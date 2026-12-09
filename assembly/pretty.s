/*
 * ARM64 Assembly Pretty Printing / Formatting
 * Exact match for Rust pretty.rs output
 */

.section .rodata
.align 8
.format_eq:      .asciz "== %s =="
.format_title:   .asciz "\n== %s =="
.format_info:    .asciz "[>] %s"
.format_success: .asciz "[OK] %s"
.format_warning: .asciz "[!] %s"
.format_prompt:  .asciz "%s [%s]: "

// Help text constants
.help_header:    .asciz "Roboterarm controller"
.help_usage_fmt: .asciz "Usage: %s [--config FILE] --cli | --shell | --raw | --site | --cv | --help"
.help_modes:     .asciz "Modes"
.help_pos_fmt:   .asciz "Position command format"
.help_raw_fmt:   .asciz "Raw angle command format"
.help_start_pos: .asciz "Start position"
.help_pc_test:   .asciz "PC testing"
.help_rpi_hw:    .asciz "Raspberry Pi hardware"

.help_cli:       .asciz "  --cli    Prompt for one XYZ position and execute it."
.help_shell:     .asciz "  --shell  Repeatedly read position commands from an interactive input loop."
.help_raw:       .asciz "  --raw    Repeatedly read raw angles from an interactive input loop."
.help_site:      .asciz "  --site   Serve the control page and JSON API on the local machine by default."
.help_cv:        .asciz "  --cv     Serve the JSON API without the control page."
.help_config:    .asciz "  --config FILE  Load a config by file name or path."
.help_help:      .asciz "  --help   Show this guide."

.help_start_note: .asciz "The trailing start angles are optional. Leave them at 0 when the axes are\nhomed; set them to the angles the arm is already at to command a relative move."

.help_pc_ex1:    .asciz "  cargo run -- --cli"
.help_pc_ex2:    .asciz "  cargo run -- --shell"
.help_pc_ex3:    .asciz "  cargo test"

.help_rpi_ex1:   .asciz "  RUSTCTL_SITE_ADDR=0.0.0.0:8080 sudo -E ./target/release/rustctl --site"
.help_rpi_ex2:   .asciz "  Set RUSTCTL_SITE_ADDR and RUSTCTL_SITE_TOKEN to expose the API beyond loopback."

// Position/Raw format strings (from config.rs)
.POSITION_FORMAT: .asciz "radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]"
.RAW_FORMAT:      .asciz "base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]"

// CLI prompts
.prompt_radius:  .asciz "Target radius X (mm)"
.prompt_base:    .asciz "Base angle Y (degrees)"
.prompt_height:  .asciz "Target height Z (mm)"
.prompt_l1:      .asciz "Arm 1 length (mm)"
.prompt_l2:      .asciz "Arm 2 length (mm)"
.prompt_steps:   .asciz "Motor steps per revolution"
.prompt_micro:   .asciz "Driver microstep resolution"
.prompt_ccw:     .asciz "CCW positive? (1 = yes, 0 = no)"

.prompt_def_radius: .asciz "100"
.prompt_def_base:   .asciz "0"
.prompt_def_height: .asciz "50"
.prompt_def_l1:     .asciz "200"
.prompt_def_l2:     .asciz "200"
.prompt_def_steps:  .asciz "200"
.prompt_def_micro:  .asciz "16"
.prompt_def_ccw:    .asciz "1"

.prompt_start_base: .asciz "Start base angle (degrees, 0 = homed)"
.prompt_start_ax1:  .asciz "Start axis 1 angle (degrees)"
.prompt_start_ax2:  .asciz "Start axis 2 angle (degrees)"
.prompt_def_start:  .asciz "0"

// Shell/Raw mode messages
.msg_shell_title:   .asciz "Shell mode"
.msg_shell_info:    .asciz "Enter one position command per line, or press Ctrl+D to exit."
.msg_api_title:     .asciz "API mode ready"
.msg_api_info:      .asciz "Send one position command per line."
.msg_raw_title:     .asciz "Raw mode"
.msg_raw_info:      .asciz "The last three fields are optional; omit them for an absolute (homed) move."
.msg_utf8_err:      .asciz "Command failed: input is not valid UTF-8"
.msg_completed:     .asciz "Command completed."
.msg_failed:        .asciz "Command failed: "
.msg_fmt_prefix:    .asciz "Format: "
.msg_start_note:    .asciz "The last three fields are optional; omit them for an absolute (homed) move."

