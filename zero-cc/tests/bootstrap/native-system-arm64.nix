{ stage ? "gcc" }:
let
  repoRoot = ../../..;
  pinned = import ../nixpkgs.nix;
  pkgs = import pinned.path { system = "aarch64-linux"; };
  inherit (pkgs) lib;
  lock = file: lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile file));
  fetch = row: let fields = lib.splitString "  " row; in
    pkgs.fetchurl { sha256 = builtins.head fields; url = builtins.elemAt fields 1; };
  common = lib.filter (row: !(lib.hasSuffix "/gcc-4.7.4.tar.bz2" row))
    (lock ../../../bootstrap/sources.lock);
  archives = map fetch (lib.filter (row: stage == "gcc" ||
    lib.hasInfix "/musl-1.2.5." row || lib.hasInfix "/gcc-linaro-" row ||
    (stage == "busybox" && lib.hasInfix "/busybox-" row))
    (common ++ lock ../../../bootstrap/sources-arm64.lock));
  zeroSources = dir: lib.fileset.fileFilter (f: f.hasExt "zero" &&
    !(lib.hasInfix "x86_64" f.name)) dir;
  repo = lib.fileset.toSource {
    root = repoRoot;
    fileset = lib.fileset.unions ([
      ../../../zero/zero-arm64 ../../../zero/zero.c ../../../zero/image.ld
      (zeroSources ../../../zero/lib) ../../../zeroc/zeroc.zero ../../../zeroc/emit-arm64.zero
      ../../../bootstrap/native-arm64.sh ../../../bootstrap/common.zero
      ../../../bootstrap/host ../../../bootstrap/chroot
      ../../cc/tests/abi-arm64.c ../../cc/tests/abi-main-arm64.c ../../cc/tests/arm64-libc.c
    ] ++ map zeroSources [ ../../cc ../../as ../../ld ../../ar ../../lib ]);
  };
in assert builtins.elem stage [ "musl" "busybox" "gcc" ];
pkgs.runCommand "zero-native-arm64-${stage}" {} ''
  set -eu -o pipefail
  mkdir "$TMPDIR/sources"
  for src in ${lib.escapeShellArgs (map toString archives)}; do
    tar -xf "$src" -C "$TMPDIR/sources"
  done
  root=$TMPDIR/root
  cd ${repo}
  ./bootstrap/native-arm64.sh "$TMPDIR/sources" "$root" "$NIX_BUILD_CORES" ${stage}
  ${if stage == "gcc" then ''
    cmp "$root/usr/bin/zero" zero/zero-arm64
  '' else ''
    cp zero-cc/cc/tests/{abi-arm64,abi-main-arm64,arm64-libc}.c "$root/tmp"
    enter() { "$root/bootstrap/zero-root" run "$root" "$@"; }
    enter /zero-tools/cc/cc --sysroot=/ /tmp/abi-arm64.c /tmp/abi-main-arm64.c -o /tmp/abi
    enter /tmp/abi
    enter /zero-tools/cc/cc --sysroot=/ /tmp/arm64-libc.c -o /tmp/libc-check
    enter /tmp/libc-check
    ${lib.optionalString (stage == "busybox") ''enter /bin/sh -c 'test "$(uname -m)" = aarch64' ''}
  ''}
  mkdir "$out"
  ${if stage == "gcc" then ''
    install -Dm644 ${../../../LICENSE} "$root/usr/share/licenses/zero/LICENSE"
    tar -C "$root" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
      gzip -n > "$out/zero-gcc-musl-arm64-linux.tar.gz"
  '' else ''touch "$out/passed"''}
''
