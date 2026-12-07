#!/bin/bash
# Shared paths/helpers for the WSLg-on-forky build. Sourced by every script.
set -euo pipefail
W=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# Preserve the existing amd64 layout. ARM64 gets its own mutable source,
# build and staging trees, including Mesa and DirectX-Headers in src/.
case ${WSLG_ARCH-amd64} in
    amd64|x64|x86_64)
        WSLG_ARCH=amd64
        artifact_arch=x64
        image_suffix=
        STATE=$W
        ;;
    arm64|aarch64)
        WSLG_ARCH=arm64
        artifact_arch=arm64
        image_suffix=-arm64
        STATE=$W/build/arm64
        ;;
    *) echo "Unsupported WSLG_ARCH: $WSLG_ARCH (expected amd64 or arm64)" >&2; return 2 ;;
esac
export WSLG_ARCH
PLATFORM=linux/$WSLG_ARCH
ARTIFACT_BASE=$W/build/artifacts/system_$artifact_arch
ROOTFS=$STATE/build/rootfs
IMG=${WSLG_BUILD_IMAGE:-wslg-forky-build:env$image_suffix}
RUNTIME_IMG=${WSLG_RUNTIME_IMAGE:-wslg-debian-14:forky$image_suffix}
SRC=/src                        # in-container view of $W
APT_CACHE=$W/cache/apt
LOG=$STATE/logs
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
    local -a mounts=(-v "$W:/src")
    if [[ $STATE != "$W" ]]; then
        mkdir -p "$STATE/src" "$STATE/work" "$ROOTFS" "$LOG"
        mounts+=(-v "$STATE/src:/src/src" -v "$STATE/work:/src/work"
                 -v "$ROOTFS:/src/build/rootfs" -v "$LOG:/src/logs")
    fi
    mkdir -p "$APT_CACHE"
    docker run --rm --platform "$PLATFORM" --network "$WSLG_DOCKER_NETWORK" \
        "${mounts[@]}" \
        -v "$APT_CACHE:/var/cache/apt" \
        -e "WSLG_VERIFY_SOURCE_CHECKSUMS=$WSLG_VERIFY_SOURCE_CHECKSUMS" \
        -e WSLG_ARCH \
        -e "DEBIAN_MIRROR=${DEBIAN_MIRROR:-}" \
        "$@"
}
dsh() { drun -w /src "$IMG" bash -lc "$*"; }
log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG/00-driver.log"; }
