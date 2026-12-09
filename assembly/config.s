/*
 * ARM64 Assembly Configuration System - Extended
 * Global settings access for hardware config
 */

.section .rodata
.align 8
.config_dir:     .asciz "src/configs"
.config_ext:     .asciz ".toml"
.config_file:    .asciz "config.toml"

.default_gear_ratio:    .double 16.0
.default_pulse_t_us:    .quad 500
.default_overhead_us:   .quad 83
.default_profile:       .quad 1        // Trapezoidal
.default_ramp_steps:    .quad 32
.default_start_mult:    .quad 2

.default_m1_step: .quad 17
.default_m1_dir:  .quad 27
.default_m2_step: .quad 22
.default_m2_dir:  .quad 23
.default_m3_step: .quad 24
.default_m3_dir:  .quad 25
.default_m4_step: .quad 5
.default_m4_dir:  .quad 6

// HardwareSettings structure
.hw_gear_ratio:      .equ 0
.hw_pulse_t_us:      .equ 8
.hw_overhead_us:     .equ 16
.hw_motion_profile:  .equ 24
.hw_ramp_steps:      .equ 32
.hw_start_mult:      .equ 40
.hw_size:            .equ 48

// Pins structure
.pin_m1_step: .equ 0
.pin_m1_dir:  .equ 8
.pin_m2_step: .equ 16
.pin_m2_dir:  .equ 24
.pin_m3_step: .equ 32
.pin_m3_dir:  .equ 40
.pin_m4_step: .equ 48
.pin_m4_dir:  .equ 56
.pin_size:    .equ 64

// Full HardwareConfig
.cfg_hardware: .equ 0
.cfg_pins:     .equ 48
.cfg_size:     .equ 112

.text
.global config_load
.global config_load_defaults
.global config_get_gear_ratio
.global config_get_pulse_t_us
.global config_get_overhead_us
.global config_get_profile
.global config_get_ramp_steps
.global config_get_start_mult
.global config_get_pin
.global settings_get_hardware
.global settings_get_pins
.global hardware_target_time_us

// BSS for global config
.bss
.align 8
global_config:
    .skip 256

.text

/******************************************************************************
 * void config_load_defaults(void)
 ******************************************************************************/
