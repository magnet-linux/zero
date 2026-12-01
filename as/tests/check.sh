#!/bin/sh
set -eu
root=$(pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
(cd zero && "$root/as/as" --64 -Os -o "$t/seed.o" zero.s)
ld -T zero/image.ld -o "$t/gnu-seed" "$t/seed.o"
ld/ld -T zero/image.ld -o "$t/seed" "$t/seed.o"
test "$(wc -c < "$t/seed")" -lt 4096
for exe in "$t/seed" "$t/gnu-seed"; do
    test "$(echo '(defun main () (mul 6 7))' | "$exe")" = 42
done
# The rebuilt seed must interpret a complete tool, including native functions.
"$t/seed" build/zeroc.zero -o "$t/compiled.s" build/zeroc.zero
cmp build/zeroc.s "$t/compiled.s"
if printf '.intel_syntax noprefix\nmov rax,\n' | as/as -o "$t/bad.o" 2>/dev/null; then exit 1; fi
as/as -o "$t/att.o" as/tests/att.s
ld -o "$t/att" "$t/att.o"
status=0
"$t/att" || status=$?
test "$status" = 42
