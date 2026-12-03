# Zero

Zero is an interpreter for a small language. Its x86-64 seed fits in **less than 4 KiB**. Its companion C compiler,
**zero-cc**, is written in that language. Together they can build a modern
Linux software system from source, including GCC, the GNU C and C++ compiler.

## From seed to GCC

On x86-64 and ARM64 Linux, each architecture starts from its own seed.
The seed builds **zeroc**, a compiler that turns Zero programs into assembly. We use zeroc to build **zero-cc**, which can then compile
C programs, including the first version of GCC in the chain.

```mermaid
flowchart TD
    seed["Zero seed for this machine"] --> zeroc["zeroc · Zero compiler"]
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

On ARM64, zero-cc builds the Linaro version of GCC 4.7. From there, the
ARM64 machine builds GCC 9.5 and GCC 16.2 and reproduces its own seed.
[ARM64 build and test instructions](bootstrap/README.md#independent-arm64-bootstrap).

## Try it

On x86-64 Linux, run the seed straight from the checkout. This prints `42`.

```sh
echo '(defun main () (+ 40 2))' | ./zero/zero
```

To bootstrap the whole system on x86-64 Linux, prepare the sources, then run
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
