#!/bin/sh
# Fetch and unpack sources. The subsequent build can run without network access.
set -eu
dest=${1:?usage: prepare.sh SOURCE_DIRECTORY}
lock=$(dirname "$0")/sources.lock
arch=${2:-$(uname -m)}
case "$arch" in aarch64|arm64|x86_64) ;; *) echo "unsupported architecture: $arch" >&2; exit 2 ;; esac
cache=${ZERO_SOURCE_CACHE:-${XDG_CACHE_HOME:-"$HOME/.cache"}/zero/sources}
if [ -e "$dest" ]; then echo "Source directory already exists: $dest" >&2; exit 1; fi
mkdir -p "$cache" "$(dirname "$dest")"
stage=$(mktemp -d "$dest.tmp.XXXXXXXX")
download=
trap 'rm -rf "$stage"; if [ -n "$download" ]; then rm -f "$download"; fi' EXIT
if [ "$arch" != x86_64 ]; then
    sed '/\/gcc-4\.7\.4\.tar\.bz2$/d' "$lock" >"$stage/sources.lock"
    cat "$(dirname "$0")/sources-arm64.lock" >>"$stage/sources.lock"
    lock=$stage/sources.lock
fi
while read -r digest url; do
    archive=${url##*/}
    name=${archive%.tar.*}
    file=$cache/$archive
    if [ ! -f "$file" ]; then
        download=$(mktemp "$cache/download.XXXXXXXX")
        if ! curl --fail --location --retry 2 --connect-timeout 15 --output "$download" "$url"; then
            project=${name%-*}
            curl --fail --location --retry 2 --connect-timeout 15 --output "$download" \
                "https://sources.buildroot.net/$project/$archive"
        fi
        printf '%s  %s\n' "$digest" "$download" | sha256sum -c -
        mv "$download" "$file"
        download=
    fi
    printf '%s  %s\n' "$digest" "$file" | sha256sum -c -
    mkdir "$stage/$name"
    tar --extract --file "$file" --directory "$stage/$name" --strip-components=1 --no-same-owner
done < "$lock"
[ "$arch" = x86_64 ] || rm "$stage/sources.lock"
mv -T "$stage" "$dest"
