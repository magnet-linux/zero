let
  host = import ../../../zero/tests/nixpkgs.nix;
  arm = import host.path { system = "aarch64-linux"; };
  inherit (host) lib;

  repo = lib.fileset.toSource {
    root = ../../..;
    fileset = lib.fileset.unions [
      ../../../bootstrap/arm64.sh
      ../../../zero/zero
      ../../../zero/zero-arm64
      ../../../zero/lib
      ../../../zeroc/zeroc.zero
      ../../../zeroc/emit-x86_64.zero
      ../../../zeroc/emit-arm64.zero
      ../../../zeroc/tests
      ../../Makefile
      ../../tests/arm64-native.sh
      (lib.fileset.unions (map (dir: lib.fileset.fileFilter (f: f.hasExt "zero") dir)
        [ ../../as ../../ar ../../ld ../../cc ../../lib ]))
      ../../cc/tests/arm64-abi-main.c
      ../../cc/tests/arm64-abi.c
      ../../cc/tests/arm64-musl.sh
      ../../cc/tests/freestanding.c
    ];
  };

  cross = host.runCommand "zero-arm64-seed-stage" {} ''
    cp -r ${repo} checkout
    chmod -R u+w checkout
    sh checkout/bootstrap/arm64.sh "$TMPDIR/stage"
    mkdir "$out"
    cp -r "$TMPDIR/stage/"{src,bin} "$out/"
  '';
  musl = let
    line = lib.findFirst (s: lib.hasSuffix "/musl-1.2.5.tar.gz" s)
      (throw "musl missing from bootstrap/sources.lock")
      (lib.splitString "\n" (builtins.readFile ../../../bootstrap/sources.lock));
    row = lib.splitString "  " line;
  in arm.fetchurl { url = builtins.elemAt row 1; sha256 = builtins.head row; };

  nativeStage = arm.runCommand "zero-arm64-independent-seed-stage" {} ''
    cmp ${repo}/zero/zero-arm64 ${import ../../../zero/tests/arm64-seed.nix}
    sh ${repo}/bootstrap/arm64.sh "$TMPDIR/stage"
    mkdir "$out"
    cp -r "$TMPDIR/stage/"{bin,src} "$out/"
  '';
  native = arm.runCommand "zero-arm64-native-bootstrap-tests" {
    nativeBuildInputs = [ arm.stdenv.cc ];
    NIX_LDFLAGS = "-L${arm.glibc.static}/lib";
  } ''
    sh ${repo}/zero-cc/tests/arm64-native.sh ${nativeStage} "$TMPDIR/tools"
    tar xf ${musl}
    sh ${repo}/zero-cc/cc/tests/arm64-musl.sh "$TMPDIR/tools/bin/cc-arm64" "$PWD/musl-1.2.5"
    mkdir "$out"
    tar -C "$TMPDIR/tools" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - bin |
      gzip -n > "$out/zero-tools-arm64.tar.gz"
  '';
in { inherit cross nativeStage native; }
