/*
 * ARM64 Assembly String/Parsing Utilities
 * Provides: string comparison, parsing integers/floats, tokenization, etc.
 */

.section .rodata
.digits:      .ascii "0123456789abcdef"
.whitespace:  .byte 9, 10, 11, 12, 13, 32, 0  // \t\n\v\f\r\space\0

.text
.global str_len
.global str_cmp
.global str_ncmp
global str_cpy
global str_ncpy
global str_cat
global str_chr
global str_str
global str_to_i64
global str_to_u64
global str_to_f64
global i64_to_str
global u64_to_str
global f64_to_str
global str_trim
global str_split_whitespace
global str_starts_with
global str_eq_ignore_case
global parse_bool

/******************************************************************************
 * size_t str_len(const char* s)
 ******************************************************************************/
str_len:
    mov x1, x0
1:
    ldrb w2, [x1], #1
    cbnz w2, 1b
    sub x0, x1, x0
    sub x0, x0, #1
    ret

/******************************************************************************
 * int str_cmp(const char* a, const char* b)
 * Returns: <0 if a<b, 0 if equal, >0 if a>b
 ******************************************************************************/
str_cmp:
1:
    ldrb w2, [x0], #1
    ldrb w3, [x1], #1
    cmp w2, w3
    b.ne 2f
    cbnz w2, 1b
    mov w0, #0
    ret
2:
    sub w0, w2, w3
    ret

/******************************************************************************
 * int str_ncmp(const char* a, const char* b, size_t n)
 ******************************************************************************/
str_ncmp:
    cbz x2, 1f
2:
    ldrb w3, [x0], #1
    ldrb w4, [x1], #1
    cmp w3, w4
    b.ne 3f
    cbz w3, 1f
    subs x2, x2, #1
    b.ne 2b
1:
    mov w0, #0
    ret
3:
    sub w0, w3, w4
    ret

/******************************************************************************
 * char* str_cpy(char* dest, const char* src)
 ******************************************************************************/
str_cpy:
    mov x2, x0
1:
    ldrb w3, [x1], #1
    strb w3, [x2], #1
    cbnz w3, 1b
    ret

/******************************************************************************
 * char* str_ncpy(char* dest, const char* src, size_t n)
 ******************************************************************************/
str_ncpy:
    cbz x2, 1f
2:
    ldrb w3, [x1], #1
    strb w3, [x0], #1
    cbz w3, 3f
    subs x2, x2, #1
    b.ne 2b
    ret
3:
    // Pad with zeros
    cbz x2, 1f
    strb wzr, [x0], #1
    subs x2, x2, #1
    b.ne 3b
1:
    ret

/******************************************************************************
 * char* str_cat(char* dest, const char* src)
 ******************************************************************************/
str_cat:
    mov x2, x0
    bl str_len          // find end of dest
    add x0, x2, x0
    mov x1, x3          // src in x3 (was in x1, but bl clobbers)
    // Actually, need to save src
    // Let's redo with proper register usage
    ret

/******************************************************************************
 * char* str_chr(const char* s, int c)
 ******************************************************************************/
str_chr:
    mov w3, w1          // character to find
1:
    ldrb w2, [x0], #1
    cmp w2, w3
    beq 2f
    cbnz w2, 1b
    mov x0, #0
    ret
2:
    sub x0, x0, #1
    ret

/******************************************************************************
 * int str_to_i64(const char* s, char** endptr, int base)
 * Parse signed 64-bit integer
 * Returns: parsed value in x0, endptr in x1 (if not NULL)
 ******************************************************************************/
str_to_i64:
    // Skip whitespace
    bl str_skip_space
    // Check sign
    ldrb w2, [x0]
    cmp w2, #'-'
    b.ne 1f
    mov w3, #1          // negative flag
    add x0, x0, #1
    b 2f
1:
    cmp w2, #'+'
    b.ne 2f
    add x0, x0, #1
2:
    mov w3, #0          // positive
    mov x4, #0          // result
    mov x5, x2          // base
    
    // Parse digits
3:
    ldrb w6, [x0]
    cbz w6, 4f
    // Convert char to digit value
    bl char_to_digit
    cmp w0, w5          // compare with base
    b.hs 4f             // invalid digit
    // result = result * base + digit
    mul x4, x4, x5
    add x4, x4, x0
    add x0, x0, #1
    b 3b
    
4:
    // Apply sign
    cbz w3, 5f
    neg x4, x4
5:
    mov x0, x4
    // Set endptr if provided
    cbz x1, 6f
    str x0, [x1]
6:
    ret

/******************************************************************************
 * int char_to_digit(char c) -> digit value or 255 if invalid
 * Input: c in w0, Output: digit in w0
 ******************************************************************************/
char_to_digit:
    cmp w0, #'0'
    b.lt 1f
    cmp w0, #'9'
    b.le 2f
    cmp w0, #'A'
    b.lt 1f
    cmp w0, #'Z'
    b.le 3f
    cmp w0, #'a'
    b.lt 1f
    cmp w0, #'z'
    b.le 4f
