# IWORKS-FPGA: Two-Dimensional Signal Detector

## Project Overview

This project implements a Two-Dimensional Signal Detector system using FPGA and Arduino. The system automatically rotates a directional antenna to always point toward the strongest signal source in the area, functioning like a radar tracker that physically moves the antenna.

### How It Works

1. A pyramidal horn antenna picks up signals from the environment
2. The FPGA measures and compares signal strengths in real time from two antenna positions
3. Based on signal strength comparison, the system rotates a stepper motor to point the antenna toward the stronger signal

## System Architecture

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
     └── Motor Control Signals
           |
           v
   [ Arduino Uno + TB6600 ] ← controls NEMA 23 stepper motor
```

## Hardware Components

- **FPGA**: DE0-Nano (Cyclone IV)
- **ADC**: ADC128S022 (dual-channel, SPI interface)
- **Motor**: NEMA 23 stepper motor (1.8° step angle)
- **Driver**: TB6600 stepper motor driver
- **Microcontroller**: Arduino Uno
- **Antenna**: Pyramidal Horn Antenna (5 GHz)

## Software Dependencies

### FPGA Development
- **Quartus II** (version 13.1 recommended for DE0-Nano Cyclone IV)
- **ModelSim** (for simulation, optional)

### Arduino Development
- **Arduino IDE** (latest version)
- **Stepper motor library** (included with Arduino IDE)

### Simulation (Optional)
- **ModelSim-Altera** or **QuestaSim**
- Testbenches provided in `sim/` directory

## Project Structure

```
├── arduino/
│   └── motor_control/
│       └── motor_control.ino    # Arduino stepper motor control
├── docs/
│   ├── 01_project_overview.md
│   ├── 02_fpga_implementation.md
│   ├── 03_arduino_implementation.md
│   ├── 04_simulation_guide.md
│   ├── 05_integration_guide.md
│   └── 06_phase2_roadmap.md
├── fpga/
│   ├── fsm/
│   │   └── signal_fsm.v         # Signal processing FSM
│   ├── pll/
│   │   └── pll_2mhz.v          # 2MHz clock generator
│   ├── spi/
│   │   └── ADC_CTRL.v          # SPI ADC controller
│   └── top/
│       ├── top_level.qsf       # Quartus settings
│       └── top_level.v         # Top-level module
├── sim/
│   ├── tb_ADC_CTRL.v
│   ├── tb_signal_fsm.v
│   └── tb_top_level.v          # Testbenches
└── README.md
```

## Getting Started

1. **FPGA Setup**:
   - Install Quartus II 13.1
   - Open project in `fpga/top/`
   - Compile and program DE0-Nano board

2. **Arduino Setup**:
   - Install Arduino IDE
   - Open `arduino/motor_control/motor_control.ino`
   - Upload to Arduino Uno

3. **Hardware Assembly**:
   - Connect ADC128S022 to FPGA via SPI
   - Connect FPGA GPIO to Arduino
   - Wire stepper motor to TB6600 driver
   - Mount antenna on motor shaft

## Testing

- Use provided testbenches in `sim/` for simulation
- Connect real hardware and verify LED patterns on FPGA
- Test motor rotation with Arduino commands

## Documentation

Detailed documentation is available in the `docs/` directory:
- Project overview and theory
- FPGA implementation details
- Arduino motor control explanation
- Simulation guide
- Quartus integration steps
- Phase 2 roadmap

## License

This project is part of a graduation project at the British University in Egypt.