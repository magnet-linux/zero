.intel_syntax noprefix
.global answer
.text
answer:
    mov rax,[rip+pointer]
    mov rax,[rax]
    mov [rip+scratch],rax
    mov rax,[rip+scratch]
    ret
.data
.balign 8
pointer: .quad constant
.section .rodata
constant: .quad 42
.bss
.balign 16
scratch: .zero 8
