ENTRY(_start)

SECTIONS {
    . = 0x0;
    .text : {
        *(.text.head)
        *(.text*)
    }
    .rodata : ALIGN(8) {
        *(.rodata*)
    }
    .data : ALIGN(8) {
        *(.data*)
    }
    .bss : ALIGN(8) {
        *(.bss*)
        *(COMMON)
    }
    /DISCARD/ : {
        *(.comment)
        *(.note*)
        *(.eh_frame*)
    }
}
