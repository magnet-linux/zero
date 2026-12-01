{ derive, busybox, musl, tools, enter, sources }:
{ name, previous ? null, archives ? [], recipes, bundles ? {}, command }:
let
  inherit (builtins) concatStringsSep baseNameOf;
  bins = "${busybox}/bin";
  mountpoints = map (n: "src/${n}") archives;
in derive {
  inherit name;
  builder = "${bins}/sh";
  args = [ "-eu" "-c" ''
    export PATH=${bins}
    mkdir "$out"
    cd "$out"
    ${if previous == null then ''
      cp -R ${busybox}/bin .
      cp -R ${musl}/usr .
      cp -R ${tools} zero-tools
      chmod -R u+w bin usr
      ln -s usr/lib lib
      for tool in as ar ld cc; do ln -s "../zero-tools/$tool/$tool" "bin/$tool"; done
      mkdir opt
    '' else ''
      cp -R ${previous}/. .
      chmod -R u+w .
    ''}
    mkdir -p proc dev tmp build src bootstrap ${concatStringsSep " " mountpoints}
    chmod 1777 tmp
    ${concatStringsSep "\n" (map (p: "cp ${p} bootstrap/${baseNameOf (toString p)}") recipes)}
    ${concatStringsSep "\n" (map (n: "cp ${bundles.${n}} bootstrap/${n}.zero") (builtins.attrNames bundles))}
    ${enter}/enter "$out" ${concatStringsSep " " (map (n: "${sources.${n}} src/${n}") archives)} -- ${command}
    rm -rf build src bootstrap tmp
    mkdir -m 1777 tmp
  '' ];
}
