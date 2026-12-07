#!/bin/bash
# Materialise the ported working trees from the pristine forky sources plus
# the patch series in patches/.  Idempotent: wipes and rebuilds work/*.
source "$(dirname "$0")/00-env.sh"
mkdir -p "$LOG"

drun -w /src "$IMG" bash -lc '
set -e
cd /src
mkdir -p work
apply() { # srcdir workdir patches...
    local src=$1 work=$2; shift 2
    rm -rf "$work"; cp -a "$src" "$work"
    for p in "$@"; do
        echo "  applying $(basename "$p")"
        patch --batch --forward -p2 -d "$work" --no-backup-if-mismatch -s < "$p"
    done
}
echo "== weston =="
apply src/weston-16.0.2 work/weston /src/patches/weston/*.patch
echo "== freerdp =="
rm -rf work/freerdp
mkdir -p work/freerdp
tar -C src/freerdp3-3.33.1+dfsg --exclude=build-wslg -c . | tar -C work/freerdp -x
for p in /src/patches/freerdp/*.patch; do
    [ -e "$p" ] || continue
    echo "  applying $(basename "$p")"
    patch --batch --forward -p1 -d work/freerdp --no-backup-if-mismatch -s < "$p"
done
echo "== pulseaudio =="
apply "src/pulseaudio-17.0+dfsg1" work/pulseaudio /src/patches/pulseaudio/0001-wslg-rdp-modules.patch
echo "== WSLGd =="
apply /src/third_party/wslg/WSLGd work/WSLGd /src/patches/wslgd/0001-winpr3-keysize.patch
echo "== rdpapplist =="
apply /src/third_party/wslg/rdpapplist work/rdpapplist
echo "work trees ready"
' 2>&1 | tee "$LOG/$TS-prepare.log" | tail -20
