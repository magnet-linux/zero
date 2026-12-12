#!/bin/sh
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cc/cc -S cc/tests/freestanding.c -o "$work/unit.s"
as/as -o "$work/unit.o" "$work/unit.s"
cc/cc -nostdlib -o "$work/run" cc/tests/entry.s "$work/unit.o"
status=0
"$work/run" || status=$?
test "$status" = 42
cc/cc -c cc/tests/freestanding.c -o "$work/again.o"
cmp "$work/unit.o" "$work/again.o"
printf '%s\n' 'int bad(void) { return 1 + ; }' > "$work/error.c"
if cc/cc -c "$work/error.c" -o "$work/error.o" 2>/dev/null; then exit 1; fi
test ! -e "$work/error.o"
cc/cc -c cc/tests/abi-x86_64.c -o "$work/abi.o"
cc/cc -c cc/tests/abi-main-x86_64.c -o "$work/caller.o"
${CC:-cc} -no-pie "$work/abi.o" cc/tests/abi-main-x86_64.c -o "$work/host-caller"
"$work/host-caller"
${CC:-cc} -no-pie "$work/caller.o" cc/tests/abi-x86_64.c -o "$work/zero-caller"
"$work/zero-caller"

cat > "$work/first.h" <<'EOF'
#define FIRST 40
EOF
cat > "$work/second.h" <<'EOF'
#ifndef FIRST
#error forced headers out of order
#endif
#define ANSWER (FIRST + 2)
EOF
cat > "$work/comments.c" <<'EOF'
#define STRING(x) #x
STRING(a/**/b)
STRING(a/**//**/b+c)
STRING(a/* across
lines */b)
STRING(a// comment
b)
#define OBJECT/**/(x)
STRING(OBJECT)
OBJECT
#if (1 /* comment crossing a physical newline
       */ && 1)
ANSWER
#endif
#define SECOND(a,b) b
#define VALUE 17
SECOND(0,
#if 0
    discarded
#elif 1
    VALUE
#endif
)
#undef VALUE
#define VALUE 23
SECOND(0, VALUE)
#define VALUEtail 82
#define USE(x) #x x x##tail x
USE(VALUE)
#define PASTE(a,b) a##b
PASTE(,VALUE) PASTE(VALUE,) PASTE(,)
#define REPEAT(x) x x
REPEAT(REPEAT(VALUE))
#define SELF SELF
SELF
#define JOIN(a,b) a b
#define EXPAND_STRING(x) STRING(x)
EXPAND_STRING(JOIN(a,b)) EXPAND_STRING(JOIN(a, b))
#define WRAP(x) (x)
EXPAND_STRING(WRAP( a))
#define SPL\
ICED 42
#line 90 "sample.c"
SPLICED __LINE__ __FILE__
EOF
cat > "$work/expected" <<'EOF'
"a b" "a b+c" "a b" "a b" "OBJECT" ( x ) ( 40 + 2 ) 17 23 "VALUE" 23 82 23 23 23 23 23 23 23 SELF "a b" "a b" "(a)" 42 90 "sample.c"
EOF
cat > "$work/bad-va.c" <<'EOF'
void variadic(int n, ...) {}
void fixed(int n) { __builtin_va_list ap; __builtin_va_start(ap, n); }
EOF
cat > "$work/relative.c" <<'EOF'
#line 10 "elsewhere/other.c"
#include "first.h"
FIRST __LINE__ __FILE__
EOF

check_frontend() {
    "$@" -S cc/tests/call-slots.c -o "$work/call-slots.s"
    cc/cc -nostdlib cc/tests/call-slots.s "$work/call-slots.s" -o "$work/call-slots"
    "$work/call-slots"

    "$@" -S cc/tests/shifts.c -o "$work/shifts.s"
    cc/cc -nostdlib cc/tests/entry.s "$work/shifts.s" -o "$work/shifts"
    status=0
    "$work/shifts" || status=$?
    test "$status" = 42

    "$@" -E -I "$work" -include first.h -include second.h -MMD \
        -MT test.o -MF "$work/test.d" "$work/comments.c" -o "$work/preprocessed"
    actual=$(tr '\n' ' ' < "$work/preprocessed" | sed 's/^ *//;s/ *$//')
    test "$actual" = "$(cat "$work/expected")"
    grep -Fqx "test.o: $work/comments.c $work/first.h $work/second.h" "$work/test.d"
    "$@" -E "$work/relative.c" -o "$work/relative.i"
    grep -Fxq '40 11 "elsewhere/other.c"' "$work/relative.i"

    if "$@" -S "$work/bad-va.c" -o "$work/bad-va.s" 2>"$work/diagnostic"; then exit 1; fi
    grep -q 'va_start in non-variadic function' "$work/diagnostic"
}

check_frontend cc/cc
check_frontend ../zero/zero build/cc1.zero