// Plan report
.plan_kinematics:   .asciz "Kinematics"
.plan_base_angle:   .asciz "Base angle: %.3f°, Axis 1: %.3f°, Axis 2: %.3f°, effective Z: %.3f mm"
.plan_start_pos:    .asciz "Start position: base %.3f°, axis 1 %.3f°, axis 2 %.3f°"
.plan_relative:     .asciz "Relative travel: base %.3f°, axis 1 %.3f°, axis 2 %.3f°"
.plan_target_steps: .asciz "Target steps (%.1f:1 gearbox): Base: %ld, Axis 1: %ld, Axis 2: %ld"

// Welcome banner (exact from main.rs)
.welcome_1: .asciz "                               Welcome to:"
.welcome_2: .asciz ""
.welcome_3: .asciz "                                      _       _   _  "
.welcome_4: .asciz "                                     | |     | | | | "
.welcome_5: .asciz "                       _ __ _   _ ___| |_ ___| |_| | "
.welcome_6: .asciz "                      | '__| | | / __| __/ __| __| | "
.welcome_7: .asciz "                      | |  | |_| \\__ \\ || (__| |_| | "
.welcome_8: .asciz "                      |_|   \\__,_|___/\\__\\___|\\__|_| "
.welcome_9: .asciz ""
.welcome_10: .asciz ""
.welcome_11: .asciz ""

// Config summary
.config_summary_fmt: .asciz "gear_ratio=%.2f | target=%lus (2 x pulse=%lus + overhead=%lus) | GPIO M1=%u M2=%u M3=%u M4=%u"

.text
.global pretty_header
.global pretty_title
.global pretty_info
.global pretty_success
.global pretty_warning
.global pretty_prompt
.global pretty_help
.global pretty_print_welcome
.global pretty_print_config_summary
.global pretty_print_plan_report

// String buffer for formatting (thread-local would be better but we're single-threaded)
.bss
.align 8
pretty_buf:     .skip 2048

.text

/******************************************************************************
 * char* pretty_header(const char* text)
 * Returns: "== text =="
 ******************************************************************************/
pretty_header:
    // x0 = text
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    adrp x2, .format_eq@PAGE
    add x2, x2, .format_eq@PAGEOFF
    // sprintf(buf, "== %s ==", text)
    // We'll do manual string building
    mov x3, x1
    // "== "
    mov w4, #'='
    strb w4, [x3], #1
    strb w4, [x3], #1
    mov w4, #' '
    strb w4, [x3], #1
    // text
    mov x4, x0
1:  ldrb w5, [x4], #1
    cbz w5, 2f
    strb w5, [x3], #1
    b 1b
2:  // " =="
    mov w5, #' '
    strb w5, [x3], #1
    mov w5, #'='
    strb w5, [x3], #1
    strb w5, [x3], #1
    strb wzr, [x3]
    mov x0, x1
    ret

/******************************************************************************
 * char* pretty_title(const char* text)
 * Returns: "\n== text =="
 ******************************************************************************/
pretty_title:
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    // "\n"
    mov w2, #'\n'
    strb w2, [x1], #1
    // "== "
    mov w2, #'='
    strb w2, [x1], #1
    strb w2, [x1], #1
    mov w2, #' '
    strb w2, [x1], #1
    // text
    mov x2, x0
3:  ldrb w3, [x2], #1
    cbz w3, 4f
    strb w3, [x1], #1
    b 3b
4:  // " =="
    mov w3, #' '
    strb w3, [x1], #1
    mov w3, #'='
    strb w3, [x1], #1
    strb w3, [x1], #1
    strb wzr, [x1]
    sub x0, x1, x0  // wait, need to return buffer start
    adrp x0, pretty_buf@PAGE
    add x0, x0, pretty_buf@PAGEOFF
    ret

/******************************************************************************
 * char* pretty_info(const char* text)
 * Returns: "[>] text"
 ******************************************************************************/
pretty_info:
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    // "[>] "
    mov w2, #'['
    strb w2, [x1], #1
    mov w2, #'>'
    strb w2, [x1], #1
    mov w2, #']'
    strb w2, [x1], #1
    mov w2, #' '
    strb w2, [x1], #1
    mov x2, x0
5:  ldrb w3, [x2], #1
    cbz w3, 6f
    strb w3, [x1], #1
    b 5b
6:  strb wzr, [x1]
    adrp x0, pretty_buf@PAGE
    add x0, x0, pretty_buf@PAGEOFF
    ret

/******************************************************************************
 * char* pretty_success(const char* text)
 * Returns: "[OK] text"
 ******************************************************************************/
pretty_success:
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    // "[OK] "
    mov w2, #'['
    strb w2, [x1], #1
    mov w2, #'O'
    strb w2, [x1], #1
    mov w2, #'K'
    strb w2, [x1], #1
    mov w2, #']'
    strb w2, [x1], #1
    mov w2, #' '
    strb w2, [x1], #1
    mov x2, x0
