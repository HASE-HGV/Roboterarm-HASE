/*
 * ARM64 Assembly Signal Handling
 * SIGINT (Ctrl+C) handler for graceful shutdown
 */

.section .rodata
.sigint:         .equ 2
.sigterm:        .equ 15
.sa_handler:     .equ 0
.sa_flags:       .equ 8
.sa_mask:        .equ 16
.sa_size:        .equ 136  // sizeof(struct sigaction)

.text
.global signal_init
.global signal_handler
.global signal_wait

// Global stop flag (shared with motion.s)
.extern motion_terminate

.signal_init:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    
    // Setup SIGINT handler
    // struct sigaction sa = {0}
    sub sp, sp, #sa_size
    mov x19, sp
    
    // sa_handler = signal_handler
    adrp x0, signal_handler@PAGE
    add x0, x0, signal_handler@PAGEOFF
    str x0, [x19, #sa_handler]
    
    // sa_flags = SA_RESTART
    mov x0, #0x10000000  // SA_RESTART
    str x0, [x19, #sa_flags]
    
    // sa_mask = empty (already zeroed)
    
    // sigaction(SIGINT, &sa, NULL)
    mov x0, #SIGINT
    mov x1, x19
    mov x2, #0
    mov x8, #134  // rt_sigaction
    svc #0
    
    // Setup SIGTERM handler
    mov x0, #SIGTERM
    mov x1, x19
    mov x2, #0
    mov x8, #134
    svc #0
    
    add sp, sp, #sa_size
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

.signal_handler:
    // Signal handler - set terminate flag
    adrp x0, motion_terminate@PAGE
    mov w1, #1
    str w1, [x0, motion_terminate@PAGEOFF]
    ret

.signal_wait:
    // Wait for signal (used by main thread)
    // Could use sigwaitinfo or pause
    mov x8, #34  // pause
    svc #0
    ret