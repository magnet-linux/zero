# Magnet Linux releases

A `vMAJOR.MINOR.PATCH` tag versions the whole project. The release workflow
creates `zero-VERSION.tar.gz` from that commit, including the executable seed
at `zero/zero`. It runs the package tests and the full GCC bootstrap from a
freshly unpacked copy. After those checks pass, it publishes the tested
tarball, attests its digest, and puts its SHA-256 in the release notes.

To test a release candidate locally, run these commands from the repository root.

```sh
.github/package.sh 0.1.0 dist
.github/test-archives.sh dist/zero-0.1.0.tar.gz
```

To verify and build a download, substitute the release version below. Compare
the SHA-256 with the release notes.

```sh
sha256sum zero-0.1.0.tar.gz
gh attestation verify zero-0.1.0.tar.gz --repo magnet-linux/zero
tar -xzf zero-0.1.0.tar.gz
cd zero-0.1.0
make
```

GitHub Actions checks the packages on pull requests and pushes to `main`.
The full bootstrap also runs weekly and on manual dispatch. Set the repository
variable `BOOTSTRAP_RUNNER` to select an x86-64 Linux runner with user and mount
namespaces and enough disk space for three GCC builds. CI uses Nix for the
independent seed check and the package test environment.
