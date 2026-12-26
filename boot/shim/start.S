.section .text.head, "ax"
.global _start

/* Standard 64-byte ARM64 Linux Image header */
_head:
    b       _start                  /* code0: branch to entry */
    .word   0                       /* code1 */
    .quad   0                       /* text_offset */
    .quad   0x04800000              /* image_size = 72 MiB (2MB shim+dtb + 46MB kernel + 24MB initramfs) */
    .quad   0x000000000000000a      /* flags: LE, 4K pages, place anywhere 2MB aligned */
    .quad   0                       /* res2 */
    .quad   0                       /* res3 */
    .quad   0                       /* res4 */
    .ascii  "ARM\x64"               /* magic */
    .word   0                       /* res5 (no PE header) */

.section .text, "ax"
_start:
    /* x0 = physical address of ABL DTB */
    mov     x19, x0

    /* Get our runtime load base address (PC-relative) */
    adr     x20, _head

    /* Set stack pointer to base + 0x20000 (top of 64KB stack, 16-byte aligned) */
    mov     x1, #0x20000
    add     sp, x20, x1

    /* Call shim_main(abl_fdt = x19, base_addr = x20) -> returns new DTB ptr in x0 */
    mov     x0, x19
    mov     x1, x20
    bl      shim_main

    /* Save patched DTB pointer in x19 */
    mov     x19, x0

    /* Memory & instruction barriers before jumping to real Linux Image */
    dsb     sy
    ic      iallu
    dsb     nsh
    isb

    /* Jump to real Linux Image at base + 0x200000 with x0 = patched DTB, x1=x2=x3=0 */
    mov     x0, x19
    mov     x1, xzr
    mov     x2, xzr
    mov     x3, xzr
    mov     x4, #0x200000
    add     x4, x20, x4
    br      x4
