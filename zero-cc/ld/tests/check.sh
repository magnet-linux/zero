#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
as/as -o "$t/start.o" ld/tests/start.s
as --64 -o "$t/answer.o" ld/tests/answer.s
for linker in ld/ld ld; do
    "$linker" -o "$t/example" "$t/start.o" "$t/answer.o"
    status=0
    "$t/example" || status=$?
    test "$status" = 42
done
if ld/ld -o "$t/bad" "$t/start.o" 2>/dev/null; then exit 1; fi
if ld/ld -o "$t/bad" "$t/start.o" "$t/answer.o" "$t/answer.o" 2>/dev/null; then exit 1; fi
printf '.global distractor\ndistractor: .quad missing\n' | as -o "$t/unused.o"
ar rcs "$t/libanswers.a" "$t/unused.o" "$t/answer.o"
ld/ld -L "$t" -o "$t/example" "$t/start.o" -lanswers
status=0
"$t/example" || status=$?
test "$status" = 42
if ld/ld -L "$t" -o "$t/bad" -lanswers "$t/start.o" 2>/dev/null; then exit 1; fi

# Link the freestanding C seed and use it to compile zeroc.
ld/ld -T ../zero/image.ld -o "$t/seed" ../zero/build/interpreter.o
test "$(wc -c < "$t/seed")" -lt 4096
"$t/seed" build/zeroc.zero -o "$t/zeroc.s" build/zeroc.zero
cmp build/zeroc.s "$t/zeroc.s"
