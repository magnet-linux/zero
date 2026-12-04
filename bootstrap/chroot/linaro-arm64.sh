#!/bin/sh
# Build Linaro GCC natively on ARM64 with the bootstrap C compiler.
set -eu
src=$(cd "${1:?supply an extracted gcc-linaro-4.7-2013.05 tree}" && pwd)
mkdir -p "${2:?supply a separate build directory}" "${3:?supply the installation prefix}"
work=$(cd "$2" && pwd)
prefix=$(cd "$3" && pwd)
jobs=${4:-1}
target=aarch64-unknown-linux-gnu
export CC="${CC:-gcc}" CFLAGS="${CFLAGS:--O0 -g0 -std=gnu89 -fcommon}" SHELL=/bin/sh CONFIG_SHELL=/bin/sh LC_ALL=C
# gcc/configure tests preprocessing an empty C++ unit even in a C-only build.
export CXXCPP="$CC -E"
# Mirror only directories containing a local edit. Their other files link to
# the read-only upstream tree. The original tarball remains reproducible.
stage_dir() {
    dir=$1
    skip=$2
    mkdir -p "$work/source/$dir"
    for entry in "$src/$dir"/*; do
        name=${entry##*/}
        case " $skip " in *" $name "*) continue ;; esac
        dest="$work/source/$dir/$name"
        test -e "$dest" || ln -s "$entry" "$dest"
    done
}
mkdir -p "$work/obj"
stage_dir . 'gcc libgcc libstdc++-v3'
stage_dir gcc 'opt-functions.awk config.build'
sed '/gsub .*regex )/s/"[^"]*"/"[+]"/g' "$src/gcc/opt-functions.awk" >"$work/source/gcc/opt-functions.awk"
sed 's/^build_install_headers_dir=install-headers-tar$/build_install_headers_dir=install-headers-cp/' \
    "$src/gcc/config.build" >"$work/source/gcc/config.build"
stage_dir libgcc config
stage_dir libgcc/config aarch64
stage_dir libgcc/config/aarch64 linux-unwind.h
sed 's/struct ucontext uc;/ucontext_t uc;/' "$src/libgcc/config/aarch64/linux-unwind.h" \
    >"$work/source/libgcc/config/aarch64/linux-unwind.h"
stage_dir libstdc++-v3 configure.host
sed 's|os_include_dir="os/gnu-linux"|os_include_dir="os/generic"|' \
    "$src/libstdc++-v3/configure.host" >"$work/source/libstdc++-v3/configure.host"
# The offline root supplies the same pinned prerequisites used for GCC 4.7 on x86-64.
for pkg in gmp-4.3.2 mpfr-2.4.2 mpc-0.8.1; do
    dep="$work/source/${pkg%%-*}"
    if [ -d "/src/$pkg" ] && [ ! -e "$dep" ]; then ln -s "/src/$pkg" "$dep"; fi
done
cd "$work/obj"
if [ ! -f Makefile ]; then
    CXX=false /bin/sh ../source/configure --build="$target" --host="$target" --target="$target" \
        --prefix="$prefix" --enable-languages=c,c++ --disable-build-with-cxx --disable-bootstrap \
        --disable-multilib --disable-nls --disable-shared --enable-static --disable-werror \
        --disable-libsanitizer --disable-libgomp --disable-libmudflap --disable-libssp \
        --disable-libquadmath --disable-libitm --disable-decimal-float --disable-lto \
        --disable-plugin --disable-libstdcxx-pch --disable-dependency-tracking \
        --disable-checking --without-isl --without-cloog --without-ppl \
        '--with-specs=%{!shared:%{!r:-static}}'
fi
build() { make -j"$jobs" SHELL=/bin/sh MAKEINFO=true "$@"; }
build all-gcc all-target-libgcc
build install-gcc install-target-libgcc
build all-target-libstdc++-v3
build install-target-libstdc++-v3
printf '%s\n' '#include <stdio.h>' 'int main(void) { return puts("linaro musl") < 0; }' > smoke.c
printf '%s\n' '#include <vector>' 'int main() {std::vector<int> x(2,21); return x[0]+x[1]!=42;}' > smoke.cc
"$prefix/bin/gcc" -static smoke.c -o smoke-c
"$prefix/bin/g++" -static smoke.cc -o smoke-cxx
test "$(./smoke-c)" = 'linaro musl'
./smoke-cxx
