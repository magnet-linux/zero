# Rewrite a few GNU expression extensions for the seed C compiler.
{ source }:
let
  edit = path: edits: builtins.toFile (builtins.baseNameOf path)
    (builtins.foldl' (s: pair:
      let from = builtins.head pair; to = builtins.elemAt pair 1;
          result = builtins.replaceStrings [ from ] [ to ] s;
      in assert result != s; result
    ) (builtins.readFile "${source}/${path}") edits);
  predicate = fn: name: expression: test: [
    "#define ${fn}(a) ({ unsigned char ${name} = ${expression}; ${test}; })"
    "static inline int ${name}_fn(int a) { unsigned char ${name} = ${expression}; return ${test}; }\n#define ${fn}(a) ${name}_fn(a)"
  ];
in {
  "include/libbb.h" = edit "include/libbb.h" [
    (predicate "isblank" "bb__isblank" "(a)" "bb__isblank == ' ' || bb__isblank == '\\t'")
    (predicate "iscntrl" "bb__iscntrl" "(a)" "bb__iscntrl < ' ' || bb__iscntrl == 0x7f")
    (predicate "isspace" "bb__isspace" "(a) - 9" "bb__isspace == (' ' - 9) || bb__isspace <= (13 - 9)")
  ];
  "findutils/xargs.c" = edit "findutils/xargs.c" [
    (predicate "ISSPACE" "xargs__isspace" "(a) - 9" "xargs__isspace == (' ' - 9) || xargs__isspace <= (13 - 9)")
  ];
  "coreutils/cut.c" = edit "coreutils/cut.c" [ [ "ltok ?: ntok" "ltok ? ltok : ntok" ] ];
  # Zero emits references in constant-false branches. Guard optional calls
  # whose definitions upstream Kbuild omits in this configuration.
  "libbb/appletlib.c" = edit "libbb/appletlib.c" [
    [ "if (re_execed_comm())\n\t\t\t\tset_task_comm(applet_name);" "#if ENABLE_FEATURE_SH_STANDALONE || ENABLE_FEATURE_PREFER_APPLETS || !BB_MMU\nif (re_execed_comm()) set_task_comm(applet_name);\n#endif" ]
  ];
  "editors/sed.c" = edit "editors/sed.c" [
    [ "if (ENABLE_FEATURE_CLEAN_UP) atexit(sed_free_and_close_stuff);" "#if ENABLE_FEATURE_CLEAN_UP\natexit(sed_free_and_close_stuff);\n#endif" ]
  ];
  "coreutils/du.c" = edit "coreutils/du.c" [
    [ "if (ENABLE_FEATURE_CLEAN_UP)\n\t\treset_ino_dev_hashtable();" "#if ENABLE_FEATURE_CLEAN_UP\nreset_ino_dev_hashtable();\n#endif" ]
  ];
  "libbb/dump.c" = edit "libbb/dump.c" [
    [ "#if defined(__i386__) || defined(__x86_64__)" "#if 0 /* use the upstream portable implementation */" ]
  ];
  "editors/diff.c" = edit "editors/diff.c" [
    [ "off_t offset;\n\t};" "off_t offset;\n\t} location;" ]
    [ ".serial" ".location.serial" ] [ "->serial" "->location.serial" ] [ ".offset" ".location.offset" ]
  ];
  "shell/ash.c" = edit "shell/ash.c" [
    [ ", ##__VA_ARGS__ STRERROR_ERRNO" ", __VA_ARGS__ STRERROR_ERRNO" ]
    [ ''ash_msg_and_raise_perror("can't set tty process group")'' ''ash_msg_and_raise_error("can't set tty process group: " STRERROR_FMT STRERROR_ERRNO)'' ]
    [ ''ash_msg_and_raise_perror("can't fork")'' ''ash_msg_and_raise_error("can't fork: " STRERROR_FMT STRERROR_ERRNO)'' ]
    [ ''ash_msg_and_raise_perror("can't create pipe")'' ''ash_msg_and_raise_error("can't create pipe: " STRERROR_FMT STRERROR_ERRNO)'' ]
    [ "shellparam.optind = number(value) ?: 1;" "{ int n = number(value); shellparam.optind = n ? n : 1; }" ]
    [ ''opt = prefix(opt, "builtin") ?: prefix(opt, "func");'' ''{ const char *p = prefix(opt, "builtin"); opt = p ? p : prefix(opt, "func"); }'' ]
    [ "synstack->prev ?: alloca" "synstack->prev ? synstack->prev : alloca" ]
  ];
}
