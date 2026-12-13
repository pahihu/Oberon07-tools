ENTRY(_core_start)
MEMORY {
    ram (rwx) : ORIGIN = 0x40000000, LENGTH = 1M
}
SECTIONS {
    .text : {
        KEEP(*(.core_entry))
        *(.text .text.* .rodata .rodata.*)
    } > ram
    .ARM.extab : { *(.ARM.extab*) } > ram
    .ARM.exidx : { *(.ARM.exidx*) } > ram
    .data : ALIGN(4) {
        __po_roots_start = .;
        *(.data .data.*)
        . = ALIGN(4);
    } > ram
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
    ASSERT(__bss_start - ORIGIN(ram) <= 128K, "Modules.bin exceeds IPL limit")
}
