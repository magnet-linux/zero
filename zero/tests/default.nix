let
  pkgs = import ./nixpkgs.nix;
  seed = assert pkgs.gcc16.version == "16.2.0"; pkgs.runCommand "independent-zero-gcc-16.2.0" {
    nativeBuildInputs = [ pkgs.gnumake ];
    allowedReferences = [];
  } ''
    cp ${../Makefile} Makefile
    cp ${../zero.c} zero.c
    cp ${../image.ld} image.ld
    make rebuild-seed SEED_CC="${pkgs.gcc16.cc}/bin/gcc -B${pkgs.binutils-unwrapped}/bin/" LD=${pkgs.binutils-unwrapped}/bin/ld
    cmp ${../zero} build/zero
    cp build/zero "$out"
  '';
in seed
