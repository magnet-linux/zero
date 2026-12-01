let
  bootstrap = import ./default.nix;
  reference = import ../../zero/tests;
in builtins.derivation {
  name = "zero-independent-seed-comparison";
  system = "x86_64-linux";
  builder = "${bootstrap}/bin/sh";
  args = [ "-ec" ''
    ${bootstrap}/bin/cmp ${reference} ${bootstrap}/usr/bin/zero
    echo "Self-hosted GCC and independent nixpkgs GCC 16.2.0 reproduced the release seed." > "$out"
  '' ];
}
