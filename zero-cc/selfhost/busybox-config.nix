{
  applets = [
    "[" "ash" "awk" "basename" "cat" "chmod" "cmp" "comm" "cp" "cut" "date" "dd" "diff"
    "dirname" "du" "echo" "egrep" "env" "expr" "false" "fgrep" "find" "grep" "head" "hostname"
    "id" "install" "kill" "link" "ln" "ls" "mkdir" "mktemp" "mv" "nl" "nproc" "od" "printf"
    "pwd" "readlink" "realpath" "rm" "rmdir" "sed" "sh" "sleep" "sort" "tail" "tee" "test"
    "touch" "tr" "true" "tty" "uname" "uniq" "wc" "which" "xargs"
  ];
  enable = [
    "HAVE_DOT_CONFIG" "BUSYBOX" "STATIC" "INSTALL_APPLET_SYMLINKS" "FEATURE_BUFFERS_USE_MALLOC"
    "SHELL_ASH" "ASH_OPTIMIZE_FOR_SIZE" "ASH_JOB_CONTROL" "ASH_ALIAS" "ASH_ECHO" "ASH_PRINTF"
    "ASH_TEST" "ASH_GETOPTS" "FEATURE_SH_MATH" "FEATURE_SH_MATH_64" "FEATURE_TEST_64"
    "FEATURE_LS_SORTFILES" "FEATURE_AWK_LIBM" "FEATURE_FIND_PRINT0" "FEATURE_FIND_MTIME"
    "FEATURE_FIND_MMIN" "FEATURE_FIND_PERM" "FEATURE_FIND_TYPE" "FEATURE_FIND_MAXDEPTH"
    "FEATURE_FIND_NEWER" "FEATURE_FIND_EXEC" "FEATURE_FIND_NOT" "FEATURE_FIND_PAREN"
    "FEATURE_FIND_PRUNE" "FEATURE_FIND_DEPTH" "FEATURE_FIND_PATH" "FEATURE_FIND_REGEX"
    "FEATURE_FIND_LINKS" "FEATURE_XARGS_SUPPORT_QUOTES" "FEATURE_XARGS_SUPPORT_ZERO_TERM"
    "FEATURE_XARGS_SUPPORT_REPL_STR" "FEATURE_SORT_BIG" "FEATURE_READLINK_FOLLOW"
    "FEATURE_DIFF_DIR" "FEATURE_TR_CLASSES" "FEATURE_TR_EQUIV" "FEATURE_FANCY_ECHO"
    "FEATURE_FANCY_HEAD" "FEATURE_FANCY_TAIL" "FEATURE_TOUCH_SUSV3" "FEATURE_PRESERVE_HARDLINKS"
    "LONG_OPTS" "FEATURE_INSTALL_LONG_OPTIONS" "FEATURE_DD_IBS_OBS" "FEATURE_DATE_ISOFMT"
    "FEATURE_DATE_COMPAT" "FEATURE_GREP_CONTEXT" "FEATURE_LS_FOLLOWLINKS"
    "FEATURE_LS_TIMESTAMPS" "FEATURE_LS_FILETYPES" "FEATURE_LS_RECURSIVE"
  ];
  files = {
    "coreutils" = [
      "basename" "cat" "chmod" "comm" "cp" "cut" "date" "dd" "dirname" "du" "echo" "env" "expr"
      "false" "head" "id" "install" "link" "ln" "ls" "mkdir" "mktemp" "mv" "nl" "nproc" "od"
      "printf" "pwd" "readlink" "realpath" "rm" "rmdir" "sleep" "sort" "tail" "tee" "test"
      "test_ptr_hack" "touch" "tr" "true" "tty" "uname" "uniq" "wc"
    ];
    "coreutils/libcoreutils" = [
      "cp_mv_stat"
    ];
    "debianutils" = [
      "which"
    ];
    "editors" = [
      "awk" "cmp" "diff" "sed"
    ];
    "findutils" = [
      "find" "grep" "xargs"
    ];
    "libbb" = [
      "alloc_affinity" "appletlib" "ask_confirmation" "auto_string" "bb_cat" "bb_getgroups"
      "bb_pwd" "bb_qsort" "bb_strtonum" "c_escape" "common_bufsiz" "compare_string_array"
      "concat_path_file" "concat_subpath_file" "copy_file" "copyfd" "default_error_retval"
      "dump" "endofname" "executable" "fclose_nonstdin" "fflush_stdout_and_exit" "full_write"
      "get_last_path_component" "get_line_from_file" "getopt32" "herror_msg" "human_readable"
      "inode_hash" "find_pid_by_name" "isdirectory" "isqrt" "last_char_is" "llist" "make_directory" "messages"
      "mode_string" "parse_config" "parse_mode" "perror_msg" "perror_nomsg_and_die"
      "poll_with_signals" "popcnt" "print_numbered_lines" "printable_string"
      "process_escape_sequence" "procps" "ptr_to_globals" "read" "read_printf"
      "recursive_action" "remove_file" "replace" "safe_gethostname" "safe_poll" "safe_strncpy"
      "safe_write" "signals" "single_argv" "skip_whitespace" "sysconf" "time" "u_signal_names"
      "verror_msg" "vfork_daemon_rexec" "wfopen" "wfopen_input" "xatonum" "xfunc_die" "xfuncs"
      "xfuncs_printf" "xgetcwd" "xgethostbyname" "xreadlink" "xrealloc_vector" "xregcomp"
    ];
    "networking" = [
      "hostname"
    ];
    "procps" = [
      "kill"
    ];
    "shell" = [
      "ash" "ash_ptr_hack" "math" "shell_common"
    ];
  };
}
