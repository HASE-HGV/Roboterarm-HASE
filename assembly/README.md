# ARM64 Assembly Robot Arm Controller

Pure ARM64 assembly implementation of the robot arm controller, translated from the Rust codebase.

## Architecture

- **Target**: Raspberry Pi 4B (Cortex-A72, ARMv8-A)
- **OS**: Linux (aarch64)
- **No standard library** - direct Linux syscalls
- **Floating-point**: VFP/NEON (FP/SIMD registers)

## Components

| File | Description |
|------|-------------|
| `syscall.s` | Linux syscall wrappers (read, write, socket, epoll, etc.) |
| `string.s` | String manipulation, parsing (int/float), tokenization |
| `math.s` | Transcendental functions (sin, cos, atan2, sqrt, acos) |
| `gpio.s` | Memory-mapped GPIO control for RPi 4 (A4988 drivers) |
| `kinematics.s` | Inverse/forward kinematics, step conversion |
| `motion.s` | Bresenham planner, trapezoidal motion profile |
| `http.s` | Minimal HTTP/1.1 server with JSON API |
| `main.s` | Entry point, CLI modes, argument parsing |
| `link.ld` | Linker script for static executable |

## Building

### On x86_64 host (cross-compile)
```bash
sudo apt-get install gcc-aarch64-linux-gnu
cd assembly
./build.sh
```

### On Raspberry Pi 4B (native)
```bash
cd assembly
AS=as LD=ld ./build.sh
```

## Running

```bash
# On RPi 4B (requires root for GPIO)
sudo ./rustctl --help
sudo ./rustctl --cli
sudo ./rustctl --shell
sudo ./rustctl --site
```

## Implementation Status

### ✅ Completed (skeleton)
- Syscall wrappers
- String utilities
- Math library (sin, cos, atan2, sqrt, acos)
- GPIO memory-mapped I/O
- Kinematics (IK/FK, step conversion)
- Motion planning (Bresenham, trapezoidal profile)
- HTTP server framework
- Main entry point with CLI modes

### ⚠️ Needs Completion
- Full TOML config parsing
- Complete HTTP request/response handling
- JSON serialization/parsing
- Signal handling (Ctrl+C)
- Floating-point math library (polynomial approximations)
- Hardware timing calibration
- Comprehensive testing

## Design Notes

### Calling Convention (AAPCS64)
- Integer args: x0-x7
- FP args: d0-d7
- Return: x0 (int), d0 (float)
- Callee-saved: x19-x29, d8-d15
- Stack: 16-byte aligned

### GPIO on RPi 4
- Base: 0xFE200000
- Requires `/dev/gpiomem` or root with `/dev/mem`
- Legacy GPPUD/GPPUDCLK for pull-up/down

### Floating-Point Math
Uses VFP/NEON registers (d0-d31):
- `math_sin`/`math_cos`: Range reduction + polynomial
- `math_atan2`: Quadrant handling + atan polynomial
- `math_sqrt`: Newton's method
- `math_acos`: π/2 - asin(x) = π/2 - atan2(x, √(1-x²))

### Motion Planning
- **Bresenham**: Multi-axis step coordination
- **Trapezoidal**: Acceleration/cruise/deceleration ramps
- **Timing**: CNTVCT_EL0 system counter (1GHz typical)

## Memory Layout (link.ld)
```
.text  @ 0x400000  (16MB)
.data  @ 0x5000000 (16MB)
.bss   (follows .data)
Stack  64KB
```

## Testing

Run on RPi 4B:
```bash
# Test math
./rustctl --cli  # Enter test values

# Test GPIO (requires hardware)
sudo ./rustctl --raw  # Direct angle control

# Test HTTP server
sudo ./rustctl --site  # http://pi:8080/
```