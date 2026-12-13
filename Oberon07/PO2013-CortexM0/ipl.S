.syntax unified
.cpu cortex-m0
.thumb

.section .vectors, "a", %progbits
.word 0x40100000
.word _start
.rept 9
.word fault
.endr
.word 0x40000009  /* core SVC vector trampoline */
.rept 4
.word fault
.endr

.section .text.start, "ax", %progbits
.global _start
.thumb_func
_start:
    bl po_ipl
.thumb_func
fault:
    bkpt 0
    b fault