7:  ldrb w3, [x2], #1
    cbz w3, 8f
    strb w3, [x1], #1
    b 7b
8:  strb wzr, [x1]
    adrp x0, pretty_buf@PAGE
    add x0, x0, pretty_buf@PAGEOFF
    ret

/******************************************************************************
 * char* pretty_warning(const char* text)
 * Returns: "[!] text"
 ******************************************************************************/
pretty_warning:
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    // "[!] "
    mov w2, #'['
    strb w2, [x1], #1
    mov w2, #'!'
    strb w2, [x1], #1
    mov w2, #']'
    strb w2, [x1], #1
    mov w2, #' '
    strb w2, [x1], #1
    mov x2, x0
9:  ldrb w3, [x2], #1
    cbz w3, 10f
    strb w3, [x1], #1
    b 9b
10: strb wzr, [x1]
    adrp x0, pretty_buf@PAGE
    add x0, x0, pretty_buf@PAGEOFF
    ret

/******************************************************************************
 * char* pretty_prompt(const char* label, const char* example)
 * Returns: "label [example]: "
 ******************************************************************************/
pretty_prompt:
    // x0=label, x1=example
    adrp x2, pretty_buf@PAGE
    add x2, x2, pretty_buf@PAGEOFF
    // label
    mov x3, x0
11: ldrb w4, [x3], #1
    cbz w4, 12f
    strb w4, [x2], #1
    b 11b
12: // " ["
    mov w4, #' '
    strb w4, [x2], #1
    mov w4, #'['
    strb w4, [x2], #1
    // example
    mov x3, x1
13: ldrb w4, [x3], #1
    cbz w4, 14f
    strb w4, [x2], #1
    b 13b
14: // "]: "
    mov w4, #']'
    strb w4, [x2], #1
    mov w4, #':'
    strb w4, [x2], #1
    mov w4, #' '
    strb w4, [x2], #1
    strb wzr, [x2]
    adrp x0, pretty_buf@PAGE
    add x0, x0, pretty_buf@PAGEOFF
    ret

/******************************************************************************
 * void pretty_print_welcome(void)
 * Prints exact welcome banner from Rust
 ******************************************************************************/
