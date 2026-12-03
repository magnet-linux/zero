#!/bin/sh
# Bootstrap native ARM64 tools using the seed for the build machine.
set -eu
out=${1:?usage: bootstrap/arm64.sh OUTPUT_DIRECTORY}
mkdir -p "$out"
out=$(cd "$out" && pwd)
cd "$(dirname "$0")/.."
mkdir -p "$out/src" "$out/bin"
case $(uname -m) in
    aarch64) runtimes=arm64 ;;
    x86_64)  runtimes="x86_64 arm64"
             mkdir -p "$out/cross"
             make -C zero-cc build/zeroc as/as ld/ld ;;
    *) echo "unsupported build machine" >&2; exit 1 ;;
esac
bundle() {
    runtime=$1
    tool=$2
    shift 2
    cat "zero/lib/linux-$runtime.zero" zero/lib/memory.zero zero/lib/common.zero "$@" > "$tool.zero"
}
for runtime in $runtimes; do
    dir=$out/src
    if [ "$runtime" = x86_64 ]; then dir=$out/cross; fi
    bundle "$runtime" "$dir/zeroc-arm64" zeroc/zeroc.zero zeroc/emit-arm64.zero
    bundle "$runtime" "$dir/as-arm64" zero-cc/lib/elf.zero zero-cc/as/as.zero zero-cc/as/encode-arm64.zero
    bundle "$runtime" "$dir/ld-arm64" zero-cc/lib/elf.zero zero-cc/lib/archive.zero zero-cc/ld/ld.zero zero-cc/ld/reloc-arm64.zero
    bundle "$runtime" "$dir/cc-arm64" zero-cc/cc/driver.zero zero-cc/cc/driver-arm64.zero
    bundle "$runtime" "$dir/cc1-arm64" zero-cc/cc/token.zero zero-cc/cc/preprocess.zero \
        zero-cc/cc/fp-literal.zero zero-cc/cc/types.zero zero-cc/cc/expr.zero zero-cc/cc/emit.zero zero-cc/cc/init.zero \
        zero-cc/cc/complex.zero zero-cc/cc/fp-constant-arm64.zero zero-cc/cc/codegen-arm64.zero zero-cc/cc/asm-arm64.zero zero-cc/cc/cc.zero
done
bundle arm64 "$out/src/ar" zero-cc/lib/elf.zero zero-cc/lib/archive.zero zero-cc/ar/ar.zero
if [ "$runtimes" = arm64 ]; then
    # Each invocation interprets a different program with its own main.
    for tool in zeroc-arm64 as-arm64 ld-arm64; do
        zero/zero-arm64 "$out/src/zeroc-arm64.zero" -o "$out/$tool.s" "$out/src/$tool.zero"
        zero/zero-arm64 "$out/src/as-arm64.zero" -o "$out/$tool.o" "$out/$tool.s"
        zero/zero-arm64 "$out/src/ld-arm64.zero" -o "$out/bin/$tool" "$out/$tool.o"
    done
    buildbin=$out/bin
    remaining="ar cc1-arm64 cc-arm64"
else
    for tool in zeroc-arm64 as-arm64 ld-arm64 cc1-arm64 cc-arm64; do
        set --
        if [ "$tool" = cc1-arm64 ]; then set -- --max-depth=8192; fi
        zero-cc/build/zeroc "$@" -o "$out/cross/$tool.s" "$out/cross/$tool.zero"
        zero-cc/as/as -o "$out/cross/$tool.o" "$out/cross/$tool.s"
        zero-cc/ld/ld -o "$out/cross/$tool" "$out/cross/$tool.o"
    done
    buildbin=$out/cross
    remaining="zeroc-arm64 as-arm64 ld-arm64 ar cc1-arm64 cc-arm64"
fi
for tool in $remaining; do
    set --
    if [ "$tool" = cc1-arm64 ]; then set -- --max-depth=8192; fi
    "$buildbin/zeroc-arm64" "$@" -o "$out/$tool.s" "$out/src/$tool.zero"
    "$buildbin/as-arm64" -o "$out/$tool.o" "$out/$tool.s"
    "$buildbin/ld-arm64" -o "$out/bin/$tool" "$out/$tool.o"
done
for tool in zeroc as ld cc; do ln -sf "$tool-arm64" "$out/bin/$tool"; done
