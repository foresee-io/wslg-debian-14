#!/bin/bash
# Build a complete Debian 14 WSLg system distro from this checkout.
source "$(dirname "$0")/00-env.sh"
command -v docker >/dev/null || { echo 'Docker is required' >&2; exit 2; }
mkdir -p "$LOG"
log 'starting complete wslg-debian-14 build'
bash "$W/scripts/10-image.sh"
bash "$W/scripts/20-fetch.sh"
bash "$W/scripts/15-prepare-work.sh"
if [[ -f "$W/scripts/51-source-audit.sh" ]]; then
    bash "$W/scripts/51-source-audit.sh" | tee "$LOG/$TS-source-audit.log"
    if grep -qF '[FAIL]' "$LOG/$TS-source-audit.log"; then exit 1; fi
fi
bash "$W/scripts/30-build.sh"
bash "$W/scripts/40-runtime.sh"
bash "$W/scripts/45-vhd.sh"
if [[ -f "$W/scripts/50-audit.sh" ]]; then
    bash "$W/scripts/50-audit.sh"
    bash "$W/scripts/52-input-audit.sh"
fi
log "complete: $W/build/artifacts/system_x64.tar and system_x64.vhd"
