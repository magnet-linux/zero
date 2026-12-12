#!/bin/sh
# Run on ARM64 Linux with GNU binutils. Stage inputs come from bootstrap/arm64.sh.
set -eu
dest=
if [ -n "${2:-}" ]; then mkdir -p "$2"; dest=$(cd "$2" && pwd); fi
stage=$(cd "${1:?usage: arm64-native.sh STAGE_DIRECTORY}" && pwd)
repo=$(cd "$(dirname "$0")/../.." && pwd)
test "$(uname -m)" = aarch64
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bin=$stage/bin
for pass in one two; do
    next=$work/$pass
    mkdir "$next"
    for tool in zeroc-arm64 as-arm64 ld-arm64 ar cc1-arm64 cc-arm64; do
        set --
        if [ "$tool" = cc1-arm64 ]; then set -- --max-depth=8192; fi
        "$bin/zeroc-arm64" "$@" -o "$next/$tool.s" "$stage/src/$tool.zero"
        "$bin/as-arm64" -o "$next/$tool.o" "$next/$tool.s"
        "$bin/ld-arm64" -o "$next/$tool" "$next/$tool.o"
        cmp "$stage/bin/$tool" "$next/$tool"
    done
    bin=$next
done

cd "$work"
check_program() {
    "$bin/zeroc-arm64" -o program.s program.zero
    for assembler in "$bin/as-arm64" as; do
        "$assembler" -o program.o program.s
        for linker in "$bin/ld-arm64" ld; do
            "$linker" -o program program.o
            test "$(./program A)" = "$1"
        done
    done
}
for spec in program=99 defer=1 blocks=103; do
    set -- "${spec%=*}" "${spec#*=}"
    cat "$repo/zero/lib/linux-arm64.zero" "$repo/zero/lib/memory.zero" \
        "$repo/zeroc/tests/$1.zero" > program.zero
    check_program "$2"
done
cat > program.zero <<'ZERO'
; AAPCS64 x5 holds the sixth argument. mov x0,x5 followed by ret.
(defasm sixth (a b c d e f) 224 3 5 170 192 3 95 214)
(defun main () (sixth 1 2 3 4 5 -9223372036854775808))
ZERO
check_program -9223372036854775808

check_error() {
    printf '%s\n' "$1" | "$bin/zeroc-arm64" -o error.s
    "$bin/as-arm64" -o error.o error.s
    "$bin/ld-arm64" -o error error.o
    if ./error 2>err; then exit 1; fi
    grep -Fx "$2" err
}
check_error '(defun main () (udiv 1 0))' 'zero: line 1: division by zero'
check_error '(defun main () (argv -1))' 'zero: line 1: argument index out of bounds'
check_error '(defun main () (main))' 'zero: depth limit exceeded'
if echo '(defasm main () 1)' | "$bin/zeroc-arm64" >bad.s 2>err; then exit 1; fi
grep -q 'unaligned ARM64 native body' err

for bad in 'mov x0,w1' 'strh x0,[sp]' 'ldr x0,[sp,#8],#8' 'b.unknown there' 'svc #65536'; do
    if printf '%s\n' "$bad" | "$bin/as-arm64" -o bad.o 2>err; then exit 1; fi
done
printf '.global _start\n_start: b destination\n' > far.s
as -o far.o far.s
printf '.global destination\n.set destination,0x40000000\n' | as -o destination.o
if "$bin/ld-arm64" -o far far.o destination.o 2>err; then exit 1; fi
grep -q 'relocation overflow' err

cat > start.s <<'ASM'
.global _start
.text
_start:
  bl answer
  mov x8,#93
  svc #0
ASM
cat > answer.s <<'ASM'
.global answer
.text
answer:
  adrp x0,pointer
  add x0,x0,:lo12:pointer
  ldr x0,[x0]
  ldr x0,[x0]
  ret
.data
.balign 8
pointer: .quad value
value: .quad 42
ASM
as -o start.o start.s
"$bin/as-arm64" -o answer.o answer.s
for archiver in "$bin/ar" ar; do
    "$archiver" rcs libanswer.a answer.o
    test "$("$bin/ar" t libanswer.a)" = answer.o
    for linker in "$bin/ld-arm64" ld; do
        "$linker" -o from_archive start.o -L. -lanswer
        status=0
        ./from_archive || status=$?
        test "$status" = 42
    done
    rm libanswer.a
done

cc=$bin/cc-arm64
tests=$repo/zero-cc/cc/tests
"$cc" -nostdlib start.s "$tests/freestanding.c" -o freestanding
status=0
./freestanding || status=$?
test "$status" = 42

# Poison the frame to expose stale upper bytes in integer argument slots.
cat > slots.s <<'ASM'
.global _start
.global zero_slots
.text
_start:
  mov x9,sp
  mov x10,#256
  sub x11,xzr,x10
1: stp x11,x11,[sp,#-16]!
  subs x10,x10,#1
  b.ne 1b
  mov sp,x9
  bl answer
  mov x8,#93
  svc #0
zero_slots:
  ldr x0,[sp]
  orr x0,x0,x1
  orr x0,x0,x6
  cmp x0,#0
  cset w0,ne
  ret
ASM
"$cc" -nostdlib slots.s "$tests/call-slots.c" -o slots
./slots

for compiler in "$cc" gcc; do
    partner=gcc
    if [ "$compiler" = gcc ]; then partner=$cc; fi
    "$compiler" -c "$tests/abi-arm64.c" -o provider.o
    "$partner" -c "$tests/abi-main-arm64.c" -o caller.o
    gcc -static -o abi caller.o provider.o
    ./abi
done
if [ -n "$dest" ]; then
    mkdir -p "$dest/bin"
    cp "$bin/zeroc-arm64" "$bin/as-arm64" "$bin/ld-arm64" "$bin/ar" \
        "$bin/cc-arm64" "$bin/cc1-arm64" "$dest/bin/"
    for tool in zeroc as ld cc; do ln -sf "$tool-arm64" "$dest/bin/$tool"; done
fi