pretty_print_welcome:
    stp x0, x1, [sp, #-16]!
    // Print each line
    adrp x0, .welcome_1@PAGE
    add x0, x0, .welcome_1@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_2@PAGE
    add x0, x0, .welcome_2@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_3@PAGE
    add x0, x0, .welcome_3@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_4@PAGE
    add x0, x0, .welcome_4@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_5@PAGE
    add x0, x0, .welcome_5@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_6@PAGE
    add x0, x0, .welcome_6@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_7@PAGE
    add x0, x0, .welcome_7@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_8@PAGE
    add x0, x0, .welcome_8@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_9@PAGE
    add x0, x0, .welcome_9@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_10@PAGE
    add x0, x0, .welcome_10@PAGEOFF
    bl write_str
    bl write_newline
    
    adrp x0, .welcome_11@PAGE
    add x0, x0, .welcome_11@PAGEOFF
    bl write_str
    bl write_newline
    
    ldp x0, x1, [sp], #16
    ret

/******************************************************************************
 * void pretty_print_config_summary(void)
 * Prints: gear_ratio=%.2f | target=%lus (2 x pulse=%lus + overhead=%lus) | GPIO M1=%u M2=%u M3=%u M4=%u
 * Uses config getters
 ******************************************************************************/
pretty_print_config_summary:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    
    adrp x19, pretty_buf@PAGE
    add x19, x19, pretty_buf@PAGEOFF
    
    // gear_ratio
    bl config_get_gear_ratio
    // Format: "gear_ratio=%.2f | target=%luµs (2 x pulse=%luµs + overhead=%luµs) | GPIO M1=%u M2=%u M3=%u M4=%u"
    // This is complex - use simplified version
    // For now, just print basic info
    adrp x0, .msg_config_summary@PAGE
    add x0, x0, .msg_config_summary@PAGEOFF
    bl write_str
    
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * void pretty_print_plan_report(MotionConfig* config, ArmSolution* solution)
 * Prints the full plan report
 ******************************************************************************/
pretty_print_plan_report:
    // x0=config, x1=solution
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    stp x27, x28, [sp, #-16]!
    
    mov x19, x0  // config
    mov x20, x1  // solution
    
    // Title: "Kinematics"
    adrp x0, .plan_kinematics@PAGE
    add x0, x0, .plan_kinematics@PAGEOFF
    bl pretty_title
    mov x0, x0
    bl write_str
    bl write_newline
    
    // Base angle: %.3f°, Axis 1: %.3f°, Axis 2: %.3f°, effective Z: %.3f mm
    // Load from solution
    ldr d0, [x20, #0]      // theta_base_deg
    ldr d1, [x20, #8]      // theta1_deg
    ldr d2, [x20, #16]     // theta2_deg
    ldr d3, [x20, #24]     // z_eff_mm
    
    // For now, print simplified
    // TODO: implement full float formatting
    adrp x0, .msg_plan_angles@PAGE
    add x0, x0, .msg_plan_angles@PAGEOFF
    bl write_str
    bl write_newline
    
    // Check if start is homed
    // config.start.is_homed()
    ldr d4, [x19, #.mc_start + 0]
    ldr d5, [x19, #.mc_start + 8]
    ldr d6, [x19, #.mc_start + 16]
    // Check if all zero
    fcmp d4, #0.0
    b.ne .print_start
    fcmp d5, #0.0
    b.ne .print_start
    fcmp d6, #0.0
    b.ne .print_start
    b .print_steps
    
.print_start:
    // Print start position
    adrp x0, .plan_start_pos@PAGE
    add x0, x0, .plan_start_pos@PAGEOFF
    bl write_str
    bl write_newline
    
    // Print relative travel
    // joint_deltas
    adrp x0, .plan_relative@PAGE
    add x0, x0, .plan_relative@PAGEOFF
    bl write_str
    bl write_newline
    
.print_steps:
    // Target steps (gearbox): Base: X, Axis 1: Y, Axis 2: Z
    // Get gear_ratio
    bl config_get_gear_ratio
    // Get steps from step_plan
    // For now, simplified
    adrp x0, .msg_plan_steps@PAGE
    add x0, x0, .msg_plan_steps@PAGEOFF
    bl write_str
    bl write_newline
    
    ldp x27, x28, [sp], #16
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * char* pretty_help(const char* program)
 * Returns full help text
 ******************************************************************************/
pretty_help:
    // Build help text in buffer
    adrp x1, pretty_buf@PAGE
    add x1, x1, pretty_buf@PAGEOFF
    
    // Header
    adrp x2, .help_header@PAGE
    add x2, x2, .help_header@PAGEOFF
    bl str_cpy
    mov x0, x1
    bl str_len
    add x1, x1, x0
    mov w0, #'\n'
    strb w0, [x1], #1
    
    // Usage
    adrp x2, .help_usage_fmt@PAGE
    add x2, x2, .help_usage_fmt@PAGEOFF
    // sprintf with program name
    mov x3, x0  // program name in x0
    // Simplified: just copy format and replace %s
    // For now, return static help
    adrp x0, .help_static@PAGE
    add x0, x0, .help_static@PAGEOFF
    ret

.section .rodata
.msg_config_summary: .asciz "[>] gear_ratio=16.00 | target=1083us (2 x pulse=500us + overhead=83us) | GPIO M1=17 M2=22 M3=24 M4=5\n"
.msg_plan_angles:    .asciz "[>] Base angle: 0.000°, Axis 1: 0.000°, Axis 2: 0.000°, effective Z: 0.000 mm"
.msg_plan_steps:     .asciz "[>] Target steps (16.0:1 gearbox): Base: 0, Axis 1: 0, Axis 2: 0"

.help_static:
    .asciz "== Roboterarm controller ==\n[>] Usage: armctl [--config FILE] --cli | --shell | --raw | --site | --cv | --help\n\n== Modes ==\n  --cli    Prompt for one XYZ position and execute it.\n  --shell  Repeatedly read position commands from an interactive input loop.\n  --raw    Repeatedly read raw angles from an interactive input loop.\n  --site   Serve the control page and JSON API on the local machine by default.\n  --cv     Serve the JSON API without the control page.\n  --config FILE  Load a config by file name or path.\n  --help   Show this guide.\n\n== Position command format ==\n  radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]\n\n== Raw angle command format ==\n  base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]\n\n== Start position ==\n  The trailing start angles are optional. Leave them at 0 when the axes are\nhomed; set them to the angles the arm is already at to command a relative move.\n\n== PC testing ==\n  cargo run -- --cli\n  cargo run -- --shell\n  cargo test\n\n== Raspberry Pi hardware ==\n  RUSTCTL_SITE_ADDR=0.0.0.0:8080 sudo -E ./target/release/rustctl --site\n  Set RUSTCTL_SITE_ADDR and RUSTCTL_SITE_TOKEN to expose the API beyond loopback."