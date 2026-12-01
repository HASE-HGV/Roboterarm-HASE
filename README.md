# Roboterarm HASE

![Rust](https://img.shields.io/badge/Rust-v1.97.1-orange?logo=rust&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Raspberry%20Pi%204B%2B-C51A4A?logo=raspberry-pi&logoColor=white)
![License](https://img.shields.io/github/license/HASE-HGV/Roboterarm-HASE)

[![Rust Tests](https://github.com/HASE-HGV/Roboterarm-HASE/actions/workflows/rust.yml/badge.svg)](https://github.com/HASE-HGV/Roboterarm-HASE/actions/workflows/rust.yml)
![Number of tests](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FHASE-HGV%2FRoboterarm-HASE%2Fmain%2Frustctl-tests.json&cacheSeconds=300)
[![CodeQL Advanced](https://github.com/HASE-HGV/Roboterarm-HASE/actions/workflows/codeql.yml/badge.svg)](https://github.com/HASE-HGV/Roboterarm-HASE/actions/workflows/codeql.yml)

> **Open-source robot arm and control software** developed by students of the  
> [Humboldt Academy for Science and Engineering](https://www.humboldt-gym.de) at HGV Vaterstetten.

**New here?** Start with the [project overview](#2-project-overview), then follow
[installation and usage](#7-installation--usage). The [project wiki](https://github.com/HASE-HGV/Roboterarm-HASE/wiki)
collects focused setup and safety guides; [GitHub Actions](https://github.com/HASE-HGV/Roboterarm-HASE/actions)
shows the latest build, test, and security checks.

> **GitHub shortcuts:** Use the wiki's [DE/EN switcher](https://github.com/HASE-HGV/Roboterarm-HASE/wiki),
> open any Actions run's **Summary** for test results, and let **Dependabot** propose
> grouped Rust and GitHub Actions updates. New issues and pull requests use guided forms/checklists.


<details>
<summary><b>statistics</b> (generated daily from git history)</summary>

<p align="center">
  <img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/summary.svg" alt="Project stats: commits, contributors, active days, last commit" width="620">
</p>
<p align="center">
  <img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/languages.svg" alt="Language breakdown of tracked source files" width="620">
</p>
<p align="center">
  <img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/cumulative_commits.svg" alt="Cumulative commits" width="620">
</p>
<p align="center">
  <img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/weekday_hour.svg" alt="Weekday × hour" width="620">
</p>

  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/heatmap.svg" alt="Commit calendar" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/commits_per_month.svg" alt="Commits per month" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/contributors.svg" alt="Contributors" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/timeline.svg" alt="Contributor timeline" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/hotspots.svg" alt="Hotspot files" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/loc_over_time.svg" alt="Source lines over time" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/languages_over_time.svg" alt="Languages over time" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/tests_over_time.svg" alt="Tests over time" width="620"></p>
  <p align="center"><img src="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/repo_size.svg" alt="Repository size" width="620"></p>
  <p align="center">
    <a href="https://www.star-history.com/?repos=hase-hgv%2Froboterarm-hase&type=date&legend=top-left">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=hase-hgv/roboterarm-hase&type=date&theme=dark&legend=top-left" />
        <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=hase-hgv/roboterarm-hase&type=date&legend=top-left" />
        <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=hase-hgv/roboterarm-hase&type=date&legend=top-left" width="620">
      </picture>
    </a>
  </p>

<p align="center"><sub>Source: <a href="https://github.com/Catrick-cpu/roboterarm-hase-stats">Catrick-cpu/roboterarm-hase-stats</a> · raw data in <a href="https://raw.githubusercontent.com/Catrick-cpu/roboterarm-hase-stats/main/stats.json"><code>stats.json</code></a></sub></p>

</details>

## Table of Contents

1. [Team](#1-team)
2. [Project Overview](#2-project-overview)
3. [Hardware](#3-hardware)
   - 3.1 [Bill of Materials](#31-bill-of-materials)
   - 3.2 [Pin Mapping](#32-pin-mapping)
   - 3.3 [Wiring Diagram](#33-wiring-diagram)
   - 3.4 [A4988 Motor Driver Setup](#34-a4988-motor-driver-setup)
   - 3.5 [Microstepping Reference](#35-microstepping-reference)
4. [Software Architecture](#4-software-architecture)
   - 4.1 [Repository Structure](#41-repository-structure)
   - 4.2 [Component Overview](#42-component-overview)
   - 4.3 [rustctl — Main Control Program](#43-rustctl--main-control-program)
   - 4.4 [gpioTest — Hardware Test Utility](#44-gpiotest--hardware-test-utility)
   - 4.5 [Web Control Page](#45-web-control-page)
   - 4.6 [Image and Build Tools](#46-image-and-build-tools)
5. [Inverse Kinematics](#5-inverse-kinematics)
   - 5.1 [Coordinate System](#51-coordinate-system)
   - 5.2 [Mathematical Model](#52-mathematical-model)
   - 5.3 [Step Conversion](#53-step-conversion)
6. [Motor Synchronization Algorithm](#6-motor-synchronization-algorithm)
7. [Installation & Usage](#7-installation--usage)
   - 7.1 [Prerequisites](#71-prerequisites)
   - 7.2 [Build & Run](#72-build--run)
   - 7.3 [CLI Modes](#73-cli-modes)
   - 7.4 [API Implementation Guide](#74-api-implementation-guide)
   - 7.5 [Testing on a PC](#75-testing-on-a-pc)
   - 7.6 [Running on a Raspberry Pi](#76-running-on-a-raspberry-pi)
   - 7.7 [Building a Raspberry Pi OS Image](#77-building-a-raspberry-pi-os-image)
8. [Known Issues & Limitations](#8-known-issues--limitations)
9. [Future Goals](#9-future-goals)
10. [References](#10-references)

---

## 1. Team

| Member | Role | Status |
|--------|------|--------|
| **Luca** | Organisation, Rust development, Web server, 3D design & printing, oscilloscope analysis, Hardware Testing | Active |
| **Patrick** | Python development, cable management, PCB design | Active |
| **Johannes** | build suite, Docker Development, Linux setup & guide | Active |
| **Florian** | Soldering, General support across tasks | Active |
| **Julian** | Soldering, calculations & design review | Active |

---

## 2. Project Overview

The **Roboterarm HASE** project builds a fully open-source robotic arm paired with control software running on a [Raspberry Pi 4B+](https://www.raspberrypi.com/products/raspberry-pi-4-model-b/). The arm has **three active degrees of freedom**:

| Axis | Motor | Joint | IK Variable |
|------|-------|-------|-------------|
| Base rotation | M3 | Rotates entire arm around vertical axis | `theta_base` |
| Shoulder | M1 | First rigid link | `theta1` |
| Elbow | M2 | Second rigid link | `theta2` |
| Auxiliary | M4 | Reserved — currently unused | — |

The control software computes **3D inverse kinematics** to translate a target XYZ coordinate in millimeters into motor step counts, then drives the three active [A4988](https://www.pololu.com/file/0J450/A4988.pdf) stepper motor channels through the Pi's GPIO pins. A fourth motor channel is reserved for future use.

The project is funded by sponsors and public grants as part of the school's STEM program.


---

## 3. Hardware

### 3.1 Bill of Materials

| Component | Qty | Purpose | Reference |
|-----------|-----|---------|-----------|
| Stepper Motor (NEMA 17-compatible) | 4 | Drives each axis | — |
| [Raspberry Pi 4B+](https://www.raspberrypi.com/products/raspberry-pi-4-model-b/) | 1 | Main compute unit; runs `rustctl` | — |
| [A4988 Stepper Driver](https://www.pololu.com/product/1182) | 4 | Translates STEP/DIR pulses to motor current | [Datasheet](https://www.pololu.com/file/0J450/A4988.pdf) |
| Power Supply Unit | 1 | Dual-rail: 5 V (logic) + 12 V (motors) | — |
| Arduino Mega | 1 | Oscilloscope signal analysis | — |
| [Rigol DS1052E Oscilloscope](https://www.rigol.eu/products/oscilloscopes/ds1000e/) | 1 | Signal quality verification | — |
| Aluminum extrusion profile | — | Structural frame | — |
| [Bambulab PETG-CF](https://bambulab.com/en/filament/high-speed) | — | Structural 3D-printed parts | — |
| [Bambulab PLA-Matte](https://bambulab.com/en/filament/pla) | — | Non-structural 3D-printed parts | — |
| Reset switch (momentary) | 1 | Shared RESET line across all 4 A4988 drivers | — |
| 100 µF electrolytic capacitor | 4 | VMOT spike suppression (one per A4988) | — |

### 3.2 Pin Mapping

Each A4988 driver needs a **STEP** and **DIR** GPIO signal from the Raspberry Pi.  
All BCM pin numbers reference the [pinout.xyz](https://pinout.xyz) standard.

| Motor | Joint | STEP pin (BCM) | DIR pin (BCM) | Status |
|-------|-------|:--------------:|:-------------:|:------:|
| M1 | Shoulder (Arm 1) | GPIO 17 | GPIO 27 | ✓ |
| M2 | Elbow (Arm 2) | GPIO 22 | GPIO 23 | ✓ |
| M3 | Base rotation | GPIO 24 | GPIO 25 | ✓ |
| M4 | Auxiliary | GPIO 5 | GPIO 6 | unused but reserved |

> Homing sensors and repeatability are not yet verified. Use the [homing sensor planning and verification worksheet](hardware/homing-verification.md) to record actual sensor wiring, reference positions, and unloaded/loaded results.

### 3.3 Wiring Diagram

```mermaid
flowchart TD
    PSU["Power Supply Unit"]

    subgraph Power["Power Rails"]
        PSU --> V5["5 V Output"]
        PSU --> V12["12 V Output"]
        PSU --> PGND["GND"]
    end

    subgraph Pi["Raspberry Pi 4B+"]
        RPi["Raspberry Pi"]
        RPi --> G17["GPIO 17 (STEP M1)"]
        RPi --> G27["GPIO 27 (DIR  M1)"]
        RPi --> G22["GPIO 22 (STEP M2)"]
        RPi --> G23["GPIO 23 (DIR  M2)"]
        RPi --> G24["GPIO 24 (STEP M3)"]
        RPi --> G25["GPIO 25 (DIR  M3)"]
        RPi --> G5["GPIO  5 (STEP M4)"]
        RPi --> G6["GPIO  6 (DIR  M4)"]
    end

    RESET_SW["Reset Switch"]
    V5 --> RPi
    V5 --> RESET_SW

    subgraph D1["A4988 Driver 1 — Shoulder (M1)"]
        A1["A4988 #1"] --> M1["Motor M1"]
    end
    subgraph D2["A4988 Driver 2 — Elbow (M2)"]
        A2["A4988 #2"] --> M2["Motor M2"]
    end
    subgraph D3["A4988 Driver 3 — Base (M3)"]
        A3["A4988 #3"] --> M3["Motor M3"]
    end
    subgraph D4["A4988 Driver 4 — Aux (M4)"]
        A4["A4988 #4"] --> M4["Motor M4"]
    end

    RESET_SW --> A1 & A2 & A3 & A4
    V12 --> A1 & A2 & A3 & A4
    PGND --> RPi & A1 & A2 & A3 & A4

    G17 --> A1
    G27 --> A1
    G22 --> A2
    G23 --> A2
    G24 --> A3
    G25 --> A3
    G5  --> A4
    G6  --> A4
```

### 3.4 A4988 Motor Driver Setup

The [A4988](https://www.pololu.com/file/0J450/A4988.pdf) is a microstepping driver with a built-in translator. See the [Last Minute Engineers tutorial](https://lastminuteengineers.com/a4988-stepper-motor-driver-arduino-tutorial/) for a full wiring guide.

| Pin | Function | Notes |
|-----|----------|-------|
| **STEP** | Advance one microstep per rising edge | Minimum pulse width: 1 µs |
| **DIR** | Rotation direction | HIGH or LOW |
| **RESET** | Active-low reset | Tie to SLEEP, or connect to shared reset switch |
| **SLEEP** | Low-power mode | Tie HIGH to keep driver active |
| **VMOT** | Motor power (8–35 V) | 12 V in this project |
| **VDD** | Logic power (3–5.5 V) | From Raspberry Pi 3.3 V or 5 V |
| **MS1/MS2/MS3** | Microstepping mode | See table below |
| **A1, A2, B1, B2** | Motor coil outputs | Connect to stepper motor windings |

> [!WARNING]
> Place a **100 µF electrolytic capacitor** close to each driver's VMOT and GND pins to suppress inductive voltage spikes. Without it, the A4988 may be destroyed when motors decelerate.

> [!IMPORTANT]
> Set the **current limit** via the onboard potentiometer before powering the motors. Exceeding the motor's rated current causes overheating. Formula: `V_ref = I_max × 8 × R_sense` (R_sense is typically 0.1 Ω on clone boards → `V_ref = 0.8 × I_max`).
>
> Record board-specific capacitor, sense-resistor, and current-limit checks in the [A4988 verification worksheet](hardware/a4988-driver-verification.md). Clone boards can differ; do not assume their sense-resistor value is identical.

### 3.5 Microstepping Reference

| MS1 | MS2 | MS3 | Resolution |
|:---:|:---:|:---:|:----------:|
| LOW | LOW | LOW | Full step |
| HIGH | LOW | LOW | 1/2 step |
| LOW | HIGH | LOW | 1/4 step |
| HIGH | HIGH | LOW | 1/8 step |
| HIGH | HIGH | HIGH | **1/16 step** ← project default |

---

## 4. Software Architecture

### 4.1 Repository Structure

```
Roboterarm-HASE/
├── rustctl/                     ← Main Rust controller
│   ├── src/                     ← CLI, shell, API, kinematics, motion, GPIO
│   ├── web/index.html           ← Embedded control page and its themes
│   ├── build.rs                 ← Counts #[test] attributes for the combined total
│   ├── .cargo/config.toml       ← Sets RUST_TEST_THREADS=1 for cargo test
│   ├── tests/site_e2e.rs        ← Tests that launch a real --site process
│   ├── tests/summary.rs         ← Prints the combined test count
│   └── Cargo.toml / Cargo.lock
├── gpioTest/                    ← Early GPIO pulse test utility
├── image-builder/               ← Raspberry Pi OS image customization tool
│   ├── builder/cli.py           ← Image build CLI
│   ├── image.sh                 ← Interactive image build helper
│   ├── config.md                ← Full image-builder configuration reference
│   ├── basic-config.yaml        ← Safe starter configuration
│   ├── minimal-config.yaml      ← Package-pruning example
│   ├── quickboot.yaml           ← Example config with package pruning and extra packages
│   ├── compose.yaml             ← Docker Compose service (privileged builder container)
│   └── examples/                ← Netplan, systemd, file, and hook examples
├── docker/                      ← Older ARM64 binary build files
├── VI21-Anlagen/                ← Drawings, gearbox notes, measurements, media
│   └── encodethesecond.py       ← Interactive ffmpeg ProRes conversion helper
├── EndEffector.scad             ← OpenSCAD end-effector connector model
├── inverseKinematics.ods        ← IK calculation spreadsheet
├── pins.md                      ← Wiring and pin mapping notes
├── A4988.png / pinout.xyz.png   ← Hardware reference images
├── arduino-oscilloscope/        ← Git submodule
├── pi-gpio-emulator/            ← Git submodule
├── compile.cmd                  ← Legacy Go-to-ARM build script
├── LICENSE
└── CODE_OF_CONDUCT.md
```

The `arduino-oscilloscope` and `pi-gpio-emulator` directories are empty after a
plain clone. Populate them with `git submodule update --init`.

The repository has no root Cargo workspace; run Rust commands from `rustctl/`
or `gpioTest/`. The `compile.cmd` helper is a legacy Go build script and the
repository contains no Go source for it.

### 4.2 Component Overview

```mermaid
flowchart LR
    Browser["Browser UI\n(control page)"]
    WebServer["rustctl --site\nHTTP server + page"]
    rustctl["rustctl\n(Rust — active)"]
    GPIO["Raspberry Pi GPIO"]
    A4988s["4× A4988 Drivers"]
    Motors["4× Stepper Motors"]
    Arm["Robot Arm"]

    Browser -->|"HTTP"| WebServer
    WebServer -->|"in-process"| rustctl
    rustctl -->|"rppal GPIO"| GPIO
    GPIO -->|"STEP + DIR pulses"| A4988s
    A4988s -->|"Motor current"| Motors
    Motors --> Arm
```

### 4.3 rustctl — Main Control Program

**Language:** Rust (edition 2024)

- **Core crates:** `serde`, `serde_json`, `if-addrs`
- **Optional Linux hardware crates:** [`rppal`](https://docs.rs/rppal/latest/rppal/) `0.22.1`, [`ctrlc`](https://docs.rs/ctrlc/latest/ctrlc/) `3.5.2`

```mermaid
flowchart TD

subgraph group_interfaces["Command interfaces"]
  node_main["rustctl binary<br/>Rust entrypoint<br/>[main.rs]"]
  node_cli["CLI commands<br/>command parser<br/>[cli.rs]"]
  node_shell["Interactive shell<br/>REPL<br/>[shell.rs]"]
  node_http["Site mode<br/>HTTP server + page<br/>[http_api.rs]"]
  node_api["JSON command parser<br/>API validation<br/>[api.rs]"]
  node_page["Control page<br/>Win95 / WinXP / Win10 / macOS / CSS-less themes<br/>[web/index.html]"]
end

subgraph group_controller["Rust controller"]
  node_config["Motion configuration<br/>validated settings<br/>[config.rs]"]
  node_kinematics["Inverse kinematics<br/>Cartesian solver<br/>[kinematics.rs]"]
  node_step_conversion["Joint-to-step conversion<br/>motor conversion<br/>[kinematics.rs]"]
  node_planner["Synchronized pulse planner<br/>Bresenham scheduler<br/>[bresenham.rs]"]
  node_motion["Motion orchestrator<br/>execution coordinator<br/>[motion.rs]"]
  node_simulation["Simulation execution<br/>default backend<br/>[motion.rs]"]
end

subgraph group_hardware["Hardware boundary"]
  node_gpio_backend["GPIO pulse backend<br/>hardware-feature backend<br/>[motion.rs]"]
  node_drivers["A4988 motor drivers<br/>stepper drivers<br/>[pins.md]"]
  node_robot["3-DOF robot arm<br/>physical mechanism<br/>[VI21-Anlagen/Gearbox.md]"]
  node_gpio_test["Legacy GPIO test<br/>direct pulse utility<br/>[gpioTest/src/main.rs]"]
end

node_main -->|"one-shot mode"| node_cli
node_main -->|"interactive mode"| node_shell
node_main -->|"site mode"| node_http
node_http -->|"serves /"| node_page
node_http -->|"JSON request"| node_api
node_cli -->|"normalized input"| node_config
node_shell -->|"normalized input"| node_config
node_api -->|"validated command"| node_config
node_config -->|"Cartesian target"| node_kinematics
node_kinematics -->|"joint angles"| node_step_conversion
node_config -->|"motor settings"| node_step_conversion
node_step_conversion -->|"signed steps"| node_planner
node_planner -->|"tick schedule"| node_motion
node_motion -->|"default build"| node_simulation
node_motion -.->|"hardware feature"| node_gpio_backend
node_gpio_backend -->|"DIR and STEP GPIO"| node_drivers
node_drivers -->|"motor power"| node_robot

click node_main "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/main.rs"
click node_cli "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/cli.rs"
click node_shell "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/shell.rs"
click node_http "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/http_api.rs"
click node_api "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/api.rs"
click node_page "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/web/index.html"
click node_config "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/config.rs"
click node_kinematics "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/kinematics.rs"
click node_step_conversion "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/kinematics.rs"
click node_planner "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/bresenham.rs"
click node_motion "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/motion.rs"
click node_simulation "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/motion.rs"
click node_gpio_backend "https://github.com/hase-hgv/roboterarm-hase/blob/main/rustctl/src/motion.rs"
click node_drivers "https://github.com/hase-hgv/roboterarm-hase/blob/main/pins.md"
click node_robot "https://github.com/hase-hgv/roboterarm-hase/blob/main/VI21-Anlagen/Gearbox.md"
click node_gpio_test "https://github.com/hase-hgv/roboterarm-hase/blob/main/gpioTest/src/main.rs"

classDef toneNeutral fill:#f8fafc,stroke:#334155,stroke-width:1.5px,color:#0f172a
classDef toneBlue fill:#dbeafe,stroke:#2563eb,stroke-width:1.5px,color:#172554
classDef toneAmber fill:#fef3c7,stroke:#d97706,stroke-width:1.5px,color:#78350f
classDef toneMint fill:#dcfce7,stroke:#16a34a,stroke-width:1.5px,color:#14532d
classDef toneRose fill:#ffe4e6,stroke:#e11d48,stroke-width:1.5px,color:#881337
classDef toneIndigo fill:#e0e7ff,stroke:#4f46e5,stroke-width:1.5px,color:#312e81
classDef toneTeal fill:#ccfbf1,stroke:#0f766e,stroke-width:1.5px,color:#134e4a
class node_main,node_cli,node_shell,node_http,node_api,node_page toneBlue
class node_config,node_kinematics,node_step_conversion,node_planner,node_motion,node_simulation toneAmber
class node_gpio_backend,node_drivers,node_robot,node_gpio_test toneMint
```

#### Function flow by file

The arrows below show the main runtime calls between functions. Each subgraph
groups functions by their source file; helper and formatting calls are omitted
where they do not change the control flow.

```mermaid
flowchart LR
  subgraph main_rs["rustctl/src/main.rs"]
    main_fn["main"]
  end
  subgraph cli_rs["rustctl/src/cli.rs"]
    get_mode["get_mode"]
    prompt_position["prompt_position → prompt_position_with_io"]
  end
  subgraph shell_rs["rustctl/src/shell.rs"]
    position_loop["run_position_loop → run_position_loop_with_io"]
    raw_loop["run_raw_loop → run_raw_loop_with_io"]
    read_line["read_input_line"]
  end
  subgraph http_rs["rustctl/src/http_api.rs"]
    run_api["run_api → run_api_with_address"]
    serve["serve_requests"]
    handle_conn["handle_connection_with_shutdown → handle_request_with_shutdown"]
    route["api_command_for_request"]
    respond["respond_to_command"]
  end
  subgraph api_rs["rustctl/src/api.rs"]
    parse_api["parse_api_request"]
    command_response["api_command_response"]
    runtime_tests["runtime_test_report"]
  end
  subgraph config_rs["rustctl/src/config.rs"]
    config_position["config_from_position"]
    config_line["config_from_line"]
    config_raw["raw_command"]
  end
  subgraph motion_rs["rustctl/src/motion.rs"]
    execute_position["execute_position"]
    execute_solution["execute_solution"]
    plan["checked_step_plan → joint_deltas"]
    plan_report["print_plan → plan_report"]
    hardware_run["run_hardware → run_motion (hardware build)"]
  end
  subgraph kinematics_rs["rustctl/src/kinematics.rs"]
    ik["ik_angles_3d_deg → forward_r_z_mm"]
    checked_steps["checked_deg_to_steps → scaled_steps"]
    timing["overhead_sleep_us"]
  end
  subgraph planner_rs["rustctl/src/bresenham.rs"]
    planner["MultiAxisPlanner::new → Iterator::next"]
  end
  subgraph control_rs["rustctl/src/control.rs"]
    busy["BusyGuard::acquire → try_acquire"]
  end

  main_fn --> get_mode
  get_mode --> prompt_position
  get_mode --> position_loop
  get_mode --> raw_loop
  get_mode --> run_api
  prompt_position --> config_position
  position_loop --> read_line
  position_loop --> config_line
  position_loop --> parse_api
  position_loop --> command_response
  position_loop --> execute_position
  raw_loop --> read_line
  raw_loop --> config_raw
  raw_loop --> execute_solution
  run_api --> serve
  serve --> handle_conn
  handle_conn --> route
  route --> parse_api
  handle_conn --> respond
  respond --> busy
  respond --> command_response
  parse_api --> command_response
  command_response --> runtime_tests
  command_response --> execute_position
  command_response --> execute_solution
  execute_position --> ik
  execute_position --> execute_solution
  execute_solution --> timing
  execute_solution --> plan
  execute_solution --> plan_report
  execute_solution --> hardware_run
  plan --> checked_steps
  plan_report --> plan
  run_motion --> planner

  classDef entry fill:#dbeafe,stroke:#2563eb,color:#172554
  classDef core fill:#fef3c7,stroke:#d97706,color:#78350f
  classDef service fill:#dcfce7,stroke:#16a34a,color:#14532d
  class main_fn,get_mode,prompt_position,position_loop,raw_loop,read_line,run_api,serve,handle_conn,route,respond,parse_api,command_response,runtime_tests entry
  class config_position,config_line,config_raw,execute_position,execute_solution,plan,plan_report,hardware_run,ik,checked_steps,timing,planner core
  class busy service
```

**Motor mapping:**

| Variable | GPIO STEP | GPIO DIR | Joint | IK Angle |
|----------|:---------:|:--------:|-------|----------|
| `m1` | 17 | 27 | Shoulder | `theta1` |
| `m2` | 22 | 23 | Elbow | `theta2` |
| `m3` | 24 | 25 | Base rotation | `theta_base` |
| `m4` | 5 | 6 | Auxiliary | *(unused)* |

### 4.4 gpioTest — Hardware Test Utility

**Language:** Rust (edition 2024) | **Crates:** [`rppal`](https://docs.rs/rppal/latest/rppal/) `0.22.1`

An early-stage test used to verify that stepper motors respond to GPIO pulses before the IK logic was written. Key differences from `rustctl`:

| Feature | gpioTest | rustctl |
|---------|:--------:|:-------:|
| Inverse kinematics | ❌ | ✅ |
| DIR pin control | ❌ | ✅ |
| Multi-axis synchronization | ❌ | ✅ |
| Graceful shutdown (Ctrl+C) | ❌ | ✅ |
| Argument parsing | ❌ | ✅ |
| Infinite loop | ✅ | ❌ |

> [!WARNING]
> `gpioTest` has no graceful shutdown or explicit pin cleanup. It runs until the process is stopped; use it only with controlled hardware. Prefer `rustctl` for normal operation.

### 4.5 Web Control Page

`rustctl --site` serves a single self-contained HTML page at `/` together with
the JSON API. The page lives in `rustctl/web/index.html` and is embedded into
the binary at compile time, so the deployed binary has no runtime file
dependency.

| Property | Value |
|----------|-------|
| Location in repo | `rustctl/web/index.html` |
| Served at | `GET /` and `GET /index.html` |
| Content type | `text/html; charset=utf-8` |
| External requests | none (no CDN, fonts, or images) |
| Themes | Win95 (default), Windows XP, Windows 10, macOS, and CSS-less |
| 3D preview | Interactive WebGL model, rendered locally from the entered link lengths and joint pose |

The five themes use the same markup with different styling:

| Theme | Behavior |
|-------|----------|
| `win95` | Classic Windows 95 look: beveled panels, chunky buttons, monospace system font. Selected by default. |
| `winxp` | Windows XP look: blue title bar, Luna-inspired controls, and a desktop background. |
| `win10` | Windows 10 look: Fluent-style controls, light title bar, and blue desktop background. |
| `macos` | macOS look: light title bar, traffic-light close control, rounded panels, and a soft desktop background. |
| `plain` | No CSS rules apply at all. Raw HTML, no layout, no colors; the close control is labeled `Quit server`. |

The title bar has a close button that quits the server; hover it to see the
action before clicking. Choose a theme from the dropdown. The selection is
written to `localStorage` under the key `rustctl-theme` and restored on the next page
load, so the browser remembers it across reloads and restarts. Switching
themes changes a `data-theme` attribute on the document element; no
stylesheet is loaded or removed.

The page has two motion forms — a Cartesian form and a raw joint-angle form —
and both accept the optional start position described in
[7.3 CLI Modes](#73-cli-modes). Leaving the three start fields at `0` means the
arm is homed and the target is absolute; entering the current joint angles makes
the move relative to that pose.

The **3D arm preview** follows the selected form's target pose. Drag the model
to orbit it and scroll to zoom. During a move, the page animates the model from
the supplied start angles to the target and shows estimated progress from the
planned step count and fixed step period. The API reports only when a move has
finished, so this percentage is a client-side estimate rather than live motor
feedback; simulation builds are labeled separately.

### 4.6 Image and Build Tools

[`image-builder/`](image-builder/) customizes a Raspberry Pi OS `.img` or
`.img.xz` inside a privileged Linux Docker container. It applies package,
network, systemd, and file configuration and writes an uncompressed image.
The build instructions are in [Section 7.7](#77-building-a-raspberry-pi-os-image).
The starter configs are
[`basic-config.yaml`](image-builder/basic-config.yaml) and
[`minimal-config.yaml`](image-builder/minimal-config.yaml); package pruning is
disabled in the basic config and enabled in the minimal one. The builder can
install a bundled `rustctl` binary for arm64 with the `hardware` feature.
Because image mounting requires loop devices and mount privileges, the compose
service runs as privileged. The full YAML reference is
[`image-builder/config.md`](image-builder/config.md).

[`VI21-Anlagen/encodethesecond.py`](VI21-Anlagen/encodethesecond.py) is a
standalone interactive FFmpeg helper that converts selected video files to
ProRes MOV files in an `encoded/` directory. It requires `ffmpeg` on the host.

The example systemd unit at
[`image-builder/examples/systemd/rustctl.service`](image-builder/examples/systemd/rustctl.service)
starts `rustctl --site` as the default control service.

[`docker/`](docker/) contains an older ARM64 build path. Its Dockerfile does
not enable the `hardware` Cargo feature, so it does not produce the GPIO-enabled
controller binary. Prefer `image-builder/` for the documented Pi image flow.
The root `compile.cmd` is a legacy Go-to-ARM script; this repository contains
no Go source for it.

---

## 5. Inverse Kinematics

> See also: [Wikipedia — Inverse Kinematics](https://en.wikipedia.org/wiki/Inverse_kinematics), [inverseKinematics.ods](inverseKinematics.ods)

### 5.1 Coordinate System

The arm is modeled as a **2-link planar manipulator** rotating around the vertical (Z) axis. Commands use cylindrical coordinates:

| Axis | Direction | Meaning |
|------|-----------|---------|
| X | Radius | Horizontal distance from the base axis, in millimeters |
| Y | Base angle | Rotation around the vertical axis, in degrees |
| Z | Height | Vertical distance, in millimeters |
| Origin | — | Center of arm base |

The base rotation motor (M3) swings the entire shoulder–elbow plane around Z. The shoulder (M1) and elbow (M2) then move within that plane.

### 5.2 Mathematical Model

**Function:** `ik_angles_3d_deg(x, y, z, l1, l2) → (theta_base, theta1, theta2, z_eff)`

```mermaid
flowchart TD
    IN["Input: radius X, base angle Y°, height Z, l1, l2"]
    S1["① Base rotation\ntheta_base = radians(Y)"]
    S2["② Use radial plane\nr = X\nr_space = √(r² + Z²)"]
    S3{"③ Reachability\n|l1 − l2| ≤ r_space ≤ l1 + l2?"}
    ERR(["Error: Out of workspace"])
    S4["④ Elbow angle (law of cosines)\ncos θ₂ = (r_space² − l1² − l2²) / (2·l1·l2)\nθ₂ = ±acos(cos θ₂)"]
    S5["⑤ Shoulder angle for both branches\nα = atan2(Z, r)\nθ₁ = α − atan2(l2·sin θ₂, l1 + l2·cos θ₂)"]
    S6["⑥ Select the branch with the highest elbow\nElbow height = l1·sin θ₁"]
    S7["⑦ Effective Z (verification)\nz_eff = l1·sin θ₁ + l2·sin(θ₁ + θ₂)"]
    OUT["Output: theta_base°, theta1°, theta2°, z_eff mm"]

    IN --> S1 --> S2 --> S3
    S3 -- No --> ERR
    S3 -- Yes --> S4 --> S5 --> S6 --> S7 --> OUT
```

All angles are returned in **degrees**. The `clamp(-1.0, 1.0)` before `acos` prevents NaN from floating-point rounding errors near the workspace boundary.
Both inverse-kinematics branches are evaluated; the returned pose maximizes
the elbow joint's height (`l1 · sin(theta1)`). The elbow is above the shoulder
when that height is positive. If neither branch can place it above the
shoulder, the higher of the two reachable poses is selected. This is a target
pose preference, not a collision check or a guarantee about the path between
the current and target poses.

### 5.3 Step Conversion

**Function:** `deg_to_steps(angle_deg, steps_per_rev, microstep) → i64`

$$
\text{steps} = \text{angle} \times \frac{\text{steps\_per\_rev} \times \text{microstep}}{360°} \times \text{gear\_ratio}
$$

| Setting | Default | Notes |
|----------|:-----:|-------|
| `gear_ratio` | 16.0 | Gearbox reduction ratio from `rustctl/src/configs/config.toml` |
| `steps_per_rev` | 200 | Typical for 1.8°/step NEMA 17 |
| `microstep` | 16 | 1/16 microstepping (MS1+MS2+MS3 all HIGH) |

Hardware settings are read from `src/configs/config.toml`, relative to the
`rustctl` working directory. The file accepts these keys (each pin pair is
`[STEP, DIR]`, using BCM numbers):

```toml
[hardware]
gear_ratio = 16.0
pulse_t_us = 500
overhead_us = 83
motion_profile = "trapezoidal" # or "fixed"
ramp_steps = 32
start_period_multiplier = 2

[pins]
m1 = [17, 27] # Shoulder
m2 = [22, 23] # Elbow
m3 = [24, 25] # Base
m4 = [5, 6]   # Auxiliary
```

The `[hardware]` section contains the gear ratio, pulse width, hardware
overhead, and step timing profile. The target cruise period is calculated as
`2 * pulse_t_us + overhead_us` (1083 µs with these defaults); it is not set
separately. `motion_profile = "trapezoidal"` slows the first and last
`ramp_steps` ticks linearly from `start_period_multiplier` times the cruise
period down to cruise speed. Short moves shorten both ramps to fit without
overlap. Set `motion_profile = "fixed"` to keep every step at the cruise
period. The `[pins]`
section names motors M1 through M4; each pair is that motor's STEP then DIR
GPIO. If the file is absent, built-in defaults are used. Startup rejects
non-positive or non-finite gear ratios, timing that cannot fit the pulse and
GPIO overhead, duplicate pins, and BCM GPIO numbers above 27; it prints the
active settings.

> [!NOTE]
> With the above defaults: **1° of joint angle = 142.2 motor steps**.  
> The **sign** of the result selects the direction; `set_direction()` maps positive/negative to HIGH/LOW on the DIR pin based on the `ccw_positive` flag.

> [!IMPORTANT]
> `deg_to_steps()` is always called with a **delta**, never an absolute angle.
> When a start position is supplied, the controller first computes
> `delta = target − start` per joint and converts that. A start of `0/0/0`
> means the axes are homed, so the delta equals the target and the behavior is
> identical to omitting the start position. Declaring a start position does
> **not** home the arm or confirm that it is actually there — it only tells the
> controller which pose to measure the move from.

---

## 6. Motor Synchronization Algorithm

The movement loop uses a **[Bresenham-like](https://en.wikipedia.org/wiki/Bresenham%27s_line_algorithm) integer accumulator** to distribute steps across three axes so they all start and finish simultaneously — achieving synchronized, coordinated motion.

```mermaid
flowchart TD
    INIT["max_steps = max(|steps_base|, |steps1|, |steps2|)\naccum_b = accum1 = accum2 = 0"]
    LOOP["for i in 0..max_steps"]
    CTRLC{"Ctrl+C?"}
    STOP(["Reset all pins → Exit"])
    ACC["Increment accumulators:\naccum_b += |steps_base|\naccum1  += |steps1|\naccum2  += |steps2|"]
    PULSE["Set pulsed STEP pins HIGH"]
    SLEEP1["sleep(pulse_t_us)"]
    UNPULSE["Set pulsed STEP pins LOW\n+ increment step counters"]
    SLEEP2["sleep(pulse_t_us)"]
    OVH{"overhead > 0?"}
    SLEEPO["sleep(overhead_us)"]
    DONE(["Reset all pins\nPrint step summary"])

    INIT --> LOOP
    LOOP --> CTRLC
    CTRLC -- Yes --> STOP
    CTRLC -- No --> ACC --> PULSE --> SLEEP1 --> UNPULSE --> SLEEP2 --> OVH
    OVH -- Yes --> SLEEPO --> LOOP
    OVH -- No --> LOOP
    LOOP -- done --> DONE
```

**Timing constraints:**

| Parameter | Description | Constraint |
|-----------|-------------|------------|
| `total_time` | Target period per tick (µs) | ≥ `2 × pulse_t_us + 83` |
| `pulse_t_us` | STEP pulse HIGH/LOW width (µs) | ≥ 1 µs ([A4988 minimum](https://www.pololu.com/file/0J450/A4988.pdf)) |
| `overhead` | Remaining idle time per tick | `total_time − 2×pulse_t_us − 83` |

The 83 µs constant (`HARDWARE_OVERHEAD_US`) accounts for measured loop and GPIO
execution overhead.

---

## 7. Installation & Usage

### 7.1 Prerequisites

| Requirement | How to get it |
|-------------|---------------|
| Raspberry Pi 4B+ running Raspberry Pi OS | [raspberrypi.com/software](https://www.raspberrypi.com/software/) |
| Rust toolchain (stable) | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh` → [rustup.rs](https://rustup.rs) |
| GPIO access | Run with `sudo`, or add user to `gpio` group: `sudo usermod -aG gpio $USER` |
| Hardware wired correctly | See [Section 3](#3-hardware) |

> [!TIP]
> To avoid running with `sudo`, create a udev rule:  
> `echo 'SUBSYSTEM=="gpio", GROUP="gpio", MODE="0660"' | sudo tee /etc/udev/rules.d/99-gpio.rules`  
> Then log out and back in.

### 7.2 Build & Run

```bash
git clone https://github.com/HASE-HGV/Roboterarm-HASE.git
cd Roboterarm-HASE
git submodule update --init
cd rustctl
cargo build --release --features hardware
sudo ./target/release/rustctl --site
```

Cross-compiling from a non-Pi machine (e.g. a laptop):

```bash
# Install the ARM64 target
rustup target add aarch64-unknown-linux-gnu

# Build (requires a matching AArch64 Linux linker, here aarch64-linux-gnu-gcc)
CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc \
  cargo build --release --features hardware --target aarch64-unknown-linux-gnu

# Copy to Pi and run the web server
scp target/aarch64-unknown-linux-gnu/release/rustctl pi@<IP>:~/
ssh pi@<IP> "sudo ./rustctl --site"
```

Cross-compilation also requires an AArch64 Linux linker/toolchain configured
for the Rust target. Building natively on the Pi or using the
[image builder](#77-building-a-raspberry-pi-os-image) avoids that host setup.

### 7.3 CLI Modes

Timing is fixed in the controller: each step period is **1083 µs** and each STEP
pulse is **500 µs**. The timing values are no longer command-line arguments.

```text
rustctl --cli | --shell | --raw | --site | --help
```

| Mode | Description |
|------|-------------|
| `--cli` | Prompt for one XYZ position and execute it. |
| `--shell` | Repeatedly read position commands until EOF or Ctrl+C. |
| `--raw` | Repeatedly read raw joint angles until EOF or Ctrl+C. |
| `--site` | Serve the web control page and JSON API (default `127.0.0.1:8080`). |
| `--help` | Print the complete usage guide. |

> [!NOTE]
> `--api` was renamed to `--site`. The old flag is rejected with a message
> pointing at the new name, and the same process now serves the browser UI in
> addition to the JSON endpoints.

Position command format:

```text
radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]
```

Here `X` is the radial distance from the base, `Y` is the base rotation in
degrees, and `Z` is the vertical height.

Raw angle command format:

```text
base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]
```

#### Start position

Both command formats accept an optional trailing start position. It describes
the joint angles the arm is **currently at**, and the controller turns the
command into a relative move:

| Field | Order | Meaning |
|-------|:-----:|---------|
| `start_base_deg` | 1 | Current base rotation, in degrees. |
| `start_axis1_deg` | 2 | Current shoulder angle, in degrees. |
| `start_axis2_deg` | 3 | Current elbow angle, in degrees. |

```text
# Absolute move (arm is homed at 0/0/0) — 8 fields, no start position
100 0 50 200 200 200 16 1

# Relative move from 5/10/15 degrees — 11 fields
100 0 50 200 200 200 16 1 5 10 15
```

Rules:

- All three start angles are supplied together or not at all. Supplying one or
  two is a parse error, in text input and in JSON.
- `0 0 0` means the arm is homed at the origin, so the move is absolute. This
  keeps the original 8-field and 6-field commands working unchanged.
- The start position is a **declaration, not a measurement**. Nothing verifies
  the arm is actually at that pose. See
  [Known Issues](#8-known-issues--limitations).
- The controller does not remember the last commanded pose between requests.
  Every motion command carries its own start position; there is no chaining
  between moves.

`--cli` prompts for the three start angles after the target values. Pressing
Enter leaves each one at `0`.

### 7.4 API Implementation Guide

`--site` runs a small HTTP server for the bundled page and JSON clients. The
page at `/` is HTML; API routes return JSON. The page is embedded in the
executable, so no separate web server or static files are needed.

#### Start the server

On a development machine, use the default simulation build:

```bash
cd rustctl
cargo run -- --site
```

The startup banner shows the listening URL and whether GPIO is enabled. On a
Raspberry Pi, build with hardware support and start site mode explicitly:

```bash
cargo build --release --features hardware
sudo ./target/release/rustctl --site
```

The server listens on `127.0.0.1:8080` by default so it stays local-only unless
explicitly configured otherwise. Set `RUSTCTL_SITE_ADDR=0.0.0.0:8080` to
expose the site on a LAN, or choose a specific interface and port.
`RUSTCTL_API_ADDR` is a deprecated fallback.

When binding beyond loopback, the server accepts requests only when the `Host`
header names localhost, a local interface address, the machine hostname (or its
`.local` name), or a hostname listed in `RUSTCTL_SITE_HOSTS`. Set that variable
to a comma-separated list when using a trusted custom DNS name or reverse proxy.
Requests using an arbitrary hostname are rejected even if its `Origin` matches;
this prevents DNS rebinding from making an attacker's domain look same-origin.

#### Routes and request format

The server accepts one HTTP/1.0 or HTTP/1.1 request per connection and closes
the connection after replying. Requests with a body need a `Content-Length`;
chunked transfer encoding is not supported. Responses include a content length
and `Cache-Control: no-store`.

| Method | Path | Body | Purpose |
|--------|------|------|---------|
| `GET` | `/` or `/index.html` | empty | Serve the control page as HTML. |
| `GET` | `/status` | empty | Report hardware capability, busy state, and commands. |
| `GET` | `/help` | empty | Return command format help. |
| `GET` | `/test` | empty | Run five runtime self-checks. |
| `POST` | `/args` | JSON object | Convert a Cartesian target with inverse kinematics and execute it. |
| `POST` | `/raw` | JSON object | Execute supplied joint angles without inverse kinematics. |
| `POST` | `/api` | JSON object | Select an API operation with a `command` field. |
| `POST` | `/quit` | empty | Stop the server after active requests finish. |

A query string is ignored for routing, so `/status?format=json` is equivalent
to `/status`. Motion requests use JSON objects with named fields. The
`ccw_positive` field is a JSON boolean.

#### Cartesian motion: `POST /args`

Required fields are `radius_mm`, `base_angle_deg`, `height_mm`, `l1_mm`,
`l2_mm`, `steps_per_rev`, `microstep`, and `ccw_positive`. Link lengths must
be positive and numeric inputs must be finite. The target radius cannot be
negative. The modeled reach condition is
`abs(l1_mm - l2_mm) <= sqrt(radius_mm^2 + height_mm^2) <= l1_mm + l2_mm`.

| Field | Type | Meaning |
|-------|------|---------|
| `radius_mm` | number | Non-negative radial distance from the base axis. |
| `base_angle_deg` | number | Base rotation about the vertical axis, in degrees. |
| `height_mm` | number | Target height, in millimeters. |
| `l1_mm`, `l2_mm` | positive numbers | Lengths of the two arm links, in millimeters. |
| `steps_per_rev` | integer | Full motor steps per revolution (commonly `200`). |
| `microstep` | integer | Driver microstep subdivision (commonly `1`, `2`, `4`, `8`, or `16`). |
| `ccw_positive` | boolean | `true` maps positive calculated steps to counterclockwise rotation. |

`steps_per_rev` must be positive. Because the configured driver is an A4988,
`microstep` must be one of `1`, `2`, `4`, `8`, or `16`; the CLI and API reject
unsupported values before planning motion.

```bash
curl -X POST http://127.0.0.1:8080/args \
  -H 'Content-Type: application/json' \
  --data '{"radius_mm":100,"base_angle_deg":0,"height_mm":50,"l1_mm":200,"l2_mm":200,"steps_per_rev":200,"microstep":16,"ccw_positive":true}'
```

Both motion routes also accept the optional `start_base_deg`,
`start_axis1_deg`, and `start_axis2_deg` fields. Supply all three or omit all
three. When supplied, the target is converted to travel relative to the
provided current pose; the controller does not measure or remember that pose.
A partial start position returns an error stating that all three fields are
required: `start position needs all of start_base_deg, start_axis1_deg and
start_axis2_deg`.

#### Raw motion: `POST /raw`

The raw route requires `base_deg`, `axis1_deg`, `axis2_deg`, `steps_per_rev`,
`microstep`, and `ccw_positive`. It bypasses inverse kinematics and does not
apply joint angle limits.

```bash
curl -X POST http://127.0.0.1:8080/raw \
  -H 'Content-Type: application/json' \
  --data '{"base_deg":0,"axis1_deg":25,"axis2_deg":30,"steps_per_rev":200,"microstep":16,"ccw_positive":true}'
```

#### Status, tests, and generic commands

Example responses (hardware capability depends on how the binary was built):

```json
{"ok":true,"status":"ready","hardware_enabled":false,"busy":false,"commands":["args","raw","status","help","test","quit"]}
{"ok":true,"status":"tests_completed","tests":{"passed":5,"failed":0,"checks":["runtime_test_ik_roundtrip","runtime_test_step_conversion","runtime_test_timing_validation","runtime_test_multi_axis_planner","runtime_test_start_position_is_relative"],"failures":[]}}
```

`POST /api` accepts the same fields with a `command` selector. Command names
are case-insensitive; `position` aliases `args`, and `tests` aliases `test`.
For example:

```bash
curl -X POST http://127.0.0.1:8080/api \
  -H 'Content-Type: application/json' --data '{"command":"status"}'
curl -X POST http://127.0.0.1:8080/api \
  -H 'Content-Type: application/json' --data '{"command":"args","radius_mm":100,"base_angle_deg":0,"height_mm":50,"l1_mm":200,"l2_mm":200,"steps_per_rev":200,"microstep":16,"ccw_positive":true}'
```

`{"command":"quit"}` sent to `/api` returns a JSON `bye` response but does
not stop the HTTP server. To shut down site mode, send an empty `POST /quit`;
the control page's title-bar close button uses this route.

#### Responses and client examples

Successful motion returns JSON such as
`{"ok":true,"status":"done","mode":"args","hardware_enabled":true}`.
A validly formatted request that cannot execute a move may still return HTTP
`200` with `"ok":false`; clients must inspect both the HTTP status and JSON
`ok` field. A non-hardware build calculates the move but sends no GPIO pulses.

| HTTP status | Meaning |
|-------------|---------|
| `200 OK` | Request handled; inspect `ok` for semantic or motion errors. |
| `400 Bad Request` | Invalid HTTP request or JSON, missing fields, or invalid `/quit` body. |
| `403 Forbidden` | The `Host` is not allowlisted or a POST included an `Origin` that does not match its `Host`. |
| `503 Service Unavailable` | The server has reached its concurrent client connection limit. |
| `404 Not Found` | Unknown GET route. |
| `405 Method Not Allowed` | Unsupported method for the route. |
| `408 Request Timeout` | Request data was not received before the read timeout. |
| `409 Conflict` | Another motion is in progress; the response reports `busy: true`. |

Python example:

```python
import json
from urllib.request import Request, urlopen
from urllib.error import HTTPError

body = {
    "radius_mm": 100, "base_angle_deg": 0, "height_mm": 50,
    "l1_mm": 200, "l2_mm": 200, "steps_per_rev": 200,
    "microstep": 16, "ccw_positive": True,
}
request = Request(
    "http://127.0.0.1:8080/args",
    data=json.dumps(body).encode("utf-8"),
    headers={"Content-Type": "application/json"},
    method="POST",
)
try:
    with urlopen(request, timeout=30) as response:
        result = json.load(response)
except HTTPError as error:
    result = json.load(error)
    raise RuntimeError(f"HTTP {error.code}: {result}") from error
if not result.get("ok"):
    raise RuntimeError(result.get("error", result))
print(result)
```

A browser page served by `rustctl` can use the same-origin API with `fetch`:

```javascript
async function moveArm(radius, baseAngle, height) {
  const response = await fetch("/args", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      radius_mm: radius,
      base_angle_deg: baseAngle,
      height_mm: height,
      l1_mm: 200,
      l2_mm: 200,
      steps_per_rev: 200,
      microstep: 16,
      ccw_positive: true,
    }),
  });
  const result = await response.json();
  if (!response.ok || !result.ok) {
    throw new Error(JSON.stringify(result));
  }
  return result;
}
```

#### Integration notes

- Each accepted connection gets its own worker. Requests can arrive while a
  move is running, but a second concurrent motion is rejected with HTTP `409`;
  queue motion commands in the client and wait for each response.
- A motion request is synchronous. Set a client timeout long enough for the
  expected move. A client-side timeout does not cancel a move already underway.
- POSTs with an `Origin` header are accepted only when its host matches the
  request's `Host`. The server does not emit CORS headers.
- The `Host` header must resolve to a local or explicitly configured hostname.
  Configure custom names with the comma-separated `RUSTCTL_SITE_HOSTS` variable.
- The API has no authentication or TLS. Keep it on loopback or protect network
  access with a firewall and a trusted proxy.
- There is no sensor-based homing, position feedback, acceleration profile,
  joint angle limit, or collision detection. Validate application-specific
  limits before forwarding commands; restrict `/raw` to trusted operators.
- The default build simulates motion. Check `hardware_enabled` before assuming
  motors were energized.

### 7.5 Testing on a PC

The default build is simulation-only and does not access GPIO. Run Rust commands
from `rustctl/`:

```bash
cd rustctl
cargo test
cargo run -- --help
cargo run -- --cli
cargo run -- --shell
```

`cargo test` runs the unit tests and the loopback HTTP end-to-end tests in
[`tests/site_e2e.rs`](rustctl/tests/site_e2e.rs). They cover API parsing and
responses, HTTP routing and validation, CLI and shell behavior, kinematics,
timing, the multi-axis planner, simulation motion, and the `--site` process.
Unit tests are organized by domain in `rustctl/tests/unit/` and run as separate
test binaries, so `cargo test --quiet` prints each heading above its test dots
without inserting progress counters between them. Tests run serially so the
headings stay grouped and readable. The final output includes the combined
test count across all Rust test targets.

CI also checks formatting, compiles all targets with the `hardware` feature on
Linux, and runs Clippy with warnings treated as errors. From `rustctl/`, those
checks are `cargo fmt --all -- --check`,
`cargo check --all-targets --features hardware`, and
`cargo clippy --all-targets --features hardware -- -D warnings`.

The hardware GPIO path still requires a Linux Raspberry Pi or suitable GPIO
test hardware.

To generate an optional LLVM coverage report, install the tooling and run it
from `rustctl/`:

```bash
rustup component add llvm-tools-preview
cargo install cargo-llvm-cov
cargo llvm-cov --summary-only
cargo llvm-cov --html --open
```
## Rust Code Coverage

<!-- COVERAGE-START -->
| File | Lines | Functions | Regions |
|---|---:|---:|---:|
| `rustctl/src/api.rs` | 97.5% | 100.0% | 92.5% |
| `rustctl/src/bresenham.rs` | 100.0% | 100.0% | 100.0% |
| `rustctl/src/cli.rs` | 88.8% | 100.0% | 87.1% |
| `rustctl/src/config.rs` | 83.7% | 79.3% | 80.9% |
| `rustctl/src/control.rs` | 100.0% | 100.0% | 100.0% |
| `rustctl/src/cv.rs` | 0.0% | 0.0% | 0.0% |
| `rustctl/src/error.rs` | 0.0% | 0.0% | 0.0% |
| `rustctl/src/http_api.rs` | 90.3% | 89.8% | 88.8% |
| `rustctl/src/kinematics.rs` | 96.3% | 91.7% | 95.0% |
| `rustctl/src/main.rs` | 88.9% | 85.7% | 90.0% |
| `rustctl/src/motion.rs` | 54.9% | 55.6% | 55.3% |
| `rustctl/src/net.rs` | 89.4% | 100.0% | 88.7% |
| `rustctl/src/pretty.rs` | 90.6% | 85.7% | 89.7% |
| `rustctl/src/shell.rs` | 81.3% | 100.0% | 71.6% |

**Overall:**

- Lines: **83.9%**
- Functions: **85.1%**
- Regions: **81.5%**
<!-- COVERAGE-END -->

The table is generated from the latest successful coverage workflow run on
GitHub Actions. Coverage measures the Rust workspace tests; it does not replace
validation on a Raspberry Pi or exercise connected motors and GPIO hardware.

### 7.6 Running on a Raspberry Pi

Build with hardware support on the Pi, then run the selected mode with GPIO access:

```bash
cd rustctl
cargo build --release --features hardware
sudo ./target/release/rustctl --shell
```

Commands are rejected with an error and the loop continues. Press **Ctrl+C** to
stop the current hardware operation safely; the shell then exits. In `--site`
mode, Ctrl+C stops an active move and shuts down the server.

### 7.7 Building a Raspberry Pi OS Image

The image builder prepares Raspberry Pi OS on macOS, Windows, or Linux through
Docker. It handles the Linux filesystem and loop-device operations inside its
container, so the host does not need an ext4 driver. The input `.img` remains
unchanged, and `.img.xz` files are decompressed automatically.

Place the Raspberry Pi OS image in `image-builder/input/`. The interactive
helper asks which image and config to use, where to write the result, and
whether to open the test shell:

```sh
./image-builder/image.sh
```

On Windows, run it from Git Bash or WSL with Docker Desktop installed. You can
also invoke the builder directly from the repository root (replace the input
filename as needed):

```sh
docker compose -f image-builder/compose.yaml run --rm --build builder \
  build \
  --input /input/image.xz \
  --config /project/basic-config.yaml \
  --output /output/raspios-custom.img
```

The output is written to `image-builder/output/raspios-custom.img`. The basic
configuration updates Raspberry Pi OS, installs `rustctl`, configures Netplan
with NetworkManager, sets the hostname to `robo`, and preserves the existing
package set. The separate
[`minimal-config.yaml`](image-builder/minimal-config.yaml) enables APT pruning;
review its `packages.keep` list carefully before using it. Add `--test` to enter
the target image's chroot shell before finalizing; type `exit` to continue.

Press Enter at each prompt to use the defaults: the first available image
(currently `image-builder/input/image.xz`), `basic-config.yaml`,
`raspios-custom.img`, no test shell, and overwrite an existing output image.
Set `IMAGE_BUILDER_INPUT`,
`IMAGE_BUILDER_CONFIG`, `IMAGE_BUILDER_OUTPUT`, or `IMAGE_BUILDER_TEST` before
running the script to change those defaults. The normal build updates the base
system, installs `rustctl`, enables its `--site` systemd service, configures
Netplan, and prepares Guacamole and its boot service. The resulting `.img` is
ready to flash; flashing itself is the only manual step outside this workflow.

The builder installs missing packages listed under `packages.keep` and
`packages.extra`. With `packages.prune: true`, it marks these roots and the
selected Netplan backend as manual, then asks APT to purge unneeded automatic
packages. Essential packages remain protected. Keep any boot, firmware, or
hardware-support packages that are not dependencies of the declared roots.

The image sizing settings in `basic-config.yaml` cap the final image at 16 GB.
The builder temporarily expands the working image for package upgrades and
Guacamole, then shrinks the filesystem to its actual contents plus a 2 GB free
reserve. Raspberry Pi OS normally expands the root filesystem on first boot to
use the flashed card's capacity.

The builder runs privileged because it mounts the image's partitions through
loop devices. Docker Desktop handles those operations inside its Linux VM, so
Windows and macOS do not need an ext4 driver. On an x86 Linux host, ARM64
package scripts may require QEMU/binfmt support; an ARM64 host can run them
natively. Configuration paths are relative to the YAML file. Netplan files,
systemd units, and extra files are declared in that YAML. Bash hooks run on the
builder host outside the target chroot and receive `ROOTFS` (the mounted image
root) and `BUILD_STAGE` (`after_packages` or `before_finalize`).
The shared Netplan example configures a static `192.168.50.2/24` Ethernet
address for a direct Mac-to-Pi cable plus the `Hothschpoth` WPA2 network.
Configure the Mac's USB Ethernet service as `192.168.50.1/24`; its Wi-Fi can
remain connected for Internet access. `basic-config.yaml` selects
NetworkManager and installs the Wi-Fi profile with restrictive file
permissions.

#### Guacamole at boot

With `guacamole.enabled: true`, the builder installs Docker and the SSH server,
preloads the official ARM64 `guacamole/guacamole` and `guacamole/guacd`
containers, and enables `guacamole.service`. On the Pi's first boot, the service
imports those local archives and starts both containers. It removes the archive
copies after a successful import to avoid storing duplicate image data. The Pi
does not need Internet access to download Guacamole when it boots.

The basic config exposes the web interface on port `2000` on the Pi's network
interfaces. Once the Pi has an IP address, open `http://<pi-ip>:2000/` directly
in a browser; no terminal or SSH tunnel is needed. With the direct Ethernet
example, use `http://192.168.50.2:2000/`.
The basic image also enables Avahi mDNS, so on a network that allows local
multicast discovery you can use `http://robo.local:2000/` instead of looking up
the Pi's IP address.

The starter config uses `root`/`root`; change the Guacamole username and
password before connecting the Pi to a shared or untrusted network. Custom
configs can keep Guacamole loopback-only with `target_bind_address: 127.0.0.1`
or expose it on all interfaces with `target_bind_address: 0.0.0.0`.

Guacamole forwards its web-login credentials to the SSH connection as
`${GUAC_USERNAME}` and `${GUAC_PASSWORD}`. This removes the second credential
prompt. When the configured Guacamole username is `root`, the builder sets the
root password to the configured password and enables password-based root SSH,
so the default `root`/`root` setup works. For a different username, that Linux
account must already exist and accept the same password. See the [Apache
Guacamole credential-token documentation](https://guacamole.apache.org/doc/gug/configuring-guacamole.html#parameter-tokens).

The builder's file-based login and root SSH access are intended for a small,
trusted setup. Change the default `root`/`root` credentials before exposing the
Pi to a shared or untrusted network.

When enabled, the builder also creates an optional
`image-builder/output/raspios-custom-guacamole/` Compose bundle for local
testing on a Docker host. See [`image-builder/config.md`](image-builder/config.md)
for all builder settings, hooks, Netplan, systemd, and Guacamole options.

---

## 8. Known Issues & Limitations

| # | Issue | Severity | Details |
|---|-------|:--------:|---------|
| 1 | **No homing or position feedback** | 🔴 High | Start angles are declarations supplied by the caller. There are no sensors to confirm the pose or detect missed steps. |
| 2 | **No measured acceleration profile** | 🟠 Medium | A configurable trapezoidal period schedule is available; verify ramp settings on the Raspberry Pi under the intended load. |
| 3 | **No mechanical joint limits or collision checks** | 🟠 Medium | IK rejects targets outside the two-link reach, but does not model joint stops, the physical arm envelope, or obstacles. |
| 4 | **M4 is unused** | 🟠 Medium | The auxiliary motor mapping has no motion command or IK axis. |
| 5 | **Gear ratio is fixed** | 🟡 Low | `GEAR_RATIO` is set to `16.0` in `rustctl/src/config.rs`. 

---

## 9. Future Goals

### Short-Term (Next Semester)

- **Homing sequence**  
  Add [limit switches](https://www.pololu.com/category/132/switches) or hall-effect sensors to all three active axes. On startup, each axis moves toward its zero position until it triggers its sensor, establishing an absolute reference frame.

- **Web UI polish**  
  Extend the bundled control page with persisted presets, last-position display, and visual feedback for successful/failed requests while keeping the plain CSS-less theme fully functional.

- **Motor M4 end-effector**  
  Assign M4 to a gripper or wrist-roll joint. Extend the IK model and add `grip_open` / `grip_close` commands to the CLI and webserver API.

- **Configurable gear ratio**  
  Replace the hardcoded `GEAR_RATIO = 16.0` with a CLI flag or a `config.toml` so the software is hardware-independent.

---

### Medium-Term

- **Acceleration / deceleration profiles**  
  Implement a trapezoidal or [S-curve ramp](https://www.linearmotiontips.com/how-to-calculate-velocity-s-curve-motion-profile/) in the step loop so motors accelerate smoothly at the start and decelerate before stopping. This eliminates the primary source of missed steps.

- **Closed-loop position feedback**  
  Add [magnetic rotary encoders](https://www.pololu.com/category/165/magnetic-encoders) (e.g. AS5600 via I²C) to each axis. Compare commanded vs. actual angle and implement a PID correction loop to compensate for missed steps.

- **Joint angle limits**  
  Enforce per-axis `[min_deg, max_deg]` bounds and add collision checks for the physical arm, beyond the current two-link reach calculation.

- **Cartesian path planning (linear interpolation)**  
  Split a move into `N` small IK waypoints spaced evenly in Cartesian space, ensuring the TCP travels in a straight line rather than an arc. Essential for precise assembly or drawing tasks.

- **GPIO simulator for development**  
  Integrate the existing `pi-gpio-emulator` submodule with a safe development backend for `rustctl`, so STEP/DIR behavior can be inspected without a Raspberry Pi.

---

### Long-Term

- **[ROS 2](https://docs.ros.org/en/jazzy/) integration**  
  Wrap `rustctl` as a [ROS 2](https://docs.ros.org/en/jazzy/) node and expose the arm as a [MoveIt 2](https://moveit.ros.org/)-compatible manipulator. Unlocks trajectory planning, obstacle avoidance, and integration with vision pipelines.

- **Computer vision pick-and-place**  
  Attach a [Raspberry Pi Camera Module 3](https://www.raspberrypi.com/products/camera-module-3/) and run an object detection model (e.g. [YOLOv8](https://docs.ultralytics.com/)) to autonomously locate and grasp objects placed in the arm's workspace.

- **Custom motor controller PCB**  
  Design a Raspberry Pi HAT that integrates all four A4988 drivers, decoupling capacitors, the reset circuit, and status LEDs in a single board — replacing the current breadboard setup with a compact, reliable solution.

- **Multi-arm coordination**  
  Extend the software to coordinate two or more arms over a local network for collaborative assembly tasks.

---

## 10. References

| Resource | Link |
|----------|------|
| A4988 Datasheet | [pololu.com](https://www.pololu.com/file/0J450/A4988.pdf) |
| A4988 Wiring Tutorial | [lastminuteengineers.com](https://lastminuteengineers.com/a4988-stepper-motor-driver-arduino-tutorial/) |
| A4988 Instructables Guide | [instructables.com](https://www.instructables.com/Stepper-Motor-Driverfor-A4988-and-Similar-Devices/) |
| Raspberry Pi GPIO Pinout | [pinout.xyz](https://pinout.xyz) |
| Raspberry Pi 4B+ Specs | [raspberrypi.com](https://www.raspberrypi.com/products/raspberry-pi-4-model-b/specifications/) |
| rppal crate docs | [docs.rs/rppal](https://docs.rs/rppal/latest/rppal/) |
| ctrlc crate docs | [docs.rs/ctrlc](https://docs.rs/ctrlc/latest/ctrlc/) |
| Rust installation | [rustup.rs](https://rustup.rs) |
| Bresenham's line algorithm | [Wikipedia](https://en.wikipedia.org/wiki/Bresenham%27s_line_algorithm) |
| Inverse kinematics | [Wikipedia](https://en.wikipedia.org/wiki/Inverse_kinematics) |
| ROS 2 documentation | [docs.ros.org](https://docs.ros.org/en/jazzy/) |
| MoveIt 2 | [moveit.ros.org](https://moveit.ros.org/) |
| Rigol DS1052E | [rigol.eu](https://www.rigol.eu/products/oscilloscopes/ds1000e/) |

# Research for CamVision using YOLO

**Compiled by:** Patrick

## Research Papers & Articles

1. **[Real-Time Object Detection for Robotic Arm Applications](https://github.com/priyanshu4999/realtime-object-detection-for-robotic-arm-applications)**  
   *GitHub Repository*

2. **[YOLO Object Detection – Research Paper](https://arxiv.org/pdf/2603.27029)**  
   *arXiv Research Paper*

3. **[YOLO-Based Object and Keypoint Detection for Autonomous Traffic Cone Placement and Retrieval for Industrial Robots](https://www.mdpi.com/2076-3417/15/19/10845)**  
   *Applied Sciences – 2025*

4. **[RealMan – YOLOv8 Visual Recognition](https://github.com/RealManRobot/YOLOv8-Visual-Recognition)**  
   *GitHub Repository*

5. **[Building a Vision-Controlled Robotic Arm with Arduino and YOLOv3](https://medium.com/@amrogamaraldwlah/building-a-vision-controlled-robotic-arm-with-arduino-and-yolov3-a81426dfbc5f)**  
   *Medium Article*

## Why We Use YOLO

We chose **YOLO (You Only Look Once)** because it enables fast, real-time object detection with high accuracy. Unlike traditional image-processing methods or slower detection models, YOLO can identify and locate objects in a single pass, making it ideal for robotic arm applications that require quick reactions and precise positioning.

Its advantages include:
- **Real-time performance:** Fast detection with low latency.
- **High accuracy:** Reliable object recognition and localization.
- **Efficiency:** Low computational requirements compared to many alternative approaches.
- **Easy integration:** Compatible with Python, OpenCV and robotic control systems.
- **Keypoint detection:** Supports precise object positioning for robotic grasping.

**In short:** YOLO offers the best balance of speed, accuracy and computational efficiency for our real-time robotic arm application.

---

*Project documentation · [HASE-HGV/Roboterarm-HASE](https://github.com/HASE-HGV/Roboterarm-HASE) · [Open an issue](https://github.com/HASE-HGV/Roboterarm-HASE/issues)*
