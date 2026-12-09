#!/bin/bash
# Build script for ARM64 Assembly Robot Arm Controller
# Assumes aarch64-linux-gnu-* toolchain is installed

set -e

BINARY_NAME="armctl"
AS=aarch64-linux-gnu-as
LD=aarch64-linux-gnu-ld

ASFLAGS="-g -march=armv8-a"
LDFLAGS="-static -nostdlib -z max-page-size=4096 -T link.ld"

SRCS=(
    "syscall.s"
    "string.s"
    "math.s"
    "gpio.s"
    "kinematics.s"
    "motion.s"
    "config.s"
    "config_parse.s"
    "json.s"
    "shell.s"
    "api.s"
    "http.s"
    "net.s"
    "pretty.s"
    "signal.s"
    "main.s"
)
OBJS=()

for src in "${SRCS[@]}"; do
    obj="${src%.s}.o"
    OBJS+=("$obj")
    echo "  Assembling $src..."
    $AS $ASFLAGS -o "$obj" "$src"
done

echo "Linking..."
$LD $LDFLAGS -o $BINARY_NAME "${OBJS[@]}"
chmod +x $BINARY_NAME
echo "Build complete: ./$BINARY_NAME"