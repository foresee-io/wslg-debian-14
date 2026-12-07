#!/bin/bash
# Build the forky build environment, optionally overriding Debian mirror URLs.
source "$(dirname "$0")/00-env.sh"
mkdir -p "$LOG" "$APT_CACHE"
log "building $IMG from docker/Dockerfile"
docker build --platform "$PLATFORM" --network "$WSLG_DOCKER_NETWORK" --target build-env -t "$IMG" \
    --build-arg "DEBIAN_MIRROR=${DEBIAN_MIRROR:-}" \
    --build-arg "DEBIAN_SECURITY_MIRROR=${DEBIAN_SECURITY_MIRROR:-}" \
    -f "$W/docker/Dockerfile" "$W/docker" 2>&1 | tee "$LOG/$TS-image.log"
log "image built: $(docker image inspect -f '{{.Id}}' "$IMG")"
