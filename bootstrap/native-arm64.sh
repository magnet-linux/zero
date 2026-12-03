#!/bin/sh
# Assemble the host driver's source. The ARM64 seed enters the namespaces.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 4 ]; then
    echo 'usage: native-arm64.sh SOURCES NEW-ROOT [JOBS [tools|musl|busybox|gcc]]' >&2
    exit 2
fi
jobs=${3:-1}
case "$jobs" in ''|*[!0-9]*) exit 2 ;; esac
test "$jobs" -gt 0
stage=${4:-gcc}
case "$stage" in tools|musl|busybox|gcc) ;; *) exit 2 ;; esac
sources=$(cd "$1" && pwd)
mkdir -m 700 "$2"
root=$(cd "$2" && pwd)
cd "$(dirname "$0")/.."
cat zero/lib/linux-arm64.zero zero/lib/memory.zero zero/lib/common.zero \
    bootstrap/host/linux-arm64.zero bootstrap/common.zero bootstrap/host/namespace.zero \
    bootstrap/host/enter.zero > "$root/host.zero"
exec ./zero/zero-arm64 "$root/host.zero" "$sources" "$root" "$jobs" "$stage"
