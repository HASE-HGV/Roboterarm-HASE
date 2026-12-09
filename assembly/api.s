/*
 * ARM64 Assembly API Command Handling
 * Processes JSON API commands: args, raw, status, help, test, stop, quit
 */

.section .rodata
.cmd_args:    .asciz "args"
.cmd_raw:     .asciz "raw"
.cmd_status:  .asciz "status"
.cmd_help:    .asciz "help"
.cmd_test:    .asciz "test"
.cmd_stop:    .asciz "stop"
.cmd_quit:    .asciz "quit"
.cmd_position:.asciz "position"

.text
.global api_parse_request
.global api_handle_command
.global api_command_args
.global api_command_raw
.global api_command_status
.global api_command_help
.global api_command_test
.global api_command_stop
.global api_command_quit

// API command enum
.set CMD_ARGS, 0
.set CMD_RAW, 1
.set CMD_STATUS, 2
.set CMD_HELP, 3
.set CMD_TEST, 4
.set CMD_QUIT, 5
.set CMD_STOP, 6

// ApiCommand structure (in stack or global)
.api_cmd_type:  .equ 0
.api_cmd_config:.equ 8   // MotionConfig* or embedded
.api_cmd_sol:   .equ 16  // ArmSolution*

// MotionConfig offsets (from config.s)
.mc_x:          .equ 0
.mc_y:          .equ 8
.mc_z:          .equ 16
.mc_l1:         .equ 24
.mc_l2:         .equ 32
.mc_steps_rev:  .equ 40
.mc_microstep:  .equ 48
.mc_ccw:        .equ 56
.mc_start:      .equ 64  // StartPosition (24 bytes)

.text

/******************************************************************************
 * int api_parse_request(char* json_body, ApiCommand* cmd)
 * Parse JSON request into ApiCommand
 * Returns: 0=success, -1=error
 ******************************************************************************/
api_parse_request:
    // x0 = json_body, x1 = cmd output
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov x19, x0
    mov x20, x1
    
    // Find "command" field
    adrp x0, .cmd_field@PAGE
    add x0, x0, .cmd_field@PAGEOFF
    bl json_get_string
    // x0 = command string (or NULL)
    cbz x0, .err_no_command
    
    // Compare command
    adrp x1, .cmd_args@PAGE
    add x1, x1, .cmd_args@PAGEOFF
    bl str_cmp
    cbz w0, .parse_args
    
    adrp x1, .cmd_raw@PAGE
    add x1, x1, .cmd_raw@PAGEOFF
    bl str_cmp
    cbz w0, .parse_raw
    
    adrp x1, .cmd_status@PAGE
    add x1, x1, .cmd_status@PAGEOFF
    bl str_cmp
    cbz w0, .cmd_status_type
    
    adrp x1, .cmd_help@PAGE
    add x1, x1, .cmd_help@PAGEOFF
    bl str_cmp
    cbz w0, .cmd_help_type
    
    adrp x1, .cmd_test@PAGE
    add x1, x1, .cmd_test@PAGEOFF
    bl str_cmp
    cbz w0, .cmd_test_type
    
    adrp x1, .cmd_quit@PAGE
    add x1, x1, .cmd_quit@PAGEOFF
    bl str_cmp
    cbz w0, .cmd_quit_type
    
    adrp x1, .cmd_stop@PAGE
    add x1, x1, .cmd_stop@PAGEOFF
    bl str_cmp
    cbz w0, .cmd_stop_type
    
    adrp x1, .cmd_position@PAGE
    add x1, x1, .cmd_position@PAGEOFF
    bl str_cmp
    cbz w0, .parse_args  // "position" alias for "args"
    
    // Unknown command
    b .err_unknown
    
