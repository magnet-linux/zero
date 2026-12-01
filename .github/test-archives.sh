#!/usr/bin/env bash
set -euo pipefail
dest=${1:?supply the archive directory}
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
cd "$dest"
sha256sum --check --strict SHA256SUMS
while read -r _ archive; do
    tar -xzf "$archive" -C "$root"
done < SHA256SUMS
cd "$root"
nix-shell zero/tests/shell.nix --run 'make -C zero check && make -C zeroc check && make -C zero-cc check check-bootstrap'
nix-build zero-cc/selfhost/compare.nix --option sandbox true --no-out-link
