ENTRY(_start)
MEMORY {
    rom (rx)  : ORIGIN = 0x00000000, LENGTH = 1M
    ram (rwx) : ORIGIN = 0x40000000, LENGTH = 1M
}
SECTIONS {
    .text : {
        KEEP(*(.vectors))
        *(.text .text.*)
        *(.rodata .rodata.*)
    } > rom
    .ARM.extab : { *(.ARM.extab*) } > rom
    .ARM.exidx : { *(.ARM.exidx*) } > rom

    .data : ALIGN(4) {
        __po_roots_start = .;
        __data_start = .;
        *(.data .data.*)
        . = ALIGN(4);
        __data_end = .;
    } > ram AT > rom
    __data_load = LOADADDR(.data);
    __data_size = SIZEOF(.data);

    .bss (NOLOAD) : ALIGN(4) {
        __bss_start = .;
        *(.bss .bss.* COMMON)
        . = ALIGN(4);
        __po_roots_end = .;
    } > ram

    .work (NOLOAD) : ALIGN(16) {
        *(.work)
        . = ALIGN(4);
        __bss_end = .;
    } > ram

    __bss_size = __bss_end - __bss_start;
    __ocg_stack_top = ORIGIN(ram) + LENGTH(ram);
    __ocg_stack_bottom = __ocg_stack_top - 64K;
    ASSERT(__bss_end <= __ocg_stack_bottom, "RAM overlaps Cortex-M0 stack")
}