config_load_defaults:
    stp x29, x30, [sp, #-16]!
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    
    // Hardware defaults
    adrp x1, .default_gear_ratio@PAGE
    ldr d1, [x1, .default_gear_ratio@PAGEOFF]
    str d1, [x0, #.cfg_hardware + .hw_gear_ratio]
    
    adrp x1, .default_pulse_t_us@PAGE
    ldr x1, [x1, .default_pulse_t_us@PAGEOFF]
    str x1, [x0, #.cfg_hardware + .hw_pulse_t_us]
    
    adrp x1, .default_overhead_us@PAGE
    ldr x1, [x1, .default_overhead_us@PAGEOFF]
    str x1, [x0, #.cfg_hardware + .hw_overhead_us]
    
    adrp x1, .default_profile@PAGE
    ldr w1, [x1, .default_profile@PAGEOFF]
    str w1, [x0, #.cfg_hardware + .hw_motion_profile]
    
    adrp x1, .default_ramp_steps@PAGE
    ldr x1, [x1, .default_ramp_steps@PAGEOFF]
    str x1, [x0, #.cfg_hardware + .hw_ramp_steps]
    
    adrp x1, .default_start_mult@PAGE
    ldr x1, [x1, .default_start_mult@PAGEOFF]
    str x1, [x0, #.cfg_hardware + .hw_start_mult]
    
    // Pin defaults
    adrp x1, .default_m1_step@PAGE
    ldr x1, [x1, .default_m1_step@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m1_step]
    adrp x1, .default_m1_dir@PAGE
    ldr x1, [x1, .default_m1_dir@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m1_dir]
    
    adrp x1, .default_m2_step@PAGE
    ldr x1, [x1, .default_m2_step@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m2_step]
    adrp x1, .default_m2_dir@PAGE
    ldr x1, [x1, .default_m2_dir@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m2_dir]
    
    adrp x1, .default_m3_step@PAGE
    ldr x1, [x1, .default_m3_step@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m3_step]
    adrp x1, .default_m3_dir@PAGE
    ldr x1, [x1, .default_m3_dir@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m3_dir]
    
    adrp x1, .default_m4_step@PAGE
    ldr x1, [x1, .default_m4_step@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m4_step]
    adrp x1, .default_m4_dir@PAGE
    ldr x1, [x1, .default_m4_dir@PAGEOFF]
    str x1, [x0, #.cfg_pins + .pin_m4_dir]
    
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * int config_load(const char* config_path)
 ******************************************************************************/
config_load:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    
    bl config_load_defaults
    
    cbz x19, .try_default_file
    mov x0, x19
    bl config_parse_file
    b .done
    
.try_default_file:
    adrp x0, .config_file@PAGE
    add x0, x0, .config_file@PAGEOFF
    bl config_parse_file
    
.done:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * int config_parse_file(const char* path)
 ******************************************************************************/
config_parse_file:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    
    mov x0, x19
    mov x1, #0
    bl sys_open
    cmp x0, #0
    b.lt .err
    mov x20, x0
    
    // Read file
    mov x0, x20
    bl file_read_all
    mov x21, x0
    mov x22, x1
    
    // Parse TOML (simplified)
    mov x0, x21
    mov x1, x22
    bl config_parse_toml
    
    mov x0, x20
    bl sys_close
    
    b .done
.err:
    mov w0, #-1
.done:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * void config_parse_toml(char* buf, size_t len)
 * Simplified TOML parser
 ******************************************************************************/
config_parse_toml:
    // TODO: implement full TOML parsing
    ret

/******************************************************************************
 * void file_read_all(int fd, char** buf, size_t* size)
 ******************************************************************************/
file_read_all:
    stp x29, x30, [sp, #-16]!
    mov x19, x0
    
    sub sp, sp, #144
    mov x0, x19
    mov x1, sp
    bl sys_fstat
    cbnz w0, .err
    
    ldr x20, [sp, #48]  // st_size
    
    mov x0, #0
    mov x1, x20
    mov x2, #1  // PROT_READ
    mov x3, #2  // MAP_PRIVATE
    mov x4, x19
    mov x5, #0
    bl sys_mmap
    cmp x0, #-1
    beq .err
    mov x19, x0
    
    mov x0, x19
    mov x1, x20
    b .done
.err:
    mov x0, #0
    mov x1, #0
.done:
    add sp, sp, #144
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * Getters
 ******************************************************************************/
config_get_gear_ratio:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr d0, [x0, #.cfg_hardware + .hw_gear_ratio]
    ret

config_get_pulse_t_us:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr x0, [x0, #.cfg_hardware + .hw_pulse_t_us]
    ret

config_get_overhead_us:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr x0, [x0, #.cfg_hardware + .hw_overhead_us]
    ret

config_get_profile:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr w0, [x0, #.cfg_hardware + .hw_motion_profile]
    ret

config_get_ramp_steps:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr x0, [x0, #.cfg_hardware + .hw_ramp_steps]
    ret

config_get_start_mult:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr x0, [x0, #.cfg_hardware + .hw_start_mult]
    ret

config_get_pin:
    // x0=motor (0-3), x1=pin_type (0=step, 1=dir)
    adrp x2, global_config@PAGE
    add x2, x2, global_config@PAGEOFF
    lsl x3, x0, #4  // motor * 16
    add x3, x3, #.cfg_pins + .pin_m1_step
    cbz x1, .ret_pin
    add x3, x3, #8
.ret_pin:
    ldr x0, [x2, x3]
    ret

/****************************************************************************>
 * void* settings_get_hardware(void)
 * Returns pointer to HardwareSettings
 ******************************************************************************/
settings_get_hardware:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    add x0, x0, #.cfg_hardware
    ret

/****************************************************************************>
 * void* settings_get_pins(void)
 * Returns pointer to Pins
 ******************************************************************************/
settings_get_pins:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    add x0, x0, #.cfg_pins
    ret

/****************************************************************************>
 * uint64_t hardware_target_time_us(void)
 * Returns 2 * pulse_t_us + overhead_us
 ******************************************************************************/
hardware_target_time_us:
    adrp x0, global_config@PAGE
    add x0, x0, global_config@PAGEOFF
    ldr x1, [x0, #.cfg_hardware + .hw_pulse_t_us]
    ldr x2, [x0, #.cfg_hardware + .hw_overhead_us]
    lsl x1, x1, #1
    add x0, x1, x2
    ret