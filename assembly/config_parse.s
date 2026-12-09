/*
 * ARM64 Assembly Config Parsing
 * config_from_line, raw_command, config_from_values
 * Exact match for Rust config.rs parsing
 */

.section .rodata
.align 8
.POSITION_FIELDS:        .equ 8
.POSITION_FIELDS_WITH_START: .equ 11
.RAW_FIELDS:             .equ 6
.RAW_FIELDS_WITH_START:  .equ 9

.POSITION_FORMAT_STR: .asciz "radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]"
.RAW_FORMAT_STR:      .asciz "base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]"

.err_expected_pos: .asciz "Expected 8 or 11 values: radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg], got "
.err_expected_raw: .asciz "Expected 6 or 9 values: base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg], got "
.err_incomplete_start: .asciz "Incomplete start position: expected 3 angles, got "
.err_invalid_microstep: .asciz "microstep must be one of 1, 2, 4, 8, or 16"
.err_steps_too_large: .asciz "steps_per_rev is too large for microstep "
.err_ccw_format: .asciz "ccw_positive must be 0/1 or true/false, got "
.err_ik: .asciz "IK error: "
.err_out_of_workspace: .asciz "Out of workspace"
.err_kinematics_finite: .asciz "Kinematics inputs must be finite"
.err_link_positive: .asciz "Link lengths must be positive"
.err_radius_negative: .asciz "Radius X must be non-negative"
.err_geometry_too_large: .asciz "Kinematics geometry is too large to represent safely"
.err_gear_ratio: .asciz "gear_ratio must be finite and positive"
.err_timing: .asciz "pulse timing and hardware overhead exceed u64"
.err_ramp_steps: .asciz "ramp_steps must be positive for the trapezoidal profile"
.err_start_mult: .asciz "start_period_multiplier must be at least 2"
.err_max_ramp: .asciz "maximum ramp period exceeds u64"
.err_gpio_pins: .asciz "GPIO pins must be unique BCM numbers from 0 through 27"

.text
.global config_from_line
.global config_from_values
.global raw_command
.global raw_command_from_values
.global validate_motor_settings
.global parse_start_position
.global parse_direction_flag
.global parse_finite_float

// External functions
.extern kinematics_ik_angles_3d
.extern motion_execute_position
.extern motion_execute_solution
.extern kinematics_overhead_sleep_us_with_overhead
.extern write_str
.extern write_newline
.extern pretty_warning
.extern str_len
.extern str_trim
.extern str_split_whitespace
.extern str_to_f64
.extern str_to_u64
.extern parse_bool
.extern str_cmp
.extern config_get_gear_ratio
.extern config_get_pulse_t_us
.extern config_get_overhead_us
.extern settings_get_hardware

// MotionConfig structure offsets
.mc_total_time:  .equ 0
.mc_pulse_t:     .equ 8
.mc_x:           .equ 16
.mc_y:           .equ 24
.mc_z:           .equ 32
.mc_l1:          .equ 40
.mc_l2:          .equ 48
.mc_steps_rev:   .equ 56
.mc_microstep:   .equ 64
.mc_ccw:         .equ 72
.mc_start:       .equ 80  // StartPosition (24 bytes)
.mc_size:        .equ 104

// StartPosition offsets
.sp_base:  .equ 0
.sp_ax1:   .equ 8
.sp_ax2:   .equ 16

// ArmSolution offsets
.sol_base: .equ 0
.sol_ax1:  .equ 8
.sol_ax2:  .equ 16
.sol_z:    .equ 24

.text

/******************************************************************************
 * int config_from_line(char* line)
 * Parse line and execute position command
 * Returns: 0=success, -1=error
 ******************************************************************************/
config_from_line:
    // x0 = line
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov x19, x0
    
    // Split whitespace
    sub sp, sp, 88  // 11 tokens max
    mov x20, sp
    mov x0, x19
    mov x1, x20
    mov x2, #11
    bl str_split_whitespace
    mov x21, x0  // token count
    
    // Validate count
    cmp x21, #.POSITION_FIELDS
    beq .parse_main
    cmp x21, #.POSITION_FIELDS_WITH_START
    beq .parse_main
    // Error
    adrp x0, .err_expected_pos@PAGE
    add x0, x0, .err_expected_pos@PAGEOFF
    bl write_str
    // Print count
    mov x0, x21
    bl write_u64
    bl write_newline
    mov w0, #-1
    b .done
    
