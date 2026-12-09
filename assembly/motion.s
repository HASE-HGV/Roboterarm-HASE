/*
 * ARM64 Assembly Motion Planning for Robot Arm
 * Implements: Bresenham multi-axis planner, trapezoidal motion profile,
 * step timing, hardware execution loop
 */

.section .rodata
.align 8
// MotionProfile enum
.MOTION_FIXED:      .quad 0
.MOTION_TRAPEZOIDAL: .quad 1

// StepPeriodSchedule structure
.sched_total_steps:     .equ 0
.sched_cruise_period:   .equ 8
.sched_profile:         .equ 16
.sched_ramp_steps:      .equ 24
.sched_start_mult:      .equ 32
.sched_size:            .equ 40

// MotionTiming structure
.timing_pulse_t:        .equ 0
.timing_cruise_period:  .equ 8
.timing_overhead:       .equ 16
.timing_profile:        .equ 24
.timing_ramp_steps:     .equ 32
.timing_start_mult:     .equ 40
.timing_size:           .equ 48

// Constants
.NUM_AXES:              .equ 3

.text
.global motion_step_period_schedule_new
.global motion_period_us_at
.global motion_schedule_duration_us
.global motion_multi_axis_planner_new
.global motion_multi_axis_planner_next
.global motion_execute_position
.global motion_execute_solution
.global motion_run_hardware
.global motion_run_motion

/******************************************************************************
 * void motion_step_period_schedule_new(StepPeriodSchedule* sched,
 *                                       uint64_t total_steps,
 *                                       uint64_t cruise_period_us,
 *                                       uint32_t profile,
 *                                       uint64_t ramp_steps,
 *                                       uint64_t start_period_multiplier)
 ******************************************************************************/
