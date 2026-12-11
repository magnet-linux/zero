#!/bin/sh
set -eu
assembler=${ZERO_AS:-as}
linker=${ZERO_LD:-ld}
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cat "lib/linux-${2:-x86_64}.zero" lib/memory.zero lib/tests/memory.zero > "$t/memory.zero"
check_memory() {
    test "$("$@" test)" = 42
    for mode in negative overflow mapping; do
        status=0
        "$@" "$mode" > /dev/null 2>"$t/error" || status=$?
        test "$status" = 1
        case "$mode" in
            mapping) message='zero: out of memory' ;;
            *) message='zero: invalid allocation size' ;;
        esac
        test "$(cat "$t/error")" = "$message"
    done
}
check_memory "${1:-./zero}" "$t/memory.zero"
if [ -n "${ZEROC:-}" ]; then
    "$ZEROC" -o "$t/memory.s" "$t/memory.zero"
    "$assembler" -o "$t/memory.o" "$t/memory.s"
    "$linker" -o "$t/memory" "$t/memory.o"
    check_memory "$t/memory"
fi