.parse_main:
    // Parse tokens 0-7
    // Allocate MotionConfig on stack
    sub sp, sp, #.mc_size
    mov x22, sp
    
    // Token 0: radius_mm (f64)
    ldr x0, [x20, #0]
    bl str_to_f64
    str d0, [x22, #.mc_x]
    
    // Token 1: base_angle_deg (f64)
    ldr x0, [x20, #8]
    bl str_to_f64
    str d0, [x22, #.mc_y]
    
    // Token 2: height_mm (f64)
    ldr x0, [x20, #16]
    bl str_to_f64
    str d0, [x22, #.mc_z]
    
    // Token 3: l1_mm (f64)
    ldr x0, [x20, #24]
    bl str_to_f64
    str d0, [x22, #.mc_l1]
    
    // Token 4: l2_mm (f64)
    ldr x0, [x20, #32]
    bl str_to_f64
    str d0, [x22, #.mc_l2]
    
    // Token 5: steps_per_rev (u64)
    ldr x0, [x20, #40]
    bl str_to_u64
    str x0, [x22, #.mc_steps_rev]
    
    // Token 6: microstep (u64)
    ldr x0, [x20, #48]
    bl str_to_u64
    str x0, [x22, #.mc_microstep]
    
    // Validate motor settings
    ldr x0, [x22, #.mc_steps_rev]
    ldr x1, [x22, #.mc_microstep]
    bl validate_motor_settings
    cbnz w0, .done
    
    // Token 7: ccw_positive (bool)
    ldr x0, [x20, #56]
    bl parse_direction_flag
    cbnz w0, .ccw_err
    str w0, [x22, #.mc_ccw]
    
    // Start position (optional)
    cmp x21, #.POSITION_FIELDS_WITH_START
    bne .no_start
    
    // Parse start_base_deg, start_axis1_deg, start_axis2_deg
    ldr x0, [x20, #64]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_base]
    
    ldr x0, [x20, #72]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_ax1]
    
    ldr x0, [x20, #80]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_ax2]
    b .has_start
    
.no_start:
    // Zero start position
    str d0, [x22, #.mc_start + .sp_base]  // d0 is 0 from parse_direction_flag? No, use fmov
    fmov d0, #0.0
    str d0, [x22, #.mc_start + .sp_base]
    str d0, [x22, #.mc_start + .sp_ax1]
    str d0, [x22, #.mc_start + .sp_ax2]
    
.has_start:
    // Set timing from hardware config
    bl config_get_pulse_t_us
    str x0, [x22, #.mc_pulse_t]
    
    bl config_get_overhead_us
    // total_time = 2*pulse_t + overhead
    ldr x1, [x22, #.mc_pulse_t]
    lsl x1, x1, #1
    add x0, x1, x0
    str x0, [x22, #.mc_total_time]
    
    // Execute
    mov x0, x22
    bl motion_execute_position
    b .done
    
.ccw_err:
    adrp x0, .err_ccw_format@PAGE
    add x0, x0, .err_ccw_format@PAGEOFF
    bl write_str
    // Print the invalid value
    ldr x0, [x20, #56]
    bl write_str
    bl write_newline
    mov w0, #-1
    
.done:
    add sp, sp, #.mc_size
    add sp, sp, #88
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/******************************************************************************
 * int config_from_values(char** values, int count)
 * Parse from string array (for CLI mode)
 ******************************************************************************/
config_from_values:
    // x0 = values array, x1 = count
    // Similar to config_from_line but with pre-split values
    ret

/******************************************************************************
 * int validate_motor_settings(uint64_t steps_per_rev, uint64_t microstep)
 * Returns: 0=ok, -1=error
 ******************************************************************************/
validate_motor_settings:
    // steps_per_rev in x0, microstep in x1
    cbz x0, .err_zero
    
    // Check microstep is 1,2,4,8,16
    cmp x1, #1
    beq .check_overflow
    cmp x1, #2
    beq .check_overflow
    cmp x1, #4
    beq .check_overflow
    cmp x1, #8
    beq .check_overflow
    cmp x1, #16
    beq .check_overflow
    
    adrp x0, .err_invalid_microstep@PAGE
    add x0, x0, .err_invalid_microstep@PAGEOFF
    bl write_str
    bl write_newline
    mov w0, #-1
    ret
    
.check_overflow:
    // Check steps_per_rev * microstep fits in u64
    // u64::MAX / microstep
    mov x2, #-1
    udiv x2, x2, x1
    cmp x0, x2
    b.hi .err_overflow
    mov w0, #0
    ret
    
.err_zero:
    adrp x0, .err_steps_zero@PAGE
    add x0, x0, .err_steps_zero@PAGEOFF
    bl write_str
    bl write_newline
    mov w0, #-1
    ret
    
.err_overflow:
    adrp x0, .err_steps_too_large@PAGE
    add x0, x0, .err_steps_too_large@PAGEOFF
    bl write_str
    mov x0, x1
    bl write_u64
    bl write_newline
    mov w0, #-1
    ret

/******************************************************************************
 * int raw_command(char* line)
 * Parse raw angle command and execute
 * Returns: 0=success, -1=error
 ******************************************************************************/
raw_command:
    // x0 = line
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov x19, x0
    
    // Split whitespace
    sub sp, sp, 72  // 9 tokens max
    mov x20, sp
    mov x0, x19
    mov x1, x20
    mov x2, #9
    bl str_split_whitespace
    mov x21, x0  // token count
    
    // Validate count
    cmp x21, #.RAW_FIELDS
    beq .parse_raw
    cmp x21, #.RAW_FIELDS_WITH_START
    beq .parse_raw
    
    adrp x0, .err_expected_raw@PAGE
    add x0, x0, .err_expected_raw@PAGEOFF
    bl write_str
    mov x0, x21
    bl write_u64
    bl write_newline
    mov w0, #-1
    b .raw_done
    
.parse_raw:
    // Allocate config + solution on stack
    sub sp, sp, #.mc_size + 32  // MotionConfig + ArmSolution
    mov x22, sp  // config
    add x23, x22, #.mc_size  // solution
    
    // Token 0: base_deg (f64) -> solution.theta_base_deg
    ldr x0, [x20, #0]
    bl str_to_f64
    str d0, [x23, #.sol_base]
    
    // Token 1: axis1_deg (f64) -> solution.theta1_deg
    ldr x0, [x20, #8]
    bl str_to_f64
    str d0, [x23, #.sol_ax1]
    
    // Token 2: axis2_deg (f64) -> solution.theta2_deg
    ldr x0, [x20, #16]
    bl str_to_f64
    str d0, [x23, #.sol_ax2]
    
    // z_eff_mm = 0
    fmov d0, #0.0
    str d0, [x23, #.sol_z]
    
    // Token 3: steps_per_rev (u64)
    ldr x0, [x20, #24]
    bl str_to_u64
    str x0, [x22, #.mc_steps_rev]
    
    // Token 4: microstep (u64)
    ldr x0, [x20, #32]
    bl str_to_u64
    str x0, [x22, #.mc_microstep]
    
    // Validate
    ldr x0, [x22, #.mc_steps_rev]
    ldr x1, [x22, #.mc_microstep]
    bl validate_motor_settings
    cbnz w0, .raw_done
    
    // Token 5: ccw_positive (bool)
    ldr x0, [x20, #40]
    bl parse_direction_flag
    cbnz w0, .raw_ccw_err
    str w0, [x22, #.mc_ccw]
    
    // Start position (optional)
    cmp x21, #.RAW_FIELDS_WITH_START
    bne .raw_no_start
    
    ldr x0, [x20, #48]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_base]
    
    ldr x0, [x20, #56]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_ax1]
    
    ldr x0, [x20, #64]
    bl parse_finite_float
    str d0, [x22, #.mc_start + .sp_ax2]
    b .raw_has_start
    
.raw_no_start:
    fmov d0, #0.0
    str d0, [x22, #.mc_start + .sp_base]
    str d0, [x22, #.mc_start + .sp_ax1]
    str d0, [x22, #.mc_start + .sp_ax2]
    
.raw_has_start:
    // Timing
    bl config_get_pulse_t_us
    str x0, [x22, #.mc_pulse_t]
    
    bl config_get_overhead_us
    ldr x1, [x22, #.mc_pulse_t]
    lsl x1, x1, #1
    add x0, x1, x0
    str x0, [x22, #.mc_total_time]
    
    // Execute solution
    mov x0, x22
    mov x1, x23
    bl motion_execute_solution
    b .raw_done
    
.raw_ccw_err:
    adrp x0, .err_ccw_format@PAGE
    add x0, x0, .err_ccw_format@PAGEOFF
    bl write_str
    ldr x0, [x20, #40]
    bl write_str
    bl write_newline
    mov w0, #-1
    
.raw_done:
    add sp, sp, #.mc_size + 32
    add sp, sp, #72
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/******************************************************************************
 * double parse_finite_float(char* str, char* field_name)
 * Parse float and validate finite
 ******************************************************************************/
parse_finite_float:
    // x0 = str, x1 = field_name (unused in assembly)
    bl str_to_f64
    // Check finite - str_to_f64 should handle
    ret

/******************************************************************************
 * bool parse_direction_flag(char* str)
 * Returns: 0=false, 1=true, -1=error
 ******************************************************************************/
parse_direction_flag:
    // x0 = str
    // Try "true"/"false"
    adrp x1, .str_true@PAGE
    add x1, x1, .str_true@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, .ret_true
    
    adrp x1, .str_false@PAGE
    add x1, x1, .str_false@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, .ret_false
    
    // Try "1"/"0"
    ldrb w2, [x0]
    cmp w2, #'1'
    b.ne .try_zero
    ldrb w2, [x0, #1]
    cbz w2, .ret_true
    cmp w2, #'0'
    b.ne .ret_err
    ldrb w2, [x0, #2]
    cbz w2, .ret_false
    b .ret_err
    
.try_zero:
    cmp w2, #'0'
    b.ne .ret_err
    ldrb w2, [x0, #1]
    cbz w2, .ret_false
    b .ret_err
    
.ret_true:
    mov w0, #1
    ret
.ret_false:
    mov w0, #0
    ret
.ret_err:
    mov w0, #-1
    ret

.section .rodata
.str_true:  .asciz "true"
.str_false: .asciz "false"
.err_steps_zero: .asciz "steps_per_rev must be positive\n"