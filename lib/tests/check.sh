#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
cat lib/memory.zero lib/tests/memory.zero > "$t/memory.zero"
zeroc/zeroc -o "$t/memory.s" "$t/memory.zero"
as/as -o "$t/memory.o" "$t/memory.s"
ld/ld -o "$t/memory" "$t/memory.o"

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
check_memory zero/zero "$t/memory.zero"
check_memory "$t/memory"
