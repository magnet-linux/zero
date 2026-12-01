# Zero interpreter for x86-64 Linux.
.include "runtime.inc"
# N_TEXT is zero for lists, negative for literals, or an interned name ID.
# Checking replaces the name ID at the head of each user call with its function record.
# N_CHILD holds the first child of a list or the value of a literal.
.equ N_TEXT, 0
.equ N_CHILD, 8
.equ N_NEXT, 16
.equ N_LINE, 24
.equ F_NAME, 0
.equ F_NEXT, 8
.equ F_PARAMS, 16
.equ F_BODY, 24
.equ F_CODE, 32
.equ B_NAME, 0
.equ B_NEXT, 8
.equ B_VALUE, 16
.section .rodata
# Interned keywords have consecutive IDs. Operator IDs index the signature table.
.set keyword_id, 0
.macro keyword id, spelling
    .set keyword_id, keyword_id + 1
    .equ \id, keyword_id
    .asciz "\spelling"
.endm
keywords:
    keyword K_MAIN, "main"
    keyword K_DEFUN, "defun"
    keyword K_DEFASM, "defasm"
    keyword K_LET, "let"
    keyword K_DEFER, "defer"
    keyword K_SET, "set"
    keyword K_IF, "if"
    keyword K_WHILE, "while"
    keyword K_DO, "do"
    keyword K_PLUS, "+"
    keyword K_MINUS, "-"
    keyword K_EQ, "="
    keyword K_LESS, "<"
    keyword K_LOAD, "load"
    keyword K_STORE, "store"
    keyword K_OFFSET, "offset"
    keyword K_ARGC, "argc"
    keyword K_ARGV, "argv"
    keyword K_BYTE, "byte"
    keyword K_STORE8, "store8"
    keyword K_MUL, "mul"
    keyword K_UDIV, "udiv"
    keyword K_AND, "and"
    keyword K_OR, "or"
    keyword K_XOR, "xor"
    keyword K_SHL, "shl"
    keyword K_SHR, "shr"
    keyword K_SAR, "sar"
    .byte 0
.equ K_NUMBER, -1
.equ K_STRING, -2
.macro operator arity, code
    .short \code - .
    .byte \arity
.endm
operators:
    operator 2, op_add
    operator 2, op_sub
    operator 2, op_equal
    operator 2, op_less
    operator 1, op_load
    operator 2, op_store
    operator 2, op_offset
    operator 0, op_argc
    operator 1, op_argv
    operator 2, op_byte
    operator 2, op_store8
    operator 2, op_mul
    operator 2, op_udiv
    operator 2, op_and
    operator 2, op_or
    operator 2, op_xor
    operator 2, op_shl
    operator 2, op_shr
    operator 2, op_sar
    state_slot source_line, 8
    state_slot parse_depth, 8
    state_slot call_depth, 8
    state_slot functions, 8
    state_slot spare_bindings, 8
    state_slot symbols, 8
    state_slot checking, 1
.section .text
_start:
    pop rcx                       # argc, with rsp now pointing to argv
    mov rsi, rsp
    mov edx, (state_offset + 64 + 7) / 8
.Lzero_state:
    push 0
    dec edx
    jnz .Lzero_state
    lea rbx, [rsp+64]
    xor edi, edi                  # default source fd is stdin
    cmp rcx, 1
    jbe .Linput
    lea rcx, [rcx-1]
    lea rsi, [rsi+8]              # source filename becomes Zero argv[0]
.Linput:
    mov [rbx+program_argc], rcx
    mov [rbx+program_argv], rsi
    jbe .Lread_stdin              # LEA and MOV preserve the argc comparison
    mov rdi, [rsi]
    xor esi, esi                  # O_RDONLY
    mov eax, SYS_open
    syscall
    test rax, rax
    js bad_io
    mov rdi, rax
    push rdi
    call read_source
    pop rdi
    mov eax, SYS_close
    syscall
    jmp .Lstart_parse
.Lread_stdin:
    call read_source
.Lstart_parse:
    push qword ptr [rbx+cursor]   # source mapping also owns the decoded literals
    inc qword ptr [rbx+source_line]
.Ldefinitions:
    call skip_space
    cmp rax, [rbx+source_end]
    je .Lcheck_all
    call parse_node
    mov rdi, rax
    call register_function
    jmp .Ldefinitions
