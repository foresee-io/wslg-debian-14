#!/bin/bash
# Convert a runtime export to a checked fixed VHD. Docker supplies Go and e2fsck
# by default; TAR2EXT4 remains an optional host-side converter override.
set -euo pipefail
source "$(dirname "$0")/00-env.sh"
export GODEBUG="${GODEBUG-netedns0=0}"
input=$(realpath -m -- "${1:-$ARTIFACT_BASE.tar}")
output=$(realpath -m -- "${2:-$ARTIFACT_BASE.vhd}")
[[ -f $input ]] || { echo "missing runtime tar: $input" >&2; exit 2; }
mkdir -p "$(dirname "$output")"
if [[ -n ${TAR2EXT4:-} ]]; then
    stage=$(mktemp -d "$(dirname "$output")/.vhd-XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    "$TAR2EXT4" -i "$input" -o "$stage/root.ext4"
    rc=0
    e2fsck -fp "$stage/root.ext4" || rc=$?
    (( rc <= 1 )) || exit "$rc"
    e2fsck -fn "$stage/root.ext4"
    "$TAR2EXT4" -only-vhd -i "$stage/root.ext4" -o "$stage/system.vhd"
    mv -fT "$stage/system.vhd" "$output"
else
    case $input in "$W"/*) ;; *) echo "input must be inside $W" >&2; exit 2 ;; esac
    case $output in "$W"/*) ;; *) echo "output must be inside $W" >&2; exit 2 ;; esac
    mkdir -p "$W/cache/go" "$W/cache/go-build"
    drun -w /src -e GOPATH=/src/cache/go -e GOCACHE=/src/cache/go-build -e GODEBUG \
        -e "GOPROXY=${GOPROXY:-https://proxy.golang.org,direct}" \
        "$IMG" bash /src/scripts/in-container-vhd.sh \
        "/src/${input#"$W"/}" "/src/${output#"$W"/}"
fi
