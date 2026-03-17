// =============================================================================
// Arduino Sketch: motor_control.ino
// Project: Two-Dimensional Signal Detector — NEMA 23 Stepper Motor Controller
// Board: Arduino Uno
// Driver: TB6600 Bipolar Microstepping Driver
//
// ── What This Sketch Does ─────────────────────────────────────────────────────
// Controls a NEMA 23 stepper motor (57HZ76-13) through a TB6600 driver:
//   • Rotates the motor in a configurable direction
//   • Uses precise pulse timing (1600 µs period = 800 µs HIGH + 800 µs LOW)
//   • Pulse frequency: 625 Hz → 625 steps/second
//   • Includes serial commands to set angle, direction, and trigger rotation
//
// ── Wiring Guide ──────────────────────────────────────────────────────────────
//
//   Arduino Uno   →   TB6600 Driver
//   ─────────────────────────────────
//   Pin 3         →   PUL+ (Pulse / Step)
//   Pin 2         →   DIR+ (Direction)
//   GND           →   PUL- and DIR- (common ground)
//
//   TB6600 Power  →   24V DC supply (external power supply)
//   TB6600 Motor  →   NEMA 23 coils A+, A-, B+, B-
//
// ── TB6600 DIP Switch Settings (example for 1/8 microstepping) ───────────────
//   SW1=ON, SW2=OFF, SW3=ON  → 1/8 microstep (1600 steps/rev)
//   For full step: SW1=OFF, SW2=OFF, SW3=OFF → 200 steps/rev
//   See TB6600 manual for all combinations.
//
// ── Motor Speed Calculation ───────────────────────────────────────────────────
//   Pulse period  = 1600 µs → frequency = 1/0.0016 = 625 Hz
//   At full step  (200 steps/rev): RPM = 625 * 60 / 200 = 187.5 RPM
//   At 1/8 step   (1600 steps/rev): RPM = 625 * 60 / 1600 = 23.4 RPM
//   At 1/16 step  (3200 steps/rev): RPM = 625 * 60 / 3200 = 11.7 RPM
//
// ── Serial Commands (115200 baud) ─────────────────────────────────────────────
//   Send via Serial Monitor:
//   "CW"     → Set direction: Clockwise
//   "CCW"    → Set direction: Counter-Clockwise
//   "STEPS:N"→ Set number of steps to N (e.g., "STEPS:200" = 1 revolution at full step)
//   "RUN"    → Execute the move with current settings
//   "STOP"   → Stop immediately
//   "STATUS" → Print current settings
// =============================================================================

// ── Pin Definitions ───────────────────────────────────────────────────────────
const int STEP_PIN = 3;   // PUL+ on TB6600 — sends step pulses
const int DIR_PIN  = 2;   // DIR+ on TB6600 — sets rotation direction

// ── Timing Constants ─────────────────────────────────────────────────────────
// Pulse period = 1600 µs → HIGH for 800 µs, LOW for 800 µs
// This gives a step frequency of 625 Hz (625 steps per second)
const unsigned long PULSE_HIGH_US = 800;  // Microseconds pulse stays HIGH
const unsigned long PULSE_LOW_US  = 800;  // Microseconds pulse stays LOW

// ── Motor Settings (adjustable via serial commands) ───────────────────────────
long  stepsToMove   = 200;    // Default: 200 steps (1 rev at full step)
bool  dirClockwise  = true;   // Default direction: Clockwise
bool  motorRunning  = false;  // Motor state flag

// ── Microstepping factor (match your TB6600 DIP switch setting) ───────────────
// Set this to match your TB6600 DIP switches:
//   FULL_STEPS  = 1    (200 steps/rev)
//   HALF_STEPS  = 2    (400 steps/rev)
//   EIGHTH_STEPS = 8   (1600 steps/rev)
//   SIXTEENTH   = 16   (3200 steps/rev)
const int MICROSTEP_FACTOR = 8;  // Change to match your driver config
// Total steps per full 360° revolution:
const int STEPS_PER_REV = 200 * MICROSTEP_FACTOR;  // = 1600 for 1/8 microstep

// =============================================================================
// SETUP — Runs once at power-on
// =============================================================================
void setup() {
    // Configure pins as outputs
    pinMode(STEP_PIN, OUTPUT);
    pinMode(DIR_PIN,  OUTPUT);

    // Initialize outputs
    digitalWrite(STEP_PIN, LOW);
    digitalWrite(DIR_PIN,  HIGH);  // HIGH = Clockwise (depends on wiring)

    // Start serial communication for command interface
    Serial.begin(115200);
    Serial.println("=== Two-Dimensional Signal Detector ===");
    Serial.println("NEMA 23 Motor Controller - Arduino Uno");
    Serial.println("Commands: CW, CCW, STEPS:N, RUN, STOP, STATUS");
    Serial.println("Ready.");
    printStatus();
}

// =============================================================================
// LOOP — Runs continuously
// =============================================================================
void loop() {
    // ── Check for incoming serial commands ────────────────────────────────────
    if (Serial.available() > 0) {
        String cmd = Serial.readStringUntil('\n');
        cmd.trim();         // Remove leading/trailing whitespace
        cmd.toUpperCase();  // Normalize to uppercase
        processCommand(cmd);
    }

    // ── Execute motor movement if commanded ───────────────────────────────────
    if (motorRunning && stepsToMove > 0) {
        moveMotor(stepsToMove);
        motorRunning = false;  // Stop after completing the move
        Serial.println("[DONE] Motor move complete.");
    }
}

