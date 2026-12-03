#!/bin/sh
set -eu
export FORCE_UNSAFE_CONFIGURE=1
export SHELL=/bin/sh CONFIG_SHELL=/bin/sh LC_ALL=C MAKEINFO=true
export CC="/bin/cc --sysroot=/"
export GREP=/bin/grep SED=/bin/sed EGREP='/bin/grep -E' FGREP='/bin/grep -F'
jobs=${JOBS:-$(/bin/nproc)}
triplet=$(uname -m)-pc-linux-musl
export PATH=/usr/bin:/bin
# The seed preprocessor omits line markers from -E. Gnulib normally
# reads those markers to discover the absolute name of each system header.
export CPPFLAGS="-I/ -D_GL_EXTERN_INLINE_STDHEADER_BUG"
for header in $(cd /usr/include && find . -name '*.h'); do
    header=${header#./}
    key=$(printf '%s' "$header" | tr '/.-' '___')
    export "gl_cv_next_${key}=\"/usr/include/$header\""
done
build_tool() {
    package=$1
    shift
    echo "Building $package"
    mkdir -p "/build/$package"
    cd "/build/$package"
    /bin/sh "/src/$package/configure" --prefix=/usr --build="$triplet" --disable-nls \
        --disable-dependency-tracking --disable-shared
    make -j"$jobs" SHELL=/bin/sh MAKEINFO=true
    for exe do cp "$exe" /usr/bin/; done
}
build_tool sed-4.9 sed/sed
export SED=/usr/bin/sed
build_tool m4-1.4.19 src/m4
