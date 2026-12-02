# Zero C toolchain

This package contains the assembler, archiver, static linker and C compiler
written in Zero. The source release includes the sibling `zero` and `zeroc` directories.
The zero-cc binary release includes the native tools and a musl sysroot.
In the source tree, run `make` here to build all six native tools, starting from `../zero/zero`.
The native Zero compiler used in this build lives at `build/zeroc`.

## Compatibility

- **as** emits x86-64 ELF relocatable objects. Its GNU assembly subset covers
  the integer instructions used by the compiler, Intel and AT&T operands,
  labels, sections, data directives, includes, macros, and conditional
  assembly. It also handles the x87 instructions and
  scalar SSE transfers used by the C compiler and musl.
- **ld** produces static ELF executables from objects and ordinary archives.
  It resolves absolute and PC-relative relocations, searches archives in
  command-line order, and supports `-e`, `-L`, and `-l`. Linker script
  support covers the layout in `../zero/image.ld`. Dynamic linking and general
  linker scripts are outside its scope.
- **ar** reads and writes ordinary System V archives with GNU long filenames
  and a symbol index. It supports replace/create, list, print, extract,
  delete, and index operations.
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

`make check` runs each tool's tests. It links the C seed object with the
repository linker and checks that the resulting interpreter compiles `zeroc`
to the same assembly as the packaged seed. `make check-bootstrap` rebuilds `zeroc`, `as`, `ld`, `ar`, `cc`,
and `cc1` twice and compares their executables byte for byte.

The [self-host bootstrap](../bootstrap/README.md) builds musl, BusyBox and GCC.

## Upstream C compatibility tests

On x86-64 Linux, run these from the repository root. Each project has its own
Nix target. Use `--keep-going` to run the other projects if one fails.

```sh
nix-build zero-cc/tests/upstream -A all --keep-going
nix-build zero-cc/tests/upstream -A sqlite
nix-build zero-cc/tests/upstream -A reference.sqlite
nix-build zero-cc/tests/upstream -A reference.all --keep-going
```

Both toolchains build static executables against the seed-built musl sysroot.
The `reference` targets use pinned Nixpkgs GCC and GNU binutils. Nixpkgs also
supplies build and test harness tools. These local checks can run before the
self-hosted GCC stages. Successful targets write `tests.log` in their output.
For a failure, Nix prints the derivation name and the command to read its full log.

| Target | Upstream coverage | zero-cc | GCC |
| --- | --- | --- | --- |
| `zlib` | 1.3.1 static `make test`, including the 64-bit file-offset tests | Pass | Pass |
| `lua` | 5.4.8 official basic suite, `_U=true`, through `final OK !!!` | Pass | Pass |
| `pcre2` | 10.44 `RunTest -bigstack` with the static 8-bit Unicode library and JIT disabled | Pass | Pass |
| `sqlite` | 3.46.1 upstream Tcl `shell2.test`, 17 tests against the compiled CLI | Pass | Pass |
| `busybox` | 1.38.0 ash, 46 alias, command, getopts, inversion, and parsing cases | Pass | Pass |

The Lua recipe checks for a decimal comma before running the optional Portuguese
locale assertions because musl accepts locale names without changing numeric
formatting. The SQLite recipe builds the engine and CLI with the selected compiler.
A native Tcl testfixture from the same SQLite release drives the CLI. BusyBox
uses the bootstrap applet configuration for both compilers.
