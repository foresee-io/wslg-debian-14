#!/bin/sh
# Keep the Debian base image's repository selection unless an override is set.
set -eu
sources=${1:-/etc/apt/sources.list.d/debian.sources}
test -f "$sources" || { echo "missing Debian sources: $sources" >&2; exit 1; }

for value in "${DEBIAN_MIRROR:-}" "${DEBIAN_SECURITY_MIRROR:-}"; do
    if [ -n "$value" ] && ! printf '%s\n' "$value" | grep -Eq '^https?://[^[:space:]|]+$'; then
        echo "mirror URLs must be a single http:// or https:// URL" >&2
        exit 2
    fi
done

tmp=$(mktemp "${sources}.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk -v main="${DEBIAN_MIRROR:-}" -v security="${DEBIAN_SECURITY_MIRROR:-}" '
    /^Types: deb$/ { $0 = "Types: deb deb-src" }
    /^URIs: / {
        if ($0 ~ /debian-security([[:space:]]|$)/) {
            if (security != "") $0 = "URIs: " security
        } else if (main != "") {
            $0 = "URIs: " main
        }
    }
    { print }
' "$sources" > "$tmp"
cat "$tmp" > "$sources"
