# Bootstrap GCC from Zero on Linux

## x86-64

Run these commands from the checkout root. Choose new paths for the unpacked
sources and the output filesystem. The last argument selects the number of
parallel jobs for the GNU builds.

```sh
./bootstrap/prepare.sh ../zero-sources
./zero/zero bootstrap/bootstrap.zero ../zero-sources ../zero-root 4
```

To check convergence from a different starting interpreter, build `zero.c`
with your host GCC and reuse the prepared sources in a second, fresh root.

```sh
make -C zero build/host-zero CC=gcc
./zero/build/host-zero bootstrap/bootstrap.zero ../zero-sources ../zero-host-root 4
```

The host GCC builds only the starting interpreter. That exact executable enters
the chroot and builds the first tools there. Its size and bytes can differ from
the committed seed.

## Independent ARM64 bootstrap

On ARM64 Linux, start a fresh root with the committed ARM64 interpreter.
The preparation script selects the Linaro GCC 4.7 source archive for this
architecture. Pass `arm64` as its second argument to prepare sources on
another machine.

```sh
./bootstrap/prepare.sh ../zero-sources-arm64 arm64
./bootstrap/native-arm64.sh ../zero-sources-arm64 ../zero-root-arm64 4 gcc
```

The host script joins the Zero source files for the namespace driver and
launches the seed. Inside the root, Zero builds the tools, musl, and the
binary128 runtime used for `long double`. The `gcc` stage continues through
BusyBox, GNU build tools, Linaro GCC, GCC 9.5, and GCC 16.2. Its final check
compares the rebuilt interpreter with `zero/zero-arm64`.

To exercise the native root with Nix on ARM64, choose `musl`, `busybox` or
`gcc`. The shorter tests compile and execute the ABI checks inside the root.
The GCC check produces a tarball after verifying the rebuilt seed.

```sh
nix-build zero-cc/tests/bootstrap/native-system-arm64.nix --argstr stage gcc
```

To build the complete native distribution and use its GCC for the upstream C
project suites, run this on ARM64. Nix reuses an existing full bootstrap.

```sh
nix-build zero-cc/tests/upstream/arm64.nix -A all --keep-going
```

## Where the bootstrap starts

**Preparation** uses a host shell, curl, sha256sum, GNU tar and its gzip,
bzip2, and xz decompressors. It fetches the archives in [sources.lock](sources.lock),
checks each archive's SHA-256, and unpacks a fresh source tree. Set
`ZERO_SOURCE_CACHE` to reuse a directory of downloaded archives. You can
also supply independently prepared source trees under the same versioned
directory names.

**On the host**, the selected interpreter reads [bootstrap.zero](bootstrap.zero)
and starts [host/enter.zero](host/enter.zero). That program creates private
user, mount, PID, and network namespaces, stages the project inputs, mounts
the upstream trees read-only, and calls `chroot`. It needs Linux,
procfs, and working user namespaces. On a system that disables unprivileged
user namespaces, an administrator can run the build with mount and chroot
privileges. A private procfs exposes processes inside the build root. Linux
also supplies randomness and devices such as `/dev/null`.

**Inside the chroot**, the same interpreter starts [chroot/build.zero](chroot/build.zero)
with the job count and target stage. This program builds the Zero compiler,
assembler, linker, archiver and C compiler. Its native build then compiles musl
and BusyBox. The resulting BusyBox shell runs [chroot/system.sh](chroot/system.sh)
to build the GNU tools and verify convergence. All of these steps run offline.

| Stage | Result |
| --- | --- |
| `tools` | Native Zero toolchain under `/zero-tools` |
| `musl` | musl 1.2.5 headers, startup objects, and static libraries |
| `busybox` | BusyBox 1.38.0 shell and utilities under `/bin` |
| `gcc` (default) | GNU Make, binutils, sed, m4, then GCC and G++ 4.7.4, 9.5.0 and 16.2.0 |

For a shorter build, add a stage name after the job count. For example,
`./zero/zero bootstrap/bootstrap.zero ../zero-sources ../busybox-root 4 busybox`
stops after BusyBox. A failed build leaves its working files in the output
directory for inspection. Retry with a fresh output path.

## Check and run the result

Inside each chroot, GCC 16.2.0 recompiles `zero.c` to `/usr/bin/zero`.
The build fails if any byte differs from the committed seed, which the driver
stages as a non-executable reference. It also runs C and C++ programs, executes a
Zero program, and uses the rebuilt interpreter to reproduce the native Zero
compiler built by the starting interpreter.

The resulting filesystem includes a launcher built from [host/run.zero](host/run.zero).
It mounts the kernel interfaces in a private namespace and runs a command
inside the root. Run these commands from the checkout.

```sh
../zero-root/usr/bin/zero-root run ../zero-root /usr/bin/gcc --version
../zero-root/usr/bin/zero-root run ../zero-root /bin/sh
```

