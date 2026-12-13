.syntax unified
.cpu cortex-m0
.thumb

#ifdef PO_DISK_BOOT
.section .core_entry, "ax", %progbits
.word 0x30434f50  /* POC0 */
.global _core_start
.thumb_func
_core_start:
    b core_start
    nop
    ldr r0, =native_svc
    bx r0
    .ltorg
#ifdef PO_NATIVE_BOOT
    /* Modules.Run entry at 0x40000010. Do not disturb its arguments. */
    .org 16
    ldr r3, =native_run_bridge
    bx r3
    .ltorg
    /* Files.Install entry at 0x40000018. */
    .org 24
    ldr r3, =native_file_io_bridge
    bx r3
    .ltorg
#endif

.text
.thumb_func
core_start:
#else
.section .vectors, "a", %progbits
.word __ocg_stack_top
.word _start
.rept 9
.word fault
.endr
.word native_svc
.rept 4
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
#endif
    ldr r0, =__bss_start
    movs r1, #0
    ldr r2, =__bss_size
    bl memset
    bl po_boot
#ifdef PO_DISK_BOOT
    bl po_core_main
#else
    bl main
#endif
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


/* Enter a native Oberon module with its module table in r6. Preserve
   AAPCS registers across the native ABI before returning to the desktop. */
.global po_native_entry
.thumb_func
po_native_entry:
    push {r3-r7, lr}
    mov r4, r8
    mov r5, r9
    mov r6, r10
    mov r7, r11
    push {r4-r7}
    mov r6, r1
    blx r0
    pop {r4-r7}
    mov r8, r4
    mov r9, r5
    mov r10, r6
    mov r11, r7
    pop {r3-r7, pc}

#ifdef PO_NATIVE_BOOT
/* The native ABI passes the fourth word in r7 and leaves r6 as the
   module table. Align SP for the C loader and preserve the caller's SP. */
.thumb_func
native_run_bridge:
    push {r4, lr}
    mov r4, sp
    mov r3, r4
    lsrs r3, r3, #3
    lsls r3, r3, #3
    mov sp, r3
    mov r3, r7
    bl po_native_run
    mov sp, r4
    pop {r4, pc}

.thumb_func
native_file_io_bridge:
    push {r4, lr}
    mov r4, sp
    mov r3, r4
    lsrs r3, r3, #3
    lsls r3, r3, #3
    mov sp, r3
    bl po_native_file_io
    mov sp, r4
    pop {r4, pc}

.global po_native_io_call
.thumb_func
po_native_io_call:
    push {r3-r7, lr}
    mov r4, r8
    mov r5, r9
    mov r6, r10
    mov r7, r11
    push {r4-r7}
    mov r12, r0
    mov r0, r1
    mov r1, r2
    mov r2, r3
    blx r12
    pop {r4-r7}
    mov r8, r4
    mov r9, r5
    mov r10, r6
    mov r11, r7
    pop {r3-r7, pc}
#endif

/* Forward the hardware exception frame. Generated Oberon procedures may
   leave SP four-byte aligned, so align the temporary C stack separately. */
.thumb_func
native_svc:
    mov r0, sp
    push {r4-r7, lr}
    mov r4, sp
    mov r1, r4
    mov r2, r4
    lsrs r2, r2, #3
    lsls r2, r2, #3
    mov sp, r2
    bl po_native_svc
    mov sp, r4
    pop {r4-r7}
    pop {r0}
    mov lr, r0
    bx lr

/* Executed in Thread mode after an SVC failure has returned. */
.global po_native_resume
.thumb_func
po_native_resume:
    mov r0, sp
    lsrs r0, r0, #3
    lsls r0, r0, #3
    mov sp, r0
    bl po_native_abort
