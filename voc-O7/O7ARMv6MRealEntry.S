.syntax unified
.thumb
.section .text.entry, "ax"
.balign 4
.global o7_real_entry
.type o7_real_entry, %function
.thumb_func
o7_real_entry:
    @ Oberon keeps its static base in r3 and uses word-aligned frames.
    push {r3, r4, lr}
    mov r4, sp
    mov r3, sp
    lsrs r3, r3, #3
    lsls r3, r3, #3
    mov sp, r3
    bl o7_real
    mov sp, r4
    pop {r3, r4, pc}
.size o7_real_entry, .-o7_real_entry
.section .note.GNU-stack, "", %progbits
