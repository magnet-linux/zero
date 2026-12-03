{ lib }:
let
  recipes = ../../../bootstrap/chroot;
  library = ../../../zero/lib;
  files = [
    (library + "/linux-x86_64.zero") (library + "/memory.zero") (library + "/common.zero")
    ../../../bootstrap/host/linux-x86_64.zero ../../../bootstrap/common.zero (recipes + "/build.zero") (recipes + "/musl.zero")
    (recipes + "/busybox.zero") (recipes + "/busybox-edits.zero")
  ];
  copy = name: ''cp ${recipes + "/${name}"} "$root/recipes/${name}"'';
in ''
  ${lib.concatMapStringsSep "\n" copy [ "busybox.files" "busybox.config" "busybox.applets" ]}
  cat ${lib.escapeShellArgs (map (file: "${file}") files)} > "$root/recipes/build.zero"
''
