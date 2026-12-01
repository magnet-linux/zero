{ source, tools, musl, build, compiler ? "${tools}/cc/cc" }:
let
  inherit (builtins) concatMap concatStringsSep filter elemAt readFile attrNames mapAttrs toFile;
  config = import ./busybox-config.nix;
  inherit (config) applets;
  captures = regex: s: filter builtins.isList (builtins.split regex ("\n" + s));
  configFile = path: let
    text = readFile "${source}/${path}";
    options = content: map (m: elemAt m 2) (captures "\n(//config:)?(menuconfig|config) +([A-Za-z0-9_]+)" content);
    subdirs = map builtins.head (captures "\nsource ([a-zA-Z0-9_/-]+)/Config[.]in" text);
    directory = builtins.dirOf path;
    files = attrNames (builtins.readDir "${source}/${directory}");
  in options text ++ concatMap (d: configFile "${d}/Config.src") subdirs ++
    (if path == "Config.in" then [] else concatMap (f: options (readFile "${source}/${directory}/${f}"))
      (filter (f: builtins.match ".*[.]c" f != null) files));
  upper = builtins.replaceStrings (builtins.genList (i: builtins.substring i 1 "abcdefghijklmnopqrstuvwxyz") 26)
    (builtins.genList (i: builtins.substring i 1 "ABCDEFGHIJKLMNOPQRSTUVWXYZ") 26);
  values = builtins.listToAttrs (map (name: { inherit name; value = "1"; })
    (config.enable ++ map (n: { "[" = "TEST1"; sh = "SH_IS_ASH"; }.${n} or (upper n)) applets)) // {
      BUSYBOX_EXEC_PATH = "\"/proc/self/exe\""; FEATURE_COPYBUF_KB = "4"; UNAME_OSNAME = "\"GNU/Linux\"";
      FEATURE_EDITING_MAX_LEN = "0"; FEATURE_EDITING_HISTORY = "0"; LAST_SUPPORTED_WCHAR = "0"; FEATURE_DEFAULT_PASSWD_ALGO = "\"\"";
    };
  define = n: let on = builtins.hasAttr n values; in
    (if on then "#define CONFIG_${n} ${values.${n}}\n" else "") + ''
      #define ENABLE_${n} ${if on then "1" else "0"}
      #define IF_${n}(...) ${if on then "__VA_ARGS__" else ""}
      #define IF_NOT_${n}(...) ${if on then "" else "__VA_ARGS__"}
    '';
  main = n: { sh = "ash"; "[" = "test"; egrep = "grep"; fgrep = "grep"; }.${n} or n;
  headers = mapAttrs toFile {
    "autoconf.h" = "#define BB_EXTRA_VERSION \"\"\n" + concatStringsSep "" (map define (configFile "Config.in"));
    "applets.h" = concatStringsSep "\n" (map (n: "int ${main n}_main(int, char **);") applets);
    "NUM_APPLETS.h" = "#define NUM_APPLETS ${toString (builtins.length applets)}\n";
    "usage_compressed.h" = "#define UNPACKED_USAGE_LENGTH 0\n";
    "common_bufsiz.h" = "enum { COMMON_BUFSIZE = 1024 };\nextern char bb_common_bufsiz1[];\n#define setup_common_bufsiz() ((void)0)\n";
    "applet_tables.h" = ''
      #include "NUM_APPLETS.h"
      #define KNOWN_APPNAME_OFFSETS 0
      const char applet_names[] ALIGN1 =
      ${concatStringsSep "\n" (map (n: "\"${n}\\0\"") applets)};
      ${concatStringsSep "\n" (builtins.genList (i: let n = elemAt applets i; in if n == "[" then "" else "#define APPLET_NO_${n} ${toString i}") (builtins.length applets))}
      #ifndef SKIP_applet_main
      int (*const applet_main[])(int, char **) = {
      ${concatStringsSep ",\n" (map (n: "${main n}_main") applets)}
      };
      #endif
    '';
  };
  edits = import ./busybox-compat.nix { inherit source; };
  files = concatMap (d: map (f: "${d}/${f}") config.files.${d}) (attrNames config.files);
  obj = f: "/tmp/${builtins.baseNameOf f}.o";
  cc = [ compiler "--sysroot=${musl}" ];
in build "zero-busybox-1.38.0" (
  [ [ "mkdir" "bin" ] [ "copy" edits."include/libbb.h" "/tmp/libbb.h" ] ] ++ map (h: [ "copy" headers.${h} "/tmp/${h}" ]) (attrNames headers) ++
  map (f: cc ++ [ "-D_GNU_SOURCE" "-DNDEBUG" "-DBB_VER=\"1.38.0\"" "-I/tmp" "-I${source}/include"
    "-I${source}/${builtins.dirOf f}" "-I${source}/libbb" "-include" "/tmp/autoconf.h" "-c" (edits."${f}.c" or "${source}/${f}.c") "-o" (obj f) ]) files ++
  [ (cc ++ [ "-o" "bin/busybox" ] ++ map obj files) ] ++ map (n: [ "link" "busybox" "bin/${n}" ]) applets ++
  [ [ "bin/sh" "-ec" "test \"$(printf '%s\\n' a b | bin/awk 'END {print NR}')\" = 2" ] ]
)