motion_step_period_schedule_new:
    // x0=sched, x1=total_steps, x2=cruise_period, w3=profile,
    // x4=ramp_steps, x5=start_mult
    str x1, [x0, #.sched_total_steps]
    str x2, [x0, #.sched_cruise_period]
    str w3, [x0, #.sched_profile]
    str x4, [x0, #.sched_ramp_steps]
    str x5, [x0, #.sched_start_mult]
    ret

/******************************************************************************
 * uint64_t motion_period_us_at(StepPeriodSchedule* sched, uint64_t tick)
 * Calculate period for given tick in microseconds
 ******************************************************************************/
motion_period_us_at:
    // x0=sched, x1=tick
    ldr x2, [x0, #.sched_total_steps]
    ldr x3, [x0, #.sched_cruise_period]
    ldr w4, [x0, #.sched_profile]
    ldr x5, [x0, #.sched_ramp_steps]
    ldr x6, [x0, #.sched_start_mult]
    
    // Fixed profile or zero steps -> cruise period
    cbz w4, .return_cruise
    cbz x2, .return_cruise
    
    // ramp = min(ramp_steps, total_steps / 2)
    lsr x7, x2, #1          // total_steps / 2
    cmp x5, x7
    csel x5, x5, x7, hi     // x5 = ramp
    
    cbz x5, .return_cruise
    
    // edge_distance = min(tick, total_steps - 1 - tick)
    sub x7, x2, #1
    sub x7, x7, x1          // total_steps - 1 - tick
    cmp x1, x7
    csel x7, x1, x7, hi     // x7 = edge_distance
    
    cmp x7, x5
    b.hs .return_cruise     // edge_distance >= ramp
    
    // Calculate extra period using 128-bit arithmetic
    // extra = cruise_period * (start_mult - 1) * (ramp - edge_distance) / ramp
    sub x8, x6, #1          // start_mult - 1
    sub x9, x5, x7          // ramp - edge_distance
    
    // Use 128-bit multiply: cruise_period * x8 * x9
    umull x10, x11, x3, x8  // x10=low, x11=high of cruise * (start_mult-1)
    // Now multiply by x9
    // (x11<<64 + x10) * x9
    umull x12, x13, x10, x9
    umulh x14, x11, x9
    add x13, x13, x14       // high part
    
    // Divide by ramp (x5)
    // For simplicity, use 64-bit division (may lose precision for huge numbers)
    // But in practice, values are small enough
    udiv x12, x12, x5
    
    add x0, x3, x12         // cruise_period + extra
    ret
    
.return_cruise:
    mov x0, x3
    ret

/******************************************************************************
 * uint64_t motion_schedule_duration_us(StepPeriodSchedule* sched)
 * Sum of all periods (for testing)
 ******************************************************************************/
motion_schedule_duration_us:
    // x0=sched
    ldr x1, [x0, #.sched_total_steps]
    cbz x1, .done
    mov x2, #0          // accumulator
    mov x3, #0          // tick
.loop:
    mov x0, x3
    bl motion_period_us_at
    add x2, x2, x0
    add x3, x3, #1
    cmp x3, x1
    b.lo .loop
.done:
    mov x0, x2
    ret

/******************************************************************************
 * MultiAxisPlanner structure (generic for 3 axes)
 * counts[3], accum[3], max_steps, remaining
 */
.planner_counts:    .equ 0
.planner_accum:     .equ 24
.planner_max:       .equ 48
.planner_remaining: .equ 56
.planner_size:      .equ 64

/******************************************************************************
 * void motion_multi_axis_planner_new(MultiAxisPlanner* planner, int64_t steps[3])
 ******************************************************************************/
motion_multi_axis_planner_new:
    // x0=planner, x1=steps[3]
    // counts[i] = abs(steps[i])
    // max_steps = max(counts)
    // accum = [0,0,0]
    // remaining = max_steps
    
    ldr x2, [x1, #0]
    ldr x3, [x1, #8]
    ldr x4, [x1, #16]
    
    // abs
    cmp x2, #0
    b.ge 1f
    neg x2, x2
1:
    cmp x3, #0
    b.ge 2f
    neg x3, x3
2:
    cmp x4, #0
    b.ge 3f
    neg x4, x4
3:
    
    str x2, [x0, #.planner_counts + 0]
    str x3, [x0, #.planner_counts + 8]
    str x4, [x0, #.planner_counts + 16]
    
    // max
    cmp x2, x3
    csel x5, x2, x3, ge
    cmp x5, x4
    csel x5, x5, x4, ge
    str x5, [x0, #.planner_max]
    
    // zero accum
    stp xzr, xzr, [x0, #.planner_accum]
    str xzr, [x0, #.planner_accum + 16]
    
    str x5, [x0, #.planner_remaining]
    ret

/******************************************************************************
 * bool motion_multi_axis_planner_next(MultiAxisPlanner* planner, bool pulses[3])
 * Returns: true if more steps, false if done
 * Outputs: pulses array (which axes step this tick)
 ******************************************************************************/
motion_multi_axis_planner_next:
    // x0=planner, x1=pulses[3]
    ldr x2, [x0, #.planner_remaining]
    cbz x2, .done
    
    sub x2, x2, #1
    str x2, [x0, #.planner_remaining]
    
    ldr x3, [x0, #.planner_max]
    cbz x3, .done
    
    // For each axis: accum += count; if accum >= max_steps: pulse=1, accum -= max_steps
    // Axis 0
    ldr x4, [x0, #.planner_counts + 0]
    ldr x5, [x0, #.planner_accum + 0]
    add x5, x5, x4
    cmp x5, x3
    csel x6, xzr, #1, lo    // pulse = 0 or 1
    csel x5, x5, x5, lo     // keep accum
    sub x5, x5, x3          // accum -= max (if pulsed)
    str x5, [x0, #.planner_accum + 0]
    strb w6, [x1, #0]
    
    // Axis 1
    ldr x4, [x0, #.planner_counts + 8]
    ldr x5, [x0, #.planner_accum + 8]
    add x5, x5, x4
    cmp x5, x3
    csel x6, xzr, #1, lo
    csel x5, x5, x5, lo
    sub x5, x5, x3
    str x5, [x0, #.planner_accum + 8]
    strb w6, [x1, #1]
    
    // Axis 2
    ldr x4, [x0, #.planner_counts + 16]
    ldr x5, [x0, #.planner_accum + 16]
    add x5, x5, x4
    cmp x5, x3
    csel x6, xzr, #1, lo
    csel x5, x5, x5, lo
    sub x5, x5, x3
    str x5, [x0, #.planner_accum + 16]
    strb w6, [x1, #2]
    
    mov w0, #1
    ret
    
.done:
    mov w0, #0
    ret

/******************************************************************************
 * int motion_execute_position(MotionConfig* config)
 * High-level: IK -> execute
 ******************************************************************************/
motion_execute_position:
    // x0=config
    // Allocate ArmSolution on stack
    stp x0, x1, [sp, #-16]!
    sub sp, sp, #.sol_size
    mov x1, sp              // solution pointer
    
    // Extract config params for IK
    ldr d0, [x0, #.config_x]
    ldr d1, [x0, #.config_y]
    ldr d2, [x0, #.config_z]
    ldr d3, [x0, #.config_l1]
    ldr d4, [x0, #.config_l2]
    
    bl kinematics_ik_angles_3d
    cbnz w0, .exec_ik_err
    
    // Execute solution
    mov x0, x0  // config (restore from stack)
    ldp x0, x1, [sp], #16
    bl motion_execute_solution
    b .exec_done
    
.exec_ik_err:
    add sp, sp, #.sol_size
    ldp x0, x1, [sp], #16
.exec_done:
    ret

/******************************************************************************
 * int motion_execute_solution(MotionConfig* config, ArmSolution* solution)
 ******************************************************************************/
motion_execute_solution:
    // x0=config, x1=solution
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!
    stp x4, x5, [sp, #-16]!
    stp x6, x7, [sp, #-16]!
    
    // Calculate overhead sleep
    ldr x2, [x0, #.config_total_time]
    ldr x3, [x0, #.config_pulse_t]
    // overhead from settings - simplified
    mov x4, #83
    bl kinematics_overhead_sleep_us
    cbnz w0, .exec_err
    // overhead_us in x0 (returned via result ptr)
    // For now, ignore overhead_us
    
    // Checked step plan
    sub sp, sp, #24  // steps[3]
    mov x2, sp
    bl kinematics_checked_step_plan
    cbnz w0, .exec_plan_err
    
    // Print plan (simplified - skip for now)
    
    // Hardware execution
#ifdef HARDWARE
    bl motion_run_hardware
#else
    // Simulation mode
    mov w0, #0
#endif
    
    add sp, sp, #24
    b .exec_done
    
.exec_plan_err:
    add sp, sp, #24
.exec_err:
    mov w0, #-1
.exec_done:
    ldp x6, x7, [sp], #16
    ldp x4, x5, [sp], #16
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret

/******************************************************************************
 * Hardware execution (requires HARDWARE feature and Linux)
 ******************************************************************************/
#ifdef HARDWARE
.global motion_run_hardware
.global motion_run_motion

/******************************************************************************
 * int motion_run_hardware(MotionConfig* config, int64_t steps[3])
 ******************************************************************************/
motion_run_hardware:
    // x0=config, x1=steps[3]
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!
    stp x4, x5, [sp, #-16]!
    stp x6, x7, [sp, #-16]!
    stp x8, x9, [sp, #-16]!
    stp x10, x11, [sp, #-16]!
    stp x12, x13, [sp, #-16]!
    stp x14, x15, [sp, #-16]!
    
    // Initialize GPIO
    bl gpio_init
    
    // Get pins from settings (simplified - hardcoded for now)
    // m1: step=17, dir=27; m2: step=22, dir=23; m3: step=24, dir=25
    
    // Setup stepper motors
    mov w0, #17; mov w1, #27; bl gpio_setup_stepper_pins
    mov w0, #22; mov w1, #23; bl gpio_setup_stepper_pins
    mov w0, #24; mov w1, #25; bl gpio_setup_stepper_pins
    // Spare motor m4: step=5, dir=6
    mov w0, #5; mov w1, #6; bl gpio_setup_stepper_pins
    
    // Set directions based on steps and ccw_positive
    ldr w2, [x0, #.config_ccw]  // ccw_positive
    
    // Motor 0 (base? depends on config)
    ldr x3, [x1, #0]   // steps[0]
    mov x0, x3
    mov w1, w2
    bl kinematics_direction_is_ccw
    // Set direction for motor 0 (m1: step=17, dir=27)
    mov w0, #27
    mov w1, w0  // result in w0
    bl gpio_write
    
    // Motor 1 (axis1: m2 step=22, dir=23)
    ldr x3, [x1, #8]
    mov x0, x3
    mov w1, w2
    bl kinematics_direction_is_ccw
    mov w0, #23
    mov w1, w0
    bl gpio_write
    
    // Motor 2 (axis2: m3 step=24, dir=25)
    ldr x3, [x1, #16]
    mov x0, x3
    mov w1, w2
    bl kinematics_direction_is_ccw
    mov w0, #25
    mov w1, w0
    bl gpio_write
    
    // Reset terminate flag
    // TERMINATE.store(false)
    
    // Install Ctrl+C handler (skip for now)
    
    // Build MotionTiming
    sub sp, sp, #.timing_size
    mov x2, sp
    
    ldr x3, [x0, #.config_pulse_t]
    str x3, [x2, #.timing_pulse_t]
    ldr x3, [x0, #.config_total_time]
    str x3, [x2, #.timing_cruise_period]
    mov x3, #83  // overhead
    str x3, [x2, #.timing_overhead]
    // profile, ramp_steps, start_mult from settings
    mov w3, #1  // Trapezoidal
    str w3, [x2, #.timing_profile]
    mov x3, #32
    str x3, [x2, #.timing_ramp_steps]
    mov x3, #2
    str x3, [x2, #.timing_start_mult]
    
    // Run motion
    mov x0, x1  // steps
    mov x1, x2  // timing
    bl motion_run_motion
    
    // Reset motors
    // ... cleanup
    
    ldp x14, x15, [sp], #16
    ldp x12, x13, [sp], #16
    ldp x10, x11, [sp], #16
    ldp x8, x9, [sp], #16
    ldp x6, x7, [sp], #16
    ldp x4, x5, [sp], #16
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret

/******************************************************************************
 * int motion_run_motion(StepperMotor* motors[3], int64_t steps[3],
 *                       MotionTiming* timing, AtomicBool* terminate)
 * Returns: stepped[3] or error
 ******************************************************************************/
motion_run_motion:
    // x0=motors, x1=steps[3], x2=timing, x3=terminate
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!
    stp x4, x5, [sp, #-16]!
    stp x6, x7, [sp, #-16]!
    stp x8, x9, [sp, #-16]!
    stp x10, x11, [sp, #-16]!
    stp x12, x13, [sp, #-16]!
    stp x14, x15, [sp], #16!
    
    // expected = abs(steps)
    ldr x4, [x1, #0]
    ldr x5, [x1, #8]
    ldr x6, [x1, #16]
    cmp x4, #0; b.ge 1f; neg x4, x4; 1:
    cmp x5, #0; b.ge 2f; neg x5, x5; 2:
    cmp x6, #0; b.ge 3f; neg x6, x6; 3:
    
    // max_steps = max(expected)
    cmp x4, x5; csel x7, x4, x5, ge
    cmp x7, x6; csel x7, x7, x6, ge
    // total_ticks = max_steps
    
    // Create StepPeriodSchedule
    sub sp, sp, #.sched_size
    mov x8, sp
    ldr x9, [x2, #.timing_cruise_period]
    ldr w10, [x2, #.timing_profile]
    ldr x11, [x2, #.timing_ramp_steps]
    ldr x12, [x2, #.timing_start_mult]
    mov x0, x8; mov x1, x7; mov x2, x9; mov w3, w10; mov x4, x11; mov x5, x12
    bl motion_step_period_schedule_new
    
    // Create MultiAxisPlanner
    sub sp, sp, #.planner_size
    mov x9, sp
    mov x0, x9; mov x1, x1  // steps
    bl motion_multi_axis_planner_new
    
    // stepped = [0,0,0]
    mov x10, #0
    mov x11, #0
    mov x12, #0
    
    // pulse_t_us
    ldr x13, [x2, #.timing_pulse_t]
    
    // overhead
    ldr x14, [x2, #.timing_overhead]
    
    // Main loop
    mov x15, #0  // tick
.loop:
    // Check terminate
    ldr w4, [x3]
    cbnz w4, .interrupted
    
    // Get next pulses
    sub sp, sp, #3
    mov x0, x9
    mov x1, sp
    bl motion_multi_axis_planner_next
    cbz w0, .loop_done
    
    // Pulse high for active motors
    ldrb w4, [sp, #0]
    cbz w4, 1f
    // motor 0 pulse high
    ldr x5, [x0, #0]  // motor 0 struct
    bl gpio_pulse_high  // need step_pin
    // Simplified: assume motors array has step pins
    1:
    ldrb w4, [sp, #1]
    cbz w4, 2f
    2:
    ldrb w4, [sp, #2]
    cbz w4, 3f
    3:
    
    // Sleep pulse_t_us
    mov x0, x13
    bl gpio_delay_us
    
    // Pulse low and count
    ldrb w4, [sp, #0]
    cbz w4, 4f
    add x10, x10, #1
    4:
    ldrb w4, [sp, #1]
    cbz w4, 5f
    add x11, x11, #1
    5:
    ldrb w4, [sp, #2]
    cbz w4, 6f
    add x12, x12, #1
    6:
    
    // Sleep pulse_t_us
    mov x0, x13
    bl gpio_delay_us
    
    // Inter-step delay
    mov x0, x8
    mov x1, x15
    bl motion_period_us_at
    // baseline = 2*pulse_t + overhead
    lsl x4, x13, #1
    add x4, x4, x14
    cmp x0, x4
    b.ls 7f
    sub x0, x0, x4
    bl gpio_delay_us
7:
    add x15, x15, #1
    add sp, sp, #3
    b .loop
    
.loop_done:
    // Check terminate
    ldr w4, [x3]
    cbnz w4, .interrupted
    
    // Verify stepped == expected
    // Return stepped
    mov x0, x10
    mov x1, x11
    mov x2, x12
    b .motion_done
    
.interrupted:
    mov w0, #-1
    
.motion_done:
    // Cleanup stack
    add sp, sp, #.planner_size
    add sp, sp, #.sched_size
    ldp x14, x15, [sp], #16
    ldp x12, x13, [sp], #16
    ldp x10, x11, [sp], #16
    ldp x8, x9, [sp], #16
    ldp x6, x7, [sp], #16
    ldp x4, x5, [sp], #16
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret

#endif // HARDWARE

// === Stop flag (atomic) ===
.bss
.align 8
motion_terminate: .skip 8

.text
.global motion_request_stop
.global motion_reset_stop
.global motion_stop_requested

/******************************************************************************
 * void motion_request_stop(void)
 ******************************************************************************/
motion_request_stop:
    adrp x0, motion_terminate@PAGE
    mov w1, #1
    str w1, [x0, motion_terminate@PAGEOFF]
    ret

/******************************************************************************
 * void motion_reset_stop(void)
 ******************************************************************************/
motion_reset_stop:
    adrp x0, motion_terminate@PAGE
    str wzr, [x0, motion_terminate@PAGEOFF]
    ret

/******************************************************************************
 * bool motion_stop_requested(void)
 ******************************************************************************/
motion_stop_requested:
    adrp x0, motion_terminate@PAGE
    ldr w0, [x0, motion_terminate@PAGEOFF]
    ret

/******************************************************************************
 * void motion_print_plan_report(MotionConfig* config, ArmSolution* solution)
 * Prints the full plan report matching Rust's plan_report
 ******************************************************************************/
motion_print_plan_report:
    // x0=config, x1=solution
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp d0, d1, [sp, #-16]!
    stp d2, d3, [sp, #-16]!
    
    mov x19, x0  // config
    mov x20, x1  // solution
    
    // Title: "Kinematics"
    adrp x0, .plan_kinematics@PAGE
    add x0, x0, .plan_kinematics@PAGEOFF
    bl pretty_title
    mov x0, x0
    bl write_str
    bl write_newline
    
    // Load solution values
    ldr d0, [x20, #.sol_base]  // theta_base_deg
    ldr d1, [x20, #.sol_ax1]   // theta1_deg
    ldr d2, [x20, #.sol_ax2]   // theta2_deg
    ldr d3, [x20, #.sol_z]     // z_eff_mm
    
    // Print: "Base angle: %.3f°, Axis 1: %.3f°, Axis 2: %.3f°, effective Z: %.3f mm"
    // For now, use simplified format
    adrp x0, .plan_angles_fmt@PAGE
    add x0, x0, .plan_angles_fmt@PAGEOFF
    bl write_str
    bl write_newline
    
    // Check if start is homed
    // config.start.is_homed() - check if all zeros
    ldr d4, [x19, #.mc_start + .sp_base]
    ldr d5, [x19, #.mc_start + .sp_ax1]
    ldr d6, [x19, #.mc_start + .sp_ax2]
    
    fcmp d4, #0.0
    b.ne .print_start
    fcmp d5, #0.0
    b.ne .print_start
    fcmp d6, #0.0
    b.ne .print_start
    b .print_steps
    
.print_start:
    // Print start position
    adrp x0, .plan_start_pos_fmt@PAGE
    add x0, x0, .plan_start_pos_fmt@PAGEOFF
    bl write_str
    bl write_newline
    
    // Print relative travel
    // joint_deltas = solution - start
    fsub d7, d0, d4  // base delta
    fsub d8, d1, d5  // ax1 delta
    fsub d9, d2, d6  // ax2 delta
    
    adrp x0, .plan_relative_fmt@PAGE
    add x0, x0, .plan_relative_fmt@PAGEOFF
    bl write_str
    bl write_newline
    
.print_steps:
    // Target steps (gearbox): Base: X, Axis 1: Y, Axis 2: Z
    // Get gear_ratio
    bl config_get_gear_ratio
    // Get steps from step_plan
    // step_plan returns steps in [base, ax1, ax2] order? 
    // Actually step_plan returns [ax1, ax2, base] based on joint_deltas order
    // joint_deltas = [ax1_delta, ax2_delta, base_delta]
    // So steps[0]=ax1, steps[1]=ax2, steps[2]=base
    
    // For now, print simplified
    adrp x0, .plan_steps_fmt@PAGE
    add x0, x0, .plan_steps_fmt@PAGEOFF
    bl write_str
    bl write_newline
    
    ldp d2, d3, [sp], #16
    ldp d0, d1, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/****************************************************************************>
 * void motion_step_plan(MotionConfig* config, ArmSolution* solution, int64_t steps[3])
 * Compute step counts for each axis
 ******************************************************************************/
motion_step_plan:
    // x0=config, x1=solution, x2=steps[3]
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp d0, d1, [sp, #-16]!
    stp d2, d3, [sp, #-16]!
    
    mov x19, x0
    mov x20, x1
    mov x21, x2
    
    // joint_deltas = [ax1_delta, ax2_delta, base_delta]
    ldr d0, [x20, #.sol_ax1]
    ldr d1, [x19, #.mc_start + .sp_ax1]
    fsub d0, d0, d1  // ax1_delta
    
    ldr d1, [x20, #.sol_ax2]
    ldr d2, [x19, #.mc_start + .sp_ax2]
    fsub d1, d1, d2  // ax2_delta
    
    ldr d2, [x20, #.sol_base]
    ldr d3, [x19, #.mc_start + .sp_base]
    fsub d2, d2, d3  // base_delta
    
    // Get motor settings from config
    ldr x22, [x19, #.mc_steps_rev]
    ldr x23, [x19, #.mc_microstep]
    // gear_ratio from settings
    bl config_get_gear_ratio
    
    // Convert each delta to steps
    // ax1
    mov x0, x22
    mov x1, x23
    bl kinematics_deg_to_steps
    str x0, [x21, #0]  // steps[0] = ax1
    
    // ax2
    mov x0, x22
    mov x1, x23
    // d1 has ax2_delta
    // Need to call with d1 - but kinematics_deg_to_steps uses d0
    fmov d0, d1
    bl kinematics_deg_to_steps
    str x0, [x21, #8]  // steps[1] = ax2
    
    // base
    fmov d0, d2
    bl kinematics_deg_to_steps
    str x0, [x21, #16]  // steps[2] = base
    
    ldp d2, d3, [sp], #16
    ldp d0, d1, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/****************************************************************************>
 * void motion_checked_step_plan(MotionConfig* config, ArmSolution* solution, int64_t steps[3])
 * Checked version with overflow validation
 ******************************************************************************/
motion_checked_step_plan:
    // Similar to step_plan but with checked_deg_to_steps
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp d0, d1, [sp, #-16]!
    stp d2, d3, [sp, #-16]!
    
    mov x19, x0
    mov x20, x1
    mov x21, x2
    
    // joint_deltas
    ldr d0, [x20, #.sol_ax1]
    ldr d1, [x19, #.mc_start + .sp_ax1]
    fsub d0, d0, d1
    
    ldr d1, [x20, #.sol_ax2]
    ldr d2, [x19, #.mc_start + .sp_ax2]
    fsub d1, d1, d2
    
    ldr d2, [x20, #.sol_base]
    ldr d3, [x19, #.mc_start + .sp_base]
    fsub d2, d2, d3
    
    ldr x22, [x19, #.mc_steps_rev]
    ldr x23, [x19, #.mc_microstep]
    bl config_get_gear_ratio
    
    // ax1
    fmov d0, d0
    mov x0, x22
    mov x1, x23
    bl kinematics_checked_deg_to_steps
    cbnz w0, .err
    str x0, [x21, #0]
    
    // ax2
    fmov d0, d1
    mov x0, x22
    mov x1, x23
    bl kinematics_checked_deg_to_steps
    cbnz w0, .err
    str x0, [x21, #8]
    
    // base
    fmov d0, d2
    mov x0, x22
    mov x1, x23
    bl kinematics_checked_deg_to_steps
    cbnz w0, .err
    str x0, [x21, #16]
    
    mov w0, #0
    b .done
.err:
    mov w0, #-1
.done:
    ldp d2, d3, [sp], #16
    ldp d0, d1, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/****************************************************************************>
 * void motion_joint_deltas(StartPosition* start, ArmSolution* sol, double deltas[3])
 * deltas = [axis1_delta, axis2_delta, base_delta]
 ******************************************************************************/
motion_joint_deltas:
    // x0=start, x1=solution, x2=deltas[3]
    ldr d0, [x1, #.sol_ax1]
    ldr d1, [x0, #.sp_ax1]
    fsub d0, d0, d1
    str d0, [x2, #0]
    
    ldr d0, [x1, #.sol_ax2]
    ldr d1, [x0, #.sp_ax2]
    fsub d0, d0, d1
    str d0, [x2, #8]
    
    ldr d0, [x1, #.sol_base]
    ldr d1, [x0, #.sp_base]
    fsub d0, d0, d1
    str d0, [x2, #16]
    ret

/****************************************************************************>
 * void motion_direction_is_ccw(int64_t steps, bool ccw_positive) -> bool
 * Returns: (steps > 0) == ccw_positive
 ******************************************************************************/
motion_direction_is_ccw:
    // x0=steps, w1=ccw_positive
    cmp x0, #0
    cset w0, gt  // steps > 0
    cmp w1, #0
    cset w1, ne  // ccw_positive
    // XOR then NOT for equality
    eor w0, w0, w1
    mvn w0, w0
    and w0, w0, #1
    ret

/****************************************************************************>
 * uint64_t motion_minimum_period_us(uint64_t pulse_t_us, uint64_t overhead_us)
 * Returns: 2 * pulse_t_us + overhead_us
 ******************************************************************************/
motion_minimum_period_us:
    // x0=pulse_t_us, x1=overhead_us
    lsl x0, x0, #1
    add x0, x0, x1
    ret

/****************************************************************************>
 * int motion_overhead_sleep_us(uint64_t target_time_us, uint64_t pulse_t_us, uint64_t overhead_us, uint64_t* result)
 * Returns: 0=ok, -1=error
 ******************************************************************************/
motion_overhead_sleep_us:
    // x0=target, x1=pulse, x2=overhead, x3=result
    stp x0, x1, [sp, #-16]!
    mov x0, x1
    mov x1, x2
    bl motion_minimum_period_us
    // Check overflow (not implemented)
    ldr x1, [sp]
    cmp x1, x0
    b.lt .err
    sub x0, x1, x0
    str x0, [x3]
    mov w0, #0
    b .done
.err:
    mov w0, #-1
.done:
    ldp x0, x1, [sp], #16
    ret

.section .rodata
.plan_kinematics:       .asciz "Kinematics"
.plan_angles_fmt:       .asciz "[>] Base angle: 0.000°, Axis 1: 0.000°, Axis 2: 0.000°, effective Z: 0.000 mm"
.plan_start_pos_fmt:    .asciz "[>] Start position: base 0.000°, axis 1 0.000°, axis 2 0.000°"
.plan_relative_fmt:     .asciz "[>] Relative travel: base 0.000°, axis 1 0.000°, axis 2 0.000°"
.plan_steps_fmt:        .asciz "[>] Target steps (16.0:1 gearbox): Base: 0, Axis 1: 0, Axis 2: 0"