.parse_args:
    // Parse args command: radius, base_angle, height, l1, l2, steps_rev, microstep, ccw, [start...]
    mov w0, #CMD_ARGS
    str w0, [x20, #.api_cmd_type]
    
    // Extract numeric fields
    // radius_mm
    adrp x0, .k_radius@PAGE; add x0, x0, .k_radius@PAGEOFF
    mov x1, x19
    bl json_get_number
    // Store to config (on stack)
    sub sp, sp, #96  // MotionConfig
    mov x21, sp
    str x0, [x21, #.mc_x]
    
    // base_angle_deg
    adrp x0, .k_base_angle@PAGE; add x0, x0, .k_base_angle@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_y]
    
    // height_mm
    adrp x0, .k_height@PAGE; add x0, x0, .k_height@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_z]
    
    // l1_mm
    adrp x0, .k_l1@PAGE; add x0, x0, .k_l1@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_l1]
    
    // l2_mm
    adrp x0, .k_l2@PAGE; add x0, x0, .k_l2@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_l2]
    
    // steps_per_rev
    adrp x0, .k_steps@PAGE; add x0, x0, .k_steps@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_steps_rev]
    
    // microstep
    adrp x0, .k_micro@PAGE; add x0, x0, .k_micro@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_microstep]
    
    // ccw_positive
    adrp x0, .k_ccw@PAGE; add x0, x0, .k_ccw@PAGEOFF
    mov x1, x19
    bl json_get_bool
    str w0, [x21, #.mc_ccw]
    
    // start position (optional)
    // Check if start_base_deg exists
    adrp x0, .k_start_base@PAGE; add x0, x0, .k_start_base@PAGEOFF
    mov x1, x19
    bl json_get_number
    cbz x0, .no_start
    str x0, [x21, #.mc_start + 0]
    adrp x0, .k_start_ax1@PAGE; add x0, x0, .k_start_ax1@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_start + 8]
    adrp x0, .k_start_ax2@PAGE; add x0, x0, .k_start_ax2@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_start + 16]
    b .has_start
