.intel_syntax noprefix
.global _start
.text
_start:
    call answer
    mov rdi,rax
    mov eax,60
    syscall
