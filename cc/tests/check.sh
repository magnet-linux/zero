#!/bin/sh
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cc/cc -S cc/tests/freestanding.c -o "$work/unit.s"
as/as -o "$work/unit.o" "$work/unit.s"
cc/cc -nostdlib -o "$work/run" cc/tests/entry.s "$work/unit.o"
status=0
"$work/run" || status=$?
test "$status" = 42
cc/cc -c cc/tests/freestanding.c -o "$work/again.o"
cmp "$work/unit.o" "$work/again.o"
printf '%s\n' 'int bad(void) { return 1 + ; }' > "$work/error.c"
if cc/cc -c "$work/error.c" -o "$work/error.o" 2>/dev/null; then exit 1; fi
test ! -e "$work/error.o"
cc/cc -c cc/tests/abi.c -o "$work/abi.o"
cc/cc -c cc/tests/abi-main.c -o "$work/caller.o"
${CC:-cc} -no-pie "$work/abi.o" cc/tests/abi-main.c -o "$work/host-caller"
"$work/host-caller"
${CC:-cc} -no-pie "$work/caller.o" cc/tests/abi.c -o "$work/zero-caller"
"$work/zero-caller"
