.intel_syntax noprefix
.global _start
.global zero_slots
_start:
    # Fill the next call frame so stale upper bytes are visible.
    sub rsp,4096
    mov rdi,rsp
    mov rax,-1
    mov ecx,512
    rep stosq
    add rsp,4096
    call answer
    mov edi,eax
    mov eax,60
    syscall

zero_slots:
    # Inspect the entire register and stack slots for the zero arguments.
    mov rax,[rsp+8]
    or rax,[rsp+24]
    or rax,rsi
    setne al
    movzx eax,al
    ret
