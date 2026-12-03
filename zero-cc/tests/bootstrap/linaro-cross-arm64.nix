{ x86System ? import ./default.nix }:
let
  pkgs = import ../../../zero/tests/nixpkgs.nix;
  inherit (pkgs) lib;
  inherit (import ./arm64-archives.nix { inherit pkgs; }) fetch backport;
  archives = backport ++ map fetch [ "musl-1.2.5.tar.gz" "binutils-2.40.tar.xz" "busybox-1.38.0.tar.bz2"
    "make-4.2.1.tar.gz" "sed-4.9.tar.xz" "m4-1.4.19.tar.xz" ];
in pkgs.runCommand "zero-cc-linaro-arm64-cross" {} ''
  set -eu -o pipefail
  root=$TMPDIR/root
  mkdir "$root"
  tar -C "$root" -xf ${x86System}/zero-gcc-musl-x86_64-linux.tar.gz
  mkdir -p "$root/src" "$root/recipes"
  for archive in ${lib.escapeShellArgs (map toString archives)}; do
    tar -C "$root/src" -xf "$archive"
  done
  cp ${../../../bootstrap/chroot/cross-arm64.sh} "$root/recipes/cross.sh"
  cp ${../../../bootstrap/chroot/linaro-arm64.sh} "$root/recipes/linaro.sh"
  cp ${../../../bootstrap/chroot/linaro-native-arm64.sh} "$root/recipes/native.sh"
  ${import ./arm64-busybox.nix { inherit lib; }}
  "$root/usr/bin/zero-root" run "$root" /bin/sh /recipes/cross.sh "$NIX_BUILD_CORES" prerequisites
  "$root/usr/bin/zero-root" run "$root" /bin/sh /recipes/linaro.sh \
    /src/gcc-linaro-4.7-2013.05 /build/linaro /opt/linaro "$NIX_BUILD_CORES"
  test "$(${pkgs.qemu}/bin/qemu-aarch64 "$root/build/linaro/obj/smoke-c")" = 'linaro musl'
  ${pkgs.qemu}/bin/qemu-aarch64 "$root/build/linaro/obj/smoke-cxx"
  "$root/usr/bin/zero-root" run "$root" /bin/sh /recipes/native.sh /build/linaro /opt/linaro "$NIX_BUILD_CORES"
  "$root/usr/bin/zero-root" run "$root" /bin/sh /recipes/cross.sh "$NIX_BUILD_CORES" native-backport-tools /opt/linaro
  mkdir "$out"
  cp "$root/build/linaro/obj/"smoke-{c,cxx} "$out/"
  tar -C "$root" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
    -cf - opt/{cross,linaro} arm64 | gzip -n > "$out/linaro-cross-musl-arm64.tar.gz"
  tar -C "$root/arm64" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
    gzip -n > "$out/gcc-linaro-musl-arm64.tar.gz"
''
