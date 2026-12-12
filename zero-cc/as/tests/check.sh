#!/bin/sh
set -eu
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
if printf '.intel_syntax noprefix\nmov rax,\n' | as/as -o "$t/bad.o" 2>/dev/null; then exit 1; fi
printf '.include "att.s"\n' | as/as -I as/tests -o "$t/att.o"
ld -o "$t/att" "$t/att.o"
status=0
"$t/att" || status=$?
test "$status" = 42

# The first jump fits only after the next one shortens. Exercise both
# boundaries of an eight-bit displacement and a fixup after compaction.
cat > "$t/branches.s" <<'ASM'
.text
start:
  jmp 1f
  jne 1f
  .space 125
1:
  .space 126
  je 1b
  jmp 1b
  jmp 2f
  .space 128
2:
  call external
.size start,.-start
ASM
as --64 -o "$t/reference.o" "$t/branches.s"
as/as -o "$t/actual.o" "$t/branches.s"
for obj in actual reference; do
    objcopy -j .text -O binary "$t/$obj.o" "$t/$obj.bin"
    nm -S "$t/$obj.o" | grep ' start$' > "$t/$obj.size"
done
cmp "$t/reference.bin" "$t/actual.bin"
cmp "$t/reference.size" "$t/actual.size"

# Macro bodies must survive the end of an included file and a long line.
cat > "$t/macro.s" <<'ASM'
.macro emit value
  .rept 2
    .if 1
      .byte \value

    .endif
  .endr
.endm
ASM
{
    printf '.include "macro.s"\n.byte 0'
    awk 'BEGIN { for (i = 0; i < 4096; i++) printf ",0"; print "" }'
    printf 'emit 42 /* across\nlines */\n.ascii "#/*" # ignored "\nemit -1'
} | as/as -I "$t" -o "$t/long.o"
objcopy -j .text -O binary "$t/long.o" "$t/long.bin"
printf '**#/*\377\377' > "$t/expected"
tail -c 7 "$t/long.bin" | cmp "$t/expected" -
test "$(wc -c < "$t/long.bin")" = 4104
if printf '.ascii "first\nsecond"\n' | as/as -o "$t/bad.o" 2>"$t/error"; then exit 1; fi
grep -q 'unterminated quote' "$t/error"
