ENTRY(_start)
SECTIONS {
    . = 0;
    .text : { KEEP(*(.vectors)) *(.text.start) *(.text*) *(.rodata*) }
    /DISCARD/ : { *(.ARM.exidx*) *(.ARM.extab*) }
    ASSERT(SIZEOF(.text) <= 4096, "Thumbulator IPL exceeds 4 KiB")
}
