# bootstrap4

Two packages bootstrap an x86-64 Linux system from a 4,075-byte interpreter.

| Package | Contents |
| --- | --- |
| [zero](zero/README.md) | The executable seed, its freestanding C source, core Zero libraries, and the Zero compiler `zeroc` |
| [zero-cc](zero-cc/README.md) | The C compiler and frontend, assembler, archiver, static linker, ELF and archive libraries, and the Nix self-host build |

```sh
echo "(defun main () (+ 40 2))" | zero/seed
make
make check check-bootstrap
```

`make` starts from the packaged seed and builds the native tools under
`zero-cc/`. The tests also use a host C compiler and GNU binutils.
For the pinned development environment, run `nix-shell zero/shell.nix`.

## Verify the seed

```sh
reference=$(nix-build zero --no-out-link)
git show HEAD:zero/seed | cmp - "$reference"
nix-build zero-cc/selfhost/compare.nix --no-out-link
```

The first check compares the Git blob with an independent nixpkgs GCC 16.2.0
build. The second starts from the packaged seed, builds musl, BusyBox and GCC,
then requires the self-hosted compiler to reproduce the same bytes. The seed's
SHA-256 is `d83bae9beccc2e02dfe55edc4c2bf7ce902d863cb07767d0b2743818e021ca61`.
See the [bootstrap instructions](zero-cc/selfhost/README.md) for intermediate stages.

## Magnet Linux releases

A single `vMAJOR.MINOR.PATCH` tag versions both packages. The release workflow
archives the tag's commit, unpacks the candidate tarballs together in a fresh
directory, and runs both test suites and the full bootstrap there. After those
checks pass, it publishes `zero-VERSION.tar.gz`, `zero-cc-VERSION.tar.gz`,
`SHA256SUMS`, and a Sigstore attestation of that manifest. Extracting both
archives into one directory gives the sibling paths the build expects.

To test a candidate locally from a commit containing both packages:

```sh
.github/package.sh 0.1.0 dist
.github/test-archives.sh dist
```

Consumers can verify the manifest and archives in their download directory:

```sh
gh attestation verify SHA256SUMS --repo magnet-linux/bootstrap4 --bundle SHA256SUMS.sigstore.json
sha256sum --check --strict SHA256SUMS
tar -xzf zero-0.1.0.tar.gz
tar -xzf zero-cc-0.1.0.tar.gz
make -C zero-cc
```

GitHub Actions checks both packages on pull requests and pushes to `main`.
The full bootstrap also runs weekly and on manual dispatch. Set the repository
variable `BOOTSTRAP_RUNNER` to select an x86-64 Linux runner with Nix sandboxing,
user and mount namespaces, and enough disk space for three GCC builds.
