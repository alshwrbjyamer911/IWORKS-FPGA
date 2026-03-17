# 🗺️ Phase 2 Roadmap — Full Auto-Alignment System
## Future Integration: FPGA + Arduino Together

> **Current status (Phase 1):** FPGA detects which ADC channel has the stronger signal and lights an LED. Arduino can rotate the motor with manual serial commands.
>
> **Phase 2 goal:** FPGA detects the strongest signal direction, tells the Arduino the target angle via serial/GPIO, and the Arduino automatically rotates the antenna to that direction — fully autonomous tracking.

---

## 🔭 Phase 2 Block Diagram

```
     [ RF Signal Sources in environment ]

           Position 0°    Position 90°   Position 180°  ...
               ↓               ↓               ↓
          [  ADC CH0   ] [ ADC CH1   ] [ ADC CH2   ] ...
                 \              |              /
                  ──────────────────────────────
                                |
                        [ DE0-Nano FPGA ]
                         ┌────────────────────┐
                         │  Extended FSM:     │
                         │  READ_CH0          │
                         │  READ_CH1          │
                         │  READ_CH2          │
                         │  ...               │
                         │  FIND_MAX → angle  │
                         └────────────────────┘
                                |
                         UART / GPIO ("ANGLE:135")
                                |
                         [ Arduino Uno ]
                         [ rotateToAngle(135) ]
                                |
                         [ TB6600 Driver ]
                                |
                         [ NEMA 23 Motor ]
                                |
                         [ Horn Antenna rotates to 135° ]
```

---

## 📋 Phase 2 Feature List

### Feature 1: Multi-Channel Scan (FPGA)

Extend the FSM from 2-channel comparison to N-channel comparison:
- Read CH0, CH1, CH2, ... CHn sequentially
- Track the channel with the maximum ADC value
- Convert the winning channel number to an angle

**Example with 4 channels (90° apart):**
```
CH0 → 0°
CH1 → 90°
CH2 → 180°
CH3 → 270°
```

### Feature 2: FPGA → Arduino Communication

Add a UART transmitter module to the FPGA that sends the detected angle as an ASCII string.

**Protocol:**
```
FPGA sends via UART (9600 baud, 8N1):   "ANGLE:135\n"
Arduino receives via Serial.readString(): "ANGLE:135"
Arduino calls:                            rotateToAngle(135)
```

The Arduino sketch's `processCommand()` already supports `"ANGLE:N"` — no changes needed there.

**Alternative (simpler Phase 2 approach): GPIO encoding**
Use 4 GPIO pins from FPGA to encode angles in 4-bit binary:
```
FPGA GPIO[3:0]    →    Arduino Digital Pins [7:4]
0000 = 0°         →    Sector 0
0001 = 45°        →    Sector 1
0010 = 90°        →    Sector 2
...
1111 = 315°        →    Sector 15
```

### Feature 3: Full 360° Scan

Add a scan mode where the Arduino slowly rotates the antenna 360° while the FPGA samples ADC values at each step. After the full scan:
1. FPGA finds the angle with the highest ADC value
2. FPGA sends that angle to Arduino
3. Arduino homes to that angle

---

## 🛠️ Implementation Plan (Phase 2 Verilog)

### New FPGA Module: `uart_tx.v`

```verilog
// Transmits 8-bit ASCII characters at configurable baud rate
module uart_tx (
    input  wire       iCLK,      // System clock
    input  wire       iRST,      // Reset
    input  wire [7:0] tx_data,   // Byte to send
    input  wire       tx_start,  // Pulse to begin transmission
    output wire       tx_serial, // UART TX pin → Arduino RX
    output wire       tx_busy    // HIGH while transmitting
);
```

### Extended FSM: `signal_fsm_v2.v`

```
States:
IDLE → SCAN_CH0 → SCAN_CH1 → SCAN_CH2 → ... → SCAN_CHn → FIND_MAX → SEND_ANGLE → IDLE

FIND_MAX state: compare all saved values, find winner channel
SEND_ANGLE state: convert winner channel to angle, send via UART
```

### Top-Level v2 Additions

```verilog
// New signals for Phase 2
output wire UART_TX;          // Serial line to Arduino RX
input  wire UART_RX;          // Optional: receive confirmation from Arduino
output wire [3:0] ANGLE_GPIO; // Alternative: 4-bit GPIO encoding
```

---

## 📐 Angle-to-Channel Mapping Table

| Channel | Angle | ADC Input | Notes |
|---|---|---|---|
| CH0 | 0° | IN0 | Antenna pointing North |
| CH1 | 45° | IN1 | |
| CH2 | 90° | IN2 | |
| CH3 | 135° | IN3 | |
| CH4 | 180° | IN4 | |
| CH5 | 225° | IN5 | |
| CH6 | 270° | IN6 | |
| CH7 | 315° | IN7 | ADC128S022 supports 8 channels max |

> For finer resolution: use fewer channels but add a second-pass scan around the coarse maximum angle.

---

## ⚡ Phase 2 Hardware Changes Needed

| What | Change |
|---|---|
| **FPGA GPIO → Arduino** | Connect DE0-Nano GPIO pin to Arduino Pin 0 (RX) via a **voltage divider** (FPGA = 3.3V, Arduino = 5V tolerant but safer with divider) |
| **ADC inputs** | Connect signal conditioning circuit outputs to IN0–IN7 on DE0-Nano ADC header |
| **Motor position tracking** | Add an encoder or limit switch to know the current antenna angle |
| **Power supply** | Ensure 24V supply for TB6600, separate 5V for Arduino, 3.3V from DE0-Nano USB |

---

## 🛡️ Voltage Level Warning

```
DE0-Nano GPIO: 3.3V logic
Arduino Uno:   5V logic

FPGA → Arduino: Use voltage divider (1kΩ + 2kΩ) to drop 3.3V → 2.4V (safe for Arduino)
Arduino → FPGA: Use voltage divider to drop 5V → 3.3V (PROTECT the FPGA!)
```

**Simple voltage divider for Arduino → FPGA:**
```
Arduino Pin ──→ [2.2kΩ] ──→ FPGA GPIO
                              ↑
                           [3.3kΩ]
                              ↓
                              GND
```

---

## 📅 Suggested Development Order (Phase 2)

1. ✅ **Start from Phase 1** (current project — already done)
2. [ ] **Write `uart_tx.v`** — FPGA UART transmitter module + testbench
3. [ ] **Write `signal_fsm_v2.v`** — extend FSM for N channels + SEND_ANGLE state
4. [ ] **Update `top_level.v`** — add UART TX port, connect to Arduino
5. [ ] **Test UART** — ModelSim: verify FPGA sends correct ASCII string
6. [ ] **Test hardware** — Use USB-to-Serial adapter to monitor what FPGA sends
7. [ ] **Update Arduino sketch** — connect to Serial for FPGA commands (already ready!)
8. [ ] **Full integration test** — rotate antenna, FPGA detects, Arduino aligns

---

## ✅ Phase 2 Done Criteria

The system is complete when:
- [ ] Antenna scans 360° automatically
- [ ] FPGA identifies the angle of the strongest signal
- [ ] Arduino receives the angle and rotates to it without human intervention
- [ ] The LED on FPGA shows the selected channel even during rotation
- [ ] System can re-scan and re-align if signal source moves
