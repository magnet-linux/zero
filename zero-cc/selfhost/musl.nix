{ source, tools, build }:
let
  inherit (builtins) attrNames readDir readFile filter concatMap mapAttrs match elemAt toFile concatStringsSep;
  entries = dir: attrNames (readDir "${source}/${dir}");
  dirs = dir: filter (n: (readDir "${source}/${dir}").${n} == "directory") (entries dir);
  lines = s: filter builtins.isString (builtins.split "\n" s);
  alltype = line: let
    typedef = match "TYPEDEF (.*) ([^ ]+);" line;
    record = match "(STRUCT|UNION) +([^ ]+) (.*);" line;
    kind = if record == null then "typedef" else if elemAt record 0 == "STRUCT" then "struct" else "union";
    name = if typedef != null then elemAt typedef 1 else "${kind}_${elemAt record 1}";
    decl = if typedef != null then elemAt typedef 0 + " " + name else elemAt record 1 + " " + elemAt record 2;
  in if typedef == null && record == null then line else ''
    #if defined(__NEED_${name}) && !defined(__DEFINED_${name})
    ${kind} ${decl};
    #define __DEFINED_${name}
    #endif
  '';
  types = concatMap (p: lines (readFile "${source}/${p}")) [ "arch/x86_64/bits/alltypes.h.in" "include/alltypes.h.in" ];
  calls = readFile "${source}/arch/x86_64/bits/syscall.h.in";
  headers = from: dest: builtins.listToAttrs (map (f: {
    name = dest + f; value = "${source}/${from}/${f}";
  }) (filter (f: match ".*[.]h" f != null) (entries from)));
  public = dirs "include";
  include = builtins.foldl' (a: d: a // headers "include/${d}" "${d}/") (headers "include" "") public
    // headers "arch/generic/bits" "bits/" // headers "arch/x86_64/bits" "bits/" // {
      "bits/alltypes.h" = toFile "alltypes.h" (concatStringsSep "\n" (map alltype types));
      "bits/syscall.h" = toFile "syscall.h" (calls + concatStringsSep "\n" (map
        (builtins.replaceStrings [ "__NR_" ] [ "SYS_" ]) (filter (s: match ".*__NR_.*" s != null) (lines calls))) + "\n");
    };
  srcDirs = map (d: "src/${d}") (dirs "src") ++ [ "src/malloc/mallocng" ];
  stem = f: elemAt (match "(.*)[.][csS]" f) 0;
  members = d: let
    arch = if builtins.pathExists "${source}/${d}/x86_64" then filter (f: match ".*[.][csS]" f != null) (entries "${d}/x86_64") else [];
    names = map stem arch;
    generic = filter (f: match ".*[.]c" f != null && !(builtins.elem (stem f) names)) (entries d);
  in map (f: "${d}/${f}") generic ++ map (f: "${d}/x86_64/${f}") arch;
  files = builtins.sort builtins.lessThan (concatMap members srcDirs);
  object = f: "/tmp/" + builtins.replaceStrings [ "/" ] [ "_" ] (stem f) + ".o";
  compile = f: output: extra: [ "${tools}/cc/cc" "-nostdinc" "-D_XOPEN_SOURCE=700"
    "-I${source}/arch/x86_64" "-I${source}/arch/generic" "-I/tmp" "-I${source}/src/include"
    "-I${source}/src/internal" "-Iusr/include" ] ++ extra ++ [ "-c" "${source}/${f}" "-o" output ];
in build "zero-musl-1.2.5" (
  map (d: [ "mkdir" d ]) ([ "usr" "usr/lib" "usr/include" ] ++ map (d: "usr/include/${d}") (public ++ [ "bits" ])) ++
  map (name: [ "copy" include.${name} "usr/include/${name}" ]) (attrNames include) ++
  [ [ "copy" (toFile "version.h" "#define VERSION \"1.2.5\"\n") "/tmp/version.h" ] ] ++
  map (f: compile f (object f) []) files ++
  [ ([ "${tools}/ar/ar" "qcs" "usr/lib/libc.a" ] ++ map object files) ] ++
  map (f: compile f ("usr/lib/" + stem (builtins.baseNameOf f) + ".o") [ "-DCRT" ]) [ "crt/crt1.c" "crt/x86_64/crti.s" "crt/x86_64/crtn.s" ] ++
  map (n: [ "${tools}/ar/ar" "rcs" "usr/lib/lib${n}.a" ]) [ "m" "rt" "pthread" "crypt" "util" "xnet" "resolv" "dl" ]
)
