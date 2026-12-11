# Zero

Zero is an interpreter for a small language. Its x86-64 and ARM64 Linux seeds
each fit in **less than 4 KiB** and come from the same [C source](zero/zero.c).
Its companion C compiler, **zero-cc**, is written in Zero. Together they can build a modern
Linux software system from source, including GCC, the GNU C and C++ compiler.

## From seed to GCC

The seed builds **zeroc**, which compiles Zero programs into assembly.
We use zeroc to build **zero-cc**, then use zero-cc to compile an early
version of GCC. That gives us the compiler we need to build newer versions.

```mermaid
flowchart TD
    seed["Zero seed"] --> zeroc["zeroc · Zero compiler"]
    zeroc --> cc["zero-cc and build tools"]
    cc --> system["musl C library and BusyBox shell"]
    system --> first["GCC 4.7"]
    first --> next["GCC 9.5"]
    next --> modern["GCC 16.2"]
    modern -->|compiles| source["zero.c · interpreter source"]
    source --> rebuilt["Rebuilt Zero interpreter"]
    rebuilt -->|must match byte for byte| seed
    seed -.->|disassemble| audit["Manual or AI-assisted audit of the seed's assembly"]
```

You can disassemble the tiny seed and review its instructions by hand or with
AI assistance. To close the loop, GCC compiles [zero.c](zero/zero.c), and the
build checks that the resulting interpreter matches the original seed byte for byte.

## Downloads

[GitHub Releases](https://github.com/magnet-linux/zero/releases) provides the source
tarball and three ready-to-run downloads for each of x86-64 and ARM64 Linux. Choose **zero-cc**
for the small C compiler, **zero-busybox** for the shell and utilities, or
**zero-gcc-musl** for the complete GCC development environment.

## Try it

On x86-64 Linux, run the seed straight from the checkout. This prints `42`.

```sh
echo '(defun main () (+ 40 2))' | ./zero/zero
```

Run `make` at the repository root to build the compilers and tools for your
machine. To bootstrap the whole system, prepare the sources, then run
the offline build from the same checkout. Use new directories for both paths.

```sh
./bootstrap/prepare.sh ../zero-sources
./zero/zero bootstrap/bootstrap.zero ../zero-sources ../zero-root 4
```

The [bootstrap guide](bootstrap/README.md) shows how to run the GCC you
just built and how to reproduce the same seed starting with your host GCC.
Read the [Zero language specification](zero/spec.md) for the syntax,
builtins, and execution rules. You can also explore the [interpreter](zero/README.md), the
[Zero compiler](zeroc/README.md), the [C compiler](zero-cc/README.md), and the [release instructions](.github/RELEASING.md).

## AI notice

We used AI tools to write and review code in this project.

## License

Zero, zeroc, and zero-cc use the [BSD 2-Clause License](LICENSE). The upstream
software built during the bootstrap has its own licenses.
