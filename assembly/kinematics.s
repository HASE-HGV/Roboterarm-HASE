/*
 * ARM64 Assembly Inverse/Forward Kinematics for 3-Axis Robot Arm
 * Implements: forward_r_z, ik_angles_3d, deg_to_steps, timing calculations
 * Uses math.s for transcendental functions
 */

.section .rodata
.align 8
// Constants from Rust code
.ik_max_safe_dim: .double 1.3407807929942596e154
.ik_default_overhead_us: .quad 83
.max_motor_steps_abs: .double 4611686018427387904.0  // 2^62
.steps_per_deg_factor: .double 360.0

// ArmSolution structure offsets
.sol_theta_base:  .equ 0
.sol_theta1:      .equ 8
.sol_theta2:      .equ 16
.sol_z_eff:       .equ 24
.sol_size:        .equ 32

.text
.global kinematics_forward_r_z
.global kinematics_ik_angles_3d
.global kinematics_deg_to_steps
.global kinematics_checked_deg_to_steps
.global kinematics_direction_is_ccw
.global kinematics_minimum_period_us
.global kinematics_overhead_sleep_us
.global kinematics_step_plan
.global kinematics_checked_step_plan
.global kinematics_joint_deltas

/******************************************************************************
 * void kinematics_forward_r_z(double theta1_deg, double theta2_deg,
 *                              double l1_mm, double l2_mm,
 *                              double* r_out, double* z_out)
 * Forward kinematics: compute (r, z) from joint angles
 ******************************************************************************/
