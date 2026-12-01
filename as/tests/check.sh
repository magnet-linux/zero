#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
as/as --64 -Os -o "$t/seed.o" experiment/zero.s
ld -T zero/image.ld -o "$t/gnu-seed" "$t/seed.o"
ld/ld -T zero/image.ld -o "$t/seed" "$t/seed.o"
test "$(wc -c < "$t/seed")" -lt 4096
for exe in "$t/seed" "$t/gnu-seed"; do
    test "$(echo '(defun main () (mul 6 7))' | "$exe")" = 42
done
# The assembly reference must produce the same compiler output as the C seed.
"$t/seed" build/zeroc.zero -o "$t/compiled.s" build/zeroc.zero
cmp build/zeroc.s "$t/compiled.s"
if printf '.intel_syntax noprefix\nmov rax,\n' | as/as -o "$t/bad.o" 2>/dev/null; then exit 1; fi
printf '.include "att.s"\n' | as/as -I as/tests -o "$t/att.o"
ld -o "$t/att" "$t/att.o"
status=0
"$t/att" || status=$?
test "$status" = 42
