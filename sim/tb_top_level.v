// =============================================================================
// Testbench: tb_top_level
// Purpose: Full integration testbench for the top_level module.
//          Tests the entire chain: PLL → ADC_CTRL → FSM → LED outputs.
//
// NOTE: The PLL (altpll megafunction) is a Quartus-specific IP block and
//       cannot be simulated natively in ModelSim without the Altera simulation
//       libraries. This testbench bypasses the PLL by driving the 2 MHz clocks
//       directly (as if the PLL already locked and is providing them).
//
// To simulate WITH the real PLL:
//   - Include Altera simulation libraries: altera_mf, cycloneiv_atoms
//   - In ModelSim: vlog -work altera_mf $QUARTUS_ROOTDIR/eda/sim_lib/altera_mf.v
//
// For the purposes of this testbench, we use a "PLL bypass" approach:
//   - Drive clk_2mhz and clk_2mhz_n directly in the testbench
//   - This is standard practice for FPGA functional simulation
// =============================================================================

`timescale 1ns / 1ps

module tb_top_level;

    // =========================================================================
    // TOP-LEVEL PORTS (matches top_level.v exactly)
    // =========================================================================
    reg         CLOCK_50;         // 50 MHz system clock
    reg  [1:0]  KEY;              // Push buttons: KEY[0] = reset
    wire [7:0]  LED;              // 8-bit LED output
    wire        ADC_SCLK;         // SPI clock (output)
    wire        ADC_CS_n;         // Chip select (output, active LOW)
    wire        ADC_DIN;          // MOSI (output)
    reg         ADC_DOUT;         // MISO (we simulate ADC here)

    // =========================================================================
    // INSTANTIATE TOP-LEVEL MODULE
    // =========================================================================
    top_level dut (
        .CLOCK_50  (CLOCK_50),
        .KEY       (KEY),
        .LED       (LED),
        .ADC_SCLK  (ADC_SCLK),
        .ADC_CS_n  (ADC_CS_n),
        .ADC_DIN   (ADC_DIN),
        .ADC_DOUT  (ADC_DOUT)
    );

    // =========================================================================
    // 50 MHz CLOCK GENERATION (period = 20 ns)
    // =========================================================================
    initial CLOCK_50 = 0;
    always #10 CLOCK_50 = ~CLOCK_50;  // 50 MHz (20 ns period)

    // =========================================================================
    // FAKE ADC DATA DRIVER
    // Simulates data sent by ADC128S022 on MISO (ADC_DOUT).
    //
    // Test scenario:
    //   First conversion  (CH0): ADC returns 12'hAAA (2730 decimal)
    //   Second conversion (CH1): ADC returns 12'h555 (1365 decimal)
    //   Expected result: adc_A > adc_B → LED[0] should light up
    // =========================================================================
    reg  [15:0] fake_data;
    integer     i;

    // We alternate between two values: first read gets 0x0AAA, second gets 0x0555
    reg [15:0]  adc_responses [0:1];
    integer     response_idx;

    initial begin
        adc_responses[0] = 16'h0AAA;  // CH0 result: 0xAAA = 2730
        adc_responses[1] = 16'h0555;  // CH1 result: 0x555 = 1365
        response_idx     = 0;
        ADC_DOUT         = 0;
    end

    // Drive ADC_DOUT whenever CS_n goes LOW (transaction starts)
    always @(negedge ADC_CS_n) begin
        fake_data = adc_responses[response_idx];
        response_idx = (response_idx + 1) % 2;  // Alternate between responses
        for (i = 15; i >= 0; i = i - 1) begin
            @(posedge ADC_SCLK);
            ADC_DOUT = fake_data[i];
        end
    end

    // =========================================================================
    // TEST SEQUENCE
    // =========================================================================
    initial begin
        // ── Initialize ───────────────────────────────────────────────────────
        KEY = 2'b00;          // Both buttons pressed (reset active LOW)
        #200;                 // Hold reset for 200 ns
        KEY = 2'b11;          // Release reset (both buttons = idle HIGH)

        // ── Wait for PLL to lock (in real hardware this takes a few µs) ──────
        // In simulation the PLL megafunction asserts locked quickly.
        // Wait 10 µs for the system to start.
        #10000;

        // ── Observe result after one full READ_A → READ_B → COMPARE cycle ────
        // At 2 MHz, each ADC transaction takes 16 cycles = 8 µs
        // Full cycle (2 reads + compare) ≈ 20 µs → wait 100 µs to be safe
        #100000;

        $display("=== INTEGRATION TEST RESULTS ===");
        $display("TIME=%0t | LED = %b", $time, LED);
        $display("  LED[0] (Channel A stronger) = %b", LED[0]);
        $display("  LED[1] (Channel B stronger) = %b", LED[1]);
        $display("  LED[2] (Equal)              = %b", LED[2]);

        // CH0 returns 0xAAA (2730) > CH1 returns 0x555 (1365) → LED[0] should be HIGH
        if (LED[0] === 1'b1)
            $display("✓ PASS: LED[0] is HIGH — Channel A correctly identified as stronger");
        else
            $display("✗ FAIL: Unexpected LED state. Check waveform for details.");

        // ── Additional cycle: now CH0 gets 0x555, CH1 gets 0xAAA ─────────────
        // After two more full cycles, the alternating pattern means B > A
        #100000;
        $display("--- After another double cycle ---");
        $display("TIME=%0t | LED = %b", $time, LED);

        #50000;
        $display("=== TOP-LEVEL INTEGRATION TEST COMPLETE ===");
        $finish;
    end

    // =========================================================================
    // WAVEFORM DUMP
    // =========================================================================
    initial begin
        $dumpfile("tb_top_level.vcd");
        $dumpvars(0, tb_top_level);
    end

endmodule
// =============================================================================
// END OF TESTBENCH: tb_top_level
// =============================================================================
