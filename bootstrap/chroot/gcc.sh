#!/bin/sh
set -eu
version=$1
export FORCE_UNSAFE_CONFIGURE=1
export SHELL=/bin/sh CONFIG_SHELL=/bin/sh LC_ALL=C MAKEINFO=true
export SED=/usr/bin/sed GREP=/bin/grep EGREP='/bin/grep -E' FGREP='/bin/grep -F'
export AS=/usr/bin/as AR=/usr/bin/ar LD=/usr/bin/ld NM=/usr/bin/nm RANLIB=/usr/bin/ranlib
export LDFLAGS=-static LDFLAGS_FOR_TARGET=-static
triplet=$(uname -m)-unknown-linux-musl
prefix=/opt/gcc-$version
export PATH=/usr/bin:/bin
case "$version" in
    4.7.4) gmp=4.3.2; mpfr=2.4.2; mpc=0.8.1
           triplet=x86_64-unknown-linux-gnu
           set -- --disable-build-with-cxx --disable-decimal-float --disable-dependency-tracking
           export CC="/bin/cc --sysroot=/"
           unset CXX ;;
    9.5.0) previous=/opt/gcc-4.7.4; gmp=6.1.0; mpfr=3.1.4; mpc=1.0.3; set -- ;;
    16.2.0) previous=/opt/gcc-9.5.0; prefix=/usr; gmp=6.3.0; mpfr=4.2.2; mpc=1.3.1; set -- ;;
    *) echo "unsupported GCC release $version" >&2; exit 2 ;;
esac
if [ "$version" != 4.7.4 ]; then
    PATH=$previous/bin:$PATH
    export CC=$previous/bin/gcc CXX=$previous/bin/g++ CFLAGS=-O1 CXXFLAGS=-O1
fi
echo "Building GCC $version with $CC"
tree=/src/gcc-$version
work=/build/gcc-$version
mkdir -p "$work/source" "$work/obj"
cd "$work"
# Keep release files in /src and stage bootstrap-specific edits under /build.
for entry in "$tree"/*; do
    name=${entry##*/}
    case "$name" in gcc) continue ;; libcpp|libstdc++-v3) [ "$version" != 4.7.4 ] || continue ;; esac
    test -e "source/$name" || ln -s "$entry" "source/$name"
done
mkdir -p source/gcc
for entry in "$tree/gcc"/*; do
    name=${entry##*/}
    case "$name" in
        # A bracket expression quotes '+' in every awk's regex and replacement syntax.
        opt-functions.awk) sed '/gsub .*regex )/s/"[^"]*"/"[+]"/g' "$entry" >source/gcc/opt-functions.tmp
                           mv -f source/gcc/opt-functions.tmp source/gcc/opt-functions.awk ;;
        config.build) sed 's/^build_install_headers_dir=install-headers-tar$/build_install_headers_dir=install-headers-cp/' "$entry" >source/gcc/config.build ;;
        *) test -e "source/gcc/$name" || ln -s "$entry" "source/gcc/$name" ;;
    esac
done
if [ "$version" = 4.7.4 ]; then
    # GCC 4.7 predates SOURCE_DATE_EPOCH. Keep its release source pristine.
    if [ -L source/libcpp ]; then rm source/libcpp; fi
    mkdir -p source/libcpp
    for entry in "$tree/libcpp"/*; do
        name=${entry##*/}
        case "$name" in
            macro.c) sed -f /bootstrap/gcc-4.7-time.sed "$entry" >source/libcpp/macro.tmp
                     mv -f source/libcpp/macro.tmp source/libcpp/macro.c ;;
            *) test -e "source/libcpp/$name" || ln -s "$entry" "source/libcpp/$name" ;;
        esac
    done
    mkdir -p source/libstdc++-v3
    for entry in "$tree/libstdc++-v3"/*; do
        name=${entry##*/}
        case "$name" in
            configure.host) sed 's|os_include_dir="os/gnu-linux"|os_include_dir="os/generic"|' "$entry" >source/libstdc++-v3/configure.host ;;
            *) test -e "source/libstdc++-v3/$name" || ln -s "$entry" "source/libstdc++-v3/$name" ;;
        esac
    done
fi
for package in gmp-$gmp mpfr-$mpfr mpc-$mpc; do
    dest=source/${package%%-*}
    test -e "$dest" || ln -s "/src/$package" "$dest"
done
cd obj
/bin/sh ../source/configure --prefix="$prefix" --build="$triplet" --host="$triplet" --target="$triplet" \
    --enable-languages=c,c++ --enable-threads=posix --enable-checking=release --disable-bootstrap \
    --with-sysroot=/ --with-native-system-header-dir=/usr/include --with-as="$AS" --with-ld="$LD" \
    '--with-specs=%{!shared:%{!r:-static}}' --disable-multilib --disable-nls --disable-shared \
    --enable-static --disable-werror --disable-libgomp --disable-libitm --disable-libmudflap \
    --disable-libquadmath --disable-libsanitizer --disable-libssp --disable-libvtv --disable-libstdcxx-pch \
    --disable-libcc1 --disable-libcilkrts --disable-libmpx --disable-libgdiagnostics --disable-libgcobol \
    --disable-libgrust --disable-liboffloadmic --disable-lto --disable-plugin --without-isl --without-zstd "$@"
jobs=${JOBS:-$(nproc)}
make -j"$jobs" SHELL=/bin/sh MAKEINFO=true
make -j"$jobs" SHELL=/bin/sh MAKEINFO=true install
if [ "$version" = 16.2.0 ]; then ln -sf gcc /usr/bin/cc; fi