.Lcheck_all:
    pop rdi
    mov rsi, [rbx+source_end]
    sub rsi, rdi
    mov edx, 1                    # PROT_READ after all tokens have been parsed
    mov eax, SYS_mprotect
    syscall
    test rax, rax
    js bad_protect
    inc byte ptr [rbx+checking]
    mov r12, [rbx+functions]
.Lcheck_next:
    test r12, r12
    jz .Lentry
    mov rdi, r12
    xor esi, esi
    xor edx, edx                  # no caller: check this declaration
    call user_call
    mov r12, [r12+F_NEXT]
    jmp .Lcheck_next
.Lentry:
    and qword ptr [rbx+error_line], 0
    mov edi, K_MAIN
    call find_function
    test rax, rax
    jz bad_main
    cmp qword ptr [rax+F_PARAMS], 0
    jne bad_main
    dec byte ptr [rbx+checking]
    push 0                        # initially empty environment
    mov rdi, rax
    mov rsi, rsp
    call run_body
    mov rdi, rax
    call decimal
    mov byte ptr [rsi+rdx], 10    # decimal reserves room for a trailing newline
    inc edx
    mov edi, 1
    call write_bytes
    xor edi, edi
    jmp exit_process

bad_main: error "expected main function ()"
# Skip ASCII whitespace and semicolon comments.
skip_space:
    mov rax, [rbx+cursor]
.Lskip:
    cmp rax, [rbx+source_end]
    je .Lskipped
    movzx edx, byte ptr [rax]
    cmp dl, ';'
    je .Lcomment
    cmp dl, ' '
    je .Ladvance
    cmp dl, 9
    jb .Lskipped
    cmp dl, 13
    ja .Lskipped
    cmp dl, 10
    jne .Ladvance
    inc qword ptr [rbx+source_line]
.Ladvance:
    inc rax
    jmp .Lskip
.Lcomment:
    inc rax
    cmp rax, [rbx+source_end]
    je .Lskipped
    cmp byte ptr [rax], 10
    jne .Lcomment
    jmp .Lskip
.Lskipped:
    mov [rbx+cursor], rax
    ret

bad_parse: error "unbalanced parentheses"
parse_node:
    frame
    inc qword ptr [rbx+parse_depth]
    mov r12, rax
    mov r13, [rbx+source_line]
    mov [rbx+error_line], r13
    cmp qword ptr [rbx+parse_depth], MAX_DEPTH
    ja bad_depth
    # Both callers skip whitespace and check for EOF before entering parse_node.
    cmp byte ptr [r12], ')'
    je bad_parse
    mov edi, 32
    call arena_alloc
    mov r14, rax
    mov [r14+N_LINE], r13
    cmp byte ptr [r12], '('
    jne .Latom
    inc qword ptr [rbx+cursor]
    lea r15, [r14+N_CHILD]        # next link to fill
.Lchildren:
    call skip_space
    cmp rax, [rbx+source_end]
    je .Lunclosed
    cmp byte ptr [rax], ')'
    je .Lclose
    call parse_node
    mov [r15], rax
    lea r15, [rax+N_NEXT]
    jmp .Lchildren
.Lunclosed:
    mov [rbx+error_line], r13
    jmp bad_parse
.Lclose:
    inc qword ptr [rbx+cursor]
    jmp .Lnode_done
.Latom:
    mov dl, [r12]
    cmp dl, '"'
    je .Lquoted
    cmp dl, 39
    je .Lquoted
    mov r15, r12
.Lscan_atom:
    cmp r15, [rbx+source_end]
    je .Lcopy_atom
    mov al, [r15]
    test al, al
    jz bad_name                   # NUL must never truncate a name
    cmp al, '"'
    je .Lcopy_atom
    # Apostrophe and both parentheses occupy three consecutive ASCII codes.
    cmp al, 39
    jb .Lother_delimiter
    cmp al, ')'
    jbe .Lcopy_atom
.Lother_delimiter:
    cmp al, ';'
    je .Lcopy_atom
    cmp al, ' '
    je .Lcopy_atom
    cmp al, 9
    jb .Lscan_more
    cmp al, 13
    jbe .Lcopy_atom
