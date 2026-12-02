# Bootstrap GCC from Zero on x86-64 Linux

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
the upstream trees read-only, and calls `chroot`. It needs x86-64 Linux,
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
