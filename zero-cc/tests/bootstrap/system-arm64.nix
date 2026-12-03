{ x86System ? import ./default.nix }:
let
  pkgs = import ../../../zero/tests/nixpkgs.nix;
  inherit (pkgs) lib;
  inherit (import ./arm64-archives.nix { inherit pkgs; }) fetch;
  names = [
    "gcc-16.2.0.tar.xz" "binutils-2.40.tar.xz" "musl-1.2.5.tar.gz" "busybox-1.38.0.tar.bz2"
    "gmp-6.3.0.tar.bz2" "mpfr-4.2.2.tar.bz2" "mpc-1.3.1.tar.gz"
    "make-4.2.1.tar.gz" "sed-4.9.tar.xz" "m4-1.4.19.tar.xz"
  ];
  archives = map fetch names;
in pkgs.runCommand "zero-gcc-musl-arm64-system" {} ''
  set -eu -o pipefail
  root=$TMPDIR/root
  mkdir "$root"
  tar -C "$root" -xf ${x86System}/zero-gcc-musl-x86_64-linux.tar.gz
  mkdir -p "$root/src" "$root/recipes"
  for archive in ${lib.escapeShellArgs (map toString archives)}; do
    tar -C "$root/src" -xf "$archive"
  done
  cp ${../../../bootstrap/chroot/cross-arm64.sh} "$root/recipes/cross-arm64.sh"
  ${import ./arm64-busybox.nix { inherit lib; }}
  "$root/usr/bin/zero-root" run "$root" /bin/sh /recipes/cross-arm64.sh "$NIX_BUILD_CORES"
  mkdir "$out"
  tar -C "$root/arm64" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
    gzip -n > "$out/zero-gcc-musl-arm64-linux.tar.gz"
''