.Lscan_more:
    inc r15
    jmp .Lscan_atom
.Lcopy_atom:
    mov [rbx+cursor], r15
    # Temporarily terminate the token, restoring its delimiter before parsing on.
    # read_source leaves a zero byte after the input, including exact-page reads.
    mov r13b, [r15]
    mov byte ptr [r15], 0
    mov rdi, r12
    call intern_atom
    mov [r14+N_TEXT], rax
    mov [r14+N_CHILD], rdx
    mov [r15], r13b
    jmp .Lnode_done
bad_quote: error "invalid quoted literal"
.Lquoted:
    # Decode in place behind the read cursor. No allocation per occurrence.
    mov rdi, r12
    lea rsi, [r12+1]
.Lstring_byte:
    lodsb                         # read_source leaves a zero sentinel at EOF
    cmp al, dl
    je .Lstring_end
    cmp al, 9
    je .Lstring_copy
    cmp al, 32
    jb bad_quote
    cmp al, 92
    jne .Lstring_copy
    lodsb
    cmp al, dl
    je .Lstring_copy
    cmp al, '"'
    je .Lstring_copy
    cmp al, 92
    je .Lstring_copy
    cmp al, 't'
    je .Lstring_tab
    cmp al, 'n'
    je .Lstring_lf
    cmp dl, 39
    jne bad_quote
    cmp al, 'r'
    je .Lchar_cr
    sub al, '0'
    jne bad_quote
    jmp .Lstring_copy
.Lchar_cr:
    mov al, 13
    jmp .Lstring_copy
.Lstring_lf:
    mov al, 10
    jmp .Lstring_copy
.Lstring_tab:
    mov al, 9
.Lstring_copy:
    stosb
    jmp .Lstring_byte
.Lstring_end:
    mov byte ptr [rdi], 0
    mov rax, K_STRING
    cmp dl, 39
    jne .Lquoted_done
    dec rdi
    cmp rdi, r12                  # exactly one decoded byte
    jne bad_quote
    movzx r12d, byte ptr [rdi]
    inc rax                       # K_STRING becomes K_NUMBER
.Lquoted_done:
    mov [r14+N_TEXT], rax
    mov [r14+N_CHILD], r12
    mov [rbx+cursor], rsi
.Lnode_done:
    dec qword ptr [rbx+parse_depth]
    mov rax, r14
    done

# Return an atom ID in rax and an integer payload in rdx for numeric atoms.
# Builtins have small IDs. Other names share one arena record per spelling.
intern_atom:
    mov r8, rdi
    mov al, [rdi]
    cmp al, '-'
    jne .Ltry_digit
    cmp byte ptr [rdi+1], 0
    jne .Lnumeric
.Ltry_digit:
    sub al, '0'
    cmp al, 9
    ja .Lkeyword
.Lnumeric:
    call integer_literal
    mov rdx, rax
    mov rax, K_NUMBER
    ret
.Lkeyword:
    addr rsi, keywords
    mov eax, 1
.Lkeyword_search:
    mov rdi, r8
    call name_equal
    je .Linterned
    inc eax
.Lnext_keyword:
    inc rsi
    cmp byte ptr [rsi-1], 0
    jne .Lnext_keyword
    cmp byte ptr [rsi], 0
    jne .Lkeyword_search
    mov rax, [rbx+symbols]
.Lsymbol_search:
    test rax, rax
    jz .Lnew_symbol
    lea rsi, [rax+8]
    mov rdi, r8
    call name_equal
    je .Linterned
    mov rax, [rax]
    jmp .Lsymbol_search
.Lnew_symbol:
    # Validate and measure the identifier before copying its terminating NUL.
    mov rsi, r8
.Lletter:
    mov dl, [rsi]
    cmp dl, '_'
    je .Lnext_char
    or dl, 32
    sub dl, 'a'
    cmp dl, 25
    ja bad_name
.Lnext_char:
    inc rsi
    mov dl, [rsi]
    test dl, dl
    jz .Lcopy_symbol
    sub dl, '0'
    cmp dl, 9
    jbe .Lnext_char
    jmp .Lletter
