/*
 * Linker Script for ARM64 Assembly Robot Arm Controller
 * Creates a static Linux executable for Raspberry Pi 4B
 */

ENTRY(_start)

SECTIONS
{
    /* Read-only sections */
    .text : {
        *(.text*)
        *(.rodata*)
    } >text

    /* Read-write sections */
    .data : {
        *(.data*)
    } >data

    /* BSS section */
    .bss : {
        *(.bss*)
        *(COMMON)
    } >data

    /* Stack */
    . = ALIGN(16);
    _stack_top = .;
    . = . + 65536;  /* 64KB stack */
    _stack_bottom = .;
} >data

/* Memory regions for Raspberry Pi 4B (Linux userspace) */
MEMORY
{
    text (rx) : ORIGIN = 0x400000, LENGTH = 16M
    data (rw) : ORIGIN = 0x5000000, LENGTH = 16M
}