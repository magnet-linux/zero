#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir "$t/one" "$t/two"
compiler=zeroc/zeroc
assembler=as/as
linker=ld/ld
for stage in "$t/one" "$t/two"; do
    for tool in zeroc as ld ar; do
        "$compiler" -o "$stage/$tool.s" "build/$tool.zero"
        "$assembler" -o "$stage/$tool.o" "$stage/$tool.s"
        "$linker" -o "$stage/$tool" "$stage/$tool.o"
        cmp "$tool/$tool" "$stage/$tool"
    done
    "$stage/ar" rcs "$stage/tools.a" "$stage/as.o" "$stage/ld.o"
    compiler="$stage/zeroc"
    assembler="$stage/as"
    linker="$stage/ld"
done
cmp "$t/one/tools.a" "$t/two/tools.a"
