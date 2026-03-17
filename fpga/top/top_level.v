// =============================================================================
// Module: top_level
// Description: Top-level integration module for the Two-Dimensional Signal
//              Detector on the DE0-Nano (Cyclone IV FPGA).
//
// This module wires together:
//   1. pll_2mhz     — Generates 2 MHz clocks (c0 and c1) from the 50 MHz oscillator
//   2. ADC_CTRL     — SPI master that talks to the ADC128S022 chip
//   3. signal_fsm   — FSM that reads both ADC channels and compares them
//
// Physical Pin Mapping (DE0-Nano):
//   CLOCK_50        → 50 MHz oscillator (pin R8)
//   KEY[0]          → Reset button (active LOW when pressed)
//   LED[0]          → Lit when Channel A (CH0) has stronger signal
//   LED[1]          → Lit when Channel B (CH1) has stronger signal
//   LED[2]          → Lit when both channels are equal
//   ADC_SCLK        → SPI clock to ADC128S022
//   ADC_CS_n        → Chip select to ADC128S022 (active LOW)
//   ADC_DIN         → MOSI: data sent from FPGA to ADC
//   ADC_DOUT        → MISO: data received from ADC to FPGA
//
// Notes for synthesis in Quartus II:
//   - Set "top_level" as the top-level entity in Quartus project settings
//   - Use the companion .qsf file for all pin assignments
//   - The PLL altpll will be automatically recognized by Quartus
// =============================================================================

module top_level (
    // ── System Clock & Reset ──────────────────────────────────────────────────
    input  wire CLOCK_50,     // 50 MHz oscillator on DE0-Nano (Pin R8)
    input  wire [1:0] KEY,    // Push buttons: KEY[0] = reset (active LOW)

    // ── LED Outputs ───────────────────────────────────────────────────────────
    output wire [7:0] LED,    // Onboard LEDs (active HIGH). We use [2:0].

    // ── ADC SPI Interface (connects to onboard ADC128S022 on DE0-Nano) ────────
    output wire ADC_SCLK,     // SPI Clock → ADC128S022 SCLK pin
    output wire ADC_CS_n,     // Chip Select → ADC128S022 CS_n pin (active LOW)
    output wire ADC_DIN,      // MOSI → ADC128S022 DIN pin
    input  wire ADC_DOUT      // MISO ← ADC128S022 DOUT pin
);

    // =========================================================================
    // INTERNAL WIRES — Connect modules together
    // =========================================================================

    wire        clk_2mhz;       // 2 MHz clock from PLL (c0) — drives SPI and FSM
    wire        clk_2mhz_n;     // 2 MHz clock, 180° shifted (c1) — for ADC sampling
    wire        pll_locked;     // PLL lock indicator (HIGH when PLL is stable)

    wire        sys_rst_n;      // System reset: active LOW
                                // = KEY[0] AND pll_locked (don't run before PLL locks)

    // ADC_CTRL ↔ signal_fsm interconnect wires
    wire [11:0] adc_value;      // 12-bit ADC result from ADC_CTRL to FSM
    wire        adc_done;       // Conversion complete flag from ADC_CTRL to FSM
    wire        fsm_go;         // Start conversion pulse from FSM to ADC_CTRL
    wire [2:0]  fsm_ch;         // Channel select from FSM to ADC_CTRL

    // FSM LED outputs
    wire        led_A;          // Channel A stronger
    wire        led_B;          // Channel B stronger
    wire        led_eq;         // Equal

    // =========================================================================
    // RESET LOGIC
    // Hold reset until KEY[0] is released AND PLL has locked.
    // KEY[0] is active LOW (pressed = 0), so:
    //   sys_rst_n = KEY[0] AND pll_locked
    //   → 0 (reset active) if button is pressed OR PLL not locked yet
    // =========================================================================
    assign sys_rst_n = KEY[0] & pll_locked;

    // =========================================================================
    // LED ASSIGNMENT
    // DE0-Nano has 8 LEDs (LED[7:0]). We use the first 3.
    // Unused LEDs are turned OFF.
    // =========================================================================
    assign LED[0] = led_A;     // Channel A stronger → LED0
    assign LED[1] = led_B;     // Channel B stronger → LED1
    assign LED[2] = led_eq;    // Equal               → LED2
    assign LED[7:3] = 5'b00000; // Unused LEDs OFF

    // =========================================================================
    // INSTANCE 1: PLL — pll_2mhz
    // Converts 50 MHz → 2 MHz (c0) and 2 MHz 180°-shifted (c1)
    // =========================================================================
    pll_2mhz pll_inst (
        .inclk0 (CLOCK_50),          // 50 MHz input
        .c0     (clk_2mhz),          // 2 MHz output → drives SPI and FSM
        .c1     (clk_2mhz_n),        // 2 MHz, 180° shifted → for MISO sampling
        .locked (pll_locked)         // HIGH when PLL is locked
    );

    // =========================================================================
    // INSTANCE 2: SPI Master — ADC_CTRL
    // Handles all SPI communication with the ADC128S022
    // =========================================================================
    ADC_CTRL spi_ctrl (
        // Control
        .iRST       (sys_rst_n),     // Active-LOW reset
        .iCLK       (clk_2mhz),     // 2 MHz SPI clock
        .iCLK_n     (clk_2mhz_n),   // 180°-shifted clock for sampling
        .iGO        (fsm_go),        // From FSM: start a conversion
        .iCH        (fsm_ch),        // From FSM: which channel to read

        // Results
        .adc_value  (adc_value),     // To FSM: 12-bit ADC result
        .adc_done   (adc_done),      // To FSM: conversion complete

        // SPI pins (to physical ADC chip)
        .oDIN       (ADC_DIN),       // MOSI
        .oCS_n      (ADC_CS_n),      // Chip Select
        .oSCLK      (ADC_SCLK),      // SPI Clock
        .iDOUT      (ADC_DOUT)       // MISO
    );

    // =========================================================================
    // INSTANCE 3: FSM — signal_fsm
    // Controls the READ_A → READ_B → COMPARE cycle and LED outputs
    // =========================================================================
    signal_fsm fsm_inst (
        .iCLK       (clk_2mhz),     // 2 MHz FSM clock
        .iRST       (sys_rst_n),     // Active-LOW reset

        // ADC_CTRL interface
        .adc_value  (adc_value),     // From ADC_CTRL: 12-bit result
        .adc_done   (adc_done),      // From ADC_CTRL: done flag
        .iGO        (fsm_go),        // To ADC_CTRL: start conversion
        .iCH        (fsm_ch),        // To ADC_CTRL: channel select

        // LED outputs
        .led_A      (led_A),         // LED0
        .led_B      (led_B),         // LED1
        .led_EQ     (led_eq)         // LED2
    );

endmodule
// =============================================================================
// END OF MODULE: top_level
// =============================================================================