.no_start:
    // Zero start
    stp xzr, xzr, [x21, #.mc_start]
    str xzr, [x21, #.mc_start + 16]
.has_start:
    // Save config pointer in cmd
    str x21, [x20, #.api_cmd_config]
    b .success
    
.parse_raw:
    // Parse raw command: base_deg, axis1_deg, axis2_deg, steps_rev, microstep, ccw, [start...]
    mov w0, #CMD_RAW
    str w0, [x20, #.api_cmd_type]
    
    sub sp, sp, #96
    mov x21, sp
    
    // base_deg
    adrp x0, .k_base@PAGE; add x0, x0, .k_base@PAGEOFF
    mov x1, x19
    bl json_get_number
    // Store as theta_base in solution
    str x0, [x21, #0]  // reuse config space for solution
    
    // axis1_deg
    adrp x0, .k_axis1@PAGE; add x0, x0, .k_axis1@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #8]
    
    // axis2_deg
    adrp x0, .k_axis2@PAGE; add x0, x0, .k_axis2@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #16]
    
    // z_eff = 0
    str xzr, [x21, #24]
    
    // steps_per_rev
    adrp x0, .k_steps@PAGE; add x0, x0, .k_steps@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_steps_rev]
    
    // microstep
    adrp x0, .k_micro@PAGE; add x0, x0, .k_micro@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_microstep]
    
    // ccw_positive
    adrp x0, .k_ccw@PAGE; add x0, x0, .k_ccw@PAGEOFF
    mov x1, x19
    bl json_get_bool
    str w0, [x21, #.mc_ccw]
    
    // start position
    adrp x0, .k_start_base@PAGE; add x0, x0, .k_start_base@PAGEOFF
    mov x1, x19
    bl json_get_number
    cbz x0, .raw_no_start
    str x0, [x21, #.mc_start + 0]
    adrp x0, .k_start_ax1@PAGE; add x0, x0, .k_start_ax1@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_start + 8]
    adrp x0, .k_start_ax2@PAGE; add x0, x0, .k_start_ax2@PAGEOFF
    mov x1, x19
    bl json_get_number
    str x0, [x21, #.mc_start + 16]
    b .raw_has_start
.raw_no_start:
    stp xzr, xzr, [x21, #.mc_start]
    str xzr, [x21, #.mc_start + 16]
.raw_has_start:
    
    str x21, [x20, #.api_cmd_config]
    str x21, [x20, #.api_cmd_sol]  // solution embedded
    b .success
    
.cmd_status_type:
    mov w0, #CMD_STATUS
    str w0, [x20, #.api_cmd_type]
    b .success
    
.cmd_help_type:
    mov w0, #CMD_HELP
    str w0, [x20, #.api_cmd_type]
    b .success
    
.cmd_test_type:
    mov w0, #CMD_TEST
    str w0, [x20, #.api_cmd_type]
    b .success
    
.cmd_quit_type:
    mov w0, #CMD_QUIT
    str w0, [x20, #.api_cmd_type]
    b .success
    
.cmd_stop_type:
    mov w0, #CMD_STOP
    str w0, [x20, #.api_cmd_type]
    b .success
    
.success:
    mov w0, #0
    b .done
    
.err_no_command:
    adrp x0, .err_msg_no_cmd@PAGE
    add x0, x0, .err_msg_no_cmd@PAGEOFF
    b .err
    
.err_unknown:
    adrp x0, .err_msg_unknown@PAGE
    add x0, x0, .err_msg_unknown@PAGEOFF
    b .err
    
.err:
    bl write_str
    mov w0, #-1
.done:
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    ret

/******************************************************************************
 * int api_handle_command(ApiCommand* cmd)
 * Execute API command, build JSON response in global buffer
 * Returns: 0=success, -1=error
 ******************************************************************************/
api_handle_command:
    ldr w0, [x0, #.api_cmd_type]
    
    cmp w0, #CMD_ARGS
    beq api_command_args
    cmp w0, #CMD_RAW
    beq api_command_raw
    cmp w0, #CMD_STATUS
    beq api_command_status
    cmp w0, #CMD_HELP
    beq api_command_help
    cmp w0, #CMD_TEST
    beq api_command_test
    cmp w0, #CMD_STOP
    beq api_command_stop
    cmp w0, #CMD_QUIT
    beq api_command_quit
    
    mov w0, #-1
    ret

/******************************************************************************
 * API Command Implementations
 ******************************************************************************/
api_command_args:
    // Get config from cmd
    ldr x0, [x0, #.api_cmd_config]
    bl motion_execute_position
    cbz w0, .args_ok
    // Error response
    adrp x0, .err_exec@PAGE
    add x0, x0, .err_exec@PAGEOFF
    bl json_build_error_response
    mov w0, #-1
    ret
.args_ok:
    // {"ok":true,"status":"done","mode":"args","hardware_enabled":true}
    bl json_build_args_response
    ret

api_command_raw:
    ldr x0, [x0, #.api_cmd_config]  // config
    ldr x1, [x0, #.api_cmd_sol]     // solution
    bl motion_execute_solution
    cbz w0, .raw_ok
    adrp x0, .err_exec@PAGE
    add x0, x0, .err_exec@PAGEOFF
    bl json_build_error_response
    mov w0, #-1
    ret
.raw_ok:
    bl json_build_raw_response
    ret

api_command_status:
    // {"ok":true,"status":"ready","hardware_enabled":true,"busy":false,"commands":[...]}
    mov x0, #1  // hardware_enabled
    mov x1, #0  // busy
    bl json_build_status_response
    ret

api_command_help:
    // {"ok":true,"help":"..."}
    // Build help string
    adrp x0, .help_text@PAGE
    add x0, x0, .help_text@PAGEOFF
    bl json_build_help_response
    ret

api_command_test:
    // Run runtime tests
    bl json_build_test_response
    ret

api_command_stop:
    bl motion_request_stop
    // {"ok":true,"status":"stopped"}
    bl json_build_stop_response
    ret

api_command_quit:
    // {"ok":true,"status":"bye","reason":"client"}
    bl json_build_quit_response
    ret

/******************************************************************************
 * Response builders (simplified - use json.s)
 ******************************************************************************/
json_build_args_response:
    bl json_init
    bl json_write_start_object
    // ok: true
    adrp x0, .k_ok@PAGE; add x0, x0, .k_ok@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    // status: "done"
    adrp x0, .k_status@PAGE; add x0, x0, .k_status@PAGEOFF; bl json_write_key
    adrp x0, .v_done@PAGE; add x0, x0, .v_done@PAGEOFF; bl json_write_string
    // mode: "args"
    adrp x0, .k_mode@PAGE; add x0, x0, .k_mode@PAGEOFF; bl json_write_key
    adrp x0, .c_args@PAGE; add x0, x0, .c_args@PAGEOFF; bl json_write_string
    // hardware_enabled
    adrp x0, .k_hw@PAGE; add x0, x0, .k_hw@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    bl json_write_end_object
    ret

json_build_raw_response:
    bl json_init
    bl json_write_start_object
    adrp x0, .k_ok@PAGE; add x0, x0, .k_ok@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    adrp x0, .k_status@PAGE; add x0, x0, .k_status@PAGEOFF; bl json_write_key
    adrp x0, .v_done@PAGE; add x0, x0, .v_done@PAGEOFF; bl json_write_string
    adrp x0, .k_mode@PAGE; add x0, x0, .k_mode@PAGEOFF; bl json_write_key
    adrp x0, .c_raw@PAGE; add x0, x0, .c_raw@PAGEOFF; bl json_write_string
    adrp x0, .k_hw@PAGE; add x0, x0, .k_hw@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    bl json_write_end_object
    ret

json_build_stop_response:
    bl json_init
    bl json_write_start_object
    adrp x0, .k_ok@PAGE; add x0, x0, .k_ok@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    adrp x0, .k_status@PAGE; add x0, x0, .k_status@PAGEOFF; bl json_write_key
    adrp x0, .v_stopped@PAGE; add x0, x0, .v_stopped@PAGEOFF; bl json_write_string
    bl json_write_end_object
    ret

json_build_quit_response:
    bl json_init
    bl json_write_start_object
    adrp x0, .k_ok@PAGE; add x0, x0, .k_ok@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    adrp x0, .k_status@PAGE; add x0, x0, .k_status@PAGEOFF; bl json_write_key
    adrp x0, .v_bye@PAGE; add x0, x0, .v_bye@PAGEOFF; bl json_write_string
    adrp x0, .k_reason@PAGE; add x0, x0, .k_reason@PAGEOFF; bl json_write_key
    adrp x0, .v_client@PAGE; add x0, x0, .v_client@PAGEOFF; bl json_write_string
    bl json_write_end_object
    ret

.section .rodata
.cmd_field:     .asciz "command"
.k_radius:      .asciz "radius_mm"
.k_base_angle:  .asciz "base_angle_deg"
.k_height:      .asciz "height_mm"
.k_l1:          .asciz "l1_mm"
.k_l2:          .asciz "l2_mm"
.k_steps:       .asciz "steps_per_rev"
.k_micro:       .asciz "microstep"
.k_ccw:         .asciz "ccw_positive"
.k_base:        .asciz "base_deg"
.k_axis1:       .asciz "axis1_deg"
.k_axis2:       .asciz "axis2_deg"
.k_start_base:  .asciz "start_base_deg"
.k_start_ax1:   .asciz "start_axis1_deg"
.k_start_ax2:   .asciz "start_axis2_deg"

.k_ok:       .asciz "ok"
.k_status:   .asciz "status"
.k_hw:       .asciz "hardware_enabled"
.k_mode:     .asciz "mode"
.k_reason:   .asciz "reason"

.v_done:     .asciz "done"
.v_stopped:  .asciz "stopped"
.v_bye:      .asciz "bye"
.v_client:   .asciz "client"

.c_args:     .asciz "args"
.c_raw:      .asciz "raw"

.err_msg_no_cmd:    .asciz "missing JSON field 'command'\n"
.err_msg_unknown:   .asciz "unknown API command\n"
.err_exec:          .asciz "execution failed"

.help_text:  .asciz "JSON commands: {\"command\":\"args\",\"radius_mm\":100,\"base_angle_deg\":0,\"height_mm\":50,\"l1_mm\":200,\"l2_mm\":200,\"steps_per_rev\":200,\"microstep\":16,\"ccw_positive\":true} | {\"command\":\"raw\",\"base_deg\":0,\"axis1_deg\":25,\"axis2_deg\":30,\"steps_per_rev\":200,\"microstep\":16,\"ccw_positive\":true} | {\"command\":\"status\"} | {\"command\":\"test\"} | {\"command\":\"help\"} | {\"command\":\"stop\"} | {\"command\":\"quit\"} | optional start position on either motion command: {\"start_base_deg\":0,\"start_axis1_deg\":10,\"start_axis2_deg\":20} makes the move relative to those joint angles."