#!/usr/bin/env bash
set -euo pipefail
archive=$(realpath "${1:?supply the release tarball}")
dest=$(dirname "$archive")
name=$(basename "$archive" .tar.gz)
version=${name#zero-}
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
tar -xzf "$archive" -C "$root"
cd "$root/$name"
if [[ $(uname -m) == aarch64 ]]; then
    output=$(nix-build zero-cc/tests/bootstrap/native-system-arm64.nix --cores "${JOBS:-$(nproc)}" --no-out-link)
    mkdir "$root/system"
    tar -C "$root/system" -xf "$output/zero-gcc-musl-arm64-linux.tar.gz"
    reference=$(nix-build zero/tests/arm64-seed.nix --no-out-link)
    cmp "$reference" "$root/system/usr/bin/zero"
    ./bootstrap/prepare.sh "$root/sources" arm64
    ./bootstrap/native-arm64.sh "$root/sources" "$root/musl" "${JOBS:-$(nproc)}" musl
    .github/binary-archives.sh "$version" "$root/system" "$root/musl" "$root/sources" "$dest"
    exit 0
fi
nix-shell zero/tests/shell.nix --run 'make -C zero check && make -C zeroc check && make -C zero-cc check check-bootstrap && make -C zero build/host-zero CC=gcc'
./bootstrap/prepare.sh "$root/sources"
./zero/zero bootstrap/bootstrap.zero "$root/sources" "$root/system" "${JOBS:-$(nproc)}"
"$root/system/usr/bin/zero-root" run "$root/system" /bin/sh -ec \
    'test "$$" = 1 && test "$(readlink /proc/1/root)" = / && /usr/bin/gcc --version'
reference=$(nix-build ./zero/tests --no-out-link)
cmp "$root/system/usr/bin/zero" "$reference"

# Exercise the alternate interpreter across chroot and compare its native tools.
./zero/build/host-zero bootstrap/bootstrap.zero "$root/sources" "$root/host-tools" 1 musl
cmp zero/build/host-zero "$root/host-tools/bootstrap/zero"
cmp zero/zero "$root/host-tools/bootstrap/expected-zero"
diff -r "$root/system/zero-tools" "$root/host-tools/zero-tools"

.github/binary-archives.sh "$version" "$root/system" "$root/host-tools" "$root/sources" "$dest"
