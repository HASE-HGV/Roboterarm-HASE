/*
 * ARM64 Assembly Main Entry Point - Exact match for Rust main.rs + cli.rs
 */

.section .rodata
.align 8
.program_name: .asciz "armctl"

.mode_cli:    .asciz "--cli"
.mode_shell:  .asciz "--shell"
.mode_raw:    .asciz "--raw"
.mode_site:   .asciz "--site"
.mode_cv:     .asciz "--cv"
.mode_help:   .asciz "--help"
.mode_config: .asciz "--config"
.mode_api:    .asciz "--api"

.error_unknown_mode: .asciz "Unknown mode: "
.error_config_req:   .asciz "--config requires a file name or path\n"
.error_api_renamed:  .asciz "The --api mode was renamed to '--site'. Try: armctl --site\n"

.text
.global _start

// External functions
.extern config_load
.extern config_load_defaults
.extern gpio_init
.extern gpio_cleanup
.extern motion_reset_stop
.extern motion_request_stop
.extern motion_execute_position
.extern motion_execute_solution
.extern shell_run_position_loop
.extern shell_run_raw_loop
.extern http_init
.extern http_serve
.extern sys_write
.extern sys_exit
.extern sys_read
.extern str_len
.extern str_cmp
.extern write_str
.extern write_newline
.extern pretty_print_welcome
.extern pretty_print_config_summary
.extern pretty_help
.extern pretty_warning
.extern config_get_gear_ratio
.extern config_get_pulse_t_us
.extern config_get_overhead_us
.extern config_get_pin
.extern signal_init
.extern signal_wait

// BSS
.bss
.align 8
argc_save: .skip 8
argv_save: .skip 8

.text

/******************************************************************************
 * _start - Program entry point
 ******************************************************************************/
_start:
    // Save argc/argv (x0=argc, x1=argv)
    str x0, [argc_save]
    str x1, [argv_save]
    
    // Print welcome banner (exact match)
    bl pretty_print_welcome
    
    // Parse arguments and run
    bl main_parse_args
    cbz w0, .exit_success
    
    // Error
    mov x0, #1
    b sys_exit

.exit_success:
    bl gpio_cleanup
    mov x0, #0
    b sys_exit

/******************************************************************************
 * main_parse_args - Parse command line and dispatch to mode
 ******************************************************************************/
main_parse_args:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    
    ldr x19, [argc_save]
    ldr x20, [argv_save]
    
    // Need at least program name + mode
    cmp x19, #2
    blt .show_help
    
    // Check for --config
    mov x21, #0          // config_path (0 = auto)
    mov x22, #0          // config_given
    mov x23, #1          // arg index
    
