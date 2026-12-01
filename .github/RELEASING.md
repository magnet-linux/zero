# Magnet Linux releases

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
gh attestation verify SHA256SUMS --repo magnet-linux/zero --bundle SHA256SUMS.sigstore.json
sha256sum --check --strict SHA256SUMS
tar -xzf zero-0.1.0.tar.gz
tar -xzf zero-cc-0.1.0.tar.gz
make -C zero-cc
```

GitHub Actions checks both packages on pull requests and pushes to `main`.
The full bootstrap also runs weekly and on manual dispatch. Set the repository
variable `BOOTSTRAP_RUNNER` to select an x86-64 Linux runner with Nix sandboxing,
user and mount namespaces, and enough disk space for three GCC builds.
