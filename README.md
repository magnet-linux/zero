# Zero

Zero is a word-oriented language for x86-64 Linux. The freestanding C interpreter
in `zero/zero.c` is the seed for the native tools written in Zero. Each tool has its own
`main` and tests. Shared Zero source lives in `lib/`.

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
zero/zero build/program.zero
zeroc/zeroc -o build/program.s build/program.zero
```

## Build and run

Run `make` at the repository root, or `make zero/zero` to build just the seed.
The root Makefile compiles `zero/zero.c` with GCC and links it with GNU
`ld -z nosectionheader` using `zero/image.ld`. The interpreter calls Linux
directly and contains its own entry point. GCC 15.3 produces a 4,075-byte
executable with the supplied flags. The build enforces a 4,095-byte maximum.
Use `make SEED_CC=/path/to/gcc` to select the host GCC. The seed then interprets
the Zero tools to produce native executables.

```sh
echo '(defun main () (mul 6 7))' | zeroc/zeroc -o build/example.s
as/as -o build/example.o build/example.s
ld/ld -o build/example build/example.o
build/example
```

The program prints `42`. The emitted assembly is standalone and can also be
assembled and linked by GNU binutils. To create an indexed object archive,
run `ar/ar rcs build/libexample.a build/example.o`.

## Compatibility

- **as** emits x86-64 ELF relocatable objects. Its GNU assembly subset covers
  the integer instructions used by the interpreter and compiler, Intel and
  AT&T operands, labels, sections, data directives, includes, and the assembly interpreter's
  macros and conditional assembly. It also handles the x87 instructions and
  scalar SSE transfers used by the C compiler and musl.
- **ld** produces static ELF executables from objects and ordinary archives.
  It resolves absolute and PC-relative relocations, searches archives in
  command-line order, and supports `-e`, `-L`, and `-l`. Linker script
  support covers the layout in `zero/image.ld`. Dynamic linking and general
  linker scripts are outside its scope.
- **ar** reads and writes ordinary System V archives with GNU long filenames
  and a symbol index. It supports replace/create, list, print, extract,
  delete, and index operations.
- **zeroc** accepts Zero from a file or standard input and emits GNU Intel
  syntax to standard output or a file selected with `-o`. It emits its own
  entry point and runtime. A compiled program prints the signed value returned
  by its parameterless `main`, as the interpreter does. Both modes allow 512 active function
  calls by default, counting `main`, `defun`, and `defasm` calls. Builtins
  and `do` execute in the current call. `zeroc --max-depth=N` sets the
  compiled program’s limit (512–65536). The C front end uses 8192.
  Both readers separately limit syntax nesting to 512.
- **cc** preprocesses C, parses declarations and typed expressions, and emits
  x86-64 assembly for the System V ABI. The driver runs the sibling front end
  and the repository's assembler and static linker. The build uses `zeroc`
  for both the driver and front end.

## Compile C

```sh
cc/cc -E cc/tests/freestanding.c
cc/cc -S cc/tests/freestanding.c -o build/answer.s
cc/cc -nostdlib cc/tests/freestanding.c cc/tests/entry.s -o build/answer
```

The freestanding executable exits with status 42. For a hosted executable,
use `cc/cc --sysroot=/path/to/sysroot hello.c -o hello`. The driver uses
headers under `usr/include` and startup objects and static archives under
`usr/lib` in that sysroot. A static x86-64 musl installation supplies these
files.

## Verify the bootstrap

`make check` runs each tool's tests. The repository linker links the C seed
object. The assembler also rebuilds the hand-written interpreter in
`experiment/zero.s`. Both interpreters must produce identical assembly for
`zeroc`. `make check-bootstrap` rebuilds `zeroc`, `as`, `ld`, `ar`, `cc`,
and `cc1` twice and compares their executables byte for byte.
