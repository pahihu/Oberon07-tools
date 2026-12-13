ENTRY(o7_real_entry)
SECTIONS {
    .text 0 : {
        KEEP(*(.text.entry))
        *(.text .text.* .rodata .rodata.*)
        . = ALIGN(4);
    }
    /DISCARD/ : { *(.ARM.exidx* .ARM.extab*) }
}
