// =============================================================================
// Module: signal_fsm
// Description: Finite State Machine (FSM) that:
//   1. Reads ADC Channel 0 (signal strength A) via ADC_CTRL
//   2. Reads ADC Channel 1 (signal strength B) via ADC_CTRL
//   3. Compares both values and drives 3 LED outputs:
//        LED0 (led_A) → Channel A has stronger signal (adc_A > adc_B)
//        LED1 (led_B) → Channel B has stronger signal (adc_B > adc_A)
//        LED2 (led_EQ)→ Both channels are equal (adc_A == adc_B)
//   4. Loops back to READ_A continuously
//
// FSM State Diagram:
//
//    RESET ──→ READ_A ──(adc_done)──→ READ_B ──(adc_done)──→ COMPARE ──→ READ_A
//               ▲                                                           |
//               └───────────────────────────────────────────────────────────┘
//
// ── States ───────────────────────────────────────────────────────────────────
//   IDLE    (2'b00): Wait state after reset.
//   READ_A  (2'b01): Trigger ADC read on channel 0. Wait for adc_done.
//   READ_B  (2'b10): Trigger ADC read on channel 1. Wait for adc_done.
//   COMPARE (2'b11): Compare adc_A vs adc_B. Update LED outputs.
// =============================================================================

module signal_fsm (
    // ── System signals ────────────────────────────────────────────────────────
    input  wire        iCLK,          // 2 MHz FSM clock (same as SPI clock c0)
    input  wire        iRST,          // Active-LOW reset

    // ── ADC_CTRL interface ────────────────────────────────────────────────────
    input  wire [11:0] adc_value,     // 12-bit result from ADC_CTRL
    input  wire        adc_done,      // Pulses HIGH when ADC result is ready
    output reg         iGO,           // Pulses HIGH to start an ADC conversion
    output reg  [2:0]  iCH,           // Channel select sent to ADC_CTRL

    // ── LED outputs (active HIGH) ─────────────────────────────────────────────
    output reg         led_A,         // LED0: Channel A is stronger
    output reg         led_B,         // LED1: Channel B is stronger
    output reg         led_EQ         // LED2: Both channels are equal
);

    // =========================================================================
    // STATE ENCODING
    // =========================================================================
    localparam IDLE    = 2'b00;      // Idle after reset
    localparam READ_A  = 2'b01;      // Reading ADC Channel 0
    localparam READ_B  = 2'b10;      // Reading ADC Channel 1
    localparam COMPARE = 2'b11;      // Comparing results, updating LEDs

    // =========================================================================
    // INTERNAL REGISTERS
    // =========================================================================
    reg [1:0]  state;                // Current FSM state (2 bits → 4 possible states)
    reg [11:0] adc_A;                // Stored 12-bit result from Channel 0
    reg [11:0] adc_B;                // Stored 12-bit result from Channel 1

    // =========================================================================
    // SEQUENTIAL LOGIC — FSM State Register
    // Runs on the rising edge of iCLK (2 MHz)
    // =========================================================================
    always @(posedge iCLK or negedge iRST) begin
        if (!iRST) begin
            // ── Reset: go to IDLE, clear all outputs ──────────────────────────
            state  <= IDLE;
            adc_A  <= 12'd0;
            adc_B  <= 12'd0;
            led_A  <= 1'b0;
            led_B  <= 1'b0;
            led_EQ <= 1'b0;
            iGO    <= 1'b0;
            iCH    <= 3'b000;
        end
        else begin
            // Default: keep iGO LOW (pulsed for only 1 cycle when needed)
            iGO <= 1'b0;

            case (state)

                // ── IDLE ───────────────────────────────────────────────────────
                // After reset, immediately move to READ_A to start the measurement loop
                IDLE: begin
                    state <= READ_A;
                end

                // ── READ_A ─────────────────────────────────────────────────────
                // Select ADC Channel 0 and trigger a conversion.
                // Wait until adc_done goes HIGH, then capture the result.
                READ_A: begin
                    iCH <= 3'b000;           // Point ADC_CTRL to Channel 0

                    if (!adc_done) begin
                        // Conversion not yet complete — trigger it by pulsing iGO
                        // Note: We only issue iGO once. The '!adc_done' condition 
                        // keeps us here until ADC_CTRL signals completion.
                        iGO <= 1'b1;         // Start conversion (pulses 1 cycle)
                    end
                    else begin
                        // adc_done = 1 → ADC has finished. Capture result.
                        adc_A <= adc_value;  // Store Channel 0 result in adc_A
                        state <= READ_B;     // Move to next state
                    end
                end

                // ── READ_B ─────────────────────────────────────────────────────
                // Select ADC Channel 1 and trigger a conversion.
                // Wait until adc_done goes HIGH, then capture the result.
                READ_B: begin
                    iCH <= 3'b001;           // Point ADC_CTRL to Channel 1

                    if (!adc_done) begin
                        iGO <= 1'b1;         // Start conversion
                    end
                    else begin
                        // adc_done = 1 → Capture Channel 1 result
                        adc_B <= adc_value;  // Store Channel 1 result in adc_B
                        state <= COMPARE;    // Move to compare state
                    end
                end

                // ── COMPARE ────────────────────────────────────────────────────
                // Compare adc_A vs adc_B and drive LED outputs accordingly.
                // Then immediately loop back to READ_A for the next cycle.
                COMPARE: begin
                    // Compare the two 12-bit values (simple unsigned comparison)
                    if (adc_A > adc_B) begin
                        // Channel A has stronger signal
                        led_A  <= 1'b1;      // LED0 ON
                        led_B  <= 1'b0;      // LED1 OFF
                        led_EQ <= 1'b0;      // LED2 OFF
                    end
                    else if (adc_B > adc_A) begin
                        // Channel B has stronger signal
                        led_A  <= 1'b0;      // LED0 OFF
                        led_B  <= 1'b1;      // LED1 ON
                        led_EQ <= 1'b0;      // LED2 OFF
                    end
                    else begin
                        // Both channels are equal (rare, but handled)
                        led_A  <= 1'b0;      // LED0 OFF
                        led_B  <= 1'b0;      // LED1 OFF
                        led_EQ <= 1'b1;      // LED2 ON
                    end

                    // Loop back — start a fresh measurement cycle
                    state <= READ_A;
                end

                // ── Default (safety net) ────────────────────────────────────────
                default: state <= IDLE;

            endcase
        end
    end

endmodule
// =============================================================================
// END OF MODULE: signal_fsm
// =============================================================================