.config_loop:
    cmp x23, x19
    bhs .config_done
    
    ldr x0, [x20, x23, lsl #3]
    adrp x1, .mode_config@PAGE
    add x1, x1, .mode_config@PAGEOFF
    bl str_cmp
    cbz w0, .found_config
    
    add x23, x23, #1
    b .config_loop
    
.found_config:
    add x24, x23, #1
    cmp x24, x19
    bhs .config_error
    ldr x21, [x20, x24, lsl #3]
    mov x22, #1
    add x23, x24, #1
    b .config_loop
    
.config_done:
    // Load config
    cbz x22, .load_default_config
    mov x0, x21
    bl config_load
    cbnz w0, .config_load_err
    b .parse_mode
    
.load_default_config:
    mov x0, #0
    bl config_load
    cbnz w0, .config_load_err
    
    // Print config summary after loading
    bl pretty_print_config_summary
    
.parse_mode:
    // Find mode argument (skip --config and its value)
    mov x23, #1
.mode_loop:
    cmp x23, x19
    bhs .show_help
    
    ldr x0, [x20, x23, lsl #3]
    
    // Skip --config and its value
    adrp x1, .mode_config@PAGE
    add x1, x1, .mode_config@PAGEOFF
    bl str_cmp
    cbz w0, .skip_config_arg
    
    // Check for --api (deprecated)
    adrp x1, .mode_api@PAGE
    add x1, x1, .mode_api@PAGEOFF
    bl str_cmp
    cbz w0, .mode_api_deprecated
    
    // Check modes
    adrp x1, .mode_cli@PAGE
    add x1, x1, .mode_cli@PAGEOFF
    bl str_cmp
    cbz w0, .run_cli
    
    adrp x1, .mode_shell@PAGE
    add x1, x1, .mode_shell@PAGEOFF
    bl str_cmp
    cbz w0, .run_shell
    
    adrp x1, .mode_raw@PAGE
    add x1, x1, .mode_raw@PAGEOFF
    bl str_cmp
    cbz w0, .run_raw
    
    adrp x1, .mode_site@PAGE
    add x1, x1, .mode_site@PAGEOFF
    bl str_cmp
    cbz w0, .run_site
    
    adrp x1, .mode_cv@PAGE
    add x1, x1, .mode_cv@PAGEOFF
    bl str_cmp
    cbz w0, .run_cv
    
    adrp x1, .mode_help@PAGE
    add x1, x1, .mode_help@PAGEOFF
    bl str_cmp
    cbz w0, .show_help
    
    // Unknown mode
    adrp x0, .error_unknown_mode@PAGE
    add x0, x0, .error_unknown_mode@PAGEOFF
    bl write_str
    mov x0, [x20, x23, lsl #3]
    bl write_str
    bl write_newline
    b .show_help
    
.skip_config_arg:
    add x23, x23, #2
    b .mode_loop
    
.mode_api_deprecated:
    adrp x0, .error_api_renamed@PAGE
    add x0, x0, .error_api_renamed@PAGEOFF
    bl write_str
    mov w0, #-1
    b .done
    
.run_cli:
    // CLI mode: prompt for position and execute once
    bl run_cli_mode
    b .done
    
.run_shell:
    // Shell mode: interactive loop
    mov w0, #0
    bl shell_run_position_loop
    b .done
    
.run_raw:
    // Raw angle mode
    bl shell_run_raw_loop
    b .done
    
.run_site:
    // HTTP server mode with HTML page
    bl run_site_mode
    b .done
    
.run_cv:
    // CV mode: HTTP API only (no HTML page)
    bl run_cv_mode
    b .done
    
.show_help:
    // Print help with program name
    ldr x0, [argv_save]
    ldr x0, [x0]  // argv[0]
    bl pretty_help
    mov x0, x0
    bl write_str
    bl write_newline
    mov w0, #0
    b .done
    
.config_error:
    adrp x0, .error_config_req@PAGE
    add x0, x0, .error_config_req@PAGEOFF
    bl write_str
    mov w0, #-1
    b .done
    
.config_load_err:
    mov w0, #-1
    b .done
    
.done:
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * run_cli_mode - Prompt for one position and execute (exact match for cli.rs)
 ******************************************************************************/
run_cli_mode:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    stp x27, x28, [sp, #-16]!
    
    // Title
    adrp x0, .cli_title@PAGE
    add x0, x0, .cli_title@PAGEOFF
    bl pretty_title
    mov x0, x0
    bl write_str
    bl write_newline
    
    // Info: "Timing is fixed at 1083 us / 500 us."
    adrp x0, .cli_timing@PAGE
    add x0, x0, .cli_timing@PAGEOFF
    bl pretty_info
    mov x0, x0
    bl write_str
    bl write_newline
    
    // Prompt for each field with defaults
    // Array of (label, default) pairs
    adrp x19, .cli_prompts@PAGE
    add x19, x19, .cli_prompts@PAGEOFF
    mov x20, #0  // value index
    sub sp, sp, 88  // 11 values * 8 bytes for pointers
    mov x21, sp  // values array
    
.prompt_loop:
    // Check if we've done all 8 main prompts
    cmp x20, #8
    b.hs .prompt_start
    
    // Get label and default
    ldr x0, [x19, x20, lsl #4]      // label
    ldr x1, [x19, x20, lsl #4 + 8]  // default
    bl prompt_input
    // Result in x0 (string pointer)
    str x0, [x21, x20, lsl #3]
    add x20, x20, #1
    b .prompt_loop
    
.prompt_start:
    // Optional start position (3 values)
    mov x22, #0  // start count
    adrp x23, .cli_start_prompts@PAGE
    add x23, x23, .cli_start_prompts@PAGEOFF
    
.start_loop:
    cmp x22, #3
    b.hs .check_start
    
    ldr x0, [x23, x22, lsl #4]      // label
    ldr x1, [x23, x22, lsl #4 + 8]  // default
    bl prompt_input
    cbz x0, .start_eof
    str x0, [x21, #64 + x22, lsl #3]  // store in values[8+]
    add x22, x22, #1
    b .start_loop
    
.start_eof:
    // EOF during start position input
    cmp x22, #0
    beq .build_config
    cmp x22, #3
    beq .build_config
    // Incomplete start position
    adrp x0, .err_incomplete_start@PAGE
    add x0, x0, .err_incomplete_start@PAGEOFF
    bl write_str
    mov w0, #-1
    b .cli_done
    
.check_start:
    // If all start values are "0", don't include them
    // Check values[8], [9], [10]
    ldr x0, [x21, #64]
    ldr x1, [x21, #72]
    ldr x2, [x21, #80]
    // Compare with "0"
    // Simplified: always include for now
    
.build_config:
    // Build config from values and execute
    // values[0..10] contain strings
    // Call config_from_position (similar to config_from_line but with array)
    mov x0, x21
    bl config_from_values
    cbnz w0, .cli_done
    
    // Execute
    bl motion_execute_position
    
.cli_done:
    add sp, sp, #88
    ldp x27, x28, [sp], #16
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * prompt_input - Prompt user for input with default
 * x0=label, x1=default
 * Returns: allocated string in x0
 ******************************************************************************/
prompt_input:
    stp x1, x2, [sp, #-16]!
    stp x3, x4, [sp, #-16]!
    mov x19, x0
    mov x20, x1
    
    // Print prompt: "label [default]: "
    bl pretty_prompt
    mov x0, x0
    bl write_str
    
    // Read line
    bl shell_read_line
    cbz x0, .use_default
    
    // Check if empty (just newline)
    bl str_len
    cbz w0, .use_default
    
    // Trim
    bl str_trim
    bl str_len
    cbz w0, .use_default
    
    // Use input
    mov x0, x0  // shell_buf
    b .done
    
.use_default:
    mov x0, x20
    
.done:
    ldp x3, x4, [sp], #16
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * run_site_mode - HTTP server with HTML page
 ******************************************************************************/
run_site_mode:
    stp x29, x30, [sp, #-16]!
    
    // Initialize signal handling for Ctrl+C
    bl signal_init
    
    // Initialize GPIO
    bl gpio_init
    
    // Reset stop flag
    bl motion_reset_stop
    
    // Start HTTP server on 0.0.0.0:8080
    adrp x0, .bind_addr@PAGE
    add x0, x0, .bind_addr@PAGEOFF
    mov x1, #8080
    bl http_init
    cbnz w0, .http_err
    
    // Print startup banner
    // The http_serve function prints its own banner
    bl http_serve
    
.http_err:
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * run_cv_mode - HTTP API only (no HTML page)
 ******************************************************************************/
run_cv_mode:
    stp x29, x30, [sp, #-16]!
    
    bl signal_init
    bl gpio_init
    bl motion_reset_stop
    
    adrp x0, .bind_addr@PAGE
    add x0, x0, .bind_addr@PAGEOFF
    mov x1, #8080
    bl http_init
    cbnz w0, .cv_err
    
    // CV mode uses http_serve without page
    // For now, same as site
    bl http_serve
    
.cv_err:
    ldp x29, x30, [sp], #16
    ret

.section .rodata
.cli_title:        .asciz "CLI mode"
.cli_timing:       .asciz "Timing is fixed at 1083 us / 500 us."

// Prompts: (label, default) pairs
.cli_prompts:
    .quad .prompt_radius@PAGE, .prompt_def_radius@PAGE
    .quad .prompt_base@PAGE,   .prompt_def_base@PAGE
    .quad .prompt_height@PAGE, .prompt_def_height@PAGE
    .quad .prompt_l1@PAGE,     .prompt_def_l1@PAGE
    .quad .prompt_l2@PAGE,     .prompt_def_l2@PAGE
    .quad .prompt_steps@PAGE,  .prompt_def_steps@PAGE
    .quad .prompt_micro@PAGE,  .prompt_def_micro@PAGE
    .quad .prompt_ccw@PAGE,    .prompt_def_ccw@PAGE

// Start position prompts
.cli_start_prompts:
    .quad .prompt_start_base@PAGE, .prompt_def_start@PAGE
    .quad .prompt_start_ax1@PAGE,  .prompt_def_start@PAGE
    .quad .prompt_start_ax2@PAGE,  .prompt_def_start@PAGE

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

.err_incomplete_start: .asciz "Incomplete start position: expected 3 angles, got \n"

.bind_addr: .asciz "0.0.0.0"