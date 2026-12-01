#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
if printf '.intel_syntax noprefix\nmov rax,\n' | as/as -o "$t/bad.o" 2>/dev/null; then exit 1; fi
printf '.include "att.s"\n' | as/as -I as/tests -o "$t/att.o"
ld -o "$t/att" "$t/att.o"
status=0
"$t/att" || status=$?
test "$status" = 42
