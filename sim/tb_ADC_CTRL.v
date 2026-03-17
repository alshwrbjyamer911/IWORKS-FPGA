// =============================================================================
// Testbench: tb_ADC_CTRL
// Purpose: Simulates the ADC128S022 ADC chip behavior and verifies that the
//          ADC_CTRL SPI master correctly sends the channel select command,
//          receives the 12-bit result, and pulses adc_done.
//
// How to run in ModelSim:
//   1. Open ModelSim
//   2. Create new project, add this file and ADC_CTRL.v
//   3. Compile All
//   4. Simulate → tb_ADC_CTRL → Run -all
//   5. Add waveforms: oSCLK, oCS_n, oDIN, iDOUT, adc_value, adc_done, iGO
//
// What to look for in the waveform:
//   - oCS_n goes LOW when conversion starts
//   - oSCLK pulses 16 times while oCS_n is LOW
//   - adc_done pulses HIGH for 1 clock cycle after 16 SCLK pulses
//   - adc_value = 12'hABC (the value we feed in as fake ADC data)
// =============================================================================

`timescale 1ns / 1ps  // Time unit = 1 nanosecond, precision = 1 picosecond

module tb_ADC_CTRL;

    // =========================================================================
    // TESTBENCH SIGNALS (these represent the "wires" in the simulation)
    // =========================================================================
    reg         iRST;          // Reset signal (active LOW)
    reg         iCLK;          // 2 MHz SPI clock
    reg         iCLK_n;        // 2 MHz, 180°-shifted clock
    reg         iGO;           // Start conversion trigger
    reg  [2:0]  iCH;           // Channel select

    wire [11:0] adc_value;     // 12-bit ADC result output
    wire        adc_done;      // Done flag output
    wire        oDIN;          // MOSI output (from FPGA to ADC)
    wire        oCS_n;         // Chip select output
    wire        oSCLK;         // SPI clock output
    reg         iDOUT;         // MISO input (we simulate ADC here)

    // =========================================================================
    // FAKE ADC DATA
    // We will inject this 16-bit pattern as iDOUT during the SPI transaction.
    // The ADC returns: [15:12] = 4'b0000 (null bits) + [11:0] = 12'hABC (result)
    // So the full 16-bit shift-out from ADC = 16'h0ABC
    // =========================================================================
    reg  [15:0] fake_adc_data;
    integer     bit_idx;       // Used to shift out the fake ADC data

    // =========================================================================
    // INSTANTIATE THE MODULE UNDER TEST
    // =========================================================================
    ADC_CTRL dut (
        .iRST      (iRST),
        .iCLK      (iCLK),
        .iCLK_n    (iCLK_n),
        .iGO       (iGO),
        .iCH       (iCH),
        .adc_value (adc_value),
        .adc_done  (adc_done),
        .oDIN      (oDIN),
        .oCS_n     (oCS_n),
        .oSCLK     (oSCLK),
        .iDOUT     (iDOUT)
    );

    // =========================================================================
    // CLOCK GENERATION
    // 2 MHz → period = 500 ns → half period = 250 ns
    // =========================================================================
    initial iCLK = 0;
    always #250 iCLK = ~iCLK;      // Toggle every 250 ns → 2 MHz

    initial iCLK_n = 1;
    always #250 iCLK_n = ~iCLK_n;  // 180°-shifted (starts HIGH)

    // =========================================================================
    // FAKE ADC: Simulate the ADC128S022 MISO (iDOUT) response
    // When CS_n goes LOW, start shifting out our fake data MSB first
    // =========================================================================
    always @(negedge oCS_n) begin
        // CS_n just went LOW — transaction is starting!
        fake_adc_data = 16'h0ABC;  // Null bits (4'b0000) + result (12'hABC)
        for (bit_idx = 15; bit_idx >= 0; bit_idx = bit_idx - 1) begin
            @(posedge oSCLK);      // Wait for each rising SCLK edge
            iDOUT = fake_adc_data[bit_idx]; // Drive MISO with next bit
        end
    end

    // =========================================================================
    // TEST SEQUENCE
    // =========================================================================
    initial begin
        // ── Initialize all signals ───────────────────────────────────────────
        iRST  = 0;           // Assert reset (active LOW = 0 means reset ON)
        iGO   = 0;
        iCH   = 3'b000;      // Channel 0
        iDOUT = 0;
        #1000;               // Hold reset for 1 µs

        iRST = 1;            // Release reset
        #1000;               // Wait for system to stabilize

        // ── Test 1: Read Channel 0 ───────────────────────────────────────────
        $display("=== TEST 1: Reading ADC Channel 0 ===");
        iCH = 3'b000;        // Select Channel 0
        iGO = 1;             // Pulse iGO for 1 clock cycle
        @(posedge iCLK);
        iGO = 0;

        // Wait for adc_done to pulse
        @(posedge adc_done);
        #100;
        $display("TIME=%0t | adc_value = 0x%h (expected 0xABC)", $time, adc_value);
        if (adc_value === 12'hABC)
            $display("✓ PASS: adc_value is correct!");
        else
            $display("✗ FAIL: adc_value is 0x%h, expected 0xABC", adc_value);

        // ── Test 2: Read Channel 1 ───────────────────────────────────────────
        #2000;
        $display("=== TEST 2: Reading ADC Channel 1 ===");
        iCH   = 3'b001;      // Select Channel 1
        iGO   = 1;
        @(posedge iCLK);
        iGO   = 0;

        @(posedge adc_done);
        #100;
        $display("TIME=%0t | adc_value = 0x%h (expected 0xABC)", $time, adc_value);

        // ── Test 3: Reset during transaction ─────────────────────────────────
        #1000;
        $display("=== TEST 3: Reset asserted mid-transaction ===");
        iGO   = 1;
        @(posedge iCLK);
        iGO   = 0;
        #100;
        iRST  = 0;           // Assert reset
        #500;
        iRST  = 1;           // Release reset
        $display("TIME=%0t | Reset released. CS_n = %b (should be 1)", $time, oCS_n);

        #5000;
        $display("=== ALL TESTS COMPLETE ===");
        $finish;             // End simulation
    end

    // =========================================================================
    // WAVEFORM DUMP (optional — for GTKWave or ModelSim waveform viewer)
    // =========================================================================
    initial begin
        $dumpfile("tb_ADC_CTRL.vcd");
        $dumpvars(0, tb_ADC_CTRL);
    end

endmodule
// =============================================================================
// END OF TESTBENCH: tb_ADC_CTRL
// =============================================================================
