.intel_syntax noprefix
.global _start
_start:
    call answer
    mov edi,eax
    mov eax,60
    syscall
