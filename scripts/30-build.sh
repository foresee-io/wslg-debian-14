#!/bin/bash
# Build every WSLg system-distro component against the forky sources.
# Order matters: DirectX-Headers -> mesa (uses it), pulseaudio, FreeRDP,
# rdpapplist (needs freerdp3), weston (needs freerdp3 + rdpapplist), WSLGd.
#
# All steps run inside the build container with:
#   - the shared workdir /src  (host: w/)
#   - the shared apt cache     (host: w/cache/apt) at /var/cache/apt
#   - eata: every apt and build command runs under eatmydata
source "$(dirname "$0")/00-env.sh"
mkdir -p "$LOG" "$W/build/rootfs"

STEPS=${*:-"directx mesa pulseaudio freerdp rdpapplist weston wslgd"}
log "building components: $STEPS"
drun -w /src "$IMG" bash -lc "/src/scripts/in-container-build.sh $STEPS" \
    2>&1 | tee "$LOG/$TS-build.log" | tail -40
rc=${PIPESTATUS[0]}
log "build exit=$rc"
exit "$rc"
