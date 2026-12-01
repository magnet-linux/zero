#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
p="$t/program.zero"
cat lib/memory.zero zeroc/tests/program.zero > "$p"
expected=$(zero/zero "$p" A)
test "$expected" = 99
zeroc/zeroc "$p" > "$t/program.s"
for assembler in as/as as; do
    "$assembler" -o "$t/program.o" "$t/program.s"
    for linker in ld/ld ld; do
        "$linker" -o "$t/program" "$t/program.o"
        test "$("$t/program" A)" = "$expected"
    done
done
for bad in '(defun main () 1) (defun bad () (if 1 2 missing))' \
           '(defun main () (+ 1))' '(defun main () 9223372036854775808)' \
           '(defun main () (let x 2) (let x 3))' '(defasm main () 256)'; do
    if echo "$bad" | zeroc/zeroc -o "$t/bad.s" 2>/dev/null; then exit 1; fi
done
printf '(defun main ()\n  (udiv 1 0))\n' | zeroc/zeroc -o "$t/error.s"
as/as -o "$t/error.o" "$t/error.s"
ld/ld -o "$t/error" "$t/error.o"
if "$t/error" 2>"$t/error.txt"; then exit 1; fi
test "$(cat "$t/error.txt")" = 'zero: line 2: division by zero'
printf '(defun main () (main))\n' | zeroc/zeroc -o "$t/depth.s"
as/as -o "$t/depth.o" "$t/depth.s"
ld/ld -o "$t/depth" "$t/depth.o"
if "$t/depth" 2>"$t/error.txt"; then exit 1; fi
test "$(cat "$t/error.txt")" = 'zero: depth limit exceeded'
cat lib/memory.zero - <<'EOF' | zeroc/zeroc -o "$t/byte.s"
(defun main () (let p (alloc 1)) (let result (store8 p 511)) (free p) result)
EOF
as/as -o "$t/byte.o" "$t/byte.s"
ld/ld -o "$t/byte" "$t/byte.o"
test "$("$t/byte")" = 255

chars=zeroc/tests/characters.zero
test "$(zero/zero "$chars")" = 1
zeroc/zeroc -o "$t/chars.s" "$chars"
as/as -o "$t/chars.o" "$t/chars.s"
ld/ld -o "$t/chars" "$t/chars.o"
test "$("$t/chars")" = 1
for literal in "''" "'ab'" "'\\q'" "'a" "'" "'\\" "'é'"; do
    printf '(defun main ()\n  %s)\n' "$literal" > "$t/bad.zero"
    for reader in zero/zero zeroc/zeroc; do
        if "$reader" "$t/bad.zero" > /dev/null 2>"$t/err"; then exit 1; fi
        grep -q 'line 2:' "$t/err"
    done
done
# A raw byte above 127 keeps its unsigned value in both readers.
printf "(defun main () '\377')\n" > "$t/high.zero"
test "$(zero/zero "$t/high.zero")" = 255
zeroc/zeroc -o "$t/high.s" "$t/high.zero"
as/as -o "$t/high.o" "$t/high.s"
ld/ld -o "$t/high" "$t/high.o"
test "$("$t/high")" = 255

compile_program() {
    zeroc/zeroc "$@" -o "$t/test.s"
    as/as -o "$t/test.o" "$t/test.s"
    ld/ld -o "$t/test" "$t/test.o"
}
cat lib/memory.zero zeroc/tests/defer.zero > "$t/defer.zero"
compile_program "$t/defer.zero"
test "$(zero/zero "$t/defer.zero")" = 1
test "$("$t/test")" = 1
for bad in '(defun main () (defer))' '(defun main () (defer 1 2))' \
           '(defun main () (+ 1 (defer 2)))' '(defun defer () 1) (defun main () 0)' \
           '(defun main () (defer later) (let later 42))' \
           '(defun main () (if 0 (do (defer (missing)) 42) 0))'; do
    for reader in zero/zero zeroc/zeroc; do
        if printf '%s\n' "$bad" | "$reader" > /dev/null 2>&1; then exit 1; fi
    done
done

# Reaching a fatal error bypasses a pending stderr write.
cat lib/memory.zero - > "$t/abort.zero" <<'EOF'
(defun main () (defer (write_all 2 "cleanup" 7)) (udiv 1 0))
EOF
compile_program "$t/abort.zero"
check_abort() {
    if "$@" > /dev/null 2>"$t/err"; then exit 1; fi
    grep -q 'division by zero' "$t/err"
    if grep -q 'cleanup' "$t/err"; then exit 1; fi
}
check_abort zero/zero "$t/abort.zero"
check_abort "$t/test"

p=zeroc/tests/blocks.zero
compile_program "$p"
test "$(zero/zero "$p" A)" = 103
test "$("$t/test" A)" = 103
for reader in 'zero/zero' 'zeroc/zeroc'; do
    for bad in '(defun main () (do))' '(defun main () (do (let x 1) x) x)' \
               '(defun do () 1) (defun main () 0)' '(defun main () (if 0 (do 1 (missing)) 42))'; do
        if printf '%s\n' "$bad" | "$reader" > /dev/null 2>&1; then exit 1; fi
    done
done

# main + 510 descend frames + one defasm frame reaches the default limit.
cat > "$t/calls.zero" <<'EOF'
(defun main ()
  (let n (+ 509 (- (byte (argv 1) 0) '0')))
  (+ (descend n) (descend n)))
(defun descend (n) (if n (do 0 (descend (- n 1))) (answer)))
(defasm answer () 184 21 0 0 0 195)
EOF
compile_program "$t/calls.zero"
test "$(zero/zero "$t/calls.zero" 0)" = 42
test "$("$t/test" 0)" = 42
if zero/zero "$t/calls.zero" 1 > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'depth limit exceeded' "$t/err"
if "$t/test" 1 > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'depth limit exceeded' "$t/err"
compile_program --max-depth=513 "$t/calls.zero"
test "$("$t/test" 1)" = 42

# Raising the compiled call limit leaves the reader's syntax limit at 512.
{
    printf '(defun main () '
    i=0
    while [ "$i" -lt 512 ]; do printf '(do '; i=$((i+1)); done
    printf '42'
    while [ "$i" -gt 0 ]; do printf ')'; i=$((i-1)); done
    printf ')\n'
} > "$t/nesting.zero"
if zero/zero "$t/nesting.zero" > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'depth limit exceeded' "$t/err"
if zeroc/zeroc --max-depth=8192 "$t/nesting.zero" > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'depth limit exceeded' "$t/err"

printf '(defun main () (argv (argc)))\n' > "$t/arg.zero"
compile_program "$t/arg.zero"
if zero/zero "$t/arg.zero" > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'argument index out of bounds' "$t/err"
if "$t/test" > /dev/null 2>"$t/err"; then exit 1; fi
grep -q 'argument index out of bounds' "$t/err"
