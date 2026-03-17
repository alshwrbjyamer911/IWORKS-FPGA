# 📙 Phase 4 — Simulation Guide
## How to Test the FPGA Code in ModelSim (Before Touching Hardware)

> Before programming a real FPGA, always simulate your code in ModelSim to check that it works correctly. Simulation costs zero hardware — bugs found in simulation save hours of debugging on the board.

---

## 🛠️ What is ModelSim?

**ModelSim** is a professional HDL simulator. You give it:
- Your Verilog design files
- A **testbench** (a special Verilog file that acts as a fake environment)

ModelSim runs the simulation and lets you see every signal in your design over time as a **waveform**.

Think of it as a **virtual oscilloscope** for your Verilog code.

---

## 📁 Simulation Files

| File | Tests |
|---|---|
| `sim/tb_ADC_CTRL.v` | SPI controller: verifies 12-bit ADC result capture |
| `sim/tb_signal_fsm.v` | FSM: verifies LED outputs for all 3 comparison cases |
| `sim/tb_top_level.v` | Full integration: tests the complete system at once |

---

## 🚀 Step-by-Step: Simulating tb_ADC_CTRL

### Step 1: Open ModelSim

Launch ModelSim from your Start Menu or Taskbar.

### Step 2: Create a New Project

```
File → New → Project...
  Project Name: tb_ADC_CTRL_sim
  Project Location: Browse to: C:\...\FPGA\sim\
  Click OK
```

### Step 3: Add Verilog Files

When asked to add items:
```
Click: "Add Existing File"
Add:  ..\fpga\spi\ADC_CTRL.v        ← the module to test
Add:  tb_ADC_CTRL.v                 ← the testbench
Click OK → Done
```

### Step 4: Compile All

```
In the Project tab: right-click on any file
→ "Compile" → "Compile All"

✅ Expected: No errors in the Transcript window
❌ If you see errors: double-check file paths were added correctly
```

### Step 5: Start Simulation

```
Simulate → Start Simulation...
  Expand: work → tb_ADC_CTRL
  Select: tb_ADC_CTRL
  Click OK
```

### Step 6: Add Signals to Waveform

```
In the "sim" panel (top left): expand tb_ADC_CTRL → dut
Right-click each signal → "Add to Wave" → Signals in design
  OR: drag all signals to the Wave window

Recommended signals to watch:
  iCLK, iCLK_n, iRST, iGO, iCH
  oCS_n, oSCLK, oDIN, iDOUT
  adc_value, adc_done
```

### Step 7: Run the Simulation

```
In the Wave window toolbar: type "run -all" in the Transcript window
    OR press F5 (Run All)
```

### Step 8: Interpret the Waveform

**What you should see:**

```
Time 0–1µs:   iRST = 0 (reset active) — all outputs idle
Time 1µs:     iRST = 1 (reset released)
Time 2µs:     iGO pulses HIGH for 1 cycle → transaction starts
Time 2–10µs:  oCS_n = LOW, oSCLK pulses 16 times
Time ~10µs:   oCS_n goes HIGH, adc_done pulses HIGH for 1 cycle
              adc_value = 0xABC (our fake ADC response)

✅ PASS if: adc_value = 12'hABC at the end of first transaction
```

---

## 🚀 Step-by-Step: Simulating tb_signal_fsm

Follow the same steps as above, but:
- Add: `fpga/fsm/signal_fsm.v` and `sim/tb_signal_fsm.v`
- Simulate: `tb_signal_fsm`

**Signals to watch:**
```
iCLK, iRST, adc_value, adc_done, iGO, iCH
led_A, led_B, led_EQ
```

**What you should see:**

```
Test A (adc_A=300 > adc_B=100):
  After COMPARE state: led_A rises to 1, led_B=0, led_EQ=0

Test B (adc_A=100 < adc_B=300):
  After COMPARE state: led_B rises to 1, led_A=0, led_EQ=0

Test C (adc_A=200 == adc_B=200):
  After COMPARE state: led_EQ rises to 1, led_A=0, led_B=0
```

The ModelSim Transcript window will also print:
```
✓ PASS: led_A is HIGH (Channel A stronger)
✓ PASS: led_B is HIGH (Channel B stronger)
✓ PASS: led_EQ is HIGH (signals equal)
✓ PASS: Handles extreme values correctly
```

---

## ⚠️ Note About top_level Simulation (PLL)

The `tb_top_level.v` testbench **bypasses the PLL** and drives the 2 MHz clocks directly. This is because the `altpll` megafunction requires Altera simulation libraries that are not always installed by default.

To simulate `tb_top_level.v` with the full PLL:
1. Locate the Altera simulation library:
   ```
   <Quartus install>\eda\sim_lib\altera_mf.v
   <Quartus install>\eda\sim_lib\cycloneive_atoms.v
   ```
2. In ModelSim, add these files first, then add your design files.
3. Compile all → simulate `tb_top_level`.

For initial verification, **simulating `tb_ADC_CTRL` and `tb_signal_fsm` separately is sufficient**.

---

## 🔍 Common Simulation Errors and Fixes

| Error | Likely Cause | Fix |
|---|---|---|
| `Module 'ADC_CTRL' not found` | File not added to project | Add `ADC_CTRL.v` to project, compile |
| `adc_value is X (unknown)` | iRST not released | Make sure testbench sets `iRST=1` after reset period |
| Waveforms all stay at 0 | Simulation ran, then ended | Type `run -all` in transcript OR check `$finish` was reached |
| `adc_done never goes HIGH` | iGO wasn't pulsed correctly | Check that tb_signal_fsm's `feed_adc_result` task fires `iGO` |
| `WARNING: [altpll] not found` | PLL simulation libs missing | Suppress warning for module-level tests; only needed for top-level |

---

## ✅ Summary

| What to do | Expected result |
|---|---|
| Run `tb_ADC_CTRL` | adc_value = 0xABC, adc_done pulses once, CS_n goes HIGH |
| Run `tb_signal_fsm` | All 4 PASS messages in Transcript |
| Run `tb_top_level` | LED[0] goes HIGH after first full cycle |
