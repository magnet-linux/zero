#!/bin/sh
set -eu
compiler=${ZEROC:-./zeroc}
assembler=${ZERO_AS:-as}
linker=${ZERO_LD:-ld}
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

compile_program() {
    "$compiler" "$@" -o "$t/test.s"
    "$assembler" -o "$t/test.o" "$t/test.s"
    "$linker" -o "$t/test" "$t/test.o"
}

# Run the same source and arguments through both implementations.
check_result() {
    expected=$1
    shift
    test "$(../zero/zero "$@")" = "$expected"
    compile_program "$1"
    shift
    test "$("$t/test" "$@")" = "$expected"
}

check_error() {
    message=$1
    shift
    if "$@" > /dev/null 2>"$t/err" || ! grep -Fq "$message" "$t/err"; then
        printf 'Expected "%s" from %s\n' "$message" "$*" >&2
        cat "$t/err" >&2
        exit 1
    fi
}

reject() {
    for reader in ../zero/zero "$compiler"; do
        printf '%s\n' "$1" | check_error 'line ' "$reader"
    done
}

# Mix the configured assembler and linker with GNU binutils.
p="$t/program.zero"
cat ../zero/lib/linux-x86_64.zero ../zero/lib/memory.zero tests/program.zero > "$p"
expected=$(../zero/zero "$p" A)
test "$expected" = 99
"$compiler" "$p" > "$t/program.s"
for test_as in "$assembler" as; do
    "$test_as" -o "$t/program.o" "$t/program.s"
    for test_ld in "$linker" ld; do
        "$test_ld" -o "$t/program" "$t/program.o"
        test "$("$t/program" A)" = "$expected"
    done
done

reject '(defun main () 1) (defun bad () (if 1 2 missing))'
reject '(defun main () (+ 1))'
reject '(defun main () (f)) (defun f (x) x)'
reject '(defun argc () 1) (defun main () 0)'
reject '(defun main () 1) (defun main () 2)'
reject '(defun main () 1))'
reject '(defun main () (+ 1 2)'
reject '(defun main () (let x 2) (let x 3))'
reject '(defasm main () 256)'

# The failing outer call keeps its line even after a nested call.
printf '(defun main ()\n  (udiv 1\n    (udiv 0 1)))\n' | compile_program
if "$t/test" 2>"$t/err"; then exit 1; fi
test "$(cat "$t/err")" = 'zero: line 2: division by zero'
printf '(defun main () (main))\n' | compile_program
if "$t/test" 2>"$t/err"; then exit 1; fi
test "$(cat "$t/err")" = 'zero: depth limit exceeded'

cat ../zero/lib/linux-x86_64.zero ../zero/lib/memory.zero - > "$t/byte.zero" <<'EOF'
(defun main () (let p (alloc 1)) (let result (store8 p 511)) (free p) result)
EOF
check_result 255 "$t/byte.zero"
check_result 1 tests/characters.zero

# Include an extra digit after the negative limit to catch accumulator wrap.
for literal in "''" "'ab'" "'\\q'" "'a" "'" "'\\" "'é'" \
               9223372036854775808 -9223372036854775809 -92233720368547758080 12x; do
    printf '(defun main ()\n  %s)\n' "$literal" > "$t/bad.zero"
    for reader in ../zero/zero "$compiler"; do
        check_error 'line 2:' "$reader" "$t/bad.zero"
    done
done
# A raw byte above 127 keeps its unsigned value in both readers.
printf "(defun main () '\377')\n" > "$t/high.zero"
check_result 255 "$t/high.zero"

# A closing quote may touch the next token, even after decoding escapes.
cat > "$t/literals.zero" <<'EOF'
(defun main ()
  (let min -9223372036854775808)
  (if (= min (+ 9223372036854775807 1)) (byte "\";\\\n"3) 0))
EOF
check_result 10 "$t/literals.zero"

cat ../zero/lib/linux-x86_64.zero ../zero/lib/memory.zero tests/defer.zero > "$t/defer.zero"
check_result 1 "$t/defer.zero"
reject '(defun main () (defer))'
reject '(defun main () (defer 1 2))'
reject '(defun main () (+ 1 (defer 2)))'
reject '(defun defer () 1) (defun main () 0)'
reject '(defun main () (defer later) (let later 42))'
reject '(defun main () (if 0 (do (defer (missing)) 42) 0))'

# Reaching a fatal error bypasses a pending stderr write.
cat ../zero/lib/linux-x86_64.zero ../zero/lib/memory.zero - > "$t/abort.zero" <<'EOF'
(defun main () (defer (write_all 2 "cleanup" 7)) (udiv 1 0))
EOF
compile_program "$t/abort.zero"
check_abort() {
    check_error 'division by zero' "$@"
    if grep -q 'cleanup' "$t/err"; then exit 1; fi
}
check_abort ../zero/zero "$t/abort.zero"
check_abort "$t/test"

check_result 103 tests/blocks.zero A
reject '(defun main () (do))'
reject '(defun main () (do (let x 1) x) x)'
reject '(defun do () 1) (defun main () 0)'
reject '(defun main () (if 0 (do 1 (missing)) 42))'

# main + 510 descend frames + one defasm frame reaches the default limit.
cat > "$t/calls.zero" <<'EOF'
(defun main ()
  (let n (+ 509 (- (byte (argv 1) 0) '0')))
  (+ (descend n) (descend n)))
(defun descend (n) (if n (do 0 (descend (- n 1))) (answer)))
(defasm answer () 184 21 0 0 0 195)
EOF
check_result 42 "$t/calls.zero" 0
check_error 'depth limit exceeded' ../zero/zero "$t/calls.zero" 1
check_error 'depth limit exceeded' "$t/test" 1
compile_program --max-depth=513 "$t/calls.zero"
test "$("$t/test" 1)" = 42
check_error 'invalid max-depth' "$compiler" --max-depth=512x "$t/calls.zero"
check_error 'max-depth outside' "$compiler" --max-depth=65537 "$t/calls.zero"

nested_program() {
    printf '(defun main () '
    i=0
    while [ "$i" -lt "$1" ]; do printf '(if 1 42 '; i=$((i+1)); done
    printf '"unreachable"'
    while [ "$i" -gt 0 ]; do printf ')'; i=$((i-1)); done
    printf ')\n'
}
# Generating the innermost string must fit the compiler's own call stack.
nested_program 165 > "$t/nesting.zero"
check_result 42 "$t/nesting.zero"
# Raising the compiled call limit leaves the reader's syntax limit at 512.
nested_program 512 > "$t/nesting.zero"
check_error 'depth limit exceeded' ../zero/zero "$t/nesting.zero"
check_error 'depth limit exceeded' "$compiler" --max-depth=8192 "$t/nesting.zero"

printf '(defun main () (argv (argc)))\n' > "$t/arg.zero"
compile_program "$t/arg.zero"
check_error 'argument index out of bounds' ../zero/zero "$t/arg.zero"
check_error 'argument index out of bounds' "$t/test"
