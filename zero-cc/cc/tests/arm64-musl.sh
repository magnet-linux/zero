#!/bin/sh
# Run on ARM64 Linux. Pass an unpacked musl 1.2.5 source tree.
set -eu
cc=$(realpath "${1:?supply cc-arm64}")
musl=$(realpath "${2:?supply musl source directory}")
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cd "$build"
make -s -C "$musl" ARCH=aarch64 obj/include/bits/alltypes.h obj/include/bits/syscall.h
compile_musl() {
    src=$1
    obj=$2
    "$cc" -I"$musl/arch/aarch64" -I"$musl/arch/generic" \
        -I"$musl/src/include" -I"$musl/src/internal" -I"$musl/obj/include" -I"$musl/include" -c "$src" -o "$obj"
}
for unit in strlen memchr memcmp strspn; do
    compile_musl "$musl/src/string/$unit.c" "$unit.o"
done
compile_musl "$musl/src/unistd/getpid.c" getpid.o
cat > atomic.c <<'C'
#include "atomic.h"
int atomic_check(void) {
    volatile int value = 17;
    return a_cas(&value, 17, 42) == 17 && value == 42 &&
           a_cas(&value, 3, 9) == 42 && value == 42 && a_ctz_64(8) == 3;
}
C
compile_musl atomic.c atomic.o
cat > check.c <<'C'
unsigned long strlen(const char *);
void *memchr(const void *, int, unsigned long);
int memcmp(const void *, const void *, unsigned long);
unsigned long strspn(const char *, const char *);
int getpid(void);
int atomic_check(void);
int check(void) {
    char data[] = "zero compiler";
    return getpid() > 0 && atomic_check() && strlen(data) == 13 && strlen("") == 0 &&
        memchr(data, ' ', 12) == data+4 && !memchr(data, 'x', 13) &&
        memcmp("\200", "\177", 1) > 0 && strspn(data, "rez") == 3;
}
C
cat > start.s <<'ASM'
.global _start
.text
_start: bl check
        cmp w0,#1
        cset w0,ne
        mov x8,#93
        svc #0
ASM
"$cc" -nostdlib start.s check.c strlen.o memchr.o memcmp.o strspn.o getpid.o atomic.o -o check
./check

# Compare final instructions, including resolved branches and executable padding.
for unit in src/setjmp/aarch64/longjmp.s src/thread/aarch64/clone.s \
            src/string/aarch64/memcpy.S src/string/aarch64/memset.S; do
    compile_musl "$musl/$unit" zero.o
    gcc -c "$musl/$unit" -o reference.o
    for obj in zero reference; do
        ld --entry=0 -o "$obj.elf" "$obj.o"
        objcopy -j .text -O binary "$obj.elf" "$obj.bin"
    done
    cmp reference.bin zero.bin
done