.Lcopy_symbol:
    sub rsi, r8
    inc rsi
    push r8
    push rsi
    lea rdi, [rsi+8]
    call arena_alloc
    pop rcx
    pop rsi
    lea rdi, [rax+8]
    rep movsb
    mov rdx, [rbx+symbols]
    mov [rax], rdx
    mov [rbx+symbols], rax
.Linterned:
    xor edx, edx
    ret

# ZF reports equality. On mismatch rsi still points at the unmatched byte.
name_equal:
    mov dl, [rdi]
    cmp dl, [rsi]
    jne .Lname_done
    test dl, dl
    je .Lname_done
    inc rdi
    inc rsi
    jmp name_equal
.Lname_done:
    ret

bad_name: error "invalid identifier"
identifier:
    test rdi, rdi
    jz bad_name
    mov rax, [rdi+N_TEXT]
    test rax, rax
    jle bad_name
    cmp rax, K_PLUS
    jb .Lidentifier_done
    cmp rax, K_LESS
    jbe bad_name
.Lidentifier_done:
    ret

find_function:
    mov rsi, rdi
    mov rax, [rbx+functions]
    jmp find_named_record
find_binding:
    mov rax, [rdi]
find_named_record:
    test rax, rax
    jz .Lrecord_done
    cmp rsi, [rax]
    je .Lrecord_done
    mov rax, [rax+B_NEXT]         # same link offset in both record types
    jmp find_named_record
.Lrecord_done:
    ret

bad_redef: error "duplicate or reserved name"
register_function:
    frame
    push 0                        # defasm parameter count
    mov rax, [rdi+N_LINE]
    mov [rbx+error_line], rax
    cmp qword ptr [rdi+N_TEXT], 0
    jne bad_def
    mov r12, [rdi+N_CHILD]
    test r12, r12
    jz bad_def
    mov r15, [r12+N_TEXT]
    sub r15, K_DEFUN              # zero for defun, one for defasm
    cmp r15, 1
    ja bad_def
    mov r12, [r12+N_NEXT]
    mov rdi, r12
    call identifier
    mov r13, rax
    cmp rax, K_DEFUN
    jb .Lcheck_duplicate
    cmp rax, K_SAR
    jbe bad_redef
.Lcheck_duplicate:
    mov rdi, rax
    call find_function
    test rax, rax
    jnz bad_redef
    mov edi, 40
    call arena_alloc
    mov r14, rax
    mov [r14+F_CODE], r15
    mov [r14+F_NAME], r13
    jmp .Lparameters
bad_def: error "invalid declaration"
.Lparameters:
    mov r12, [r12+N_NEXT]         # parameter list
    test r12, r12
    jz bad_def
    cmp qword ptr [r12+N_TEXT], 0
    jne bad_def
    mov r15, [r12+N_CHILD]
    mov [r14+F_PARAMS], r15
.Lparam_decl:
    test r15, r15
    jz .Lbody_decl
    mov rdi, r15
    call identifier
    cmp qword ptr [r14+F_CODE], 0
    je .Lnext_param
    inc byte ptr [rsp]
    cmp byte ptr [rsp], 6
    ja bad_asm_sig
.Lnext_param:
    mov r15, [r15+N_NEXT]
    jmp .Lparam_decl
.Lbody_decl:
    mov r12, [r12+N_NEXT]
    test r12, r12
    jnz .Lhas_body
    cmp qword ptr [r14+F_CODE], 0
    jne bad_asm_byte
    jmp bad_def
bad_asm_sig: error "max six parameters"
.Lhas_body:
    mov [r14+F_BODY], r12
    mov rax, [rbx+functions]
    mov [r14+F_NEXT], rax
    mov [rbx+functions], r14
    done 8

# Bind the word to name rsi in environment rdi.
bad_binding: error "duplicate binding"
bind_value:
    push rdi
    push rsi
    push rax
    call find_binding
    test rax, rax
    jnz bad_binding
    mov rax, [rbx+spare_bindings]
    test rax, rax
    jz .Lnew_binding
    mov rdx, [rax+B_NEXT]
    mov [rbx+spare_bindings], rdx
    jmp .Lfill_binding
.Lnew_binding:
    mov edi, 24
    call arena_alloc
.Lfill_binding:
    pop [rax+B_VALUE]
    pop [rax+B_NAME]
    pop rdi
    mov rdx, [rdi]
    mov [rax+B_NEXT], rdx
    mov [rdi], rax
    ret

