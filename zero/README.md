# Zero

This package contains the freestanding x86-64 Linux interpreter, its executable
seed, and the Zero language libraries. Run the
following commands from this directory.

```sh
echo "(defun main () (+ 40 2))" | ./zero
make check
nix-build ./tests --no-out-link
```

The Nix build recompiles `zero.c` using GCC 16.2.0 and GNU ld 2.46 and checks
every byte against `zero`. The executable is less than 4 KiB and its SHA-256 is
`d83bae9beccc2e02dfe55edc4c2bf7ce902d863cb07767d0b2743818e021ca61`.
`make rebuild-seed` writes a development rebuild to `build/zero`.
The sibling [zeroc package](../zeroc/README.md) compiles Zero programs to assembly.

## Language and libraries

The [language specification](spec.md) describes Zero’s syntax, functions,
scopes, and builtins. `lib/memory.zero` supplies `(alloc words)` and `(free p)`. Each successful
allocation returns zero-initialized storage in units of eight bytes. Pass the
original pointer to `free` once, including for a zero-word allocation. These
are ordinary library calls. An allocation failure prints an error message and
exits with status 1.

For a standalone program, concatenate the allocator with your source before
interpreting or compiling it.

```sh
cat lib/memory.zero program.zero > program-with-memory.zero
./zero program-with-memory.zero
```
