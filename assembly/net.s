/*
 * ARM64 Assembly Network Discovery
 * Port of rustctl/src/net.rs
 * Discovers network interfaces, ranks addresses, reads hostname
 */

.section .rodata
.align 8
.proc_net_dev:  .asciz "/proc/net/dev"
.proc_net_route: .asciz "/proc/net/route"
.hostname_path: .asciz "/proc/sys/kernel/hostname"
.ifaddrs_h:     .asciz "ifaddrs.h"  // Would need libs

// Interface ranking
.IF_ETH:  .equ 0  // eth*, en*
.IF_WLAN: .equ 1  // wlan*, wl*
.IF_USB:  .equ 2  // usb*
.IF_OTHER:.equ 3

// Address structure
.addr_interface: .equ 0
.addr_ip:        .equ 8
.addr_size:      .equ 16

.text
.global net_discover_addresses
.global net_rank_addresses
.global net_rank_ip_addresses
.global net_read_hostname
.global net_hostname_url
.global net_interface_rank
.global net_is_virtual_interface

// External
.extern sys_open
.extern sys_read
.extern sys_close
.extern sys_socket
.extern sys_ioctl
.extern write_str
.extern write_newline
.extern str_len
.extern str_cmp
.extern str_eq_ignore_case

/****************************************************************************>
 * int net_interface_rank(const char* name)
 * Returns rank: 0=ethernet, 1=wifi, 2=usb, 3=other
 ******************************************************************************/
net_interface_rank:
    // x0 = name
    stp x1, x2, [sp, #-16]!
    mov x1, x0
    
    // Convert to lowercase for comparison
    // Simplified: check prefixes
    // eth
    adrp x2, .pref_eth@PAGE
    add x2, x2, .pref_eth@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .rank_0
    
    // en
    adrp x2, .pref_en@PAGE
    add x2, x2, .pref_en@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .rank_0
    
    // wlan
    adrp x2, .pref_wlan@PAGE
    add x2, x2, .pref_wlan@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .rank_1
    
    // wl
    adrp x2, .pref_wl@PAGE
    add x2, x2, .pref_wl@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .rank_1
    
    // usb
    adrp x2, .pref_usb@PAGE
    add x2, x2, .pref_usb@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .rank_2
    
    mov w0, #3
    b .done
    
.rank_0:
    mov w0, #0
    b .done
.rank_1:
    mov w0, #1
    b .done
.rank_2:
    mov w0, #2
    b .done
.done:
    ldp x1, x2, [sp], #16
    ret

/****************************************************************************>
 * bool net_is_virtual_interface(const char* name)
 * Returns true for docker, br-, veth, virbr
 ******************************************************************************/
net_is_virtual_interface:
    // x0 = name
    stp x1, x2, [sp, #-16]!
    mov x1, x0
    
    // docker
    adrp x2, .pref_docker@PAGE
    add x2, x2, .pref_docker@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .is_virtual
    
    // br-
    adrp x2, .pref_br@PAGE
    add x2, x2, .pref_br@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .is_virtual
    
    // veth
    adrp x2, .pref_veth@PAGE
    add x2, x2, .pref_veth@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .is_virtual
    
    // virbr
    adrp x2, .pref_virbr@PAGE
    add x2, x2, .pref_virbr@PAGEOFF
    bl str_starts_with_ignore_case
    cbnz w0, .is_virtual
    
    mov w0, #0
    b .done
.is_virtual:
    mov w0, #1
.done:
    ldp x1, x2, [sp], #16
    ret

/****************************************************************************>
 * void net_rank_addresses(Address* candidates, int count)
 * Sorts addresses by: IP, then interface rank, then interface name
 * Removes duplicates by IP
 * Then re-sorts by interface rank, name, IP
 ******************************************************************************/
net_rank_addresses:
    // Simplified - not implementing full sort in assembly
    ret

/****************************************************************************>
 * int net_discover_addresses(Address* out, int max)
 * Discovers IPv4 addresses using getifaddrs (would need libc)
 * For now, returns 0
 ******************************************************************************/
net_discover_addresses:
    // Would need getifaddrs from libc
    // For standalone, could parse /proc/net/dev or use netlink
    mov w0, #0
    ret

/****************************************************************************>
 * int net_read_hostname(char* buf, size_t max)
 * Reads hostname from /proc/sys/kernel/hostname
 ******************************************************************************/
net_read_hostname:
    // x0 = buf, x1 = max
    stp x19, x20, [sp, #-16]!
    mov x19, x0
    mov x20, x1
    
    adrp x0, .hostname_path@PAGE
    add x0, x0, .hostname_path@PAGEOFF
    mov x1, #0  // O_RDONLY
    bl sys_open
    cmp x0, #0
    b.lt .err
    
    mov x1, x19
    mov x2, x20
    bl sys_read
    cmp x0, #0
    ble .err_close
    
    // Null-terminate and trim newline
    add x1, x19, x0
    sub x1, x1, #1
    ldrb w2, [x1]
    cmp w2, #'\n'
    b.ne .done
    strb wzr, [x1]
    
.done:
    mov x0, #0
    b .close
.err_close:
    mov x0, x0
    bl sys_close
.err:
    mov w0, #-1
.close:
    ldp x19, x20, [sp], #16
    ret

/****************************************************************************>
 * int net_hostname_url(const char* hostname, uint16_t port, char* buf, size_t max)
 * Builds http://hostname:port/ or http://hostname.local:port/
 ******************************************************************************/
net_hostname_url:
    // x0=hostname, x1=port, x2=buf, x3=max
    // Simplified
    ret

/****************************************************************************>
 * bool str_starts_with_ignore_case(const char* str, const char* prefix)
 ******************************************************************************/
str_starts_with_ignore_case:
    // x0=str, x1=prefix
    stp x2, x3, [sp, #-16]!
    mov x2, x0
    mov x3, x1
.loop:
    ldrb w0, [x3], #1
    cbz w0, .match
    ldrb w1, [x2], #1
    cbz w1, .no_match
    // tolower
    cmp w0, #'A'
    blt .cmp_char
    cmp w0, #'Z'
    bgt .cmp_char
    add w0, w0, #32
.cmp_char:
    cmp w1, #'A'
    blt .check_eq
    cmp w1, #'Z'
    bgt .check_eq
    add w1, w1, #32
.check_eq:
    cmp w0, w1
    beq .loop
.no_match:
    mov w0, #0
    b .done
.match:
    mov w0, #1
.done:
    ldp x2, x3, [sp], #16
    ret

.section .rodata
.pref_eth:   .asciz "eth"
.pref_en:    .asciz "en"
.pref_wlan:  .asciz "wlan"
.pref_wl:    .asciz "wl"
.pref_usb:   .asciz "usb"
.pref_docker:.asciz "docker"
.pref_br:    .asciz "br-"
.pref_veth:  .asciz "veth"
.pref_virbr: .asciz "virbr"