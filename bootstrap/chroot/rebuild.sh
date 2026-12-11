set -eu
cd /build
case $(uname -m) in
    aarch64) set -- -mgeneral-regs-only -mcmodel=tiny -fno-guess-branch-probability \
                 -fno-shrink-wrap -fno-thread-jumps ;;
    x86_64) set -- -m64 -fno-jump-tables ;;
    *) exit 1 ;;
esac
gcc "$@" -std=gnu11 -Oz -ffreestanding -fno-pie -fno-stack-protector \
    -fno-asynchronous-unwind-tables -fno-unwind-tables -fomit-frame-pointer \
    -fno-tree-forwprop -fno-tree-dominator-opts -fno-optimize-sibling-calls \
    -c /bootstrap/zero.c -o interpreter.o
ld -T /bootstrap/image.ld -o /usr/bin/zero interpreter.o
gcc /bootstrap/strip-sections.c -o strip-sections
./strip-sections /usr/bin/zero
cmp /bootstrap/expected-zero /usr/bin/zero
test "$(/usr/bin/zero /bootstrap/smoke.zero)" = 42
printf '%s\n' '#include <stdio.h>' 'int main(void) { return puts("musl") < 0; }' > hello.c
gcc hello.c -o hello
test "$(./hello)" = musl
printf '%s\n' '#include <vector>' 'int main() { std::vector<int> v(2, 21); return v[0]+v[1] != 42; }' > hello.cc
g++ hello.cc -o hello-cxx
./hello-cxx
# Close the loop: the new interpreter must reconstruct the native compiler
# produced by the starting interpreter, including its ELF headers and machine code.
/usr/bin/zero /bootstrap/zeroc.zero -o again.s /bootstrap/zeroc.zero
/usr/bin/zero /bootstrap/as.zero -o again.o again.s
/usr/bin/zero /bootstrap/ld.zero -o again again.o
cmp again /zero-tools/zeroc/zeroc
for tool in cc as ar ld; do ln -sf "../usr/bin/$tool" "/bin/$tool"; done
rm -rf /opt/gcc-4.7.4 /opt/gcc-9.5.0
wc -c /usr/bin/zero
