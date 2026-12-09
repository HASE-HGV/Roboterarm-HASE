/*
 * ARM64 Assembly GPIO Control for Raspberry Pi 4B
 * Rootless via /dev/gpiomem (character device)
 * Also supports direct memory mapping if /dev/gpiomem unavailable
 */

.section .rodata
.gpiomem_path:  .asciz "/dev/gpiomem"
.gpio_mem_path: .asciz "/dev/mem"
.GPIO_BASE_PHYS: .quad 0xFE200000
.GPIO_BLOCK_SIZE: .quad 4096

// GPIO register offsets (from base)
.GPFSEL0: .equ 0x00
.GPFSEL1: .equ 0x04
.GPFSEL2: .equ 0x08
.GPFSEL3: .equ 0x0C
.GPFSEL4: .equ 0x10
.GPFSEL5: .equ 0x14
.GPSET0:  .equ 0x1C
.GPSET1:  .equ 0x20
.GPCLR0:  .equ 0x28
.GPCLR1:  .equ 0x2C
.GPLEV0:  .equ 0x34
.GPLEV1:  .equ 0x38
.GPEDS0:  .equ 0x40
.GPREN0:  .equ 0x4C
.GPFEN0:  .equ 0x58
.GPHEN0:  .equ 0x64
.GPLEN0:  .equ 0x6C
.GPAREN0: .equ 0x74
.GPAFEN0: .equ 0x7C
.GPPUD:   .equ 0x94
.GPPUDCLK0: .equ 0x98
.GPPUDCLK1: .equ 0x9C

// Function select values
.FUNC_IN:  .equ 0
.FUNC_OUT: .equ 1
.FUNC_ALT0: .equ 4
.FUNC_ALT1: .equ 5
.FUNC_ALT2: .equ 6
.FUNC_ALT3: .equ 7
.FUNC_ALT4: .equ 3
.FUNC_ALT5: .equ 2

// Pull-up/down
.PUD_OFF: .equ 0
.PUD_DOWN: .equ 1
.PUD_UP: .equ 2

.text
.global gpio_init
.global gpio_cleanup
.global gpio_set_func
.global gpio_get_func
.global gpio_write
.global gpio_read
.global gpio_set_pull
.global gpio_pulse_high
.global gpio_pulse_low
.global gpio_delay_us
.global gpio_delay_ns
.global gpio_setup_stepper_pins
.global gpio_step_pulse

// Cached state
.bss
.align 8
gpio_fd:        .skip 8       // file descriptor for /dev/gpiomem or /dev/mem
gpio_base:      .skip 8       // mapped base address
gpio_map_size:  .skip 8       // mmap size
gpio_use_mem:   .skip 8       // 1 if using /dev/mem (needs root), 0 for /dev/gpiomem

.text

/******************************************************************************
 * int gpio_init(void)
 * Initialize GPIO - open /dev/gpiomem (rootless) or /dev/mem (root)
 * Returns: 0=success, -1=error
 ******************************************************************************/
