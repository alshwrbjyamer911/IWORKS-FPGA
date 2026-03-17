---
marp: true
theme: default
paginate: true
backgroundColor: #0d1117
color: #c9d1d9
style: |
  section {
    font-family: 'JetBrains Mono', 'Fira Code', monospace;
    font-size: 18px;
  }
  h1 { color: #58a6ff; border-bottom: 2px solid #21262d; padding-bottom: 10px; }
  h2 { color: #79c0ff; }
  h3 { color: #56d364; }
  code { background: #161b22; color: #f0883e; padding: 2px 6px; border-radius: 4px; }
  pre { background: #161b22; border: 1px solid #30363d; border-radius: 8px; padding: 16px; }
  pre code { color: #e6edf3; background: transparent; padding: 0; }
  strong { color: #f78166; }
  em { color: #d2a8ff; }
  table { 
    border-collapse: collapse; 
    width: 100%; 
  }
  th { 
    background: #1f6feb; 
    color: #ffffff; 
    padding: 8px; 
    border: 1px solid #30363d; 
  }
  td { 
    padding: 8px; 
    border: 1px solid #30363d; 
  }
  tr:nth-child(even) td { 
    background: #161b22; 
  }
  tr:nth-child(odd) td { 
    background: #0d1117; 
  }
---

# 📡 Phase 1 — Project Overview
## Two-Dimensional Signal Detector using FPGA
### British University in Egypt — Graduation Project

---

## Who is This For?

> This document is written for someone who knows **nothing** about FPGAs, signal processing, or electronics.

By the end, you will understand:
- ✅ What the system does
- ✅ Why each part exists
- ✅ How everything connects together

---

## 🌐 What Does This System Do?

Imagine: A **directional antenna** (like a satellite dish for 5 GHz)

**Goal:** Automatically rotate the antenna to **always point toward the strongest signal source**

**How it works:**
1. Antenna picks up signals from the environment
2. FPGA measures and compares signal strengths in **real time**
3. System rotates a motor to point the antenna toward stronger signal

Think of it like a **radar tracker** that physically moves!

---

## 🧩 System Block Diagram

```
[ RF Signal Source ]
    ↓
[ Pyramidal Horn Antenna ] ← rotated by stepper motor
    ↓
┌─────┴─────┐
│           │
Channel A   Channel B (ADC)
│           │
└─────┬─────┘
    ↓
[ ADC128S022 ] ← analog to digital
    ↓ (SPI)
[ DE0-Nano FPGA ] ← brain
├─ PLL (2 MHz)
├─ SPI Master
├─ FSM (READ_A → READ_B → COMPARE)
└─ LED Output
    ↓
[ Arduino Uno ] → [ TB6600 Driver ] → [ NEMA 23 Motor ]
```

---

## 1️⃣ Pyramidal Horn Antenna (5 GHz)

- **Directional** — picks up signals best from where it points
- **5 GHz** operating frequency (5G Wi-Fi band)
- **12 dB gain** = ~16× more sensitive than simple wire
- Rotated by stepper motor on platform

---

## 2️⃣ Rectangular Waveguide (36mm × 18mm)

- **Hollow metal tube** guiding radio waves
- Dimensions determine **cutoff frequency** (~4.17 GHz)
- 5 GHz signal travels through efficiently
- Mode: **TE10** (Transverse Electric)

---

## 3️⃣ ADC128S022 (Analog-to-Digital Converter)

- Converts **analog voltage** → **12-bit digital number** (0–4095)
- **8 channels**, we use **CH0 and CH1**
- Communication: **SPI** protocol
- Max clock: **3.2 MHz** (we use **2 MHz**)
- 12-bit = 4096 steps — measures tiny signal differences

---

## 4️⃣ DE0-Nano FPGA (Altera Cyclone IV)

- **FPGA** = programmable chip that becomes any digital circuit
- Unlike CPU: runs **many things simultaneously in hardware**

**Our FPGA runs:**
- **50 MHz** system clock
- **PLL** generating **2 MHz** for SPI
- **SPI Master** communicating with ADC
- **FSM** coordinating reads and comparison
- **LED drivers** showing results

**The "brain" of the system**

---

## 5️⃣ Arduino Uno (Microcontroller)

- **Phase 1** (now): runs pre-programmed motor control sketch
- **Phase 2** (future): receives angle commands from FPGA
- Acts as **motor driver interface** to physical motor

---

## 6️⃣ TB6600 Stepper Driver

- NEMA 23 motor needs **high current** (up to 4A)
- Takes **low-power logic signals** from Arduino
- Converts to **high-power signals** for motor coils
- Supply: **24V DC** (vs Arduino's 5V)
- Supports **microstepping** for finer control

---

## 7️⃣ NEMA 23 Stepper Motor

- **Discrete steps** — like a clock's second hand
- **1.8°/step** → 200 steps per 360°
- With microstepping (1/16): 3200 steps/revolution
- **Precise positioning** for antenna rotation

---

## 📊 One Complete Measurement Cycle

```
Step 1: FPGA → ADC: "Read Channel 0"
        16 SPI clock pulses
Step 2: adc_A = 2048 (signal strength A)

Step 3: FPGA → ADC: "Read Channel 1"
        16 SPI clock pulses
Step 4: adc_B = 3100 (signal strength B)

Step 5: Compare: 3100 > 2048 → LED1 lights (B stronger)

Step 6: Loop back to Step 1 → thousands of times/second
```

---

## 💡 Key Concepts

| Term | Meaning |
|---|---|
| **FPGA** | Programmable chip → any digital circuit |
| **PLL** | Generates precise clock from another clock |
| **SPI** | 4-wire protocol for chip communication |
| **ADC** | Measures voltage → gives number |
| **FSM** | Moves through defined states sequentially |
| **12-bit** | 4096 levels (0–4095) |
| **Stepper Motor** | Fixed exact steps → precise positioning |
| **Microstepping** | Sub-steps for finer control |
| **dB** | Signal gain/loss unit (12 dB = ~16×) |

---

## 📁 How to Read This Project

Follow this order:

1. ✅ **This file** — System overview (you are here)
2. 📘 `02_fpga_implementation.md` — Verilog code
3. 📗 `03_arduino_implementation.md` — Arduino code
4. 📙 `04_simulation_guide.md` — Testing code
5. 📕 `05_integration_guide.md` — Hardware compilation
6. 🗺️ `06_phase2_roadmap.md` — Future improvements

---

## ✅ Summary

| Aspect | Method |
|---|---|
| **Detect direction** | Two ADC channels measure signal strength |
| **Real-time compare** | FPGA FSM compares every cycle |
| **Show result** | LEDs indicate stronger channel |
| **Rotate antenna** | Arduino controls stepper via TB6600 |
| **Precision** | 1.8°/step (or finer with microstepping) |

---

## Bottom Line

> This system is a **smart, real-time antenna tracker** that uses an FPGA for fast signal comparison and a stepper motor for physical antenna alignment.

🎯 **Signal Detection** → 🧠 **FPGA Processing** → 🤖 **Motor Control**
