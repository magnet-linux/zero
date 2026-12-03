let
  pinned = import ./nixpkgs.nix;
  pkgs = import pinned.path { system = "aarch64-linux"; };
in assert pkgs.gcc16.version == "16.2.0";
pkgs.runCommand "zero-arm64-seed-gcc-16.2.0" { allowedReferences = []; } ''
  ${pkgs.gcc16.cc}/bin/gcc -B${pkgs.binutils-unwrapped}/bin/ \
    -std=gnu11 -Oz -ffreestanding -fPIC -fno-stack-protector \
    -fno-asynchronous-unwind-tables -fomit-frame-pointer -mgeneral-regs-only \
    -ffunction-sections -fdata-sections -c ${../zero.c} -o interpreter.o
  ${pkgs.binutils-unwrapped}/bin/ld -z nosectionheader -T ${../image.ld} -o "$out" interpreter.o
  cmp ${../zero-arm64} "$out"
  test "$(echo '(defun main () 42)' | "$out")" = 42
''
