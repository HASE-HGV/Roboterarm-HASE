/*
 * ARM64 Assembly JSON Parser/Serializer
 * Minimal implementation for API responses and requests
 */

.section .rodata
.json_true:  .asciz "true"
.json_false: .asciz "false"
.json_null:  .asciz "null"
.json_obj_start: .asciz "{"
.json_obj_end:  .asciz "}"
.json_arr_start: .asciz "["
.json_arr_end:  .asciz "]"
.json_colon: .asciz ":"
.json_comma: .asciz ","
.json_quote: .asciz "\""
.json_escape: .asciz "\\\\"
.json_newline: .asciz "\\n"
.json_tab: .asciz "\\t"

.text
.global json_write_start_object
.global json_write_end_object
.global json_write_start_array
.global json_write_end_array
.global json_write_key
.global json_write_string
.global json_write_number
.global json_write_bool
.global json_write_null
.global json_write_raw
.global json_parse_object
.global json_get_string
.global json_get_number
.global json_get_bool
.global json_skip_whitespace
.global json_parse_value

// JSON Writer - uses a buffer
.bss
.align 8
json_buf:      .skip 8192
json_buf_pos:  .skip 8
json_buf_size: .skip 8

.text

/******************************************************************************
 * void json_init(void* buf, size_t size)
 ******************************************************************************/
json_init:
    // x0=buf, x1=size
    adrp x2, json_buf@PAGE
    str x0, [x2, json_buf@PAGEOFF]
    adrp x2, json_buf_pos@PAGE
    str xzr, [x2, json_buf_pos@PAGEOFF]
    adrp x2, json_buf_size@PAGE
    str x1, [x2, json_buf_size@PAGEOFF]
    ret

/******************************************************************************
 * void json_write_char(char c)
 ******************************************************************************/
json_write_char:
    adrp x1, json_buf@PAGE
    ldr x1, [x1, json_buf@PAGEOFF]
    adrp x2, json_buf_pos@PAGE
    ldr x2, [x2, json_buf_pos@PAGEOFF]
    adrp x3, json_buf_size@PAGE
    ldr x3, [x3, json_buf_size@PAGEOFF]
    cmp x2, x3
    b.ge .overflow
    strb w0, [x1, x2]
    add x2, x2, #1
    adrp x3, json_buf_pos@PAGE
    str x2, [x3, json_buf_pos@PAGEOFF]
.overflow:
    ret

/******************************************************************************
 * void json_write_str(const char* s)
 ******************************************************************************/
