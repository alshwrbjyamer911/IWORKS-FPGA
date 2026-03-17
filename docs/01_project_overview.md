# 📡 Phase 1 — Project Overview
# Two-Dimensional Signal Detector using FPGA
### British University in Egypt — Graduation Project

---

> **Who is this document for?**
> This document is written for someone who knows **nothing** about FPGAs, signal processing, or electronics.
> By the end of reading this, you will fully understand what the system does, why each part exists, and how everything connects together.

---

## 🌐 What Does This System Do?

Imagine you have a directional antenna (like a satellite dish, but for 5 GHz signals).
You want to automatically rotate this antenna to **always point toward the strongest signal source** in the area.

This system does exactly that:
1. The antenna picks up signals from the environment.
2. The FPGA measures and compares signal strengths **in real time**.
3. Based on which direction has the stronger signal, the system rotates a motor to point the antenna that way.

Think of it like a **radar tracker** — but instead of showing blips on a screen, it physically moves the antenna.

---

## 🧩 System Block Diagram

```
   [ RF Signal Source ]
           |
           v
   [ Pyramidal Horn Antenna ]   <── physically rotated by stepper motor
           |
  (two antenna positions compared)
           |
     ┌─────┴─────┐
     |           |
  Channel A   Channel B
  (ADC Ch0)  (ADC Ch1)
     |           |
     └─────┬─────┘
           |
   [ ADC128S022 ]        ← converts analog signal strength to digital numbers
           | (SPI)
           v
   [ DE0-Nano FPGA ]     ← reads both channels, compares them
     ├── PLL (2 MHz)
     ├── SPI Master (ADC_CTRL)
     ├── FSM (READ_A → READ_B → COMPARE)
     └── LED Output (shows which signal is stronger)
           |
           | (future: GPIO / UART)
           v
   [ Arduino Uno ]       ← receives direction command
           |
   [ TB6600 Driver ]     ← amplifies pulses to drive the motor
           |
   [ NEMA 23 Stepper Motor ] ← physically rotates the antenna
```

---

## 🔩 Hardware Components — What Each One Does

### 1. 📡 Pyramidal Horn Antenna (5 GHz, 12 dB gain)
- A **horn antenna** looks like a megaphone made of metal.
- It is highly **directional** — it picks up signals best from the direction it is pointing.
- Operating frequency: **5 GHz** (same as 5G Wi-Fi band).
- Gain of **12 dB** means it is about 16× more sensitive than a simple wire antenna.
- It is mounted on a rotating platform driven by the stepper motor.

### 2. 🌊 Rectangular Waveguide (36mm × 18mm)
- A **waveguide** is a hollow metal tube that guides radio waves, like a pipe for light.
- The dimensions (36mm × 18mm) determine the **cutoff frequency** — signals below ~4.17 GHz cannot travel through it.
- Our 5 GHz signal is well above the cutoff, so it travels through efficiently.
- Mode: **TE10** (Transverse Electric, the fundamental waveguide mode).

### 3. ⚡ ADC128S022 (Analog-to-Digital Converter)
- Converts an **analog voltage** (continuous signal) into a **12-bit digital number** (0–4095).
- Has 8 channels, but we use **Channel 0 (CH0)** and **Channel 1 (CH1)**.
- Communicates with the FPGA via **SPI** (Serial Peripheral Interface).
- Maximum clock speed: **3.2 MHz** — we use **2 MHz** to be safe.
- 12-bit resolution means: voltage range divided into 4096 steps. Tiny differences in signal power are measurable.

### 4. 🧠 DE0-Nano FPGA (Altera Cyclone IV)
- **FPGA** = Field Programmable Gate Array. It is like a chip you can program to **become any digital circuit you want**.
- Unlike a CPU (which runs one instruction at a time), the FPGA runs **many things simultaneously in hardware**.
- Our FPGA:
  - Runs at **50 MHz** system clock (50 million cycles per second).
  - Uses a **PLL** to generate a **2 MHz** clock for the SPI bus.
  - Contains an **SPI Master** module to talk to the ADC.
  - Contains an **FSM** (Finite State Machine) to coordinate reading both channels and comparing them.
  - Drives **3 LEDs** to indicate the comparison result.
- The FPGA is the "brain" of this system.

