// =============================================================================
// Module: ADC_CTRL (SPI Master Controller for ADC128S022)
// Description: Implements a full SPI Master to communicate with the ADC128S022
//              12-bit, 8-channel ADC using SPI Mode 0, MSB-first protocol.
//
// ── How the ADC128S022 SPI Protocol Works ────────────────────────────────────
//
//   The ADC uses a 16-bit SPI frame per conversion:
//
//   MOSI (oDIN) frame sent TO the ADC:
//   Bit 15-14: Don't care (0)
//   Bit 13-11: Channel select (iCH[2:0]) — which channel to read NEXT cycle
//   Bit 10-0:  Don't care (0)
//
//   MISO (iDOUT) frame received FROM the ADC:
//   Bit 15-12: "0" (leading zeros / null bits — ignore these)
//   Bit 11-0:  12-bit conversion result (MSB first)
//
//   Timing:
//   - CS_n (oCS_n) must be LOW for the entire 16-bit transaction
//   - Data is shifted on the RISING edge of SCLK (SPI Mode 0)
//   - We sample iDOUT on the FALLING edge (which iCLK_n provides, being 180° shifted)
//   - After 16 SCLK pulses, CS_n goes HIGH and adc_done pulses HIGH for 1 cycle
//
// ── Signal Descriptions ──────────────────────────────────────────────────────
//   iRST        : Active-LOW reset. Resets the module to IDLE state.
//   iCLK        : 2 MHz SPI clock (c0 from PLL). Drives SCLK.
//   iCLK_n      : 2 MHz, 180° shifted clock (c1 from PLL). Used to sample iDOUT.
//   iGO         : Pulse HIGH for 1 cycle to start a conversion.
//   iCH[2:0]    : ADC channel to read (0 = CH0 = Channel A, 1 = CH1 = Channel B).
//   adc_value   : 12-bit result from the ADC (valid when adc_done = 1).
//   adc_done    : Pulses HIGH for 1 clock cycle when conversion is complete.
//   oDIN        : SPI MOSI (Master Out, Slave In) → goes to ADC DIN pin.
//   oCS_n       : SPI Chip Select, active LOW → goes to ADC CS_n pin.
//   oSCLK       : SPI clock output → goes to ADC SCLK pin.
//   iDOUT       : SPI MISO (Master In, Slave Out) → from ADC DOUT pin.
// =============================================================================

