// =============================================================================
// Testbench: tb_signal_fsm
// Purpose: Verifies the signal_fsm module by:
//   1. Feeding mock ADC values (adc_value) when adc_done is pulsed
//   2. Checking that the correct LED output goes HIGH after COMPARE state
//
// Test Cases:
//   Test A: adc_A = 300, adc_B = 100  → led_A should be HIGH
//   Test B: adc_A = 100, adc_B = 300  → led_B should be HIGH
//   Test C: adc_A = 200, adc_B = 200  → led_EQ should be HIGH
//
// How to run in ModelSim:
//   1. Add this file and signal_fsm.v to your ModelSim project
//   2. Compile All → Simulate → Run -all
//   3. Add waveforms: state, adc_value, adc_done, iGO, iCH, led_A, led_B, led_EQ
// =============================================================================

`timescale 1ns / 1ps

module tb_signal_fsm;

    // =========================================================================
    // SIGNAL DECLARATIONS
    // =========================================================================
    reg         iCLK;          // 2 MHz clock
    reg         iRST;          // Active-LOW reset

    // Signals FROM tb → signal_fsm (we control adc_value and adc_done)
    reg  [11:0] adc_value;     // We feed mock ADC results here
    reg         adc_done;      // We pulse this to signal "ADC conversion complete"

    // Signals FROM signal_fsm → tb (we observe these)
    wire        iGO;           // FSM requests a new conversion
    wire [2:0]  iCH;           // FSM selects channel
    wire        led_A;
    wire        led_B;
    wire        led_EQ;

    // =========================================================================
    // INSTANCE: signal_fsm (Device Under Test)
    // =========================================================================
    signal_fsm dut (
        .iCLK      (iCLK),
        .iRST      (iRST),
        .adc_value (adc_value),
        .adc_done  (adc_done),
        .iGO       (iGO),
        .iCH       (iCH),
        .led_A     (led_A),
        .led_B     (led_B),
        .led_EQ    (led_EQ)
    );

    // =========================================================================
    // CLOCK: 2 MHz → 500 ns period
    // =========================================================================
    initial iCLK = 0;
    always #250 iCLK = ~iCLK;

    // =========================================================================
    // HELPER TASK: feed_adc_result
    // Simulates the ADC completing a conversion:
    //   - Sets adc_value to the given value
    //   - Waits for FSM to issue iGO, then pulses adc_done for 1 clock
    // =========================================================================
    task feed_adc_result;
        input [11:0] value;
        begin
            // Wait for FSM to request a conversion (iGO HIGH)
            wait (iGO == 1);
            @(posedge iCLK);     // Let iGO be captured
            // Simulate ADC conversion delay (8 SPI clock cycles ~ 4 µs at 2 MHz)
            repeat(8) @(posedge iCLK);
            adc_value = value;   // Set the result value
            adc_done  = 1;       // Pulse done for 1 clock cycle
            @(posedge iCLK);
            adc_done  = 0;       // De-assert done
        end
    endtask

    // =========================================================================
    // TEST SEQUENCE
    // =========================================================================
    initial begin
        // ── Initialize ───────────────────────────────────────────────────────
        iRST     = 0;
        adc_value = 12'd0;
        adc_done  = 0;
        #1000;

        iRST = 1;            // Release reset → FSM enters IDLE → moves to READ_A
        #500;

        // ── TEST A: Channel A stronger ───────────────────────────────────────
        $display("=== TEST A: adc_A=300 > adc_B=100 → expect led_A=1 ===");

        // FSM in READ_A → feed Channel 0 result
        feed_adc_result(12'd300);   // adc_A = 300

        // FSM in READ_B → feed Channel 1 result
        feed_adc_result(12'd100);   // adc_B = 100

        // FSM moves to COMPARE — wait 2 clock cycles for outputs to settle
        repeat(2) @(posedge iCLK);

        $display("TIME=%0t | led_A=%b led_B=%b led_EQ=%b", $time, led_A, led_B, led_EQ);
        if (led_A === 1 && led_B === 0 && led_EQ === 0)
            $display("✓ PASS: led_A is HIGH (Channel A stronger)");
        else
            $display("✗ FAIL: unexpected LED state");

        // ── TEST B: Channel B stronger ───────────────────────────────────────
        #1000;
        $display("=== TEST B: adc_A=100 < adc_B=300 → expect led_B=1 ===");

        feed_adc_result(12'd100);   // adc_A = 100
        feed_adc_result(12'd300);   // adc_B = 300

        repeat(2) @(posedge iCLK);

        $display("TIME=%0t | led_A=%b led_B=%b led_EQ=%b", $time, led_A, led_B, led_EQ);
        if (led_A === 0 && led_B === 1 && led_EQ === 0)
            $display("✓ PASS: led_B is HIGH (Channel B stronger)");
        else
            $display("✗ FAIL: unexpected LED state");

        // ── TEST C: Equal channels ────────────────────────────────────────────
        #1000;
        $display("=== TEST C: adc_A=200 == adc_B=200 → expect led_EQ=1 ===");

        feed_adc_result(12'd200);   // adc_A = 200
        feed_adc_result(12'd200);   // adc_B = 200

        repeat(2) @(posedge iCLK);

        $display("TIME=%0t | led_A=%b led_B=%b led_EQ=%b", $time, led_A, led_B, led_EQ);
        if (led_A === 0 && led_B === 0 && led_EQ === 1)
            $display("✓ PASS: led_EQ is HIGH (signals equal)");
        else
            $display("✗ FAIL: unexpected LED state");

        // ── TEST D: Extreme values ────────────────────────────────────────────
        #1000;
        $display("=== TEST D: adc_A=4095 (max) vs adc_B=0 (min) → expect led_A=1 ===");

        feed_adc_result(12'hFFF);   // adc_A = 4095 (maximum 12-bit value)
        feed_adc_result(12'h000);   // adc_B = 0    (minimum)

        repeat(2) @(posedge iCLK);

        $display("TIME=%0t | led_A=%b led_B=%b led_EQ=%b", $time, led_A, led_B, led_EQ);
        if (led_A === 1)
            $display("✓ PASS: Handles extreme values correctly");
        else
            $display("✗ FAIL: Extreme value test failed");

        #5000;
        $display("=== ALL FSM TESTS COMPLETE ===");
        $finish;
    end

    // =========================================================================
    // WAVEFORM DUMP
    // =========================================================================
    initial begin
        $dumpfile("tb_signal_fsm.vcd");
        $dumpvars(0, tb_signal_fsm);
    end

endmodule
// =============================================================================
// END OF TESTBENCH: tb_signal_fsm
// =============================================================================