gpio_init:
    stp x29, x30, [sp, #-16]!
    stp x19, x20, [sp, #-16]!
    
    // Try /dev/gpiomem first (rootless, recommended)
    adrp x0, .gpiomem_path@PAGE
    add x0, x0, .gpiomem_path@PAGEOFF
    mov x1, #2    // O_RDWR
    bl sys_open
    cmp x0, #0
    b.ge .got_fd
    
    // Fallback: /dev/mem (requires root)
    adrp x0, .gpio_mem_path@PAGE
    add x0, x0, .gpio_mem_path@PAGEOFF
    mov x1, #2    // O_RDWR
    bl sys_open
    cmp x0, #0
    b.lt .err
    
    // Using /dev/mem - need to map at GPIO_BASE_PHYS
    mov x19, #1   // use_mem = true
    b .mmap_gpio
    
.got_fd:
    mov x19, #0   // use_mem = false
    mov x20, x0   // fd
    
    // mmap 4KB block
    // /dev/gpiomem maps GPIO at offset 0
    mov x0, #0
    adrp x1, .GPIO_BLOCK_SIZE@PAGE
    ldr x1, [x1, .GPIO_BLOCK_SIZE@PAGEOFF]
    mov x2, #3    // PROT_READ | PROT_WRITE
    mov x3, #1    // MAP_SHARED
    mov x4, x20
    mov x5, #0
    bl sys_mmap
    cmp x0, #-1
    beq .err_mmap
    
    mov x21, x0   // base address
    b .store_state
    
.mmap_gpio:
    // Map /dev/mem at GPIO physical address
    mov x0, #0
    adrp x1, .GPIO_BLOCK_SIZE@PAGE
    ldr x1, [x1, .GPIO_BLOCK_SIZE@PAGEOFF]
    mov x2, #3
    mov x3, #1
    mov x4, x20
    adrp x5, .GPIO_BASE_PHYS@PAGE
    ldr x5, [x5, .GPIO_BASE_PHYS@PAGEOFF]
    bl sys_mmap
    cmp x0, #-1
    beq .err_mmap
    
    mov x21, x0
    
.store_state:
    // Save state
    adrp x0, gpio_fd@PAGE
    str x20, [x0, gpio_fd@PAGEOFF]
    
    adrp x0, gpio_base@PAGE
    str x21, [x0, gpio_base@PAGEOFF]
    
    adrp x1, .GPIO_BLOCK_SIZE@PAGE
    ldr x1, [x1, .GPIO_BLOCK_SIZE@PAGEOFF]
    adrp x0, gpio_map_size@PAGE
    str x1, [x0, gpio_map_size@PAGEOFF]
    
    adrp x0, gpio_use_mem@PAGE
    str x19, [x0, gpio_use_mem@PAGEOFF]
    
    mov w0, #0
    b .done
    
.err_mmap:
    mov x0, x20
    bl sys_close
.err:
    mov w0, #-1
.done:
    ldp x19, x20, [sp], #16
    ldp x29, x30, [sp], #16
    ret

/******************************************************************************
 * void gpio_cleanup(void)
 ******************************************************************************/
gpio_cleanup:
    adrp x0, gpio_base@PAGE
    ldr x0, [x0, gpio_base@PAGEOFF]
    cbz x0, .done
    
    adrp x1, gpio_map_size@PAGE
    ldr x1, [x1, gpio_map_size@PAGEOFF]
    mov x0, x0
    bl sys_munmap
    
    adrp x0, gpio_fd@PAGE
    ldr x0, [x0, gpio_fd@PAGEOFF]
    bl sys_close
    
    adrp x0, gpio_base@PAGE
    str xzr, [x0, gpio_base@PAGEOFF]
.done:
    ret

/******************************************************************************
 * void* gpio_get_reg(uint32_t offset)
 * Get register address from cached base
 ******************************************************************************/
gpio_get_reg:
    // x0 = offset
    adrp x1, gpio_base@PAGE
    ldr x1, [x1, gpio_base@PAGEOFF]
    add x0, x1, x0
    ret

/******************************************************************************
 * void gpio_set_func(uint32_t pin, uint32_t func)
 * func: 0=in, 1=out, 4-7=alt
 ******************************************************************************/
gpio_set_func:
    // w0=pin, w1=func
    stp x1, x2, [sp, #-16]!
    
    // GPFSEL register = pin / 10, bit = (pin % 10) * 3
    udiv x2, x0, #10
    msub x3, x2, #10, x0
    lsl x3, x3, #3
    
    // Get register address
    mov x0, x2
    lsl x0, x0, #2  // * 4
    bl gpio_get_reg
    
    // Read-modify-write
    ldr w1, [x0]
    mov w2, #0b111
    lsl w2, w2, w3
    bic w1, w1, w2
    lsl w2, w1, w3  // wait, w1 is func
    lsl w2, w1, w3
    orr w1, w1, w2
    str w1, [x0]
    dmb sy
    
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * uint32_t gpio_get_func(uint32_t pin)
 ******************************************************************************/
gpio_get_func:
    udiv x1, x0, #10
    msub x2, x1, #10, x0
    lsl x2, x2, #3
    mov x0, x1
    lsl x0, x0, #2
    bl gpio_get_reg
    ldr w0, [x0]
    lsr w0, w0, w2
    and w0, w0, #0b111
    ret

/******************************************************************************
 * void gpio_write(uint32_t pin, uint32_t value)
 * value: 0=low, 1=high
 ******************************************************************************/
gpio_write:
    // w0=pin, w1=value
    stp x1, x2, [sp, #-16]!
    
    // GPSET/GPCLR register
    cmp w0, #32
    b.lt .low_reg
    // High bank
    sub w0, w0, #32
    cbz w1, .clr_high
    mov x1, #.GPSET1
    b .do_write
.clr_high:
    mov x1, #.GPCLR1
    b .do_write
.low_reg:
    // Low bank
    cbz w1, .clr_low
    mov x1, #.GPSET0
    b .do_write
.clr_low:
    mov x1, #.GPCLR0
.do_write:
    bl gpio_get_reg
    mov w2, #1
    lsl w2, w2, w0
    str w2, [x0]
    dmb sy
    
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * uint32_t gpio_read(uint32_t pin)
 ******************************************************************************/
gpio_read:
    cmp w0, #32
    b.lt .low
    sub w0, w0, #32
    mov x1, #.GPLEV1
    b .do_read
.low:
    mov x1, #.GPLEV0
.do_read:
    bl gpio_get_reg
    ldr w1, [x0]
    lsr w0, w1, w0
    and w0, w0, #1
    ret

/******************************************************************************
 * void gpio_set_pull(uint32_t pin, uint32_t pud)
 * Legacy GPPUD/GPPUDCLK method (works on all Pi models)
 ******************************************************************************/
gpio_set_pull:
    stp x1, x2, [sp, #-16]!
    stp x3, x4, [sp, #-16]!
    
    bl gpio_get_reg  // get base
    mov x2, x0
    
    // 1. Write GPPUD
    str w1, [x2, #.GPPUD]
    
    // 2. Wait 150 cycles
    mov w3, #150
1:  subs w3, w3, #1
    b.ne 1b
    
    // 3. Write GPPUDCLK
    cmp w0, #32
    b.lt .clk0
    sub w0, w0, #32
    mov w3, #1
    lsl w3, w3, w0
    str w3, [x2, #.GPPUDCLK1]
    b .wait2
.clk0:
    mov w3, #1
    lsl w3, w3, w0
    str w3, [x2, #.GPPUDCLK0]
.wait2:
    // 4. Wait 150 cycles
    mov w3, #150
2:  subs w3, w3, #1
    b.ne 2b
    
    // 5. Clear
    str wzr, [x2, #.GPPUD]
    str wzr, [x2, #.GPPUDCLK0]
    str wzr, [x2, #.GPPUDCLK1]
    dmb sy
    
    ldp x3, x4, [sp], #16
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void gpio_pulse_high(uint32_t pin)
 * Fast step pulse - single register write
 ******************************************************************************/
gpio_pulse_high:
    stp x1, x2, [sp, #-16]!
    cmp w0, #32
    b.lt .low
    sub w0, w0, #32
    mov x1, #.GPSET1
    b .do_pulse
.low:
    mov x1, #.GPSET0
.do_pulse:
    bl gpio_get_reg
    mov w2, #1
    lsl w2, w2, w0
    str w2, [x0]
    // No dmb for speed - caller handles if needed
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void gpio_pulse_low(uint32_t pin)
 ******************************************************************************/
gpio_pulse_low:
    stp x1, x2, [sp, #-16]!
    cmp w0, #32
    b.lt .low
    sub w0, w0, #32
    mov x1, #.GPCLR1
    b .do_pulse
.low:
    mov x1, #.GPCLR0
.do_pulse:
    bl gpio_get_reg
    mov w2, #1
    lsl w2, w2, w0
    str w2, [x0]
    ldp x1, x2, [sp], #16
    ret

/******************************************************************************
 * void gpio_delay_us(uint64_t us)
 * Busy-wait using system counter (CNTVCT_EL0)
 ******************************************************************************/
gpio_delay_us:
    mrs x1, cntvct_el0
    mrs x2, cntfrq_el0
    // ticks = us * freq / 1_000_000
    udiv x2, x2, #1000000
    mul x0, x0, x2
    add x0, x0, x1
1:  mrs x1, cntvct_el0
    cmp x1, x0
    b.lo 1b
    ret

/******************************************************************************
 * void gpio_delay_ns(uint64_t ns)
 ******************************************************************************/
gpio_delay_ns:
    mrs x1, cntvct_el0
    mrs x2, cntfrq_el0
    // ticks = ns * freq / 1_000_000_000
    // Use 128-bit multiply
    umull x3, x4, x0, x2
    // divide by 1e9 (approximate)
    mov x5, #1000000000
    udiv x3, x3, x5
    add x0, x1, x3
1:  mrs x1, cntvct_el0
    cmp x1, x0
    b.lo 1b
    ret

/******************************************************************************
 * void gpio_setup_stepper_pins(uint8_t step_pin, uint8_t dir_pin)
 ******************************************************************************/
gpio_setup_stepper_pins:
    stp x0, x1, [sp, #-16]!
    mov w1, #1  // FUNC_OUT
    bl gpio_set_func
    ldr w0, [sp], #16  // dir_pin
    bl gpio_set_func
    // Initialize low
    ldr w0, [sp, #-16]
    mov w1, #0
    bl gpio_write
    ldr w0, [sp, #8]
    bl gpio_write
    ret

/******************************************************************************
 * void gpio_step_pulse(uint8_t step_pin, uint8_t dir_pin, 
 *                      uint32_t dir_value, uint64_t pulse_us)
 ******************************************************************************/
gpio_step_pulse:
    stp x0, x1, [sp, #-16]!
    stp x2, x3, [sp, #-16]!
    
    // Set direction
    mov w0, w1      // dir_pin
    mov w1, w2      // dir_value
    bl gpio_write
    
    // Pulse high
    ldr w0, [sp, #16]
    mov w1, #1
    bl gpio_write
    
    // Delay
    ldr x0, [sp, #24]
    bl gpio_delay_us
    
    // Pulse low
    ldr w0, [sp, #16]
    mov w1, #0
    bl gpio_write
    
    // Inter-pulse delay
    ldr x0, [sp, #24]
    bl gpio_delay_us
    
    ldp x2, x3, [sp], #16
    ldp x0, x1, [sp], #16
    ret