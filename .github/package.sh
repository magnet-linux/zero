#!/usr/bin/env bash
# Build release assets from the commit being tested. Run at repository root.
set -euo pipefail
version=${1:?supply the version without the v prefix}
dest=${2:?supply the output directory}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]] || { echo "Invalid release version: $version" >&2; exit 2; }
mkdir -p "$dest"
for pkg in zero zeroc zero-cc; do
    git archive --format=tar HEAD "$pkg" | gzip -n > "$dest/$pkg-$version.tar.gz"
done
(cd "$dest" && sha256sum "zero-$version.tar.gz" "zeroc-$version.tar.gz" "zero-cc-$version.tar.gz" > SHA256SUMS)