# Validate every defasm before execution, including unused declarations.
bad_asm_byte: error "expected literal bytes"
prepare_asm:
    frame
    mov r12, rdi
    mov r13, [r12+F_BODY]
    mov rdi, r13
    xor r14d, r14d
.Lcount_bytes:
    inc r14
    mov rdi, [rdi+N_NEXT]
    test rdi, rdi
    jnz .Lcount_bytes
    mov rdi, r14
    call map_memory
    mov [r12+F_CODE], rax
    mov r15, rax
.Lcopy_byte:
    mov rax, [r13+N_LINE]
    mov [rbx+error_line], rax
    cmp qword ptr [r13+N_TEXT], K_NUMBER
    jne bad_asm_byte
    mov rax, [r13+N_CHILD]
    cmp rax, 255
    ja bad_asm_byte
    mov [r15], al
    inc r15
    mov r13, [r13+N_NEXT]
    test r13, r13
    jnz .Lcopy_byte
    mov rdi, [r12+F_CODE]
    mov rsi, r14
    mov edx, 5                    # PROT_READ | PROT_EXEC
    mov eax, SYS_mprotect
    syscall
    test rax, rax
    js bad_protect
    done

bad_protect: error "mprotect failed"
interpret_asm:
    asm_frame
    mov rax, [rdi+F_CODE]
    mov rsi, [rsi]                # newest binding is the final parameter
.Lasm_argument:
    test rsi, rsi
    jz enter_asm
    push [rsi+B_VALUE]
    mov rsi, [rsi+B_NEXT]
    jmp .Lasm_argument

# Evaluate statements in order, then recycle this call's local bindings.
run_body:
    inc qword ptr [rbx+call_depth]
    cmp qword ptr [rbx+call_depth], MAX_DEPTH
    ja bad_depth
    frame
    mov r12, rdi
    mov r13, rsi
    cmp qword ptr [r12+F_CODE], 0
    je .Lzero_body
    cmp byte ptr [rbx+checking], 0
    je .Lnative_body
    call prepare_asm
    jmp .Lrelease_frame
.Lnative_body:
    call interpret_asm
    jmp .Lrelease_frame
.Lzero_body:
    mov r14, [r12+F_BODY]
    call statements
.Lrelease_frame:
    dec qword ptr [rbx+call_depth]
    xor edx, edx                  # release all bindings in this invocation
    call recycle_until
    done

# Evaluate a nonempty body, updating the binding list at r13.
statements:
    push 0                        # end of this scope's deferred expressions
.Lstatement:
    mov rax, [r14+N_LINE]
    mov [rbx+error_line], rax
    cmp qword ptr [r14+N_TEXT], 0
    jne .Lbody_expr
    mov r15, [r14+N_CHILD]
    test r15, r15
    jz .Lbody_expr
    cmp qword ptr [r15+N_TEXT], K_DEFER
    je .Ldefer
    cmp qword ptr [r15+N_TEXT], K_LET
    jne .Lbody_expr
    mov r15, [r15+N_NEXT]
    mov rdi, r15
    call identifier
    mov rdi, [r15+N_NEXT]
    test rdi, rdi
    jz bad_let
    cmp qword ptr [rdi+N_NEXT], 0
    jne bad_let
    mov rsi, r13
    call eval
    mov rdi, r13
    mov rsi, [r15+N_TEXT]
    call bind_value
    mov rax, [rax+B_VALUE]        # let evaluates to the bound word
    jmp .Lbody_next
.Ldefer:
    mov rdi, [r15+N_NEXT]
    test rdi, rdi
    jz bad_arity
    cmp qword ptr [rdi+N_NEXT], 0
    jne bad_arity
    cmp byte ptr [rbx+checking], 0
    jne .Lcheck_defer
    push [r13]                    # capture visible bindings, retaining their live values
    push rdi
    jmp .Ldefer_registered
.Lcheck_defer:
    mov rsi, r13
    call eval
.Ldefer_registered:
    xor eax, eax                  # a final defer statement gives the scope value zero
    jmp .Lbody_next
.Lbody_expr:
    mov rdi, r14
    mov rsi, r13
    call eval