json_write_str:
    stp x1, x2, [sp, #-16]!
1:  ldrb w1, [x0], #1
    cbz w1, 2f
    mov w0, w1
    bl json_write_char
    b 1b
2:  ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void json_write_start_object(void)
 ******************************************************************************/
json_write_start_object:
    adrp x0, .json_obj_start@PAGE
    add x0, x0, .json_obj_start@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_end_object(void)
 ******************************************************************************/
json_write_end_object:
    adrp x0, .json_obj_end@PAGE
    add x0, x0, .json_obj_end@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_start_array(void)
 ******************************************************************************/
json_write_start_array:
    adrp x0, .json_arr_start@PAGE
    add x0, x0, .json_arr_start@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_end_array(void)
 ******************************************************************************/
json_write_end_array:
    adrp x0, .json_arr_end@PAGE
    add x0, x0, .json_arr_end@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_key(const char* key)
 * Writes "key":
 ******************************************************************************/
json_write_key:
    mov w0, #'"'
    bl json_write_char
    bl json_write_str
    mov w0, #'"'
    bl json_write_char
    mov w0, #':'
    bl json_write_char
    ret

/******************************************************************************
 * void json_write_string(const char* s)
 * Writes escaped string
 ******************************************************************************/
json_write_string:
    mov w0, #'"'
    bl json_write_char
    stp x1, x2, [sp, #-16]!
1:  ldrb w1, [x0], #1
    cbz w1, 2f
    // Escape special chars
    cmp w1, #'"'
    beq .esc_quote
    cmp w1, #'\\'
    beq .esc_backslash
    cmp w1, #'\n'
    beq .esc_newline
    cmp w1, #'\t'
    beq .esc_tab
    cmp w1, #'\r'
    beq .esc_cr
    cmp w1, #'\b'
    beq .esc_bs
    cmp w1, #'\f'
    beq .esc_ff
    mov w0, w1
    bl json_write_char
    b 1b
.esc_quote:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'"'
    bl json_write_char
    b 1b
.esc_backslash:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'\\'
    bl json_write_char
    b 1b
.esc_newline:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'n'
    bl json_write_char
    b 1b
.esc_tab:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'t'
    bl json_write_char
    b 1b
.esc_cr:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'r'
    bl json_write_char
    b 1b
.esc_bs:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'b'
    bl json_write_char
    b 1b
.esc_ff:
    adrp x0, .json_escape@PAGE
    add x0, x0, .json_escape@PAGEOFF
    bl json_write_str
    mov w0, #'f'
    bl json_write_char
    b 1b
2:  mov w0, #'"'
    bl json_write_char
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void json_write_number(int64_t val)
 ******************************************************************************/
json_write_number:
    stp x1, x2, [sp, #-16]!
    sub sp, sp, #32
    mov x1, sp
    mov x2, x0
    bl i64_to_str
    mov x0, x1
    bl json_write_str
    add sp, sp, #32
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void json_write_bool(uint32_t val)
 ******************************************************************************/
json_write_bool:
    cbz w0, .write_false
    adrp x0, .json_true@PAGE
    add x0, x0, .json_true@PAGEOFF
    b json_write_str
.write_false:
    adrp x0, .json_false@PAGE
    add x0, x0, .json_false@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_null(void)
 ******************************************************************************/
json_write_null:
    adrp x0, .json_null@PAGE
    add x0, x0, .json_null@PAGEOFF
    b json_write_str

/******************************************************************************
 * void json_write_raw(const char* json)
 * Write pre-formatted JSON
 ******************************************************************************/
json_write_raw:
    b json_write_str

/******************************************************************************
 * char* json_get_buffer(void)
 * Returns current buffer pointer
 ******************************************************************************/
json_get_buffer:
    adrp x0, json_buf@PAGE
    ldr x0, [x0, json_buf@PAGEOFF]
    ret

/******************************************************************************
 * size_t json_get_length(void)
 ******************************************************************************/
json_get_length:
    adrp x0, json_buf_pos@PAGE
    ldr x0, [x0, json_buf_pos@PAGEOFF]
    ret

/******************************************************************************
 * JSON Parser
 ******************************************************************************/

/******************************************************************************
 * void json_skip_whitespace(char** ptr)
 ******************************************************************************/
json_skip_whitespace:
    // x0 = ptr to char*
    ldr x1, [x0]
1:  ldrb w2, [x1]
    cbz w2, 2f
    cmp w2, #' '
    beq .skip
    cmp w2, #'\t'
    beq .skip
    cmp w2, #'\n'
    beq .skip
    cmp w2, #'\r'
    beq .skip
    b 2f
.skip:
    add x1, x1, #1
    b 1b
2:  str x1, [x0]
    ret

/******************************************************************************
 * int json_parse_value(char** ptr, JsonValue* out)
 * Parse JSON value (recursive)
 * Returns: 0=success, -1=error
 ******************************************************************************/
json_parse_value:
    // Simplified - just skip for now
    ret

/******************************************************************************
 * int json_parse_object(char** ptr, JsonObject* out)
 ******************************************************************************/
json_parse_object:
    ret

/******************************************************************************
 * int json_get_string(char* json, const char* key, char* out, size_t max)
 ******************************************************************************/
json_get_string:
    ret

/******************************************************************************
 * int json_get_number(char* json, const char* key, int64_t* out)
 ******************************************************************************/
json_get_number:
    ret

/******************************************************************************
 * int json_get_bool(char* json, const char* key, uint32_t* out)
 ******************************************************************************/
json_get_bool:
    ret

/******************************************************************************
 * Common API response builders
 ******************************************************************************/

// {"ok":true,"status":"ready","hardware_enabled":true,"busy":false,"commands":[...]}
.global json_build_status_response
json_build_status_response:
    // x0=hardware_enabled (bool), x1=busy (bool)
    bl json_init
    bl json_write_start_object
    
    adrp x0, .k_ok@PAGE
    add x0, x0, .k_ok@PAGEOFF
    bl json_write_key
    mov w0, #1
    bl json_write_bool
    
    adrp x0, .k_status@PAGE
    add x0, x0, .k_status@PAGEOFF
    bl json_write_key
    adrp x0, .v_ready@PAGE
    add x0, x0, .v_ready@PAGEOFF
    bl json_write_string
    
    adrp x0, .k_hw@PAGE
    add x0, x0, .k_hw@PAGEOFF
    bl json_write_key
    mov w0, w0  // hardware_enabled
    bl json_write_bool
    
    adrp x0, .k_busy@PAGE
    add x0, x0, .k_busy@PAGEOFF
    bl json_write_key
    mov w0, w1  // busy
    bl json_write_bool
    
    adrp x0, .k_cmds@PAGE
    add x0, x0, .k_cmds@PAGEOFF
    bl json_write_key
    bl json_write_start_array
    // Commands array
    adrp x0, .c_args@PAGE; add x0, x0, .c_args@PAGEOFF; bl json_write_string
    adrp x0, .c_raw@PAGE; add x0, x0, .c_raw@PAGEOFF; bl json_write_string
    adrp x0, .c_status@PAGE; add x0, x0, .c_status@PAGEOFF; bl json_write_string
    adrp x0, .c_help@PAGE; add x0, x0, .c_help@PAGEOFF; bl json_write_string
    adrp x0, .c_test@PAGE; add x0, x0, .c_test@PAGEOFF; bl json_write_string
    adrp x0, .c_stop@PAGE; add x0, x0, .c_stop@PAGEOFF; bl json_write_string
    adrp x0, .c_quit@PAGE; add x0, x0, .c_quit@PAGEOFF; bl json_write_string
    bl json_write_end_array
    
    bl json_write_end_object
    ret

// {"ok":true,"help":"..."}
.global json_build_help_response
json_build_help_response:
    bl json_init
    bl json_write_start_object
    adrp x0, .k_ok@PAGE; add x0, x0, .k_ok@PAGEOFF; bl json_write_key; mov w0,#1; bl json_write_bool
    adrp x0, .k_help@PAGE; add x0, x0, .k_help@PAGEOFF; bl json_write_key
    // Help string would be passed in x1
    mov x0, x1
    bl json_write_string
    bl json_write_end_object
    ret

// {"ok":true,"status":"tests_completed","tests":{...}}
.global json_build_test_response
json_build_test_response:
    ret

// {"ok":false,"error":{"message":"..."}}
.global json_build_error_response
json_build_error_response:
    // x0 = error message
    bl json_init
    bl json_write_start_object
    adrp x1, .k_ok@PAGE; add x1, x1, .k_ok@PAGEOFF; bl json_write_key; mov w0,#0; bl json_write_bool
    adrp x1, .k_error@PAGE; add x1, x1, .k_error@PAGEOFF; bl json_write_key
    bl json_write_start_object
    adrp x1, .k_msg@PAGE; add x1, x1, .k_msg@PAGEOFF; bl json_write_key
    mov x0, x0
    bl json_write_string
    bl json_write_end_object
    bl json_write_end_object
    ret

.section .rodata
.k_ok:       .asciz "ok"
.k_status:   .asciz "status"
.k_hw:       .asciz "hardware_enabled"
.k_busy:     .asciz "busy"
.k_cmds:     .asciz "commands"
.k_help:     .asciz "help"
.k_error:    .asciz "error"
.k_msg:      .asciz "message"
.k_mode:     .asciz "mode"

.v_ready:    .asciz "ready"
.v_done:     .asciz "done"
.v_stopped:  .asciz "stopped"
.v_bye:      .asciz "bye"

.c_args:     .asciz "args"
.c_raw:      .asciz "raw"
.c_status:   .asciz "status"
.c_help:     .asciz "help"
.c_test:     .asciz "test"
.c_stop:     .asciz "stop"
.c_quit:     .asciz "quit"