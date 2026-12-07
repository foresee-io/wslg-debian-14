#!/bin/bash
# Fetch the tested Debian sources without overwriting an existing source tree.
source "$(dirname "$0")/00-env.sh"
mkdir -p "$W/src" "$W/build/rootfs" "$W/build/artifacts" "$LOG"
log "fetching locked Debian sources (checksum verification=$WSLG_VERIFY_SOURCE_CHECKSUMS)"
drun -w /src "$IMG" python3 /src/scripts/fetch-sources.py \
    2>&1 | tee "$LOG/$TS-fetch.log"
