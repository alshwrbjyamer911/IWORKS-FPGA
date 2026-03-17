# 📘 Phase 2 — FPGA Implementation Explained
## Two-Dimensional Signal Detector — DE0-Nano (Cyclone IV)

> **Who is this for?** Someone who read `01_project_overview.md` and now wants to understand the Verilog code in detail — step by step, like reading a story.

---

## 🧠 What is Verilog?

Verilog is a **Hardware Description Language (HDL)**.  
Instead of writing software (instructions for a CPU), you are describing **electronic circuits** in text form.

When you write `if (a > b)` in Verilog, you're not writing a software comparison — you're describing a **real hardware comparator circuit** that will be physically built inside the FPGA chip.

Think of Verilog code as a **blueprint for circuits**, not a list of instructions.

---

## 🗂️ Module Overview

The FPGA design is split into 4 modules (files):

```
top_level.v
├── pll_2mhz.v       (generates stable 2 MHz clocks)
├── ADC_CTRL.v       (talks to the ADC chip over SPI)
└── signal_fsm.v     (controls the measurement cycle, drives LEDs)
```

Each module is like a **black box** with input and output wires. The top-level module connects them all together.

---

## 🔵 Module 1: pll_2mhz.v — The Clock Generator

### Why do we need a PLL?

The DE0-Nano has a **50 MHz** crystal oscillator onboard. But our ADC can only handle a maximum SPI clock of **3.2 MHz**. We need to slow down our clock.

A **PLL (Phase-Locked Loop)** is a circuit that can multiply or divide a clock frequency with extreme precision.

| Parameter | Value |
|---|---|
| Input clock | 50 MHz |
| Divide by | 25 |
| Output c0 | 2 MHz (exactly) |
| Output c1 | 2 MHz, phase-shifted 180° |

### Why two clocks?

- **c0 (0°)** — drives the SPI master. Rising edges clock data OUT of the FPGA.
- **c1 (180°)** — used to sample data IN from the ADC. Because c1 is 180° shifted, it samples on what is effectively the **falling edge** of c0, which is exactly when the ADC is guaranteed to have its output data stable.

```
c0: ___/‾‾‾\___/‾‾‾\___   (rising = send data)
c1: ‾‾‾\___/‾‾‾\___/‾‾‾   (rising = sample ADC data — between c0 edges)
```

### Key Quartus concept: `altpll`

`altpll` is Altera/Intel's built-in PLL megafunction for Cyclone IV. You don't build a PLL from scratch — you instantiate this pre-built block and configure it with parameters (divide-by, phase shift, etc.).

---

## 🟠 Module 2: ADC_CTRL.v — The SPI Master

### What is SPI?

**SPI (Serial Peripheral Interface)** is a communication protocol that uses 4 wires:

| Wire | Direction | Purpose |
|---|---|---|
| SCLK | FPGA → ADC | Clock: synchronizes data transfer |
| CS_n | FPGA → ADC | Chip Select: active LOW, enables the ADC |
| DIN (MOSI) | FPGA → ADC | Data OUT from FPGA, IN to ADC |
| DOUT (MISO) | ADC → FPGA | Data OUT from ADC, IN to FPGA |

### The ADC128S022 SPI Frame (16 bits)

Every SPI transaction is exactly **16 clock pulses** long:

```
         Bit 15  14  13  12  11  10   9 ...  4   3   2   1   0
MOSI:    [  0    0  CH2 CH1 CH0  0   0 ...  0   0   0   0   0  ]
          ↑ Don't care   ↑ Channel select    ↑ Don't care

MISO:    [  0    0   0   0   B11 B10 B9 ... B2  B1  B0  -   -  ]
          ↑ 4 null bits  ↑ 12-bit ADC result (MSB first)
```

- **MOSI**: We send 2 zeros + the 3-bit channel select + 11 zeros
- **MISO**: ADC sends 4 null zeros + 12 bits of the conversion result

### What the module does, step by step:

```
1. iGO goes HIGH for 1 clock cycle (FSM says "start a conversion")
2. CS_n goes LOW (chip select asserted — ADC is now listening)
3. SPI clock (oSCLK = gated iCLK) starts pulsing
4. On each rising edge: shift out next bit of MOSI (channel select)
5. On each falling edge (iCLK_n): sample MISO bit from ADC, shift into shift_in register
6. After 16 clock pulses: CS_n goes HIGH (transaction ends)
7. shift_in[11:0] now holds the 12-bit ADC result
8. adc_done pulses HIGH for exactly 1 clock cycle
9. FSM reads adc_value and stores it
```

### The shift register trick

Instead of counting which bit to send/receive, we use a **shift register**:
- `shift_out` starts with our 16-bit MOSI frame
- Every clock, we shift it LEFT by 1: `shift_out <= {shift_out[14:0], 1'b0}`
- The MSB (`shift_out[15]`) is always connected to `oDIN` — automatically sending the right bit each cycle

