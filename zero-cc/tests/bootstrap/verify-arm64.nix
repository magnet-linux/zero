{ system ? import ./system-arm64.nix {} }:
let
  pinned = import ../../../zero/tests/nixpkgs.nix;
  arm = import pinned.path { system = "aarch64-linux"; };
in arm.runCommand "zero-verified-gcc-musl-arm64-system" {
  nativeBuildInputs = [ arm.util-linux ];
} ''
  set -eu -o pipefail
  root=$TMPDIR/root
  mkdir "$root"
  tar -C "$root" -xf ${system}/zero-gcc-musl-arm64-linux.tar.gz
  mkdir -p "$root/tmp/verify" "$root/dev"
  touch "$root/dev/null"
  cp ${../../../zero/zero-arm64} "$root/tmp/verify/expected-zero"
  cp ${../../../zero/zero.c} "$root/tmp/verify/zero.c"
  cp ${../../../zero/image.ld} "$root/tmp/verify/image.ld"
  cp ${../../../bootstrap/chroot/strip-sections.c} "$root/tmp/verify/strip-sections.c"
  cp ${../../../bootstrap/chroot/rebuild-arm64.sh} "$root/tmp/verify/rebuild.sh"
  unshare --user --map-root-user --mount --net --propagation private sh -ec '
    mount --bind /dev/null "$1/dev/null"
    exec chroot "$1" /bin/env -i PATH=/usr/bin:/bin HOME=/tmp LC_ALL=C SOURCE_DATE_EPOCH=0 /bin/sh /tmp/verify/rebuild.sh
  ' sh "$root"
  rm -r "$root/tmp/verify"
  mkdir "$out"
  tar -C "$root" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
    gzip -n > "$out/zero-gcc-musl-arm64-linux.tar.gz"
''
