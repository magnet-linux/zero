#!/bin/sh
set -eu
export FORCE_UNSAFE_CONFIGURE=1
export SHELL=/bin/sh CONFIG_SHELL=/bin/sh LC_ALL=C MAKEINFO=true
export CC="/bin/cc --sysroot=/"
export GREP=/bin/grep SED=/bin/sed EGREP='/bin/grep -E' FGREP='/bin/grep -F'
jobs=${JOBS:-$(/bin/nproc)}
triplet=$(uname -m)-pc-linux-musl
PATH=/bin
export PATH
mkdir -p /usr/bin /build/make
cd /build/make
echo "Building GNU Make 4.2.1"
/bin/sh /src/make-4.2.1/configure --prefix=/usr --build="$triplet" --disable-nls --without-guile
/bin/sh ./build.sh
cp make /usr/bin/make

PATH=/usr/bin:/bin
echo "Building GNU binutils 2.40"
mkdir -p /build/binutils
cd /build/binutils
AR=/bin/ar RANLIB=: LD=/bin/ld lt_cv_sys_max_cmd_len=65536 \
    /bin/sh /src/binutils-2.40/configure --prefix=/usr --build="$triplet" \
    --disable-nls --disable-dependency-tracking --disable-werror --disable-shared --enable-static \
    --disable-gdb --disable-gprof --disable-gprofng --disable-gold --disable-sim \
    --disable-default-execstack --disable-plugins --disable-libctf --without-zstd --enable-deterministic-archives
make -j"$jobs" AR=/bin/ar RANLIB=: SHELL=/bin/sh MAKEINFO=true all-binutils all-gas all-ld
make AR=/bin/ar RANLIB=: SHELL=/bin/sh MAKEINFO=true install-binutils install-gas install-ld

[ "$(uname -m)" = x86_64 ] || exit 0

# GAS reverses operands for one Intel encoding. Both AT&T spellings must
# emit XCHG, including the form that GCC uses for an atomic exchange.
printf '.text\nxchgl %%eax,(%%rdi)\nxchgl (%%rdi),%%eax\n' > exchange.s
/usr/bin/as -o exchange.o exchange.s
/usr/bin/objcopy -j .text -O binary exchange.o exchange.bin
printf '\207\007\207\007' > expected.bin
cmp expected.bin exchange.bin
