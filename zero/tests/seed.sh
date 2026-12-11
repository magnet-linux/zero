#!/bin/sh
# Run against either a committed seed or a local rebuild.
set -eu
seed=$1
arch=$2
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

expect() {
    result=$(printf '%s\n' "$2" | "$seed")
    if [ "$result" != "$1" ]; then
        printf 'expected %s, got %s for %s\n' "$1" "$result" "$2" >&2
        exit 1
    fi
}

reject() {
    status=0
    printf '%s\n' "$1" | "$seed" > "$t/out" 2> "$t/err" || status=$?
    test "$status" = 1
    test ! -s "$t/out"
    grep -Fq "$2" "$t/err"
}

# Adjacent tokens share separators. Keep identifiers distinct from keywords
# and from one another even when one spelling is a prefix of another.
expect 42 '(defun main()(let doer 40)(let doer2 2)(+ doer doer2))'
expect 42 '(defun main () (let if 40) (let do 2) (+ if do))'
expect 42 '(defun main()(let x"*")(byte x 0))'
expect 9 "(defun main()(-'9''0'))"
expect -9223372036854775808 '(defun main () (+ 9223372036854775807 1))'
expect -9223372036854775808 '(defun main () -9223372036854775808)'

# Evaluate arguments left to right in the caller, with fresh callee bindings.
expect 42 '(defun main () (let x 1) (pair (+ 1 (set x 3)) (- x 1)))
           (defun pair (x y) (+ (mul x 10) y))'
expect 42 '(defun main () (let x 1) (let y (do (defer (set x 40)) 2)) (+ x y))'
expect 42 '(defun main () (if 0 (udiv 1 0) 42))'

case "$arch" in
    x86_64) sixth='76 137 200 195' ;;       # mov rax, r9 and ret
    arm64)  sixth='224 3 5 170 192 3 95 214' ;;  # mov x0, x5 and ret
esac
expect 42 "(defasm sixth (a b c d e f) $sixth) (defun main () (sixth 1 2 3 4 5 42))"

# Grow the source mapping and check file argument handling.
printf '%8192s(defun main () (+ (argc) (byte (argv 1) 0)))' '' > "$t/input"
printf '42\n' > "$t/expected"
"$seed" "$t/input" '(' > "$t/actual"
cmp "$t/expected" "$t/actual"
if "$seed" "$t/missing" > "$t/out" 2> "$t/err"; then exit 1; fi
grep -q 'I/O' "$t/err"

for bad in '(defun main () 9223372036854775808)' \
           '(defun main () -9223372036854775809)' \
           '(defun main () (argc 1))' \
           '(defun main () (argv))' \
           '(defun main () (if 1 2))' \
           '(defun main () (if 1 2 (+ 3)))' \
           '(defun main () (if 1 2 missing))' \
           '(defun main () 1) (defun unused () (main 42))' \
           '(defun main () 1) (defun unused (a a) a)' \
           '(defun main () (let x 1) (do (let x 2)))' \
           '(defun main () (defer later) (let later 42))' \
           '(defun main () 1) (defun do () 2)' \
           '(defasm main () 256 0 0 0)' \
           "(defun main () 1) (defasm unused (a b c d e f g) $sixth)"; do
    reject "$bad" 'invalid program'
done
reject '(defun main ()
  (if 0 missing 42))' 'line 2: invalid program'
reject '(defun main ()
  (udiv 1 0))' 'line 2: division by zero'
reject '(defun main () (argv (argc)))' 'argument index out of bounds'
reject '(defun main () (main))' 'depth limit exceeded'
