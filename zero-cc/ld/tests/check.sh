#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
check_example() {
    status=0
    "$t/example" || status=$?
    test "$status" = 42
}
as/as -o "$t/start.o" ld/tests/start.s
as --64 -o "$t/answer.o" ld/tests/answer.s
for linker in ld/ld ld; do
    "$linker" -o "$t/example" "$t/start.o" "$t/answer.o"
    check_example
done
if ld/ld -o "$t/bad" "$t/start.o" 2>/dev/null; then exit 1; fi
if ld/ld -o "$t/bad" "$t/start.o" "$t/answer.o" "$t/answer.o" 2>/dev/null; then exit 1; fi
printf '.global distractor\ndistractor: .quad missing\n' | as -o "$t/unused.o"
ar rcs "$t/libanswers.a" "$t/unused.o" "$t/answer.o"
ld/ld -L "$t" -o "$t/example" "$t/start.o" -lanswers
check_example
if ld/ld -L "$t" -o "$t/bad" -lanswers "$t/start.o" 2>/dev/null; then exit 1; fi

# A later member needs an earlier one. A weak reference must not pull in
# the unused member, which would introduce an unresolved reference.
printf '.global dep\ndep: mov $42,%%eax\nret\n' | as -o "$t/dep.o"
printf '.global answer\nanswer: jmp dep\n.weak distractor\n.quad distractor\n' | as -o "$t/parent.o"
ar rcs "$t/reverse.a" "$t/unused.o" "$t/dep.o" "$t/parent.o"
ld/ld -o "$t/example" "$t/start.o" "$t/reverse.a"
check_example

# Reserve GOT slots even when the reference is at offset zero in .data.
as -o "$t/got.o" <<'ASM'
.global _start
_start:
    lea ptr(%rip),%rax
    movslq (%rax),%rdx
    add %rdx,%rax
    mov (%rax),%rax
    mov (%rax),%edi
    mov $60,%eax
    syscall
.data
ptr: .long val@GOTPCREL
val: .long 42
ASM
ld/ld -o "$t/example" "$t/got.o"
check_example

# Truncate the last entry of each ELF table in the assembler's start.o.
shoff=$(od -An -tu8 -j40 -N8 "$t/start.o")
for section in 4 6; do
    cp "$t/start.o" "$t/short.o"
    printf '\001' | dd of="$t/short.o" bs=1 seek=$((shoff + section * 64 + 32)) conv=notrunc 2>/dev/null
    if ld/ld -o "$t/bad" "$t/short.o" "$t/answer.o" 2>"$t/error"; then exit 1; fi
    grep -q 'truncated ELF table' "$t/error"
done

# Link the freestanding C seed and use it to compile zeroc.
ld/ld -T ../zero/image.ld -o "$t/seed" ../zero/build/interpreter.o
test "$(wc -c < "$t/seed")" -lt 4096
"$t/seed" build/zeroc.zero -o "$t/zeroc.s" build/zeroc.zero
cmp build/zeroc.s "$t/zeroc.s"
