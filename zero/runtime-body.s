# Runtime primitives shared by the seed and native programs.
.section .rodata
prefix: .asciz "zero: "
line_s: .asciz "line "
colon:  .asciz ": "
lf:     .asciz "\n"
.section .text
# mmap anonymous private read/write memory of rdi bytes.
bad_memory:
    call fatal
    .asciz "out of memory"
map_memory:
    mov rsi, rdi
    xor edi, edi
    mov edx, 3
    mov r10d, 0x22
    or r8, -1
    xor r9d, r9d
    mov eax, SYS_mmap
    syscall
    test rax, rax
    js bad_memory
    ret

# Read through EOF, including pipes and non-seekable input.
bad_io:
    call fatal
    .asciz "source I/O failed"
read_source:
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13d, 4096
    mov rdi, r13
    call map_memory
    mov r14, rax
    xor r15d, r15d
.Lread:
    mov rdx, r13
    sub rdx, r15
    jz .Lgrow
    mov rdi, r12
    lea rsi, [r14+r15]
    xor eax, eax    # SYS_read
    syscall
    cmp rax, -4    # EINTR
    je .Lread
    test rax, rax
    js bad_io
    jz .Lread_done
    add r15, rax
    jmp .Lread
.Lgrow:
    mov rdi, r14
    mov rsi, r13
    add r13, r13
    jo bad_memory
    mov rdx, r13
    mov r10d, 1    # MREMAP_MAYMOVE
    mov eax, SYS_mremap
    syscall
    test rax, rax
    js bad_memory
    mov r14, rax
    jmp .Lread
.Lread_done:
    mov [rbx+cursor], r14
    add r14, r15
    mov [rbx+source_end], r14
    pop r15
    pop r14
    pop r13
    pop r12
    ret

# Zero-initialized monotonic storage for syntax, names, and bindings.
arena_alloc:
    push r12
    push r13
    lea r12, [rdi+7]
    and r12, -8
    mov rax, [rbx+arena_cursor]
    mov rdx, [rbx+arena_end]
    sub rdx, rax
    cmp rdx, r12
    jae .Lar_take
    mov r13d, 65536
    cmp r12, r13
    cmova r13, r12
    mov rdi, r13
    call map_memory
    add r13, rax
    mov [rbx+arena_end], r13
.Lar_take:
    lea rdx, [rax+r12]
    mov [rbx+arena_cursor], rdx
    pop r13
    pop r12
    ret

op_add:
    lea rax, [rdi+rsi]
    ret
op_sub:
    mov rax, rdi
    sub rax, rsi
    ret
op_equal:
    xor eax, eax
    cmp rdi, rsi
    sete al
    ret
op_less:
    xor eax, eax
    cmp rdi, rsi
    setl al
    ret

op_offset:
    lea rax, [rdi+rsi*8]
    ret
op_load:
    mov rax, [rdi]
    ret
op_store:
    mov [rdi], rsi
    mov rax, rsi
    ret
op_byte:
    movzx eax, byte ptr [rdi+rsi]
    ret

op_store8:
    mov [rdi], sil
    movzx eax, sil
    ret
op_mul:
    mov rax, rdi
    imul rax, rsi
    ret
op_udiv:
    test rsi, rsi
    jz bad_divisor
    mov rax, rdi
    xor edx, edx
    div rsi
    ret
bad_divisor:
    call fatal
    .asciz "division by zero"
op_and:
    mov rax, rdi
    and rax, rsi
    ret
op_or:
    mov rax, rdi
    or rax, rsi
    ret
op_xor:
    mov rax, rdi
    xor rax, rsi
    ret
op_shl:
    mov rax, rdi
    mov rcx, rsi
    shl rax, cl
    ret
op_shr:
    mov rax, rdi
    mov rcx, rsi
    shr rax, cl
    ret
op_sar:
    mov rax, rdi
    mov rcx, rsi
    sar rax, cl
    ret

op_argc:
    mov rax, [rbx+program_argc]
    ret

# Borrow the NUL-terminated argument from the initial process stack.
bad_arg:
    call fatal
    .asciz "argument index out of bounds"
op_argv:
    cmp rdi, [rbx+program_argc]
    jae bad_arg
    mov rax, [rbx+program_argv]
    mov rax, [rax+rdi*8]
    ret

# Both execution modes push the word arguments in reverse declaration order.
# Zero-fill unused register slots and save the exact incoming stack alignment.
enter_asm:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop r8
    pop r9
    mov rsp, rbp
    and rsp, -16
    call rax
    leave
    ret

# Format signed rdi as decimal. Return slice rsi, rdx.
decimal:
    lea rsi, [rbx+num_last]
    mov rax, rdi
    test rax, rax
    jns .Ldecimal_magnitude
    neg rax    # unsigned magnitude also handles INT64_MIN
.Ldecimal_magnitude:
    mov r8d, 10
.Ldecimal_loop:
    xor edx, edx
    div r8
    add dl, 48
    dec rsi
    mov [rsi], dl
    test rax, rax
    jnz .Ldecimal_loop
    test rdi, rdi
    jns .Ldecimal_done
    dec rsi
    mov byte ptr [rsi], 45
.Ldecimal_done:
    lea rdx, [rbx+num_last]
    sub rdx, rsi
    ret
write_string:
    xor edx, edx
.Lstrlen:
    cmp byte ptr [rsi+rdx], 0
    je write_bytes
    inc rdx
    jmp .Lstrlen
write_bytes:
    test rdx, rdx
    jz .Lwritten
    mov eax, SYS_write
    syscall
    cmp rax, -4
    je write_bytes
    test rax, rax
    jle .Lwrite_failed
    add rsi, rax
    sub rdx, rax
    jmp write_bytes
.Lwritten:
    ret
.Lwrite_failed:
    mov edi, 1
    jmp exit_process


stderr_string:
    mov edi, 2
    jmp write_string

fatal:
    pop r12    # return address points to the message
    lea rsi, [rip+prefix]
    call stderr_string
    mov rdi, [rbx+error_line]
    test rdi, rdi
    jz .Lmessage
    lea rsi, [rip+line_s]
    call stderr_string
    mov rdi, [rbx+error_line]
    call decimal
    mov edi, 2
    call write_bytes
    lea rsi, [rip+colon]
    call stderr_string
.Lmessage:
    mov rsi, r12
    call stderr_string
    lea rsi, [rip+lf]
    call stderr_string
    mov edi, 1
exit_process:
    mov eax, SYS_exit
    syscall