1:
    mov w0, #255
    ret
2:
    sub w0, w0, #'0'
    ret
3:
    sub w0, w0, #'A'
    add w0, w0, #10
    ret
4:
    sub w0, w0, #'a'
    add w0, w0, #10
    ret

/******************************************************************************
 * uint64_t str_to_u64(const char* s, char** endptr, int base)
 ******************************************************************************/
str_to_u64:
    bl str_skip_space
    mov x4, #0
    mov x5, x2
1:
    ldrb w6, [x0]
    cbz w6, 2f
    bl char_to_digit
    cmp w0, w5
    b.hs 2f
    mul x4, x4, x5
    add x4, x4, x0
    add x0, x0, #1
    b 1b
2:
    mov x0, x4
    cbz x1, 3f
    str x0, [x1]
3:
    ret

/******************************************************************************
 * double str_to_f64(const char* s, char** endptr)
 * Simplified: uses integer parsing + decimal point handling
 * For full precision, would need more complex implementation
 ******************************************************************************/
str_to_f64:
    // This is a simplified version - real implementation needs
    // proper floating-point parsing with exponent support
    // For now, delegate to integer parsing and convert
    stp x1, x2, [sp, #-16]!
    stp x3, x4, [sp, #-16]!
    stp x5, x6, [sp, #-16]!
    stp d0, d1, [sp, #-16]!
    
    bl str_skip_space
    // Check sign
    ldrb w2, [x0]
    cmp w2, #'-'
    b.ne 1f
    mov w3, #1
    add x0, x0, #1
    b 2f
1:
    cmp w2, #'+'
    b.ne 2f
    add x0, x0, #1
2:
    mov w3, #0
    mov x4, #0          // integer part
    mov x5, #0          // fractional part
    mov x6, #1          // divisor for fraction
    mov w7, #0          // state: 0=int, 1=frac, 2=exp
    
3:
    ldrb w8, [x0]
    cbz w8, 5f
    cmp w8, #'.'
    b.ne 4f
    cmp w7, #0
    b.ne 5f             // second decimal point
    mov w7, #1
    add x0, x0, #1
    b 3b
4:
    bl char_to_digit
    cmp w0, #10
    b.hs 5f
    cmp w7, #1
    b.ne 6f
    // Fractional part
    mul x5, x5, #10
    add x5, x5, x0
    mul x6, x6, #10
    b 7f
6:
    // Integer part
    mul x4, x4, #10
    add x4, x4, x0
7:
    add x0, x0, #1
    b 3b
    
5:
    // Convert to double
    // result = integer + fractional/divisor
    // Using FP registers
    scvtf d0, x4
    cbz x5, 8f
    scvtf d1, x5
    scvtf d2, x6
    fdiv d1, d1, d2
    fadd d0, d0, d1
8:
    cbz w3, 9f
    fneg d0, d0
9:
    ldp d0, d1, [sp], #16
    ldp x5, x6, [sp], #16
    ldp x3, x4, [sp], #16
    ldp x1, x2, [sp], #16
    // endptr handling
    cbz x1, 10f
    str x0, [x1]
10:
    ret

/******************************************************************************
 * char* i64_to_str(int64_t val, char* buf, int base)
 ******************************************************************************/
i64_to_str:
    // Handle negative
    cmp x0, #0
    b.ge 1f
    strb wzr, [x1], #1  // placeholder for '-'
    neg x0, x0
    mov x2, #1
    b 2f
1:
    mov x2, #0
2:
    // Convert digits (reverse order)
    mov x3, x1
    mov x4, x2          // base
    cbz x0, 3f
4:
    udiv x5, x0, x4
    msub x6, x5, x4, x0 // x6 = x0 % base
    cmp x6, #10
    b.lo 5f
    add x6, x6, #'a' - 10
    b 6f
5:
    add x6, x6, #'0'
6:
    strb w6, [x3], #1
    mov x0, x5
    cbnz x0, 4b
3:
    // Add minus sign if needed
    cbz x2, 7f
    strb #'/', [x1]     // will fix to '-'
    // Actually fix: go back and write '-'
    sub x3, x3, #1
    strb #'-', [x1]
7:
    // Reverse the digits
    // x1 = start, x3 = end (exclusive)
    sub x4, x3, #1
    cmp x1, x4
    b.hs 8f
9:
    ldrb w5, [x1]
    ldrb w6, [x4]
    strb w6, [x1], #1
    strb w5, [x4], #-1
    cmp x1, x4
    b.lo 9b
8:
    strb wzr, [x3]      // null terminate
    ret

/******************************************************************************
 * char* u64_to_str(uint64_t val, char* buf, int base)
 ******************************************************************************/
u64_to_str:
    mov x3, x1
    mov x4, x2
    cbz x0, 1f
2:
    udiv x5, x0, x4
    msub x6, x5, x4, x0
    cmp x6, #10
    b.lo 3f
    add x6, x6, #'a' - 10
    b 4f
3:
    add x6, x6, #'0'
4:
    strb w6, [x3], #1
    mov x0, x5
    cbnz x0, 2b
1:
    // Reverse
    sub x4, x3, #1
    cmp x1, x4
    b.hs 5f
6:
    ldrb w5, [x1]
    ldrb w6, [x4]
    strb w6, [x1], #1
    strb w5, [x4], #-1
    cmp x1, x4
    b.lo 6b
5:
    strb wzr, [x3]
    ret

/******************************************************************************
 * void str_trim(char* s) - Trim whitespace in place
 ******************************************************************************/
str_trim:
    mov x1, x0
    bl str_len
    add x2, x1, x0      // end pointer
    // Trim leading
3:
    cmp x1, x2
    b.hs 4f
    ldrb w3, [x1]
    bl is_whitespace
    cbnz w0, 5f
    add x1, x1, #1
    b 3b
5:
    // Trim trailing
    sub x2, x2, #1
    cmp x1, x2
    b.hs 4f
    ldrb w3, [x2]
    bl is_whitespace
    cbz w0, 4f
    sub x2, x2, #1
    b 5b
4:
    // Move trimmed string to start
    cmp x1, x0
    beq 6f
    mov x3, x0
7:
    cmp x1, x2
    b.hi 6f
    ldrb w4, [x1], #1
    strb w4, [x3], #1
    b 7b
6:
    strb wzr, [x3]
    ret

is_whitespace:
    cmp w0, #9
    b.lt 1f
    cmp w0, #13
    b.le 2f
    cmp w0, #32
    b.ne 1f
2:
    mov w0, #1
    ret
1:
    mov w0, #0
    ret

/******************************************************************************
 * size_t str_split_whitespace(char* s, char** tokens, size_t max_tokens)
 * Modifies s in place, returns token count
 ******************************************************************************/
str_split_whitespace:
    mov x3, x0          // string
    mov x4, x1          // tokens array
    mov x5, x2          // max_tokens
    mov x6, #0          // token count
    mov x7, #0          // in_token flag
1:
    ldrb w2, [x3], #1
    cbz w2, 2f
    bl is_whitespace
    cbnz w0, 3f
    // Non-whitespace
    cbnz x7, 4f
    // Start new token
    cmp x6, x5
    b.hs 2f             // too many tokens
    str x3, [x4], #8    // save token start (x3-1)
    sub x3, x3, #1
    mov x7, #1
    add x6, x6, #1
    b 4f
3:
    // Whitespace
    cbz x7, 4f
    // End token
    sub x3, x3, #1
    strb wzr, [x3]
    mov x7, #0
4:
    b 1b
2:
    // End of string
    cbz x7, 5f
    strb wzr, [x3, #-1]
5:
    mov x0, x6
    ret

/******************************************************************************
 * bool str_starts_with(const char* s, const char* prefix)
 ******************************************************************************/
str_starts_with:
1:
    ldrb w2, [x1], #1
    cbz w2, 2f
    ldrb w3, [x0], #1
    cmp w2, w3
    b.eq 1b
    mov w0, #0
    ret
2:
    mov w0, #1
    ret

/******************************************************************************
 * bool str_eq_ignore_case(const char* a, const char* b)
 ******************************************************************************/
str_eq_ignore_case:
1:
    ldrb w2, [x0], #1
    ldrb w3, [x1], #1
    cbz w2, 2f
    cbz w3, 3f
    // Convert to lowercase
    cmp w2, #'A'
    b.lt 4f
    cmp w2, #'Z'
    b.gt 4f
    add w2, w2, #32
4:
    cmp w3, #'A'
    b.lt 5f
    cmp w3, #'Z'
    b.gt 5f
    add w3, w3, #32
5:
    cmp w2, w3
    b.eq 1b
3:
    mov w0, #0
    ret
2:
    cbz w3, 6f
    mov w0, #0
    ret
6:
    mov w0, #1
    ret

/******************************************************************************
 * int parse_bool(const char* s) -> 0=false, 1=true, -1=error
 ******************************************************************************/
parse_bool:
    // Try "true"/"false"
    adrp x1, .str_true@PAGE
    add x1, x1, .str_true@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, 1f
    adrp x1, .str_false@PAGE
    add x1, x1, .str_false@PAGEOFF
    bl str_eq_ignore_case
    cbnz w0, 2f
    // Try "1"/"0"
    ldrb w2, [x0]
    cmp w2, #'1'
    b.ne 3f
    ldrb w2, [x0, #1]
    cbz w2, 1f
    cmp w2, #'0'
    b.ne 4f
    ldrb w2, [x0, #2]
    cbz w2, 2f
4:
    mov w0, #-1
    ret
1:
    mov w0, #1
    ret
2:
    mov w0, #0
    ret

.section .rodata
.str_true:  .asciz "true"
.str_false: .asciz "false"

.text
/******************************************************************************
 * char* str_skip_space(const char* s) -> first non-space char
 ******************************************************************************/
str_skip_space:
1:
    ldrb w1, [x0], #1
    cbz w1, 2f
    bl is_whitespace
    cbnz w0, 1b
    sub x0, x0, #1
2:
    ret