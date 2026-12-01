let
  pkgs = import ../../../zero/tests/nixpkgs.nix;
  bootstrap = import ../../selfhost;
  inherit (bootstrap) tools musl;
  busyboxSrc = (import ../../selfhost/sources.nix)."busybox-1.38.0";
  ashConfig = import ../../selfhost/busybox-config.nix;
  config = pkgs.writeText "busybox.config" (pkgs.lib.concatMapStringsSep "\n"
    (key: "CONFIG_${key}=y") (ashConfig.enable ++ map
      (name: { "[" = "TEST1"; sh = "SH_IS_ASH"; }.${name} or (pkgs.lib.toUpper name))
      ashConfig.applets));
  archive = url: sha256: builtins.fetchurl { inherit url sha256; };
  zlibSrc = archive "https://zlib.net/fossils/zlib-1.3.1.tar.gz"
    "9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23";
  luaSrc = archive "https://www.lua.org/ftp/lua-5.4.8.tar.gz"
    "4f18ddae154e793e46eeab727c59ef1c0c0c2b744e7b94219710d76f530629ae";
  luaTests = archive "https://www.lua.org/tests/lua-5.4.8-tests.tar.gz"
    "9581d5a7c39ffbf29b8ccde2709083c380f7bbddbd968dcb15712d2f2e33f4e5";
  pcre2Src = archive "https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.44/pcre2-10.44.tar.gz"
    "86b9cb0aa3bcb7994faa88018292bc704cdbb708e785f7c74352ff6ea7d3175b";
  sqliteSrc = archive "https://www.sqlite.org/2024/sqlite-src-3460100.zip"
    "def3fc292eb9ecc444f6c1950e5c79d8462ed5e7b3d605fd6152d145e1d5abb4";

  # The host fixture provides Tcl test commands. Upstream shell tests invoke
  # the sqlite3 executable alongside the fixture.
  fixture = pkgs.stdenv.mkDerivation {
    name = "sqlite-3.46.1-shell-test-harness";
    src = sqliteSrc;
    nativeBuildInputs = [ pkgs.unzip pkgs.tcl ];
    buildInputs = [ pkgs.tcl pkgs.zlib ];
    configureFlags = [ "--disable-shared" "--disable-readline" ];
    buildFlags = [ "testfixture" "shell.c" ];
    installPhase = ''
      mkdir -p "$out"
      cp testfixture sqlite3.c sqlite3.h sqlite3ext.h shell.c "$out/"
    '';
  };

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
  gccBusybox = import ../../selfhost/busybox.nix {
    inherit tools musl;
    compiler = gccMusl;
    source = busyboxSrc;
    build = _: bootstrap.build "gcc-reference-busybox";
  };

  suite = reference: let
    label = if reference then "gcc" else "zero-cc";
    cc = if reference then gccMusl else pkgs.writeShellScript "zero-cc-musl" ''
      exec ${tools}/cc/cc --sysroot=${musl} "$@"
    '';
    ar = if reference then "${gnu}/bin/ar" else "${tools}/ar/ar";
    ranlib = pkgs.writeShellScript "index-archive" ''exec ${ar} s "$@"'';
    run = name: inputs: script: pkgs.runCommand "${label}-upstream-${name}" {
      nativeBuildInputs = inputs;
      inherit cc ar ranlib;
      ld = if reference then "${gnu}/bin/ld" else "${tools}/ld/ld";
    } ''
      set -eu -o pipefail
      mkdir -p "$out" "$TMPDIR/drivers"
      for alias in cc gcc; do ln -s "$cc" "$TMPDIR/drivers/$alias"; done
      ln -s "$ar" "$TMPDIR/drivers/ar"
      ln -s "$ranlib" "$TMPDIR/drivers/ranlib"
      ln -s "$ld" "$TMPDIR/drivers/ld"
      export PATH="$TMPDIR/drivers:$PATH" CC=cc AR=ar RANLIB=ranlib LD=ld CFLAGS=-O2
      ${script}
    '';
    projects = {
      zlib = run "zlib" [] ''
        tar xf ${zlibSrc}
        cd zlib-1.3.1
        sh configure --static
        make -j"$NIX_BUILD_CORES" test | tee "$out/tests.log"
        grep -F '*** zlib test OK ***' "$out/tests.log"
      '';
      lua = run "lua" [] ''
        tar xf ${luaSrc}
        tar xf ${luaTests}
        make -C lua-5.4.8/src -j"$NIX_BUILD_CORES" all CC="$CC" \
          CFLAGS="-O2 -DLUA_COMPAT_5_3 -DLUA_USE_POSIX" AR="$AR rcu" RANLIB="$RANLIB"
        cd lua-5.4.8-tests
        # musl accepts locale names even when numeric formatting uses the C locale.
        # Probe the decimal separator before running the Portuguese locale tests.
        substituteInPlace literals.lua --replace-fail \
          'if os.setlocale("pt_BR") or os.setlocale("ptb") then' \
          'if (os.setlocale("pt_BR") or os.setlocale("ptb")) and string.format("%.1f", 3.4) == "3,4" then'
        ../lua-5.4.8/src/lua -e '_U=true' all.lua | tee "$out/tests.log"
        grep -Fx 'final OK !!!' "$out/tests.log"
      '';
      pcre2 = run "pcre2" [] ''
        tar xf ${pcre2Src}
        cd pcre2-10.44
        sh configure --disable-shared --enable-static --disable-jit --disable-cpp \
          --disable-dependency-tracking --disable-pcre2-16 --disable-pcre2-32
        make -j"$NIX_BUILD_CORES" pcre2test
        sh RunTest -bigstack | tee "$out/tests.log"
      '';
      sqlite = run "sqlite" [ pkgs.unzip ] ''
        unzip -q ${sqliteSrc}
        cp ${fixture}/testfixture .
        cc -O2 -DSQLITE_ENABLE_MATH_FUNCTIONS -I${fixture} \
          ${fixture}/sqlite3.c ${fixture}/shell.c -o sqlite3 -lm
        ./testfixture sqlite-src-3460100/test/shell2.test | tee "$out/tests.log"
        grep -E '^0 errors out of 17 tests ' "$out/tests.log"
      '';
      busybox = run "busybox-ash" [ pkgs.which ] ''
        cp -r ${busyboxSrc}/shell/ash_test .
        chmod -R u+w ash_test
        cd ash_test
        cp ${config} .config
        ln -s ${if reference then gccBusybox else bootstrap.busybox}/bin/ash ash
        if ! sh run-all ash-alias ash-getopts ash-comm ash-invert ash-parsing | tee "$out/tests.log"; then
          find . -name '*.fail' -print -exec cat {} \;
          exit 1
        fi
        test -z "$(find . -name '*.fail' -print -quit)"
        test "$(grep -c ': ok$' "$out/tests.log")" -eq 46
      '';
    };
  in projects // { all = pkgs.linkFarm "${label}-upstream" projects; };
in (suite false) // { reference = suite true; }
