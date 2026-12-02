{ pkgs }:
let
  inherit (pkgs) lib;
  workspace = lib.fileset.toSource {
    root = ../../..;
    fileset = lib.fileset.unions [
      ../../../zero/zero
      ../../../zero/zero.c
      ../../../zero/image.ld
      (lib.fileset.fileFilter (f: f.hasExt "zero") ../../../zero/lib)
      ../../../zeroc/zeroc.zero
      (lib.fileset.fileFilter (f: f.hasExt "zero") ../..)
      ../../../bootstrap
    ];
  };
  # Use the same archive digests and Zero build driver as the offline bootstrap.
  lock = map (lib.splitString "  ") (lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile ../../../bootstrap/sources.lock)));
  archive = name: let row = lib.findFirst (r: lib.hasSuffix "/${name}" (builtins.elemAt r 1)) (throw "missing ${name}") lock;
    in pkgs.fetchurl { url = builtins.elemAt row 1; sha256 = builtins.head row; };
  sources = pkgs.runCommand "zero-test-sources" {} ''
    mkdir "$out"
    cd "$out"
    tar xf ${archive "musl-1.2.5.tar.gz"}
    tar xf ${archive "busybox-1.38.0.tar.bz2"}
  '';
  root = pkgs.runCommand "zero-upstream-test-root" {} ''
    cd ${workspace}
    zero/zero bootstrap/bootstrap.zero ${sources} "$TMPDIR/root" 1 busybox
    mkdir "$out"
    cp -R "$TMPDIR/root/"{zero-tools,usr,bin} "$out/"
    cp "$TMPDIR/root/bootstrap/build" "$out/build"
  '';
in { inherit sources root; }