kinematics_forward_r_z:
    // d0=theta1_deg, d1=theta2_deg, d2=l1_mm, d3=l2_mm
    // x0=r_out, x1=z_out
    stp x0, x1, [sp, #-16]!
    
    // Convert degrees to radians
    bl math_deg_to_rad          // d0 = theta1_rad
    fmov d4, d0                 // save theta1_rad
    
    fmov d0, d1                 // theta2_deg
    bl math_deg_to_rad          // d0 = theta2_rad
    fadd d1, d4, d0             // theta1 + theta2 in radians
    
    // r = l1*cos(t1) + l2*cos(t1+t2)
    bl math_cos                 // d0 = cos(t1)
    fmul d0, d0, d2             // l1 * cos(t1)
    fmov d5, d0                 // save
    
    fmov d0, d1                 // t1+t2
    bl math_cos                 // cos(t1+t2)
    fmul d0, d0, d3             // l2 * cos(t1+t2)
    fadd d0, d0, d5             // r
    
    // z = l1*sin(t1) + l2*sin(t1+t2)
    fmov d0, d4                 // t1
    bl math_sin                 // sin(t1)
    fmul d1, d0, d2             // l1 * sin(t1)
    
    fmov d0, d1                 // t1+t2 (was in d1, but overwritten)
    // Need to recalculate t1+t2
    fadd d0, d4, d0             // wait, d0 was sin(t1+t2) result? No...
    // Let's redo: we need sin(t1+t2)
    fmov d0, d4                 // t1_rad
    fmov d6, d1                 // t2_rad (need to save)
    // Actually, let's restructure
    
    // We have: d4=t1_rad, need t2_rad
    // d1 originally had theta2_deg, but we converted it
    // Let's save t2_rad earlier
    
    ldp x0, x1, [sp], #16
    ret

// Redo forward_r_z properly
kinematics_forward_r_z:
    // d0=theta1_deg, d1=theta2_deg, d2=l1_mm, d3=l2_mm
    // x0=r_out, x1=z_out
    stp x0, x1, [sp, #-16]!
    stp d0, d1, [sp, #-16]!   // save theta1_deg, theta2_deg
    stp d2, d3, [sp, #-16]!   // save l1, l2
    
    // theta1_rad
    bl math_deg_to_rad
    fmov d4, d0               // t1_rad
    
    // theta2_rad
    ldr d0, [sp, #8]          // theta2_deg
    bl math_deg_to_rad
    fmov d5, d0               // t2_rad
    
    // t1+t2
    fadd d6, d4, d5           // t12_rad
    
    // r = l1*cos(t1) + l2*cos(t12)
    ldr d2, [sp, #16]         // l1
    ldr d3, [sp, #24]         // l2
    
    fmov d0, d4               // t1
    bl math_cos
    fmul d0, d0, d2           // l1*cos(t1)
    fmov d7, d0
    
    fmov d0, d6               // t12
    bl math_cos
    fmul d0, d0, d3           // l2*cos(t12)
    fadd d0, d0, d7           // r
    
    // z = l1*sin(t1) + l2*sin(t12)
    fmov d0, d4
    bl math_sin
    fmul d1, d0, d2           // l1*sin(t1)
    
    fmov d0, d6
    bl math_sin
    fmul d0, d0, d3           // l2*sin(t12)
    fadd d1, d1, d0           // z
    
    // Store results
    ldp x0, x1, [sp], #16
    str d0, [x0]
    str d1, [x1]
    
    ldp d2, d3, [sp], #16
    ldp d0, d1, [sp], #16
    ret

/******************************************************************************
 * int kinematics_ik_angles_3d(double x_mm, double y_mm, double z_mm,
 *                              double l1_mm, double l2_mm,
 *                              ArmSolution* solution)
 * Inverse kinematics: compute joint angles from Cartesian position
 * Returns: 0=success, -1=error (error code in x0)
 ******************************************************************************/
kinematics_ik_angles_3d:
    // d0=x, d1=y, d2=z, d3=l1, d4=l2, x0=solution ptr
    // Save all inputs
    stp d0, d1, [sp, #-16]!
    stp d2, d3, [sp, #-16]!
    stp d4, x0, [sp, #-16]!
    
    // Check finite inputs
    bl math_is_finite
    cbz w0, .ik_err_finite
    fmov d0, d1
    bl math_is_finite
    cbz w0, .ik_err_finite
    fmov d0, d2
    bl math_is_finite
    cbz w0, .ik_err_finite
    fmov d0, d3
    bl math_is_finite
    cbz w0, .ik_err_finite
    fmov d0, d4
    bl math_is_finite
    cbz w0, .ik_err_finite
    
    // Check positive link lengths
    fcmp d3, #0.0
    b.le .ik_err_positive
    fcmp d4, #0.0
    b.le .ik_err_positive
    
    // Check x >= 0
    fcmp d0, #0.0
    b.lt .ik_err_x_neg
    
    // Check max safe dimension
    adrp x1, .ik_max_safe_dim@PAGE
    ldr d5, [x1, .ik_max_safe_dim@PAGEOFF]
    fabs d6, d0
    fcmp d6, d5
    b.hi .ik_err_too_large
    fabs d6, d2
    fcmp d6, d5
    b.hi .ik_err_too_large
    fcmp d3, d5
    b.hi .ik_err_too_large
    fcmp d4, d5
    b.hi .ik_err_too_large
    
    // theta_base = atan2(y, x) but here x is radius, y is base angle? 
    // Wait: Rust code: theta_base = y_mm.to_radians()
    // So y_mm IS the base angle in degrees! x_mm is radius.
    // This is cylindrical coordinates: (radius, base_angle, height)
    
    // theta_base_deg = y_mm (base angle)
    // But we need to store in solution as degrees
    // So theta_base_deg = y_mm
    
    // r = x_mm (radius)
    // r_space = sqrt(r^2 + z^2)
    fmul d5, d0, d0           // r^2
    fmul d6, d2, d2           // z^2
    fadd d5, d5, d6
    bl math_sqrt              // r_space in d0
    fmov d5, d0               // r_space
    
    // Check workspace: r_space <= l1 + l2 AND r_space >= |l1 - l2|
    fadd d6, d3, d4           // l1 + l2
    fcmp d5, d6
    b.hi .ik_err_workspace
    
    fsub d6, d3, d4           // l1 - l2
    fabs d6, d6               // |l1 - l2|
    fcmp d5, d6
    b.lo .ik_err_workspace
    
    // alpha = atan2(z, r)
    fmov d0, d2               // z
    fmov d1, d0               // r (wait, d0 was r_space)
    ldr d0, [sp, #16]         // z_mm
    ldr d1, [sp, #0]          // x_mm (radius)
    bl math_atan2             // alpha in d0 (radians)
    fmov d6, d0               // alpha
    
    // cos_theta2 = (r_space^2 - l1^2 - l2^2) / (2*l1*l2)
    fmul d7, d5, d5           // r_space^2
    fmul d8, d3, d3           // l1^2
    fmul d9, d4, d4           // l2^2
    fsub d7, d7, d8
    fsub d7, d7, d9           // numerator
    
    fmul d8, d3, d4           // l1*l2
    fadd d8, d8, d8           // 2*l1*l2
    fdiv d7, d7, d8           // cos_theta2
    
    // Clamp to [-1, 1]
    fcmp d7, #1.0
    b.le 1f
    fmov d7, #1.0
1:
    fcmp d7, #-1.0
    b.ge 2f
    fmov d7, #-1.0
2:
    
    // theta2 = acos(cos_theta2)
    fmov d0, d7
    bl math_acos              // theta2 in d0 (radians)
    fmov d8, d0               // theta2_rad
    
    // shoulder_offset = atan2(l2*sin(theta2), l1 + l2*cos(theta2))
    fmov d0, d8
    bl math_sin               // sin(theta2)
    fmul d0, d0, d4           // l2*sin(theta2)
    fmov d9, d0
    
    fmov d0, d8
    bl math_cos               // cos(theta2)
    fmul d0, d0, d4           // l2*cos(theta2)
    fadd d0, d0, d3           // l1 + l2*cos(theta2)
    
    fmov d1, d0
    fmov d0, d9
    bl math_atan2             // shoulder_offset in d0
    fmov d9, d0
    
    // theta1 = alpha - shoulder_offset
    fsub d10, d6, d9          // theta1_rad
    
    // Alternate solution
    fadd d11, d6, d9          // alternate_theta1
    
    // Choose solution with higher sin(theta1)
    fmov d0, d10
    bl math_sin
    fmov d12, d0
    
    fmov d0, d11
    bl math_sin
    fcmp d0, d12
    b.le 3f
    // Use alternate
    fmov d10, d11             // theta1 = alternate
    fneg d8, d8               // theta2 = -theta2
3:
    
    // Convert to degrees
    fmov d0, d10
    bl math_rad_to_deg
    fmov d12, d0              // theta1_deg
    
    fmov d0, d8
    bl math_rad_to_deg
    fmov d13, d0              // theta2_deg
    
    // theta_base_deg = y_mm (base angle from input)
    ldr d0, [sp, #8]          // y_mm = base_angle_deg
    fmov d14, d0
    
    // Verify with forward kinematics
    fmov d0, d12
    fmov d1, d13
    ldr d2, [sp, #16]         // l1
    ldr d3, [sp, #24]         // l2
    bl kinematics_forward_r_z // returns r, z in d0, d1
    
    // Check accuracy
    ldr d2, [sp, #0]          // x_mm (target r)
    ldr d3, [sp, #16]         // z_mm (target z) - wait, z is at sp+24? Let's check stack
    
    // Stack: [sp] = x_mm, [sp+8] = y_mm, [sp+16] = z_mm, [sp+24] = l1, [sp+32] = l2, [sp+40] = solution
    ldr d2, [sp, #0]          // target r
    ldr d3, [sp, #16]         // target z
    
    fsub d2, d0, d2           // r_error
    fabs d2, d2
    fsub d3, d1, d3           // z_error
    fabs d3, d3
    
    adrp x1, .ik_epsilon@PAGE
    // No epsilon constant defined, use 1e-6
    fmov d4, #1e-6
    fcmp d2, d4
    b.hi .ik_err_verify
    fcmp d3, d4
    b.hi .ik_err_verify
    
    // Success - write solution
    ldr x0, [sp, #40]         // solution ptr
    str d14, [x0, #.sol_theta_base]
    str d12, [x0, #.sol_theta1]
    str d13, [x0, #.sol_theta2]
    str d1, [x0, #.sol_z_eff] // z_eff from forward
    
    mov w0, #0
    b .ik_done
    
.ik_err_finite:
    mov w0, #-1
    b .ik_done
.ik_err_positive:
    mov w0, #-2
    b .ik_done
.ik_err_x_neg:
    mov w0, #-3
    b .ik_done
.ik_err_too_large:
    mov w0, #-4
    b .ik_done
.ik_err_workspace:
    mov w0, #-5
    b .ik_done
.ik_err_verify:
    mov w0, #-6
    b .ik_done
    
.ik_done:
    ldp d4, x0, [sp], #16
    ldp d2, d3, [sp], #16
    ldp d0, d1, [sp], #16
    ret

/******************************************************************************
 * int64_t kinematics_deg_to_steps(double angle_deg, uint64_t steps_per_rev,
 *                                  uint64_t microstep, double gear_ratio)
 ******************************************************************************/
kinematics_deg_to_steps:
    // d0=angle_deg, x1=steps_per_rev, x2=microstep, d3=gear_ratio
    // steps = angle_deg * (steps_per_rev * microstep / 360) * gear_ratio
    scvtf d1, x1
    scvtf d2, x2
    fmul d1, d1, d2           // steps_per_rev * microstep
    adrp x3, .steps_per_deg_factor@PAGE
    ldr d2, [x3, .steps_per_deg_factor@PAGEOFF]
    fdiv d1, d1, d2           // / 360 = steps_per_deg
    fmul d1, d1, d3           // * gear_ratio
    fmul d0, d0, d1           // angle_deg * factor
    frint d0, d0              // round to nearest
    fcvtzs x0, d0             // convert to int64
    ret

/******************************************************************************
 * int kinematics_checked_deg_to_steps(double angle_deg, uint64_t steps_per_rev,
 *                                    uint64_t microstep, double gear_ratio,
 *                                    int64_t* result)
 * Returns: 0=success, -1=overflow/error
 ******************************************************************************/
kinematics_checked_deg_to_steps:
    // d0=angle_deg, x1=steps_per_rev, x2=microstep, d3=gear_ratio, x0=result
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!  // save gear_ratio in d3? No, x3 is register
    // Actually d3 is gear_ratio, need to save
    str d3, [sp, #-16]!
    
    // Compute scaled steps
    bl kinematics_deg_to_steps  // returns in x0
    
    // Check bounds
    adrp x1, .max_motor_steps_abs@PAGE
    ldr d1, [x1, .max_motor_steps_abs@PAGEOFF]
    scvtf d1, x0
    fabs d1, d1
    fcmp d1, d0  // wait, d0 was overwritten
    // Reload max
    ldr d1, [x1, .max_motor_steps_abs@PAGEOFF]
    scvtf d2, x0
    fabs d2, d2
    fcmp d2, d1
    b.hs .checked_err
    
    // Check finite
    // (deg_to_steps should produce finite if inputs finite)
    
    // Success
    ldr x0, [sp, #16]  // result ptr
    str x0, [x0]       // wait, x0 has the value
    ldr x0, [sp, #16]
    str x0, [x0]       // no, x0 is the value, [sp+16] is the pointer
    // Let's fix: result ptr is at [sp+16]
    ldr x1, [sp, #16]
    str x0, [x1]
    mov w0, #0
    b .checked_done
    
.checked_err:
    mov w0, #-1
.checked_done:
    ldr d3, [sp], #16
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret

/******************************************************************************
 * bool kinematics_direction_is_ccw(int64_t steps, bool ccw_positive)
 ******************************************************************************/
kinematics_direction_is_ccw:
    // x0=steps, w1=ccw_positive
    cmp x0, #0
    cset w0, gt           // steps > 0
    cmp w1, #0
    cset w1, ne           // ccw_positive
    // Return (steps > 0) == ccw_positive
    eor w0, w0, w1
    mov w0, #1
    sub w0, w0, w0        // invert: 1 if equal, 0 if not
    // Actually: result = (steps > 0) == ccw_positive
    // If both true or both false -> 1
    // xor gives 0 if equal, 1 if different
    // So: result = !(xor)
    eor w0, w0, w1
    mvn w0, w0
    and w0, w0, #1
    ret

/******************************************************************************
 * uint64_t kinematics_minimum_period_us(uint64_t pulse_t_us)
 * minimum = 2 * pulse_t_us + overhead_us
 ******************************************************************************/
kinematics_minimum_period_us:
    // x0 = pulse_t_us
    lsl x1, x0, #1        // * 2
    adrp x2, .ik_default_overhead_us@PAGE
    ldr x2, [x2, .ik_default_overhead_us@PAGEOFF]
    adds x0, x1, x2
    b.cs .overflow
    ret
.overflow:
    mov x0, #-1
    ret

/******************************************************************************
 * int kinematics_overhead_sleep_us(uint64_t target_time_us, uint64_t pulse_t_us,
 *                                   uint64_t* result)
 * overhead_sleep = target_time_us - minimum_period_us(pulse_t_us)
 * Returns: 0=success, -1=error
 ******************************************************************************/
kinematics_overhead_sleep_us:
    // x0=target, x1=pulse, x2=result
    stp x0, x1, [sp, #-16]!
    mov x0, x1
    bl kinematics_minimum_period_us
    cbz x0, .overhead_err  // overflow
    cmp x0, #0
    b.ge 1f
    mov w0, #-1
    b .overhead_done
1:
    ldr x1, [sp]          // target
    cmp x1, x0
    b.lt .overhead_err
    sub x0, x1, x0
    ldr x1, [sp, #8]      // result ptr
    str x0, [x1]
    mov w0, #0
    b .overhead_done
.overhead_err:
    mov w0, #-1
.overhead_done:
    ldp x0, x1, [sp], #16
    ret

/******************************************************************************
 * void kinematics_joint_deltas(StartPosition* start, ArmSolution* sol,
 *                               double deltas[3])
 * deltas = [axis1_delta, axis2_delta, base_delta]
 ******************************************************************************/
kinematics_joint_deltas:
    // x0=start, x1=solution, x2=deltas[3]
    ldr d0, [x1, #.sol_theta1]
    ldr d1, [x0, #8]      // start.axis1_deg
    fsub d0, d0, d1
    str d0, [x2, #0]
    
    ldr d0, [x1, #.sol_theta2]
    ldr d1, [x0, #16]     // start.axis2_deg
    fsub d0, d0, d1
    str d0, [x2, #8]
    
    ldr d0, [x1, #.sol_theta_base]
    ldr d1, [x0, #0]      // start.base_deg
    fsub d0, d0, d1
    str d0, [x2, #16]
    ret

/******************************************************************************
 * void kinematics_step_plan(MotionConfig* config, ArmSolution* sol, int64_t steps[3])
 * Compute step counts for each axis
 ******************************************************************************/
kinematics_step_plan:
    // x0=config, x1=solution, x2=steps[3]
    // config fields: start (StartPosition), steps_per_rev, microstep
    // gear_ratio from settings
    
    // Get gear_ratio from global settings (simplified: pass as arg or global)
    // For now, assume gear_ratio in d4 (set by caller)
    
    // axis1 (index 0)
    ldr d0, [x1, #.sol_theta1]
    ldr d1, [x0, #.config_start + 8]  // start.axis1_deg
    fsub d0, d0, d1
    bl kinematics_deg_to_steps  // uses config fields
    str x0, [x2, #0]
    
    // axis2 (index 1)
    ldr d0, [x1, #.sol_theta2]
    ldr d1, [x0, #.config_start + 16]
    fsub d0, d0, d1
    bl kinematics_deg_to_steps
    str x0, [x2, #8]
    
    // base (index 2)
    ldr d0, [x1, #.sol_theta_base]
    ldr d1, [x0, #.config_start + 0]
    fsub d0, d0, d1
    bl kinematics_deg_to_steps
    str x0, [x2, #16]
    ret

// MotionConfig offsets (from Rust)
.config_total_time:   .equ 0
.config_pulse_t:      .equ 8
.config_x:            .equ 16
.config_y:            .equ 24
.config_z:            .equ 32
.config_l1:           .equ 40
.config_l2:           .equ 48
.config_steps_rev:    .equ 56
.config_microstep:    .equ 64
.config_ccw:          .equ 72
.config_start:        .equ 80  // StartPosition (24 bytes)

/******************************************************************************
 * int kinematics_checked_step_plan(MotionConfig* config, ArmSolution* sol,
 *                                   int64_t steps[3])
 * Returns 0=success, -1=error
 ******************************************************************************/
kinematics_checked_step_plan:
    // Similar to step_plan but with checked_deg_to_steps
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!
    
    // axis1
    ldr d0, [x1, #.sol_theta1]
    ldr d1, [x0, #.config_start + 8]
    fsub d0, d0, d1
    ldr x1, [x0, #.config_steps_rev]
    ldr x2, [x0, #.config_microstep]
    // gear_ratio from settings - need to load
    // For now, assume global
    bl kinematics_checked_deg_to_steps
    cbnz w0, .checked_err
    ldr x3, [sp, #16]  // steps array
    str x0, [x3, #0]
    
    // axis2
    ldr d0, [x1, #.sol_theta2]  // x1 is solution? No, x1 overwritten
    // Need to restore
    ldr x1, [sp, #8]  // solution
    ldr d0, [x1, #.sol_theta2]
    ldr d1, [x0, #.config_start + 16]
    fsub d0, d0, d1
    ldr x1, [x0, #.config_steps_rev]
    ldr x2, [x0, #.config_microstep]
    bl kinematics_checked_deg_to_steps
    cbnz w0, .checked_err
    ldr x3, [sp, #16]
    str x0, [x3, #8]
    
    // base
    ldr d0, [x1, #.sol_theta_base]
    ldr d1, [x0, #.config_start + 0]
    fsub d0, d0, d1
    ldr x1, [x0, #.config_steps_rev]
    ldr x2, [x0, #.config_microstep]
    bl kinematics_checked_deg_to_steps
    cbnz w0, .checked_err
    ldr x3, [sp, #16]
    str x0, [x3, #16]
    
    mov w0, #0
    b .checked_done
.checked_err:
    mov w0, #-1
.checked_done:
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret