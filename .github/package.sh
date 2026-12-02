#!/usr/bin/env bash
# Package the entire commit, including the executable seed.
set -euo pipefail
version=${1:?supply the version without the v prefix}
dest=${2:?supply the output directory}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]] || { echo "Invalid release version: $version" >&2; exit 2; }
mkdir -p "$dest"
archive="$dest/zero-$version.tar.gz"
tmp=$(mktemp "$archive.XXXXXX")
trap 'rm -f "$tmp"' EXIT
git archive --format=tar --prefix="zero-$version/" HEAD | gzip -n > "$tmp"
mv "$tmp" "$archive"
