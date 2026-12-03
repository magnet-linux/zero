{ system ? import ./verify-arm64.nix {}
, archiveName ? "zero-gcc-musl-arm64-linux.tar.gz"
}:
let
  pinned = import ../../../zero/tests/nixpkgs.nix;
  arm = import pinned.path { system = "aarch64-linux"; };
  inherit (arm) lib;
  inherit (import ./arm64-archives.nix { pkgs = arm; }) backport;
in arm.runCommand "zero-arm64-linaro-gcc-4.7" {
  nativeBuildInputs = [ arm.util-linux ];
} ''
  set -eu -o pipefail
  root=$TMPDIR/root
  mkdir "$root"
  tar -C "$root" -xf ${lib.escapeShellArg "${system}/${archiveName}"}
  mkdir -p "$root/src" "$root/dev" "$root/recipes"
  touch "$root/dev/null"
  for archive in ${lib.escapeShellArgs (map toString backport)}; do
    tar -C "$root/src" -xf "$archive"
  done
  cp ${../../../bootstrap/chroot/linaro-arm64.sh} "$root/recipes/linaro.sh"
  unshare --user --map-root-user --mount --net --propagation private sh -ec '
    mount --bind /dev/null "$1/dev/null"
    exec chroot "$1" /bin/env -i PATH=/usr/bin:/bin HOME=/tmp LC_ALL=C SOURCE_DATE_EPOCH=0 /bin/sh /recipes/linaro.sh /src/gcc-linaro-4.7-2013.05 /build/linaro /opt/gcc-4.7 "$2"
  ' sh "$root" "$NIX_BUILD_CORES"
  mkdir "$out"
  tar -C "$root/opt/gcc-4.7" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
    gzip -n > "$out/gcc-linaro-arm64.tar.gz"
''