### 5. 🤖 Arduino Uno (Microcontroller)
- A simple, easy-to-program microcontroller board.
- In **Phase 1** (current): runs a pre-programmed motor control sketch.
- In **Phase 2** (future): receives angle commands from the FPGA via serial/GPIO and moves the motor to the correct position.
- Acts as a **motor driver interface** between the FPGA and the physical motor.

### 6. ⚙️ TB6600 Stepper Motor Driver
- The NEMA 23 motor needs **high current** (up to 4A per phase) that an Arduino cannot provide directly.
- The TB6600 takes **low-power logic signals** (Step, Direction) from the Arduino and converts them into **high-power signals** for the motor coils.
- Supply: **24V DC** (much higher than Arduino's 5V logic).
- Supports **microstepping**: allows finer steps than the basic 1.8°/step — e.g., 1/8 step = 0.225°/step.

### 7. 🔄 NEMA 23 Stepper Motor (57HZ76-13)
- A **stepper motor** moves in fixed, discrete steps (like a clock's second hand).
- Step angle: **1.8°** per step → **200 steps** per full 360° rotation.
- With microstepping (1/16): 3200 steps/revolution → very precise positioning.
- Used to physically rotate the horn antenna.

---

## 📊 Data Flow — Step by Step

Here is exactly what happens in **one complete measurement cycle**:

```
Step 1: [FPGA FSM enters READ_A state]
         FPGA tells ADC: "Read Channel 0 (CH0)"
         SPI clock pulses 16 times, ADC sends 12-bit result

Step 2: [FPGA captures CH0 value into adc_A register]
         Example: adc_A = 2048  (signal strength at position A)

Step 3: [FPGA FSM enters READ_B state]
         FPGA tells ADC: "Read Channel 1 (CH1)"
         SPI clock pulses 16 times, ADC sends 12-bit result

Step 4: [FPGA captures CH1 value into adc_B register]
         Example: adc_B = 3100  (signal strength at position B)

Step 5: [FPGA FSM enters COMPARE state]
         Compares adc_A (2048) vs adc_B (3100)
         → adc_B > adc_A → LED1 lights up (Channel B is stronger)

Step 6: [FPGA loops back to READ_A]
         Cycle repeats continuously, ~thousands of times per second
```

---

## 💡 Key Concepts Glossary

| Term | Plain English |
|---|---|
| **FPGA** | A chip you program to become any digital circuit |
| **PLL** | Phase-Locked Loop — generates a precise, stable clock frequency from another clock |
| **SPI** | Serial Peripheral Interface — a common protocol for chips to talk to each other using 4 wires |
| **ADC** | Analog-to-Digital Converter — measures a voltage and gives you a number |
| **FSM** | Finite State Machine — a circuit that moves through defined states in sequence |
| **12-bit** | The number the ADC gives ranges from 0 to 4095 (2^12 = 4096 levels) |
| **Stepper Motor** | A motor that moves in fixed, exact steps — perfect for precise positioning |
| **Microstepping** | Dividing one step into smaller sub-steps for finer motor control |
| **TE10 mode** | The fundamental wave pattern inside the rectangular waveguide |
| **dB (Decibel)** | A unit for measuring signal gain/loss — 12 dB gain means ~16× amplification |
| **Synthesizable** | Verilog code that Quartus can compile into actual FPGA hardware |
| **Quartus II** | Intel/Altera's software for FPGA programming |
| **ModelSim** | Software for simulating Verilog code before programming the FPGA |

---

## 📁 How to Read This Project

Read the documents in this order:

1. ✅ **This file** — Understand what the system does (you are here)
2. 📘 `docs/02_fpga_implementation.md` — Understand the Verilog code (FPGA brain)
3. 📗 `docs/03_arduino_implementation.md` — Understand the Arduino motor code
4. 📙 `docs/04_simulation_guide.md` — How to test the code before touching hardware
5. 📕 `docs/05_integration_guide.md` — How to compile and program the real hardware
6. 🗺️ `docs/06_phase2_roadmap.md` — Future improvements (auto-alignment)

---

## ✅ Summary

| What | How |
|---|---|
| Detect signal direction | Two ADC channels read signal strength |
| Compare in real-time | FPGA FSM compares 12-bit values every cycle |
| Show result | LEDs indicate which channel is stronger |
| Rotate physically | Arduino controls stepper motor via TB6600 |
| Precision | 1.8°/step (or finer with microstepping) |

> **Bottom line:** This system is a smart, real-time antenna tracker that uses an FPGA for fast signal comparison and a stepper motor for physical antenna alignment.