.Lbody_next:
    mov r14, [r14+N_NEXT]
    test r14, r14
    jnz .Lstatement
    mov r15, rax                  # cleanups cannot replace the body's result
.Lrun_deferred:
    pop rdi
    test rdi, rdi
    jz .Lstatements_done
    mov rsi, rsp                  # saved binding-list head for this expression
    call eval
    add rsp, 8
    jmp .Lrun_deferred
.Lstatements_done:
    mov rax, r15
    ret

# Evaluate a block and restore its outer bindings, retaining the last value.
scoped_statements:
    push [r13]
    call statements
    pop rdx
    jmp recycle_until

# Pop bindings back to the saved outer scope in rdx, preserving the result.
recycle_until:
    mov rdi, [r13]
    mov [r13], rdx
.Lrecycle:
    cmp rdi, rdx
    je .Lbody_done
    mov rsi, [rdi+B_NEXT]
    mov r8, [rbx+spare_bindings]
    mov [rdi+B_NEXT], r8
    mov [rbx+spare_bindings], rdi
    mov rdi, rsi
    jmp .Lrecycle
.Lbody_done:
    ret

# Evaluate node rdi in environment rsi. Checking mode follows the same
# expression rules, visits both if branches and checks calls without executing them.
bad_let: error "invalid let"
bad_depth: error "depth limit exceeded"
bad_variable: error "unbound name"
bad_form: error "expected operator name"
# Resolve the identifier node in rdi within the current environment in r13.
local_binding:
    call identifier
    mov rsi, rax
    mov rdi, r13
    call find_binding
    test rax, rax
    jz bad_variable
    ret
eval:
    frame
    mov r12, rdi
    mov r13, rsi
    mov rax, [r12+N_LINE]
    mov [rbx+error_line], rax
    mov r14, [r12+N_TEXT]
    test r14, r14
    jz .Leval_list
    js .Leval_literal
    call local_binding
    mov rax, [rax+B_VALUE]
    jmp .Leval_done
.Leval_literal:
    mov rax, [r12+N_CHILD]
    jmp .Leval_done
.Leval_list:
    mov r15, [r12+N_CHILD]
    test r15, r15
    jz bad_form
    mov r14, [r15+N_TEXT]
    test r14, r14
    jz bad_form
    mov r15, [r15+N_NEXT]         # first argument
    cmp r14, K_SET
    je .Leval_set
    cmp r14, K_IF
    je .Leval_if
    cmp r14, K_WHILE
    je .Leval_while
    cmp r14, K_DO
    je .Leval_do
    lea rax, [r14-K_PLUS]
    cmp rax, K_SAR-K_PLUS
    ja .Leval_call
    lea rdi, [rax+2*rax+operators]
    mov rsi, r15
    mov rdx, r13
    mov rcx, [r12+N_LINE]
    call builtin
    jmp .Leval_done
.Leval_call:
    mov rdi, r14
    cmp byte ptr [rbx+checking], 0
    je .Lresolved_call
    call find_function
    test rax, rax
    jz bad_function
    mov rdi, rax
    mov rax, [r12+N_CHILD]
    mov [rax+N_TEXT], rdi         # subsequent executions use this function record
.Lresolved_call:
    mov rsi, r15
    mov rdx, r13
    call user_call
    jmp .Leval_done
.Leval_set:
    test r15, r15
    jz bad_arity
    mov r12, [r15+N_NEXT]         # right-hand expression
    test r12, r12
    jz bad_arity
    cmp qword ptr [r12+N_NEXT], 0
    jne bad_arity
    mov rdi, r15
    call local_binding
    mov r14, rax
    mov rdi, r12
    mov rsi, r13
    call eval
    cmp byte ptr [rbx+checking], 0
    jne .Leval_done
    mov [r14+B_VALUE], rax
    jmp .Leval_done
.Leval_do:
    test r15, r15
    jz bad_arity
    mov r14, r15
    call scoped_statements
    jmp .Leval_done
.Leval_while:
    test r15, r15
    jz bad_arity
    mov r12, r15                  # condition node survives body evaluation
    cmp qword ptr [r12+N_NEXT], 0
    je bad_arity
