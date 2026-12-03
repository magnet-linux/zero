{ system ? import ../bootstrap/native-system-arm64.nix {} }:
let
  pinned = import ../../../zero/tests/nixpkgs.nix;
  pkgs = import pinned.path { system = "aarch64-linux"; };
  root = pkgs.runCommand "zero-arm64-gcc-sysroot" {} ''
    mkdir "$out"
    tar -C "$out" -xf ${system}/zero-gcc-musl-arm64-linux.tar.gz
  '';
  cc = pkgs.writeShellScript "zero-arm64-gcc" ''
    exec ${root}/usr/bin/gcc -B${root}/usr/bin/ -B${root}/usr/lib/ --sysroot=${root} "$@"
  '';
  busyboxSrc = (import ./fixtures.nix { inherit pkgs; }).sources + "/busybox-1.38.0";
in import ./projects.nix {
  inherit pkgs cc busyboxSrc;
  label = "seed-gcc-arm64";
  ar = "${root}/usr/bin/ar";
  ld = "${root}/usr/bin/ld";
  busybox = root;
}
