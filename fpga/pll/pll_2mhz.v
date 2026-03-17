// =============================================================================
// Module: pll_2mhz
// Description: PLL (Phase-Locked Loop) wrapper for DE0-Nano (Cyclone IV)
//              Generates two 2 MHz output clocks from the 50 MHz onboard clock:
//                c0 → 2 MHz, 0° phase   (used as SPI clock and FSM clock)
//                c1 → 2 MHz, 180° phase (used for sampling ADC data on falling edge)
//
// How it works:
//   Input clock  = 50 MHz
//   Divide by 25 → Output = 50 MHz / 25 = 2 MHz
//   c1 is c0 but phase-shifted 180° so it samples data exactly between SPI edges
//
// Quartus tool: altpll megafunction (Cyclone IV compatible)
//              Generated via Quartus MegaWizard, wrapped here for project use.
// =============================================================================

module pll_2mhz (
    input  wire inclk0,    // 50 MHz input clock from DE0-Nano oscillator
    output wire c0,        // 2 MHz output clock — used by ADC_CTRL and FSM
    output wire c1,        // 2 MHz output clock, 180° shifted — used for sampling
    output wire locked     // HIGH when PLL has locked onto the input frequency
);

    // -------------------------------------------------------------------------
    // altpll instantiation
    // This is Altera's built-in PLL megafunction for Cyclone IV.
    // Parameters below configure it to divide 50 MHz by 25 to get 2 MHz.
    // -------------------------------------------------------------------------
    altpll #(
        // ── Reference clock settings ─────────────────────────────────────────
        .inclk0_input_frequency (20000),   // Input period in ps: 1/50MHz = 20,000 ps
        .clk0_divide_by         (25),      // Divide by 25 to get 2 MHz
        .clk0_multiply_by       (1),       // Multiply by 1
        .clk0_phase_shift       ("0"),     // c0: 0° phase shift

        // ── Second output clock (c1) — same frequency, 180° shifted ──────────
        .clk1_divide_by         (25),
        .clk1_multiply_by       (1),
        .clk1_phase_shift       ("250000"),// 180° shift = half period = 1/(2*2MHz)
                                           // = 250,000 ps at 2 MHz

        // ── Device family settings ────────────────────────────────────────────
        .intended_device_family ("Cyclone IV E"),
        .operation_mode         ("NORMAL"),

        // ── Other required parameters (defaults) ─────────────────────────────
        .compensate_clock       ("CLK0"),
        .clk0_duty_cycle        (50),
        .clk1_duty_cycle        (50),
        .port_clkena0           ("PORT_UNUSED"),
        .port_clkena1           ("PORT_UNUSED"),
        .self_reset_on_loss_lock("OFF"),
        .lpm_type               ("altpll")
    ) pll_inst (
        .inclk  ({1'b0, inclk0}), // {reserve, input_clock}
        .clk    ({c1, c0}),       // output clocks: {c1, c0}
        .locked (locked),         // lock signal
        // Unused ports — must be explicitly left open
        .activeclock (),
        .clkbad      (),
        .clkloss     (),
        .enable0     (),
        .enable1     (),
        .extclk      (),
        .extclkena   (),
        .fbin        (1'b1),
        .phasecounterselect (),
        .phasedone   (),
        .phasestep   (1'b1),
        .phaseupdown (1'b1),
        .scanclk     (1'b1),
        .scandataout (),
        .scandone    (),
        .scanread    (1'b0),
        .scanwrite   (1'b0),
        .sclkout0    (),
        .sclkout1    (),
        .areset      (1'b0)       // no async reset for PLL
    );

endmodule
// =============================================================================
// END OF MODULE: pll_2mhz
// =============================================================================
