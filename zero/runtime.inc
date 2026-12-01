.intel_syntax noprefix
.global _start
.include "runtime-layout.s"

# rbx holds the runtime state base. Calls preserve r12-r15. Expressions return one word in rax.
.macro frame bytes=0, saved=4
    push r12
    .if \saved >= 2
        push r13
    .endif
    .if \saved >= 3
        push r14
    .endif
    .if \saved >= 4
        push r15
    .endif
    .if \bytes
        sub rsp, \bytes
    .endif
.endm
.macro done bytes=0, saved=4
    .if \bytes
        add rsp, \bytes
    .endif
    .if \saved >= 4
        pop r15
    .endif
    .if \saved >= 3
        pop r14
    .endif
    .if \saved >= 2
        pop r13
    .endif
    pop r12
    ret
.endm
.macro addr reg, sym
    lea \reg, [rip + \sym]
.endm
.macro error message
    call fatal
    .asciz "\message"
.endm

# Interpreter-specific state follows the common fields.
.set state_offset, runtime_end
.macro state_slot name, size=8
    .set \name, state_offset
    .set state_offset, state_offset + \size
.endm

.macro asm_frame
    push rbp
    mov rbp, rsp
    .rept 6
        push 0
    .endr
.endm

.include "runtime-body.s"
.section .note.GNU-stack,"",@progbits
