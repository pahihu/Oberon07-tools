.syntax unified
.cpu cortex-m0
.thumb

.section .vectors, "a", %progbits
.word __ocg_stack_top
.word _start
.rept 14
.word fault
.endr

.text
.global _start
.thumb_func
_start:
    ldr r0, =__data_start
    ldr r1, =__data_load
    ldr r2, =__data_size
    bl memcpy
    ldr r0, =__bss_start
    movs r1, #0
    ldr r2, =__bss_size
    bl memset
    bl po_boot
    bl main
    ldr r0, =0xF0000000
    str r0, [r0]

.thumb_func
fault:
    bkpt 0
    b fault

/* Preserve callee-saved registers as additional conservative roots. */
.global po_collect
.thumb_func
po_collect:
    push {r4-r7, lr}
    mov r4, r8
    mov r5, r9
    mov r6, r10
    mov r7, r11
    push {r3-r7}
    mov r0, sp
    bl po_mark_sweep
    pop {r3-r7}
    mov r8, r4
    mov r9, r5
    mov r10, r6
    mov r11, r7
    pop {r4-r7, pc}
