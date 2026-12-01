#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir "$t/one" "$t/two"
compiler=build/zeroc
assembler=as/as
linker=ld/ld
for stage in "$t/one" "$t/two"; do
    for tool in zeroc as ld ar cc cc1; do
        expected="$tool/$tool"
        if [ "$tool" = zeroc ]; then expected=build/zeroc; fi
        set --
        if [ "$tool" = cc1 ]; then
            expected=cc/cc1
            set -- --max-depth=8192
        fi
        "$compiler" "$@" -o "$stage/$tool.s" "build/$tool.zero"
        "$assembler" -o "$stage/$tool.o" "$stage/$tool.s"
        "$linker" -o "$stage/$tool" "$stage/$tool.o"
        cmp "$expected" "$stage/$tool"
    done
    "$stage/ar" rcs "$stage/tools.a" "$stage/as.o" "$stage/ld.o"
    compiler="$stage/zeroc"
    assembler="$stage/as"
    linker="$stage/ld"
done
cmp "$t/one/tools.a" "$t/two/tools.a"
