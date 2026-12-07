#!/bin/bash
set -euo pipefail
input=$1
output=$2
stage=$(mktemp -d "$(dirname "$output")/.vhd-XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
converter=(go run github.com/Microsoft/hcsshim/cmd/tar2ext4@v0.13.0)
"${converter[@]}" -i "$input" -o "$stage/root.ext4"
rc=0
e2fsck -fp "$stage/root.ext4" || rc=$?
(( rc <= 1 )) || exit "$rc"
e2fsck -fn "$stage/root.ext4"
"${converter[@]}" -only-vhd -i "$stage/root.ext4" -o "$stage/system.vhd"
mv -fT "$stage/system.vhd" "$output"