module ADC_CTRL (
    // ── Control signals ───────────────────────────────────────────────────────
    input  wire        iRST,          // Active-LOW reset
    input  wire        iCLK,          // 2 MHz SPI clock (drives SCLK)
    input  wire        iCLK_n,        // 2 MHz, 180° shifted (used for MISO sampling)
    input  wire        iGO,           // Start conversion (pulse HIGH for 1 cycle)
    input  wire [2:0]  iCH,           // ADC channel select (3-bit: 000=CH0, 001=CH1, ...)

    // ── Output results ────────────────────────────────────────────────────────
    output reg  [11:0] adc_value,     // 12-bit ADC conversion result
    output reg         adc_done,      // Pulses HIGH for 1 cycle when result is ready

    // ── SPI interface (connect directly to ADC128S022 pins) ──────────────────
    output wire        oDIN,          // SPI MOSI: data sent TO the ADC
    output reg         oCS_n,         // SPI Chip Select: LOW during transaction
    output wire        oSCLK,         // SPI Clock: gated 2 MHz clock
    input  wire        iDOUT          // SPI MISO: data received FROM the ADC
);

    // =========================================================================
    // INTERNAL REGISTERS
    // =========================================================================

    reg [3:0]  spi_bit_cnt;    // Counts 0 to 15 (16 bits per SPI frame)
    reg [15:0] shift_out;      // Data we send to ADC (channel select embedded)
    reg [11:0] shift_in;       // Shift register to collect 12-bit ADC result
    reg        busy;           // 1 = transaction in progress, 0 = idle

    // =========================================================================
    // SPI CLOCK GATING
    // The SCLK only runs while CS_n is LOW (transaction active).
    // When idle (CS_n=1), SCLK is stopped LOW (SPI Mode 0 idle state).
    // =========================================================================
    assign oSCLK = iCLK & ~oCS_n;  // Gate: SCLK = clock AND (CS_n is LOW)

    // =========================================================================
    // SPI MOSI: Drive oDIN from the MSB of shift_out register
    // =========================================================================
    assign oDIN = shift_out[15];    // Always send the top bit (MSB first)

    // =========================================================================
    // STATE MACHINE: Runs on iCLK (rising edge)
    // Controls: CS_n, shift_out (MOSI), bit counter, busy flag
    // =========================================================================
    always @(posedge iCLK or negedge iRST) begin
        if (!iRST) begin
            // ── Synchronous Reset ─────────────────────────────────────────────
            oCS_n       <= 1'b1;     // Deassert chip select (idle HIGH)
            spi_bit_cnt <= 4'd0;
            shift_out   <= 16'd0;
            busy        <= 1'b0;
            adc_done    <= 1'b0;
        end
        else begin
            adc_done <= 1'b0;        // Default: adc_done is LOW (pulse only 1 cycle)

            if (!busy && iGO) begin
                // ── iGO received: Start a new 16-bit SPI transaction ──────────
                // Build the 16-bit MOSI frame:
                //   [15:14] = 2'b00 (don't care)
                //   [13:11] = iCH  (channel select — tells ADC which channel to read NEXT time)
                //   [10:0]  = 11'b0 (don't care)
                shift_out   <= {2'b00, iCH, 11'b0};
                oCS_n       <= 1'b0;     // Assert chip select (start transaction)
                spi_bit_cnt <= 4'd0;
                busy        <= 1'b1;
            end
            else if (busy) begin
                // ── Transaction in progress: shift out one bit per clock ───────
                if (spi_bit_cnt < 4'd15) begin
                    // Shift MOSI data left (send next bit)
                    shift_out   <= {shift_out[14:0], 1'b0};
                    spi_bit_cnt <= spi_bit_cnt + 1'b1;
                end
                else begin
                    // ── All 16 bits sent/received: end transaction ─────────────
                    oCS_n       <= 1'b1;  // Deassert chip select
                    busy        <= 1'b0;
                    adc_done    <= 1'b1;  // Pulse done flag HIGH for 1 cycle
                    adc_value   <= shift_in; // Latch the captured 12-bit result
                end
            end
        end
    end

    // =========================================================================
    // MISO SAMPLING: Runs on iCLK_n (180°-shifted = falling edge of SCLK)
    // We sample iDOUT on the falling edge of SCLK to meet ADC setup/hold times.
    // The ADC shifts out data on rising edge, so sampling on falling edge
    // guarantees the data is stable.
    //
    // The ADC DOUT frame (MSB first, bits 15 down to 0):
    //   Bits [15:12] → null bits (0s from ADC) — we receive but discard these
    //   Bits [11:0]  → actual 12-bit conversion result
    //
    // We use a 4-bit counter (spi_bit_cnt from the main clock domain) 
    // to decide when to start collecting. The first 4 bits received are null.
    // =========================================================================
    always @(posedge iCLK_n or negedge iRST) begin
        if (!iRST) begin
            shift_in <= 12'd0;
        end
        else begin
            if (busy) begin
                // Shift in bits from ADC on each falling SCLK edge
                // The first 4 bits (null) are shifted in too, but get overwritten.
                // After 16 shifts, shift_in[11:0] holds the 12-bit result.
                shift_in <= {shift_in[10:0], iDOUT}; // Left-shift, insert new bit at LSB
            end
        end
    end

endmodule
// =============================================================================
// END OF MODULE: ADC_CTRL
// =============================================================================
