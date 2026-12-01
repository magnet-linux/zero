# Zero

This package contains the freestanding x86-64 Linux interpreter, its executable
seed, the Zero language libraries, and the Zero-to-assembly compiler. Run the
following commands from this directory.

```sh
echo "(defun main () (+ 40 2))" | ./seed
make check
nix-build . --no-out-link
```

The Nix build recompiles `zero.c` using GCC 16.2.0 and GNU ld 2.46 and checks
every byte against `seed`. The executable is 4,075 bytes and its SHA-256 is
`d83bae9beccc2e02dfe55edc4c2bf7ce902d863cb07767d0b2743818e021ca61`.
`make rebuild-seed` writes a development rebuild to `build/seed`.
`make` uses the packaged seed and GNU as and ld to build `zeroc/zeroc`.
The sibling zero-cc package supplies the seed-only path to a native compiler.

## Language

A character literal is an unsigned byte written in single quotes. It has the
same value as the corresponding integer anywhere a numeric literal is accepted,
including in a `defasm` body. For example, `(- '9' '0')` evaluates to 9.
Use `'\n'`, `'\r'`, `'\t'`, `'\0'`, `'\\'`, and `'\''` for newline,
carriage return, tab, NUL, backslash, and apostrophe. Each literal must
decode to exactly one byte.

`(do expr ...)` evaluates a nonempty sequence from left to right and returns
the last value. A `let` inside `do` is local to that block. A `set` can
update an enclosing binding. For example, `(if ready (do (send p) 1) 0)`
calls `send` and returns 1 when `ready` is nonzero.

`(defer expr)` is a statement in a function body, a `do` block, or a
`while` body. On normal exit the scope saves its result, then evaluates its
deferred expressions in reverse order. A loop runs its cleanups at the end
of each iteration. Names in `expr` refer to bindings visible at the
`defer` statement, and their values are read when cleanup runs. A final
`defer` statement gives the scope a result of zero. Fatal errors and direct
process exits bypass cleanup.

```lisp
(defun read_file (path)
  (let fd (open_input path))
  (defer (system3 3 fd 0 0))
  (read_fd fd))
```

`(argv i)` borrows a NUL-terminated string for the lifetime of the process.
Repeated access to the same index returns the same pointer. Treat the string
as read-only. To get storage you can modify and free, use `(slice s (length s))`
from `lib/common.zero`.

`lib/memory.zero` supplies `(alloc words)` and `(free p)`. Each successful
allocation returns zero-initialized storage in units of eight bytes. Pass the
original pointer to `free` once, including for a zero-word allocation. These
are ordinary library calls. An allocation failure prints an error message and
exits with status 1.

For a standalone program, concatenate the allocator with your source before
interpreting or compiling it.

```sh
cat lib/memory.zero program.zero > build/program.zero
./seed build/program.zero
zeroc/zeroc -o build/program.s build/program.zero
```

## Compiler

- **zeroc** accepts Zero from a file or standard input and emits GNU Intel
  syntax to standard output or a file selected with `-o`. It emits its own
  entry point and runtime. A compiled program prints the signed value returned
  by its parameterless `main`, as the interpreter does. Both modes allow 512 active function
  calls by default, counting `main`, `defun`, and `defasm` calls. Builtins
  and `do` execute in the current call. `zeroc --max-depth=N` sets the
  compiled program’s limit (512–65536). The C front end uses 8192.
  Both readers separately limit syntax nesting to 512.
