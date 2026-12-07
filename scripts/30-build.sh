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
mkdir -p "$LOG" "$ROOTFS"

read -r -a steps <<< "${*:-directx mesa pulseaudio freerdp rdpapplist weston wslgd}"
log "building components: ${steps[*]}"
drun -w /src -e JOBS "$IMG" /src/scripts/in-container-build.sh "${steps[@]}" \
    2>&1 | tee "$LOG/$TS-build.log" | tail -40
rc=${PIPESTATUS[0]}
log "build exit=$rc"
exit "$rc"
