let
  inherit (builtins) concatStringsSep concatMap mapAttrs readFile toFile;
  lib = [ ../../zero/lib/memory.zero ../../zero/lib/common.zero ];
  bundle = name: files: toFile (name + ".zero") (concatStringsSep "" (map readFile (lib ++ files)));
  src = mapAttrs bundle {
    zeroc = [ ../../zero/zeroc/zeroc.zero ];
    as = [ ../lib/elf.zero ../as/as.zero ];
    ld = [ ../lib/elf.zero ../lib/archive.zero ../ld/ld.zero ];
    ar = [ ../lib/elf.zero ../lib/archive.zero ../ar/ar.zero ];
    cc = [ ../cc/driver.zero ];
    cc1 = map (f: ../cc + "/${f}.zero") [
      "token" "preprocess" "types" "expr" "float" "complex" "codegen" "abi" "init" "asm" "cc"
    ];
    build = [ ./build.zero ];
  };
  seed = builtins.path { path = ../../zero/seed; name = "zero-seed"; };
  derive = attrs: builtins.derivation ({
    system = "x86_64-linux";
    allowSubstitutes = false;
    preferLocalBuild = true;
  } // attrs);
  stage = name: builder: args: lines: derive {
    inherit name builder;
    args = args ++ [ (builtins.placeholder "out") ];
    passAsFile = [ "plan" ];
    plan = concatStringsSep "\n" (map (xs: concatStringsSep "\t" xs) lines);
  };
  tools = stage "zero-native-tools" seed [ src.build ] (
    (map (d: [ "mkdir" d ]) [ "as" "ld" "ar" "cc" "zeroc" "bin" ]) ++
    concatMap (name: let
      asm = "/tmp/${name}.s";
      obj = "/tmp/${name}.o";
      dest = { cc1 = "cc/cc1"; build = "bin/build"; }.${name} or "${name}/${name}";
    in [
      ((if name == "zeroc" then [ "${seed}" src.zeroc ] else [ "zeroc/zeroc" ]) ++
        (if name == "cc1" then [ "--max-depth=8192" ] else []) ++ [ "-o" asm src.${name} ])
      ((if builtins.elem name [ "zeroc" "as" ] then [ "${seed}" src.as ] else [ "as/as" ]) ++ [ "-o" obj asm ])
      ((if builtins.elem name [ "zeroc" "as" "ld" ] then [ "${seed}" src.ld ] else [ "ld/ld" ]) ++ [ "-o" dest obj ])
    ]) [ "zeroc" "as" "ld" "ar" "cc" "cc1" "build" ]
  );
  sources = import ./sources.nix;
  build = name: stage name "${tools}/bin/build" [];
  musl = import ./musl.nix { inherit tools build; source = sources."musl-1.2.5"; };
  busybox = import ./busybox.nix { inherit tools build musl; source = sources."busybox-1.38.0"; };
  enter = build "zero-enter-root" [
    [ "${tools}/cc/cc" "--sysroot=${musl}" "${./enter.c}" "-o" "enter" ]
  ];
  root = import ./root.nix { inherit derive busybox musl tools enter sources; };
  binutils = root {
    name = "zero-gnu-binutils";
    archives = [ "make-4.2.1" "binutils-2.40" ];
    recipes = [ ./build-tools.sh ]; command = "/bin/sh /bootstrap/build-tools.sh";
  };
  buildTools = root {
    name = "zero-gnu-text-tools";
    previous = binutils;
    archives = [ "sed-4.9" "m4-1.4.19" ];
    recipes = [ ./text-tools.sh ]; command = "/bin/sh /bootstrap/text-tools.sh";
  };
  gcc = version: previous: prerequisites: root {
    name = "zero-gcc-${version}";
    inherit previous;
    archives = [ "gcc-${version}" ] ++ prerequisites;
    recipes = [ ./gcc.sh ./gcc-4.7-time.sed ];
    command = "/bin/sh /bootstrap/gcc.sh ${version}";
  };
  gcc4 = gcc "4.7.4" buildTools [ "gmp-4.3.2" "mpfr-2.4.2" "mpc-0.8.1" ];
  gcc9 = gcc "9.5.0" gcc4 [ "gmp-6.1.0" "mpfr-3.1.4" "mpc-1.0.3" ];
  gcc16 = gcc "16.2.0" gcc9 [ "gmp-6.3.0" "mpfr-4.2.2" "mpc-1.3.1" ];
  final = root {
    name = "zero-selfhost-x86_64-linux";
    previous = gcc16;
    recipes = [ ./rebuild.sh ../../zero/zero.c ../../zero/image.ld ../../zero/seed ./strip-sections.c ./smoke.zero ];
    bundles = { inherit (src) zeroc as ld; };
    command = "/bin/sh /bootstrap/rebuild.sh";
  };
in final // { inherit build tools musl busybox enter binutils buildTools gcc4 gcc9 gcc16; }
