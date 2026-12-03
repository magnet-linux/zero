{ lib }:
let
  zeroFiles = dir: lib.fileset.fileFilter (f: f.hasExt "zero" && !(lib.hasInfix "arm64" f.name)) dir;
in lib.fileset.toSource {
  root = ../..;
  fileset = lib.fileset.unions [
    ../../zero/zero ../../zero/zero-x86_64 ../../zero/zero.c ../../zero/image.ld
    ../../zero/lib/linux-x86_64.zero ../../zero/lib/memory.zero ../../zero/lib/common.zero
    ../../zeroc/zeroc.zero ../../zeroc/emit-x86_64.zero
    (lib.fileset.unions (map zeroFiles [ ../as ../ar ../ld ../cc ../lib ]))
    ../../bootstrap/bootstrap.zero ../../bootstrap/common.zero ../../bootstrap/host
    (lib.fileset.fileFilter (f: !(lib.hasInfix "arm64" f.name)) ../../bootstrap/chroot)
  ];
}