The [independent seed test](../zero/tests/default.nix) uses a separately built
GCC to check the committed executable. It can be run separately from the bootstrap.

## ARM64 tools

On either ARM64 or x86-64 Linux, the following command uses the seed for that machine to build
`zeroc-arm64`, `cc-arm64`, `cc1-arm64`, `as-arm64`, `ld-arm64`, and `ar`.

```sh
make -C zero-cc arm64
tar -C zero-cc/build/arm64 -czf arm64-stage.tar.gz bin src
```

The x86-64 build also produces a `cross` directory with executables that emit ARM64 code.
The `bin` directory contains static ARM64 Linux executables. To repeat the
bootstrap on ARM64, copy the tarball to an ARM64 machine with a matching
checkout, GCC and GNU binutils. From the checkout run

```sh
mkdir stage
tar -C stage -xzf arm64-stage.tar.gz
sh zero-cc/tests/arm64-native.sh stage native
echo '(defun main () 42)' | native/bin/zeroc -o answer.s
native/bin/as -o answer.o answer.s
native/bin/ld -o answer answer.o
./answer
```

The test rebuilds all six binaries twice and compares each with its
starting executable. It also checks object and archive interchange with GNU binutils
and C calls between GCC and zero-cc. With an unpacked musl 1.2.5 source tree,
run `sh zero-cc/cc/tests/arm64-musl.sh native/bin/cc-arm64 /path/to/musl-1.2.5`.

The ARM64 Actions workflow independently recompiles the ARM64 seed with pinned GCC,
uses the checked-in ARM64 seed to build the tools, runs these checks, and uploads
`zero-tools-arm64.tar.gz`. Manual runs offer the independent `musl`, `busybox`, and `gcc` stages.
Selecting `cross` builds the ARM64 distribution on x86-64 and verifies it on an ARM64 runner.

## Running the bootstraps with Nix

On x86-64 Linux, build the complete GCC and musl root and run the upstream
project suites with both compilers.

```sh
nix-build zero-cc/tests/bootstrap --cores 8
nix-build zero-cc/tests/upstream -A all -A reference.all --keep-going
```

On ARM64 Linux, rebuild the ARM64 interpreter and native Zero tools and run
the interoperability and musl smoke tests. This job is independent of the
x86-64 job. It can run in an ARM64 QEMU guest.

```sh
nix-build zero-cc/tests/bootstrap/arm64.nix -A native
```

To cross-build the ARM64 GCC distribution, run the following on x86-64.
The derivation first builds the x86-64 GCC from Zero, then uses that compiler
inside the offline root to build ARM64 musl, BusyBox, binutils and GCC.

```sh
nix-build zero-cc/tests/bootstrap/system-arm64.nix --cores 8
```

Copy `result/zero-gcc-musl-arm64-linux.tar.gz` into a directory named
`cross-system` in the ARM64 checkout. Run these commands there to rebuild
the ARM64 seed inside the distribution, test a C++ program using
`std::vector`, and run the zlib, Lua, PCRE2, SQLite and BusyBox suites.

```sh
verified=$(nix-build zero-cc/tests/bootstrap/verify-arm64.nix --arg system ./cross-system --no-out-link)
nix-build zero-cc/tests/upstream/arm64.nix --arg system "builtins.storePath \"$verified\"" -A all --keep-going
```

### GCC 4.7 backport

Linaro shipped an AArch64 backend for GCC 4.7 that can be built with a C
compiler. On x86-64 the experiment uses the project's zero-cc to build
that GCC, then uses GCC 4.7 to build ARM64 musl, libstdc++, BusyBox and an
ARM64-hosted copy of GCC 4.7. The result contains the cross compiler and its
sysroot in `linaro-cross-musl-arm64.tar.gz`. The `gcc-linaro-musl-arm64.tar.gz`
archive contains the ARM64 development root. The build runs a C program and
a C++ program under QEMU and includes both executables as `smoke-c` and `smoke-cxx`.
Select `cross` and enable `linaro` when starting the ARM64 Actions workflow to publish both
archives as workflow artifacts and rebuild GCC 4.7 with itself on the ARM64 runner.

```sh
nix-build zero-cc/tests/bootstrap/linaro-cross-arm64.nix --cores 8
```

To try building Linaro GCC on ARM64 itself, run the following on ARM64 with
the verified GCC distribution from above. This checks the backport with a
native C compiler from the cross-bootstrap.

```sh
nix-build zero-cc/tests/bootstrap/linaro-arm64.nix --arg system "builtins.storePath \"$verified\"" --cores 8
```

To use the backport itself as the starting compiler, copy
`gcc-linaro-musl-arm64.tar.gz` into a `linaro-system` directory on ARM64 and run

```sh
nix-build zero-cc/tests/bootstrap/linaro-arm64.nix --arg system ./linaro-system --argstr archiveName gcc-linaro-musl-arm64.tar.gz --cores 8
```
