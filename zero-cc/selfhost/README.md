# Self-hosting Zero on x86-64 Linux

From the repository root, build the complete filesystem with

```sh
nix-build ./zero-cc/selfhost --cores 16 -o result-selfhost
```

The result uses conventional Linux paths. It contains a static musl libc,
BusyBox ash, GNU binutils, GCC and G++, and the rebuilt interpreter at
`usr/bin/zero`. GCC expects to run inside this root. To execute the tools there
without installing them on the host, build the same launcher the recipes use

```sh
enter=$(nix-build ./zero-cc/selfhost -A enter --no-out-link)
"$enter/enter" "$PWD/result-selfhost" -- /usr/bin/gcc --version
"$enter/enter" "$PWD/result-selfhost" -- /bin/sh -c \
  'echo "(defun main () (+ 40 2))" | /usr/bin/zero'
```

The store output is read-only. To use the filesystem for development, copy it
to a writable directory before launching a shell.

## Build inputs

`zero/zero` is the repository's precompiled, freestanding x86-64 Zero interpreter.
It is less than 4 KiB and its SHA-256 is
`d83bae9beccc2e02dfe55edc4c2bf7ce902d863cb07767d0b2743818e021ca61`.
Nix imports the project sources and verifies the unpacked upstream releases
against the hashes in `sources.nix`. Fetching and unpacking are performed by
Nix itself. The build requires x86-64 Linux, procfs, and permission to create
user and mount namespaces. Use Nix's Linux build sandbox.

The first derivation invokes the seed as its builder. A short Zero program
runs explicit argument vectors and checks each child. It builds the native
Zero toolchain, then the native version of that program drives the musl and
BusyBox recipes. The namespace launcher is compiled by Zero's C compiler and
linked with that musl. Later configure and make scripts run under the new
BusyBox shell in a root containing the previous stage and the named release
sources. The Linux kernel provides the system calls, procfs and device files.
There is no nixpkgs import or stdenv dependency.

## Stages

Each completed stage is cached. To build or inspect one separately, use
`nix-build ./zero-cc/selfhost -A NAME --no-out-link`.

| Name | Output |
| --- | --- |
| `tools` | Native Zero compiler, assembler, archiver, linker, C driver, C frontend, and build runner |
| `musl` | musl 1.2.5 headers, startup objects, and static libraries |
| `busybox` | BusyBox 1.38.0 with ash and 58 other applet names |
| `enter` | Static build-root launcher |
| `binutils` | GNU Make 4.2.1 and binutils 2.40 built using Zero cc |
| `buildTools` | GNU sed and m4 for the GCC build |
| `gcc4` | GCC and G++ 4.7.4, built from C |
| `gcc9` | GCC and G++ 9.5.0, built with GCC 4.7.4 |
| `gcc16` | GCC and G++ 16.2.0, built with GCC 9.5.0 |
| default | GCC 16.2.0 recompiles the seed and the build runs the closure checks |

The final check executes C and C++ programs and runs Zero code with the new
interpreter. It uses that interpreter to compile, assemble, and link another
copy of `zeroc`, then compares it byte for byte with the compiler produced
from the original seed. The build also requires the rebuilt interpreter to match the packaged seed byte for byte.

The BusyBox selection, source versions and GCC stage recipes are adapted
from the earlier bootstrap3 project. The stage drivers and bootstrapped
executables here come from this repository.

## Independent byte comparison

```sh
report=$(nix-build ./zero-cc/selfhost/compare.nix --no-out-link)
cat "$report"
```

The optional comparison uses the zero package's pinned nixpkgs GCC 16.2.0
and GNU ld 2.46. Both the independent and self-hosted builds must reproduce
`zero/zero`. To verify only the independent rebuild, run
`nix-build ./zero/tests --no-out-link` from the repository root.
