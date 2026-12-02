#!/usr/bin/env bash
set -euo pipefail
archive=${1:?supply the release tarball}
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
tar -xzf "$archive" -C "$root"
cd "$root/$(basename "$archive" .tar.gz)"
nix-shell zero/tests/shell.nix --run 'make -C zero check && make -C zeroc check && make -C zero-cc check check-bootstrap'
nix-build zero-cc/selfhost/compare.nix --option sandbox true --cores "${NIX_BUILD_CORES:-$(nproc)}" --no-out-link
