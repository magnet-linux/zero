# Zero

This package contains the freestanding Linux interpreter, its executable seeds,
and the Zero language libraries. On x86-64, run the following commands from
this directory.

```sh
echo "(defun main () (+ 40 2))" | ./zero
make check
```

## Interpreter seeds

`./zero` points to `./zero-x86_64`. On ARM64 Linux use `./zero-arm64`.
Both are freestanding Linux executables built from [zero.c](zero.c). Sizes include
the ELF and program headers.

| Seed | Bytes | SHA-256 |
| --- | ---: | --- |
| `zero-x86_64` | 3,274 | `47c23f46a0ab93e2d54c980472daf667fb28e7345633dc9f18bda114b7751ab7` |
| `zero-arm64` | 3,760 | `91a7289c1b4049ba783a59f47f79d9c5f441f911d4fc693a77e98a4b999713c2` |

The interpreter checks all declarations and branches before running `main`.
Syntax, binding and arity errors share a short `invalid program` diagnostic
with a line number. Division by zero, bad argument indices and depth limits
keep their own messages.

`make check` tests the committed seed for the host architecture.
`make rebuild-seed` uses GCC and GNU ld to write a development build to
`build/zero`. `make check-rebuild` runs the same tests on it. Older linkers
use the bootstrap's [section stripper](../bootstrap/chroot/strip-sections.c).
For GCC versions without `-Oz`, use `make check-rebuild SEED_OPT=-Os`.
Host compiler versions can produce different bytes. The
[full bootstrap](../bootstrap/README.md) uses its own GCC on each architecture
and compares the result byte for byte with the committed seed.

For an independent starting interpreter with the system linker's normal
layout, use `make build/host-zero CC=gcc` or `make build/host-zero CC=clang`.
Run `make check SEED=./build/host-zero` to test it. The compact build uses
GCC's global register variables to avoid a writable data segment.

## Language and libraries

The [language specification](spec.md) describes Zero’s syntax, functions,
scopes, and builtins. The sibling [zeroc package](../zeroc/README.md)
compiles Zero programs to assembly. `lib/memory.zero` supplies
`(alloc words)` and `(free p)`. Each successful
allocation returns zero-initialized storage in units of eight bytes. Pass the
original pointer to `free` once, including for a zero-word allocation. These
are ordinary library calls. An allocation failure prints an error message and
exits with status 1.

For a standalone program, concatenate the allocator with your source before
interpreting or compiling it.

```sh
cat lib/linux-x86_64.zero lib/memory.zero program.zero > program-with-memory.zero
./zero program-with-memory.zero
```
