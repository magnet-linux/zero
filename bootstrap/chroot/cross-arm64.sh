#!/bin/sh
# Runs inside the completed, offline x86-64 Zero bootstrap root.
set -eu
jobs=${1:?supply parallel build jobs}
build=x86_64-unknown-linux-musl
target=aarch64-unknown-linux-musl
prefix=/opt/cross
root=/arm64
trees=/src
work=/build/arm64
export PATH="$prefix/bin:/usr/bin:/bin" SHELL=/bin/sh CONFIG_SHELL=/bin/sh
export LD_LIBRARY_PATH='' FORCE_UNSAFE_CONFIGURE=1 MAKEINFO=true
export SED=/usr/bin/sed GREP=/bin/grep EGREP='/bin/grep -E' FGREP='/bin/grep -F'
export CFLAGS=-O1 CXXFLAGS=-O1 LDFLAGS=-static
mkdir -p "$work" "$root/usr/lib" "$root/proc" "$root/dev" "$root/tmp"
chmod 1777 "$root/tmp"
if [ ! -e "$root/lib" ]; then ln -s usr/lib "$root/lib"; fi

make_stage() { make -j"$jobs" SHELL=/bin/sh MAKEINFO=true "$@"; }
stage() {
    name=$1
    shift
    if [ -f "$work/$name.done" ]; then return; fi
    mkdir -p "$work/$name"
    (cd "$work/$name"; "$@")
    touch "$work/$name.done"
}
binutils_build() {
    host=$1
    dest=$2
    toolprefix=$3
    confprefix=$4
    CC="${toolprefix}gcc" CXX="${toolprefix}g++" AR="${toolprefix}ar" RANLIB="${toolprefix}ranlib" \
        /bin/sh "$trees/binutils-2.40/configure" --build="$build" --host="$host" --target="$target" \
        --prefix="$confprefix" --disable-nls --disable-werror --disable-shared --enable-static \
        --disable-gdb --disable-gprof --disable-gprofng --disable-gold --disable-sim \
        --disable-default-execstack --enable-deterministic-archives --disable-plugins --disable-libctf --without-zstd
    make_stage all-binutils all-gas all-ld
    make_stage DESTDIR="$dest" install-binutils install-gas install-ld
}
busybox_build() {
    # The Zero build driver generates the same applet set as the x86-64 release.
    dest=$(mktemp -d "$PWD/install.XXXXXX")
    /usr/bin/zero /recipes/build.zero busybox-test "$trees/busybox-1.38.0" /recipes "$PWD" \
        "$prefix/bin/$target-gcc" "$root" "$dest/bin"
    mkdir -p "$root/bin"
    cp -af "$dest/bin/." "$root/bin/"
}

native_utility() {
    tree=$1
    shift
    CFLAGS="$CFLAGS -std=gnu11" CC="$target-gcc" AR="$target-ar" RANLIB="$target-ranlib" \
        /bin/sh "$trees/$tree/configure" --build="$build" --host="$target" \
        --prefix=/usr --disable-nls "$@"
    make_stage
    make_stage DESTDIR="$root" install
}
native_utilities() {
    stage native-make native_utility make-4.2.1 --without-guile
    stage native-sed native_utility sed-4.9 --disable-acl --without-selinux
    stage native-m4 native_utility m4-1.4.19
}
if [ "${2:-}" = native-backport-tools ]; then
    prefix=${3:?supply the Linaro cross compiler prefix}
    PATH="$prefix/bin:$PATH"
    stage busybox busybox_build
    stage native-binutils binutils_build "$target" "$root" "$target-" /usr
    native_utilities
    exit 0
fi
stage cross-binutils binutils_build "$build" '' '' "$prefix"

