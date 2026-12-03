#!/bin/sh
# This shell and every program in its PATH were built inside this root.
set -eu
mkdir -p /usr/bin /opt /build
ln -s usr/lib /lib
for tool in as ar ld cc; do ln -s "../zero-tools/$tool/$tool" "/bin/$tool"; done
for recipe in build-tools text-tools; do
    /bin/sh "/bootstrap/$recipe.sh"
    rm -rf /build
    mkdir /build
done
for version in 4.7.4 9.5.0 16.2.0; do
    if [ "$version" = 4.7.4 ] && [ "$(uname -m)" = aarch64 ]; then
        CC='/zero-tools/cc/cc --sysroot=/' CC_FOR_BUILD='/zero-tools/cc/cc --sysroot=/' CFLAGS=-O0 LDFLAGS=-static \
            /bin/sh /bootstrap/linaro-arm64.sh /src/gcc-linaro-4.7-2013.05 /build/linaro /opt/gcc-4.7.4 "$JOBS"
    else
        /bin/sh /bootstrap/gcc.sh "$version"
    fi
    rm -rf /build
    mkdir /build
done
/bin/sh /bootstrap/rebuild.sh
cp /bootstrap/zero-root /usr/bin/zero-root
cd /
rm -rf /build /tmp /bootstrap
mkdir /tmp
chmod 1777 /tmp
