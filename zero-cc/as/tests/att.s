.globl _start
.text
_start:
    movq $6, %rax
1:  subq $1, %rax
    jne 1b
    leaq constant(%rip), %rsi
    movzbl (%rsi), %edi
    movl $60, %eax
    syscall
.size _start, .-_start
.section .rodata
.macro emit_byte value, enabled=1
    .if \enabled
        .byte \value
    .endif
.endm
constant:
    emit_byte 99, 0
    emit_byte 42
.type _start,@function
