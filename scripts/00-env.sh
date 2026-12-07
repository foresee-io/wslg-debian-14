#!/bin/bash
# Shared paths/helpers for the WSLg-on-forky build. Sourced by every script.
set -euo pipefail
W=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
IMG=${WSLG_BUILD_IMAGE:-wslg-forky-build:env}
RUNTIME_IMG=${WSLG_RUNTIME_IMAGE:-wslg-debian-14:forky}
SRC=/src                        # in-container view of $W
APT_CACHE=$W/cache/apt
LOG=$W/logs
TS=$(date +%Y%m%d-%H%M%S)
WSLG_DOCKER_NETWORK=${WSLG_DOCKER_NETWORK:-host}

# Preserve an explicitly supplied 0. An empty or other value is a configuration
# error, rather than an implicit request to disable source archive verification.
if [[ ! ${WSLG_VERIFY_SOURCE_CHECKSUMS+x} ]]; then
    WSLG_VERIFY_SOURCE_CHECKSUMS=1
fi
case $WSLG_VERIFY_SOURCE_CHECKSUMS in
    0|1) export WSLG_VERIFY_SOURCE_CHECKSUMS ;;
    *) echo 'WSLG_VERIFY_SOURCE_CHECKSUMS must be 0 or 1' >&2; return 2 2>/dev/null || exit 2 ;;
esac

# docker run wrapper: host network (bridge DNS is broken in this sandbox),
# shared workdir, and the mandated shared /var/cache/apt volume.
drun() {
    mkdir -p "$APT_CACHE"
    docker run --rm --network "$WSLG_DOCKER_NETWORK" \
        -v "$W:/src" \
        -v "$APT_CACHE:/var/cache/apt" \
        -e "WSLG_VERIFY_SOURCE_CHECKSUMS=$WSLG_VERIFY_SOURCE_CHECKSUMS" \
        -e "DEBIAN_MIRROR=${DEBIAN_MIRROR:-}" \
        "$@"
}
dsh() { drun -w /src "$IMG" bash -lc "$*"; }
log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG/00-driver.log"; }
