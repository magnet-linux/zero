#!/bin/sh
# Run with the final ARM64 GCC from inside its own musl root.
set -eu
cd /tmp/verify
gcc -std=gnu11 -Oz -ffreestanding -fPIC -fno-stack-protector \
    -fno-asynchronous-unwind-tables -fomit-frame-pointer -mgeneral-regs-only \
    -ffunction-sections -fdata-sections -c zero.c -o interpreter.o
ld -T image.ld -o /usr/bin/zero interpreter.o
gcc strip-sections.c -o strip-sections
./strip-sections /usr/bin/zero
cmp expected-zero /usr/bin/zero
test "$(echo '(defun main () 42)' | /usr/bin/zero)" = 42
printf '%s\n' '#include <stdio.h>' 'int main(void) { return puts("musl") < 0; }' > smoke.c
gcc smoke.c -o smoke
test "$(./smoke)" = musl
printf '%s\n' '#include <vector>' 'int main() { std::vector<int> a(2,21); return a[0]+a[1]!=42; }' > smoke.cc
g++ smoke.cc -o smoke-cxx
./smoke-cxx
