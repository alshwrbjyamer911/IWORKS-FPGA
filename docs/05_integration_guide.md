# 📕 Phase 5 — Quartus II Integration Guide
## From Verilog Code to Running FPGA Hardware

> **Goal**: Compile the Verilog code in Quartus II and program it into the DE0-Nano FPGA board. By the end of this guide, your board will have LEDs reacting to real ADC signal strengths.

---

## 🖥️ Prerequisites

Before starting:
- ✅ Quartus II installed (version 13.1 recommended for DE0-Nano Cyclone IV)
- ✅ DE0-Nano board connected via USB (USB-Blaster driver installed)
- ✅ All Verilog files are in the `fpga/` directory as described in this project

---

## 📋 Overview of Steps

```
1. Create a new Quartus project
2. Add all Verilog source files
3. Set the top-level entity
4. Import pin assignments
5. Compile (Synthesize → Fit → Place & Route → Assemble)
6. Program the DE0-Nano
7. Test with real hardware
```

---

## 📂 Step 1: Create a New Quartus II Project

1. Open **Quartus II**
2. Go to: `File → New Project Wizard`
3. Fill in the dialog:

| Field | Value |
|---|---|
| **Project directory** | `C:\...\FPGA\fpga\top\` (or your full path) |
| **Project name** | `signal_detector` |
| **Top-level entity** | `top_level` ← must match the module name |

4. Click **Next** until the **Device Selection** page.

---

## 🔧 Step 2: Select the Device

On the Device Selection page:

| Field | Value |
|---|---|
| **Family** | Cyclone IV E |
| **Device** | EP4CE22F17C6 |
| **Package** | FBGA |
| **Pin count** | 256 |

> 💡 Tip: Type "EP4CE22F17C6" in the "Available devices" filter to find it quickly.

Click **Next → Next → Finish**.

---

## 📁 Step 3: Add All Verilog Source Files

Go to: `Project → Add/Remove Files in Project...`

Click **Add All** or browse and add each file:

```
fpga/top/top_level.v
fpga/pll/pll_2mhz.v
fpga/spi/ADC_CTRL.v
fpga/fsm/signal_fsm.v
```

> ⚠️ Do **NOT** add simulation testbench files (`tb_*.v`) to the synthesis project. Those are for ModelSim only.

Click **OK**.

---

## 📌 Step 4: Import Pin Assignments

**Option A: Import from .qsf file (easiest)**
```
Assignments → Import Assignments...
Browse to: fpga/top/top_level.qsf
Click OK
```

**Option B: Use Pin Planner GUI**
```
Assignments → Pin Planner
For each signal, click "Location" column and type the pin name:
  CLOCK_50 → R8
  KEY[0]   → J15
  LED[0]   → A15
  LED[1]   → A13
  LED[2]   → B13
  ADC_CS_n  → A10
  ADC_SCLK  → B10
  ADC_DIN   → B14
  ADC_DOUT  → A9
Close Pin Planner (saves automatically)
```

---

## ⚙️ Step 5: Compile the Project

Click the **▶ (Play / Start Compilation)** button, or go to:
```
Processing → Start Compilation   (Ctrl + L)
```

Quartus runs 5 stages automatically:
1. **Analysis & Synthesis** — translates Verilog into logic gates
2. **Fitter (Place & Route)** — places gates in specific FPGA cells
3. **Assembler** — creates the programming file (`.sof`)
4. **Timing Analysis** — checks all signals meet timing
5. **EDA Netlist Writer** — generates simulation netlists

**✅ Expected result:**
```
Compilation was successful!
0 errors, 0 warnings (or only minor warnings about unused signals)
```

**❌ If you get errors:**

| Error | Cause | Fix |
|---|---|---|
| `Module 'altpll' has no instance` | PLL file wrong | Make sure `pll_2mhz.v` is in the project |
| `Top-level entity not found` | Wrong entity name | Verify `TOP_LEVEL_ENTITY` = `top_level` in Settings |
| `Error (12006): Node not found` | Pin not in device | Check pin numbers against DE0-Nano manual |
| Timing violations | Clock constraints missing | Add timing constraint for CLOCK_50 in QSF |

---

## 📡 Step 6: Program the DE0-Nano

1. Connect the DE0-Nano to your PC via USB (the mini-USB cable is connected to the on-board USB-Blaster).

2. Open the programmer:
```
Tools → Programmer
```

3. If the USB-Blaster is not shown, click **Hardware Setup**:
```
Hardware Setup → Currently selected hardware: USB-Blaster [USB-0]
```

4. The `.sof` file should be auto-detected. If not, click **Add File** and browse to:
```
fpga/top/output_files/top_level.sof
```

5. Check the **"Program/Configure"** checkbox next to the `.sof` file.

6. Click **Start** → Progress bar reaches **100%** → Done!

> 💡 **Note**: `.sof` programming is NOT permanent. It lives in the FPGA's SRAM and disappears when power is removed. For permanent programming, convert to `.pof` and use the EPCS flash chip on the DE0-Nano.

---

## 🧪 Step 7: Hardware Testing

### Basic Connection Test (no antenna needed)

1. **Power up the DE0-Nano** (via USB).
2. Wait 1 second for PLL to lock.
3. **Connect a resistor voltage divider** to the ADC analog inputs:
   - To ADC IN0 (Channel 0): connect a voltage between 0V and 3.3V
   - To ADC IN1 (Channel 1): connect a different voltage

4. **Observe the LEDs**:

| Condition | Expected LED |
|---|---|
| IN0 voltage > IN1 voltage | **LED0** (leftmost) lights up |
| IN1 voltage > IN0 voltage | **LED1** (middle) lights up |
| IN0 voltage ≈ IN1 voltage | **LED2** lights up |

5. **Press KEY[0]** → This resets the system (all LEDs go off briefly, then restart).

### With Antenna Connected

1. Connect your signal conditioning circuit output to ADC IN0 and IN1.
2. Point the antenna in different directions.
3. The correct LED shows which ADC channel (antenna position) has the stronger signal.

---

## 📊 Quartus II Key Windows Reference

| Window | Opens from | Shows |
|---|---|---|
| **Pin Planner** | Assignments menu | Pin assignments table |
| **Compilation Report** | Processing menu | Synthesis/timing results |
| **Timing Analyzer** | Tools menu | Setup/Hold slack for all paths |
| **Chip Planner** | Tools menu | Physical placement of logic on FPGA |
| **Programmer** | Tools menu | Programs/configures the FPGA |

---

## ✅ Final Checklist Before Programming

```
[ ] Top-level entity set to "top_level"
[ ] Device: EP4CE22F17C6 (Cyclone IV E)  
[ ] All 4 Verilog files added to project
[ ] Pin assignments imported from top_level.qsf
[ ] Compilation: 0 errors
[ ] USB-Blaster connected and recognized
[ ] .sof file selected in Programmer
[ ] DE0-Nano powered on
[ ] "Program/Configure" checkbox checked → Start!
```
