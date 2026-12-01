#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

# Forward and mutually recursive calls share function records with repeated calls.
result=$(zero/zero <<'EOF'
(defun main ()
  (let i 0)
  (let sum 0)
  (while (< i 8)
    (set sum (+ sum (if (even i) (answer) 1)))
    (set i (+ i 1)))
  sum)
(defun even (n) (if n (odd (- n 1)) 1))
(defun odd (n) (if n (even (- n 1)) 0))
(defasm answer () 184 42 0 0 0 195)
EOF
)
test "$result" = 172

# Validation must resolve even a call in an untaken branch of an unused function.
if zero/zero > /dev/null 2>"$t/error" <<'EOF'
(defun main () 42)
(defun unused ()
  (if 1 0 (missing)))
EOF
then exit 1; fi
test "$(cat "$t/error")" = 'zero: line 3: unknown function'

if printf '(defun main () 42 ; trailing comment' | zero/zero > /dev/null 2>"$t/error"; then exit 1; fi
test "$(cat "$t/error")" = 'zero: line 1: unbalanced parentheses'
