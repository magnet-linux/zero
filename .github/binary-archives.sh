#!/usr/bin/env bash
# Package a verified bootstrap and run each binary distribution after extraction.
set -euo pipefail
version=${1:?supply the Zero release version}
system=${2:?supply the complete bootstrap root}
musl=${3:?supply the musl stage root}
sources=${4:?supply the unpacked upstream sources}
dest=${5:?supply the output directory}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]]
mkdir -p "$dest"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
case $(uname -m) in
    aarch64) arch=arm64; seed=zero/zero-arm64 ;;
    x86_64) arch=x86_64; seed=zero/zero-x86_64 ;;
    *) echo "Unsupported release architecture" >&2; exit 1 ;;
esac
suffix=$version-$arch-linux
cc=zero-cc-$suffix
bb=zero-busybox-$suffix
gcc=zero-gcc-musl-$suffix
mkdir -p "$work/packages" "$work/archives" "$work/test"

# Keep the sibling paths the zero-cc driver uses to locate its tools.
cp -a "$system/zero-tools" "$work/packages/$cc"
mkdir "$work/packages/$cc/sysroot"
# Use the early musl stage as the file list, and take the bytes from the
# finished seed-built root. Later stages add GNU headers and libraries to /usr.
(cd "$musl" && find usr -print0) |
    tar -C "$system" --null --no-recursion -T - -cf - |
    tar -C "$work/packages/$cc/sysroot" -xf -
diff -r "$musl/usr" "$work/packages/$cc/sysroot/usr"
install -D -m 644 "$sources/musl-1.2.5/COPYRIGHT" "$work/packages/$cc/share/licenses/musl/COPYRIGHT"
install -D -m 644 LICENSE "$work/packages/$cc/share/licenses/zero/LICENSE"

# Select the BusyBox applets by name. The final root also has GNU tools in /bin.
mkdir -p "$work/packages/$bb/bin"
cp -a "$system/bin/busybox" "$work/packages/$bb/bin/"
while IFS= read -r applet; do
    test "$(readlink "$system/bin/$applet")" = busybox
    cp -a "$system/bin/$applet" "$work/packages/$bb/bin/"
done < bootstrap/chroot/busybox.applets

# Preserve hard links, the /lib symlink, device mount points, and sticky /tmp.
cp -a "$system" "$work/packages/$gcc"
chmod 755 "$work/packages/$gcc"
share="$work/packages/$bb/usr/share"
install -D -m 644 "$sources/busybox-1.38.0/LICENSE" "$share/licenses/busybox/LICENSE"
install -D -m 644 "$sources/musl-1.2.5/COPYRIGHT" "$share/licenses/musl/COPYRIGHT"
mkdir -p "$share/src"
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
    -C "$sources" -cf - busybox-1.38.0 | gzip -n > "$share/src/busybox-1.38.0.tar.gz"
cp -a "$share/." "$work/packages/$gcc/usr/share/"
licenses="$work/packages/$gcc/usr/share/licenses"
install -D -m 644 LICENSE "$licenses/zero/LICENSE"
for project in gcc-16.2.0 binutils-2.40 make-4.2.1 sed-4.9 m4-1.4.19 gmp-6.3.0 mpfr-4.2.2 mpc-1.3.1; do
    mkdir -p "$licenses/$project"
    cp "$sources/$project"/COPYING* "$licenses/$project/"
done
cp bootstrap/sources.lock "$work/packages/$gcc/usr/share/src/"
if [[ $arch == arm64 ]]; then
    cp bootstrap/sources-arm64.lock "$work/packages/$gcc/usr/share/src/"
    for name in "$cc" "$bb" "$gcc"; do
        install -D -m 644 "$sources/gcc-linaro-4.7-2013.05/COPYING3" "$work/packages/$name/usr/share/licenses/libgcc/COPYING3"
        install -D -m 644 "$sources/gcc-linaro-4.7-2013.05/COPYING.RUNTIME" "$work/packages/$name/usr/share/licenses/libgcc/COPYING.RUNTIME"
    done
fi

for name in "$cc" "$bb" "$gcc"; do
    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
        -C "$work/packages" -cf - "$name" | gzip -n > "$work/archives/$name.tar.gz"
    tar -xzf "$work/archives/$name.tar.gz" -C "$work/test"
done

cd "$work/test"
printf '%s\n' '#include <stdio.h>' 'int main(void) { return puts("musl") < 0; }' > hello.c
"./$cc/cc/cc" --sysroot="$PWD/$cc/sysroot" -c hello.c -o hello.o
"./$cc/ar/ar" rcs hello.a hello.o
"./$cc/cc/cc" --sysroot="$PWD/$cc/sysroot" hello.a -o hello
test "$(./hello)" = musl
test "$(env -i PATH="$PWD/$bb/bin" "./$bb/bin/sh" -c 'printf "yes\n" | grep yes')" = yes

launcher="$PWD/$gcc/usr/bin/zero-root"
"$launcher" run "$PWD/$gcc" /bin/sh -ec 'test "$$" = 1 && gcc --version && g++ --version'
"$launcher" run "$PWD/$gcc" /bin/sh -ec 'gcc -x c - -o /tmp/hello && /tmp/hello' < hello.c | grep -Fx musl
printf '%s\n' '#include <vector>' 'int main() { std::vector<int> v(2, 21); return v[0]+v[1] != 42; }' |
    "$launcher" run "$PWD/$gcc" /bin/sh -ec 'g++ -x c++ - -o /tmp/hello-cxx && /tmp/hello-cxx'
cd - >/dev/null
cmp "$seed" "$work/test/$gcc/usr/bin/zero"
mv "$work/archives/"*.tar.gz "$dest/"