---

## 🟢 Module 3: signal_fsm.v — The Brain (Finite State Machine)

### What is an FSM?

An **FSM (Finite State Machine)** is a circuit that can only be in **one state at a time** and moves between states based on inputs.

Think of a traffic light:
```
RED → wait 30s → GREEN → wait 25s → YELLOW → wait 5s → RED → ...
```
Our FSM has 4 states:

### State Diagram

```
         ┌──────────────────────────────────────────────────────┐
         ↓                                                       │
    ┌─────────┐   iGO=1       ┌─────────┐   adc_done   ┌──────────┐
    │  IDLE   │ ────────────→ │  READ_A │ ──────────→  │  READ_B  │
    └─────────┘               └─────────┘              └──────────┘
                                                             │
                                                        adc_done
                                                             │
                                                             ↓
                                                       ┌──────────┐
                                                       │ COMPARE  │
                                                       └──────────┘
                                                             │
                                                      (loop back)
                                                             │
                                                             ↓
                                                          READ_A
```

### What happens in each state:

| State | Action | Duration |
|---|---|---|
| **IDLE** | Clear everything, wait | 1 cycle, then → READ_A |
| **READ_A** | Set iCH=0, pulse iGO, wait for adc_done | ~16 SPI clocks (~8 µs at 2 MHz) |
| **READ_B** | Set iCH=1, pulse iGO, wait for adc_done | ~8 µs |
| **COMPARE** | Compare adc_A vs adc_B, set LEDs | 1 clock cycle |

### The comparison logic (synthesized as a comparator circuit)

```verilog
if (adc_A > adc_B)  → led_A  = 1, led_B = 0, led_EQ = 0
if (adc_B > adc_A)  → led_A  = 0, led_B = 1, led_EQ = 0
if (adc_A == adc_B) → led_A  = 0, led_B = 0, led_EQ = 1
```

The Quartus synthesizer converts this `if/else` chain directly into a **combinational comparator** made of logic gates inside the FPGA fabric.

---

## 🔴 Module 4: top_level.v — The Director

This module does **no logic of its own**. Its only job is to:
1. **Instantiate** the other three modules (create them inside the FPGA)
2. **Wire** their signals together using internal wires
3. **Map** internal signals to the physical DE0-Nano pins (LEDs, SPI pins, clock)

### Reset Logic

```verilog
assign sys_rst_n = KEY[0] & pll_locked;
```

- Reset is only released when: KEY[0] is released (=1) **AND** PLL has locked (=1)
- This prevents the system from starting with an unstable clock

### LED Mapping

```
LED[0] ← led_A   (Channel A stronger)
LED[1] ← led_B   (Channel B stronger)
LED[2] ← led_EQ  (Equal)
LED[7:3] ← 0     (Unused, driven LOW)
```

---

## ⏱️ Timing: How Long Does One Cycle Take?

At 2 MHz:
- 1 clock period = 500 ns
- 16 SPI clocks = 8 µs (one ADC conversion)
- 2 conversions (CH0 + CH1) = 16 µs
- COMPARE state = 1 cycle = 0.5 µs
- **Total cycle time ≈ 16.5 µs**
- **Measurement rate ≈ 60,000 comparisons per second!**

The system is comparing signal strengths **60,000 times every second** — far faster than any physical signal changes would require.

---

## 🔌 DE0-Nano ADC Connection

The DE0-Nano board has the ADC128S022 chip **already soldered on the board** and connected to the FPGA via dedicated trace. You don't need to wire any external ADC — the onboard pins are:

| FPGA Pin | Signal | Description |
|---|---|---|
| PIN_A10 | ADC_CS_n | SPI Chip Select |
| PIN_B10 | ADC_SCLK | SPI Clock |
| PIN_B14 | ADC_DIN | SPI MOSI |
| PIN_A9 | ADC_DOUT | SPI MISO |

> ⚠️ **Important**: To measure external RF signal voltages, you connect the output of your signal conditioning circuit to the ADC's analog input pins (IN0, IN1) on the DE0-Nano's expansion header.

---

## ✅ Summary Table

| File | What it does | Key concept |
|---|---|---|
| `pll_2mhz.v` | Converts 50 MHz → 2 MHz | PLL, clock division, phase shift |
| `ADC_CTRL.v` | Reads ADC via SPI | SPI protocol, shift registers, MISO sampling |
| `signal_fsm.v` | Coordinates reading + comparing | FSM, state transitions, comparator |
| `top_level.v` | Connects everything + pin map | Module instantiation, wire connections |
| `top_level.qsf` | Quartus pin assignments | Physical I/O mapping |
