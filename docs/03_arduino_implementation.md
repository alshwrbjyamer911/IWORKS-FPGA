# 📗 Phase 3 — Arduino Motor Controller Explained
## Stepper Motor Control with NEMA 23 + TB6600 + Arduino Uno

> **Who is this for?** Someone who wants to understand how the Arduino controls the physical antenna rotation, including the wiring, timing, and math behind motor speed.

---

## 🔄 What is a Stepper Motor?

A **stepper motor** is a special type of electric motor that rotates in **fixed, discrete steps** rather than spinning freely.

Regular motor:
```
Apply voltage → spins freely at some speed (not precise)
```

Stepper motor:
```
1 pulse → moves exactly 1.8° (guaranteed, repeatable)
200 pulses → exactly 360° (one full revolution)
```

This makes stepper motors perfect for **precision positioning** — exactly what we need to rotate the antenna to a specific angle.

---

## ⚙️ Our Motor: NEMA 23 (57HZ76-13)

| Property | Value |
|---|---|
| Frame size | NEMA 23 (57mm × 57mm face) |
| Step angle | 1.8° per step |
| Steps per revolution | 200 |
| Current per phase | Up to 3A |
| Supply voltage | 24V DC (via TB6600) |
| Type | Bipolar (4 wires: A+, A-, B+, B-) |

A **bipolar stepper** has two coil sets (A and B). To move the motor, you alternate current through these coils in a specific pattern. The TB6600 driver handles this automatically — you just send pulses.

---

## 🔌 Wiring Diagram

```
  Arduino Uno         TB6600 Driver           NEMA 23 Motor
  ─────────────       ─────────────────       ─────────────────
  Pin 3 ──────────→   PUL+ (Step)
  GND  ──────────→   PUL- (Ground)            A+  (coil A positive)
  Pin 2 ──────────→   DIR+ (Direction)         A-  (coil A negative)
  GND  ──────────→   DIR- (Ground)             B+  (coil B positive)
                      B+ ──────────────────→   B-  (coil B negative)
  External 24V ───→   VCC (+)
  GND External ───→   GND (-)
```

> ⚠️ **Important**: The Arduino's 5V is only used for the logic signals (Step/Dir). The 24V power supply connects **directly** to the TB6600, not to the Arduino. Never connect 24V to Arduino pins!

---

## 📡 TB6600 Driver — What It Does

The TB6600 is a **stepper motor driver IC** that:
1. Accepts **low-power step pulses** from Arduino (5V, tiny current)
2. Converts them into **high-power coil currents** (24V, up to 4A per phase)
3. Handles the complex coil switching pattern automatically
4. Supports **microstepping** for smoother motion

### Microstepping

At **full step** (1.8°/step):
- Motor moves in 1.8° jerky jumps
- Noisier, less smooth

At **1/8 microstep** (0.225°/step):
- Each full step is divided into 8 sub-steps
- Much smoother rotation
- 1600 steps per revolution instead of 200

| TB6600 DIP Setting | Microstepping | Steps/Rev | Step Angle |
|---|---|---|---|
| OFF OFF OFF | Full | 200 | 1.8° |
| ON OFF OFF | Half | 400 | 0.9° |
| ON ON OFF | 1/4 | 800 | 0.45° |
| ON OFF ON | 1/8 | 1600 | 0.225° |
| OFF OFF ON | 1/16 | 3200 | 0.1125° |
| OFF ON ON | 1/32 | 6400 | 0.05625° |

---

## ⏱️ Pulse Timing: How the Motor Gets Its Commands

The Arduino controls the motor by sending **square wave pulses** to the TB6600 PUL+ pin:

```
Step Pulses (Pin 3):
‾‾‾‾‾|_____|‾‾‾‾‾|_____|‾‾‾‾‾|_____|
   800µs 800µs 800µs 800µs   ← each HIGH and LOW = 800 µs

One complete pulse = 800 + 800 = 1600 µs
Frequency = 1 / 0.0016s = 625 Hz = 625 steps/second
```

### Speed Calculation

```
Formula: RPM = (step_frequency × 60) / steps_per_revolution

At full step (200 steps/rev):
  RPM = (625 × 60) / 200 = 187.5 RPM

At 1/8 microstep (1600 steps/rev):
  RPM = (625 × 60) / 1600 = 23.4 RPM

At 1/16 microstep (3200 steps/rev):
  RPM = (625 × 60) / 3200 = 11.7 RPM
```

To change speed, change `PULSE_HIGH_US` and `PULSE_LOW_US` in the sketch. Smaller values = faster.

---

## 🔁 Direction Control

The direction is set by the **DIR+ pin (Pin 2)**:
- `HIGH` = one direction (e.g., Clockwise)
- `LOW` = opposite direction (e.g., Counter-Clockwise)

The actual CW/CCW direction depends on how you wired the motor phases (A+, A-). If the motor runs in the wrong direction, swap the A+ and A- wires on the TB6600, or invert the DIR pin logic in the sketch.

---

## 📐 Rotating to a Specific Angle

```
Steps needed = (target_angle / 360°) × steps_per_revolution

Example:
  Target angle: 90°
  Microstepping: 1/8 (1600 steps/rev)
  Steps = (90 / 360) × 1600 = 400 steps
```

The `rotateToAngle()` function in the sketch does this calculation automatically.

### Example Serial Commands:
```
CW              → Set direction to Clockwise
CCW             → Set direction to Counter-Clockwise
STEPS:200       → Queue 200 steps (1 rev at full step)
ANGLE:90        → Rotate 90 degrees (auto-calculates steps)
RUN             → Execute queued move
STOP            → Halt immediately
STATUS          → Print current settings
```

---

## 🔮 Phase 2: FPGA → Arduino Communication

In Phase 2, the Arduino will receive an angle command from the FPGA instead of manual serial commands:

```
FPGA detects max signal at angle 135°
         ↓ (via GPIO or UART)
Arduino receives: "ANGLE:135"
         ↓
Arduino rotates motor to 135°
```

The `processCommand()` function in the sketch already handles `"ANGLE:N"` commands — it's ready for Phase 2 with no modification needed.

---

## ✅ Summary

| Item | Value |
|---|---|
| Step pin | Arduino Pin 3 → TB6600 PUL+ |
| Dir pin | Arduino Pin 2 → TB6600 DIR+ |
| Pulse period | 1600 µs (800 HIGH + 800 LOW) |
| Frequency | 625 Hz |
| Default microstep | 1/8 (1600 steps/rev) |
| Speed at 1/8 | 23.4 RPM |
| Angle resolution | 0.225°/step at 1/8 microstep |
