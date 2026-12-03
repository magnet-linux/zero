#!/bin/sh
# Use the Linaro cross compiler to build the same compiler hosted on ARM64.
# Run after linaro-arm64.sh in the x86-64 Zero root.
set -eu
work=${1:?supply the completed Linaro cross build directory}
prefix=${2:?supply the Linaro cross installation prefix}
jobs=${3:-1}
host=aarch64-unknown-linux-musl
root=/arm64
export PATH="$prefix/bin:/opt/cross/bin:/usr/bin:/bin" SHELL=/bin/sh CONFIG_SHELL=/bin/sh
export SED=/usr/bin/sed GREP=/bin/grep EGREP='/bin/grep -E' FGREP='/bin/grep -F'
export CC="$host-gcc" CXX=false CXXCPP="$host-gcc -E" CFLAGS='-O0 -g0 -std=gnu89 -fcommon' LDFLAGS=-static
export AR="$host-ar" RANLIB="$host-ranlib" NM="$host-nm"
export CC_FOR_BUILD='gcc -std=gnu89' CXX_FOR_BUILD=g++ CC_FOR_TARGET="$CC" CXX_FOR_TARGET="$host-g++"

# The old GMP falls back to its generic CPU on AArch64. Its bundled config.sub
# predates the resulting none-unknown-linux-musl triplet.
src=$work/native-source
mkdir -p "$src"
for entry in "$work/source"/*; do
    name=${entry##*/}
    case "$name" in
        gmp|mpfr|mpc)
            mkdir -p "$src/$name"
            for f in "$entry"/*; do
                part=${f##*/}
                test "$part" != config.sub || f=/src/binutils-2.40/config.sub
                test -e "$src/$name/$part" || ln -s "$f" "$src/$name/$part"
            done ;;
        *) test -e "$src/$name" || ln -s "$entry" "$src/$name" ;;
    esac
done
mkdir -p "$work/native"
cd "$work/native"
if [ ! -f Makefile ]; then
    /bin/sh "$src/configure" --build=x86_64-unknown-linux-gnu --host="$host" --target="$host" \
        --prefix=/usr --enable-languages=c,c++ --disable-build-with-cxx --disable-bootstrap \
        --disable-multilib --disable-nls --disable-shared --enable-static --disable-werror \
        --disable-libsanitizer --disable-libgomp --disable-libmudflap --disable-libssp \
        --disable-libquadmath --disable-libitm --disable-decimal-float --disable-lto --disable-plugin \
        --disable-libstdcxx-pch --disable-dependency-tracking --disable-checking --without-isl \
        --without-cloog --without-ppl --with-sysroot=/ --with-build-sysroot="$root" \
        --with-as=/usr/bin/as --with-ld=/usr/bin/ld '--with-specs=%{!shared:%{!r:-static}}'
fi
make -j"$jobs" SHELL=/bin/sh MAKEINFO=true all-gcc
make -j"$jobs" SHELL=/bin/sh MAKEINFO=true DESTDIR="$root" install-gcc
dir=lib/gcc/$host/4.7.4
cp "$prefix/$dir/"*.a "$prefix/$dir/"*.o "$root/usr/$dir/"
cp -R "$prefix/$host/include/c++" "$root/usr/include/"
cp -a "$prefix/$host/lib/"*.a "$root/usr/lib/"
ln -sf gcc "$root/usr/bin/cc"