// =============================================================================
// FUNCTION: moveMotor
// Generates 'steps' number of step pulses to move the motor.
// Each pulse = 800µs HIGH + 800µs LOW = 1600µs total = 625 Hz
// =============================================================================
void moveMotor(long steps) {
    // Set direction pin
    // HIGH = one direction, LOW = opposite. Swap if your motor runs backwards.
    digitalWrite(DIR_PIN, dirClockwise ? HIGH : LOW);
    delayMicroseconds(5);  // Small settling time after direction change

    Serial.print("[MOVING] ");
    Serial.print(steps);
    Serial.print(" steps ");
    Serial.println(dirClockwise ? "Clockwise" : "Counter-Clockwise");

    // Generate 'steps' number of pulses
    for (long i = 0; i < steps; i++) {
        digitalWrite(STEP_PIN, HIGH);
        delayMicroseconds(PULSE_HIGH_US);   // Hold HIGH for 800 µs
        digitalWrite(STEP_PIN, LOW);
        delayMicroseconds(PULSE_LOW_US);    // Hold LOW for 800 µs

        // Safety: check for STOP command every 100 steps
        // (Serial port not readable mid-pulse, but this is a placeholder for Phase 2)
    }
}

// =============================================================================
// FUNCTION: rotateToAngle
// Rotates the motor to a specific angle (0–359 degrees).
// Calculates the required number of steps based on STEPS_PER_REV.
// Used in Phase 2 when the FPGA sends an angle command.
// =============================================================================
void rotateToAngle(int angleDegrees) {
    if (angleDegrees < 0 || angleDegrees > 359) {
        Serial.println("[ERROR] Angle must be 0–359 degrees.");
        return;
    }
    // Calculate steps: angle / 360 * STEPS_PER_REV
    long steps = (long)((float)angleDegrees / 360.0 * STEPS_PER_REV);
    Serial.print("[ANGLE] Rotating to ");
    Serial.print(angleDegrees);
    Serial.print("° → ");
    Serial.print(steps);
    Serial.println(" steps");
    moveMotor(steps);
}

// =============================================================================
// FUNCTION: processCommand
// Parses and executes incoming serial commands
// =============================================================================
void processCommand(String cmd) {
    if (cmd == "CW") {
        dirClockwise = true;
        Serial.println("[SET] Direction: Clockwise");
    }
    else if (cmd == "CCW") {
        dirClockwise = false;
        Serial.println("[SET] Direction: Counter-Clockwise");
    }
    else if (cmd.startsWith("STEPS:")) {
        // Parse the number after "STEPS:"
        long n = cmd.substring(6).toInt();
        if (n > 0) {
            stepsToMove = n;
            Serial.print("[SET] Steps: ");
            Serial.println(stepsToMove);
        } else {
            Serial.println("[ERROR] Invalid step count. Use STEPS:N where N > 0");
        }
    }
    else if (cmd.startsWith("ANGLE:")) {
        // Parse and execute angle rotation immediately
        int angle = cmd.substring(6).toInt();
        rotateToAngle(angle);
    }
    else if (cmd == "RUN") {
        motorRunning = true;
        Serial.println("[CMD] Run command received.");
    }
    else if (cmd == "STOP") {
        motorRunning = false;
        digitalWrite(STEP_PIN, LOW);
        Serial.println("[CMD] Motor stopped.");
    }
    else if (cmd == "STATUS") {
        printStatus();
    }
    else {
        Serial.print("[UNKNOWN CMD] '");
        Serial.print(cmd);
        Serial.println("' — valid commands: CW, CCW, STEPS:N, ANGLE:N, RUN, STOP, STATUS");
    }
}

// =============================================================================
// FUNCTION: printStatus
// Prints current motor configuration over serial
// =============================================================================
void printStatus() {
    Serial.println("── Motor Status ──────────────────────────");
    Serial.print("  Direction:       ");
    Serial.println(dirClockwise ? "Clockwise (CW)" : "Counter-Clockwise (CCW)");
    Serial.print("  Steps queued:    ");
    Serial.println(stepsToMove);
    Serial.print("  Steps/rev:       ");
    Serial.println(STEPS_PER_REV);
    Serial.print("  Pulse HIGH time: ");
    Serial.print(PULSE_HIGH_US);
    Serial.println(" µs");
    Serial.print("  Pulse LOW time:  ");
    Serial.print(PULSE_LOW_US);
    Serial.println(" µs");
    Serial.print("  Pulse frequency: ");
    Serial.print(1000000.0 / (PULSE_HIGH_US + PULSE_LOW_US));
    Serial.println(" Hz");
    float rpm = (1000000.0 / (PULSE_HIGH_US + PULSE_LOW_US)) * 60.0 / STEPS_PER_REV;
    Serial.print("  Motor speed:     ");
    Serial.print(rpm, 1);
    Serial.println(" RPM");
    Serial.println("──────────────────────────────────────────");
}

// =============================================================================
// END OF SKETCH: motor_control.ino
// =============================================================================
