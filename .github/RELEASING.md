# Magnet Linux releases

A `vMAJOR.MINOR.PATCH` tag versions the whole project. Each release contains
the tagged source tree and three binary tarballs built from that tree on CI.

| Archive | Contents |
| --- | --- |
| `zero-VERSION.tar.gz` | Project source, committed seed, and bootstrap recipes |
| `zero-cc-VERSION-x86_64-linux.tar.gz` | zeroc, cc, cc1, as, ar, ld, and a static musl sysroot |
| `zero-busybox-VERSION-x86_64-linux.tar.gz` | Static BusyBox shell and utilities with their applet links |
| `zero-gcc-musl-VERSION-x86_64-linux.tar.gz` | Complete root filesystem with GCC, G++, musl headers and libraries, binutils, Make, BusyBox, and the rebuilt Zero seed |

CI bootstraps the system from the unpacked source tarball, checks the rebuilt
seed, then tests fresh extractions of all three binary tarballs. The release
notes contain the SHA-256 of each archive. Each archive has a GitHub attestation.

To build and test a release candidate locally, run these commands from the
checkout root. All four tarballs will be in `dist/`.

```sh
.github/package.sh 0.2.0 dist
.github/test-archives.sh dist/zero-0.2.0.tar.gz
```

Verify a downloaded tarball using its filename, then extract it into a new
directory. The following commands open the GCC filesystem.

```sh
archive=zero-gcc-musl-0.2.0-x86_64-linux.tar.gz
gh attestation verify "$archive" --repo magnet-linux/zero
tar -xzf "$archive"
cd "${archive%.tar.gz}"
./usr/bin/zero-root run "$PWD" /bin/sh
```

From the extracted zero-cc directory, `./cc/cc --sysroot="$PWD/sysroot" hello.c
-o hello` builds a static executable. From the BusyBox directory, `./bin/sh`
starts the shell. The upstream source URLs and digests are in
[bootstrap/sources.lock](../bootstrap/sources.lock). The source release includes
the configuration and patches used to build the binaries.

GitHub Actions checks the packages on pull requests and pushes to `main`.
The full bootstrap also runs weekly and on manual dispatch. These runs upload
the four tested tarballs as a workflow artifact. Set the repository
variable `BOOTSTRAP_RUNNER` to select an x86-64 Linux runner with user and mount
namespaces and enough disk space for three GCC builds. CI uses Nix for the
independent seed check and the package test environment.