.Lwhile_test:
    mov rdi, r12
    mov rsi, r13
    call eval
    cmp byte ptr [rbx+checking], 0
    jne .Lwhile_body              # validate the body once without side effects
    test rax, rax
    jz .Leval_done
.Lwhile_body:
    mov r14, [r12+N_NEXT]
    call scoped_statements
    cmp byte ptr [rbx+checking], 0
    je .Lwhile_test
    xor eax, eax
    jmp .Leval_done
.Leval_if:
    test r15, r15
    jz bad_arity
    mov r14, [r15+N_NEXT]         # true branch
    test r14, r14
    jz bad_arity
    mov r12, [r14+N_NEXT]         # false branch
    test r12, r12
    jz bad_arity
    cmp qword ptr [r12+N_NEXT], 0
    jne bad_arity
    mov rdi, r15
    mov rsi, r13
    call eval
    cmp byte ptr [rbx+checking], 0
    jne .Lboth_branches
    test rax, rax
    cmovnz r12, r14
    jmp .Lchosen_branch
.Lboth_branches:
    mov rdi, r14
    mov rsi, r13
    call eval
.Lchosen_branch:
    mov rdi, r12
    mov rsi, r13
    call eval
.Leval_done:
    done

# Signed decimal literals accept exactly the range [-2^63, 2^63-1].
bad_number: error "invalid word literal"
bad_function: error "unknown function"
integer_literal:
    mov cl, [rdi]
    cmp cl, '-'
    jne .Ldigits_start
    inc rdi
.Ldigits_start:
    xor eax, eax
.Ldigit:
    movzx edx, byte ptr [rdi]
    sub edx, '0'
    cmp edx, 9
    ja bad_number
    # Accumulate negatively so INT64_MIN is representable throughout.
    imul rax, rax, 10
    jo bad_number
    sub rax, rdx
    jo bad_number
    inc rdi
    cmp byte ptr [rdi], 0
    jne .Ldigit
    cmp cl, '-'
    je .Linteger_done
    neg rax
    jo bad_number
.Linteger_done:
    ret

# With a null caller, validate a declaration by binding its parameter names.
# Otherwise evaluate arguments in the caller and bind them for execution.
user_call:
    frame 0, 3
    push rdi
    push 0
    mov r12, [rdi+F_PARAMS]
    mov r13, rsi
    mov r14, rdx
.Largument:
    test r12, r12
    jz .Larguments_done
    test r14, r14
    jnz .Lactual_argument
    mov rcx, [r12+N_LINE]
    mov [rbx+error_line], rcx
    jmp .Lbind_argument
.Lactual_argument:
    test r13, r13
    jz bad_arity
    mov rdi, r13
    mov rsi, r14
    call eval
    mov r13, [r13+N_NEXT]
    cmp byte ptr [rbx+checking], 0
    jne .Largument_next
.Lbind_argument:
    mov rdi, rsp
    mov rsi, [r12+N_TEXT]
    call bind_value
.Largument_next:
    mov r12, [r12+N_NEXT]
    jmp .Largument
.Larguments_done:
    test r13, r13
    jnz bad_arity
    mov rdi, [rsp+8]
    test r14, r14
    jz .Lenter_call
    cmp byte ptr [rbx+checking], 0
    je .Lenter_call
    jmp .Lcall_done
.Lenter_call:
    mov rsi, rsp
    call run_body
.Lcall_done:
    done 16, 3

bad_arity: error "wrong number of arguments"
builtin:
    frame 16
    mov [rsp+8], rcx              # restore the call location after its operands
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    movzx r15d, byte ptr [r12+2]
    test r15d, r15d
    jz .Lapply
    call .Loperand
    mov [rsp], rax
    cmp r15d, 2
    jne .Lapply
    call .Loperand
.Lapply:
    test r13, r13
    jnz bad_arity
    cmp byte ptr [rbx+checking], 0
    jne .Lbuiltin_done
    mov rcx, [rsp+8]
    mov [rbx+error_line], rcx
    mov rdi, [rsp]
    mov rsi, rax
    movsx r8, word ptr [r12]
    add r8, r12
    call r8
.Lbuiltin_done:
    done 16
.Loperand:
    test r13, r13
    jz bad_arity
    mov rdi, r13
    mov r13, [r13+N_NEXT]
    mov rsi, r14
    jmp eval
