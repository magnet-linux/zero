let
  pkgs = import ../../../zero/tests/nixpkgs.nix;
  fixtures = import ./fixtures.nix { inherit pkgs; };
  musl = fixtures.root;
  tools = "${fixtures.root}/zero-tools";
  busyboxSrc = "${fixtures.sources}/busybox-1.38.0";
  gcc = pkgs.gcc.cc;
  gnu = pkgs.binutils-unwrapped;
  gccMusl = pkgs.writeShellScript "gcc-musl" ''
    gcc=${gcc}/bin/gcc
    lib=${musl}/usr/lib
    args=(-B${gnu}/bin/ --sysroot=${musl} -fno-pie -nostdinc
          -isystem "$("$gcc" -print-file-name=include)" -isystem ${musl}/usr/include)
    for option do
      case "$option" in
        -c|-S|-E|--version|-dump*|-print-*) exec "$gcc" "''${args[@]}" "$@" ;;
      esac
    done
    exec "$gcc" "''${args[@]}" -static -no-pie -nostdlib "$lib/crt1.o" "$lib/crti.o" \
      "$("$gcc" -print-file-name=crtbeginT.o)" "$@" -L"$lib" -Wl,--start-group \
      -lc -lgcc -lgcc_eh -Wl,--end-group "$("$gcc" -print-file-name=crtend.o)" "$lib/crtn.o"
  '';
  gccBusybox = pkgs.runCommand "gcc-reference-busybox" {} ''
    mkdir "$out" "$TMPDIR/headers"
    ${fixtures.root}/build busybox-test ${busyboxSrc} ${../../../bootstrap/chroot} \
      "$TMPDIR/headers" ${gccMusl} ${musl} "$out/bin"
  '';

  suite = reference: let
    label = if reference then "gcc" else "zero-cc";
    cc = if reference then gccMusl else pkgs.writeShellScript "zero-cc-musl" ''
      exec ${tools}/cc/cc --sysroot=${musl} "$@"
    '';
    ar = if reference then "${gnu}/bin/ar" else "${tools}/ar/ar";
    ld = if reference then "${gnu}/bin/ld" else "${tools}/ld/ld";
    busybox = if reference then gccBusybox else fixtures.root;
  in import ./projects.nix { inherit pkgs label cc ar ld busybox busyboxSrc; };
in (suite false) // { reference = suite true; }
