let pkgs = import ./nixpkgs.nix;
in pkgs.mkShell {
  nativeBuildInputs = [ pkgs.gnumake pkgs.binutils ];
  SEED_CC = "${pkgs.gcc16.cc}/bin/gcc -B${pkgs.binutils-unwrapped}/bin/";
}