gcc_sources() {
    # GCC's build requires GNU-compatible awk regexes and installable headers.
    mkdir -p gcc
    for entry in "$trees/gcc-16.2.0"/*; do
        name=${entry##*/}
        if [ "$name" != gcc ] && [ ! -e "$name" ]; then ln -s "$entry" "$name"; fi
    done
    for entry in "$trees/gcc-16.2.0/gcc"/*; do
        name=${entry##*/}
        case "$name" in
        opt-functions.awk) sed '/gsub .*regex )/s/"[^"]*"/"[+]"/g' "$entry" >"gcc/$name" ;;
        config.build) sed 's/^build_install_headers_dir=install-headers-tar$/build_install_headers_dir=install-headers-cp/' "$entry" >"gcc/$name" ;;
        *) test -e "gcc/$name" || ln -s "$entry" "gcc/$name" ;;
        esac
    done
    for package in gmp-6.3.0 mpfr-4.2.2 mpc-1.3.1; do
        test -e "${package%%-*}" || ln -s "$trees/$package" "${package%%-*}"
    done
}

# fixincludes inspects the target headers while building the compiler.
# musl generates and installs them with sed, without a target C compiler.
musl_headers() {
    make_stage -f "$trees/musl-1.2.5/Makefile" srcdir="$trees/musl-1.2.5" \
        ARCH=aarch64 prefix=/usr DESTDIR="$root" install-headers
}
stage musl-headers musl_headers
if [ "${2:-}" = prerequisites ]; then exit 0; fi
stage gcc-source gcc_sources

gcc_config() {
    /bin/sh "$work/gcc-source/configure" --build="$build" --target="$target" \
        --enable-languages=c,c++ --enable-threads=posix --disable-bootstrap \
        --with-native-system-header-dir=/usr/include --enable-checking=release \
        '--with-specs=%{!shared:%{!r:-static}}' --disable-multilib --disable-nls --disable-shared --enable-static \
        --disable-werror --disable-libgomp --disable-libitm --disable-libquadmath --disable-libsanitizer \
        --disable-libssp --disable-libvtv --disable-libstdcxx-pch --disable-libcc1 --disable-libgdiagnostics \
        --disable-libgcobol --disable-libgrust --disable-lto --disable-plugin --without-isl --without-zstd "$@"
}
cross_compiler() {
    if [ ! -f Makefile ]; then gcc_config --host="$build" --prefix="$prefix" --with-sysroot="$root"; fi
    make_stage all-gcc
    make_stage install-gcc
}
stage cross-gcc cross_compiler

musl_config() {
    CC="$target-gcc" /bin/sh "$trees/musl-1.2.5/configure" --target="$target" \
        --prefix=/usr --syslibdir=/lib --disable-shared --disable-wrapper
    make_stage DESTDIR="$root" install-headers
}
stage musl musl_config

libgcc_build() {
    cd "$work/cross-gcc"
    make_stage all-target-libgcc
    make_stage install-target-libgcc
}
stage libgcc libgcc_build

musl_build() {
    cd "$work/musl"
    make_stage
    make_stage DESTDIR="$root" install
}
stage libc musl_build

target_libraries() {
    cd "$work/cross-gcc"
    make_stage "all-target-$1"
    make_stage "install-target-$1"
}
stage libatomic target_libraries libatomic
stage libstdcpp target_libraries libstdc++-v3

stage busybox busybox_build
stage native-binutils binutils_build "$target" "$root" "$target-" /usr

native_compiler() {
    export CC="$target-gcc" CXX="$target-g++" AR="$target-ar" RANLIB="$target-ranlib" NM="$target-nm"
    export CC_FOR_BUILD=gcc CXX_FOR_BUILD=g++ CC_FOR_TARGET="$CC" CXX_FOR_TARGET="$CXX"
    gcc_config --host="$target" --prefix=/usr --with-sysroot=/ --with-build-sysroot="$root" \
        --with-as=/usr/bin/as --with-ld=/usr/bin/ld
    make_stage all-gcc
    make_stage DESTDIR="$root" install-gcc
    # Install target runtime archives and headers from the matching cross build.
    dir=lib/gcc/$target/16.2.0
    for f in "$prefix/$dir"/*.a "$prefix/$dir"/*.o; do cp "$f" "$root/usr/$dir/"; done
    cp -R "$prefix/$target/include/c++" "$root/usr/include/"
    mkdir -p "$root/usr/lib64"
    cp -a "$prefix/$target/lib64/"*.a "$root/usr/lib64/"
    ln -sf gcc "$root/usr/bin/cc"
}
stage native-gcc native_compiler

native_utilities
