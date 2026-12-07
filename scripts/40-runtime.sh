#!/bin/bash
# Assemble the WSLg runtime rootfs and build/export the system distro image.
# Mirrors upstream Dockerfile's "runtime" stage, but on Debian forky and with
# the artifacts produced by scripts/in-container-build.sh.
source "$(dirname "$0")/00-env.sh"
# The staging tree is written by root inside the build container, so every
# rootfs subdirectory is created inside the container below; only host-writable
# output directories are created here.
mkdir -p "$W/build/artifacts" "$W/build/rootfs" "$LOG"

R=$W/build/rootfs
WSLG_COMMIT=$(cat "$W/third_party/wslg/SOURCE_REVISION")
log "assembling runtime config files into $R (inside container, root-owned tree)"

drun -w /src wslg-forky-build:env bash -lc '
set -e
R=/src/build/rootfs
mkdir -p "$R/etc" "$R/home/wslg/.config" "$R/usr/share/icons/wsl"          "$R/usr/share/doc/pulseaudio" "$R/usr/share/doc/weston"          "$R/usr/share/doc/FreeRDP" "$R/usr/share/doc/mesa"
install -D -m 0644 /src/config/wsl.conf       "$R/etc/wsl.conf"
install -D -m 0644 /src/config/weston.ini     "$R/home/wslg/.config/weston.ini"
install -D -m 0644 /src/config/local.conf     "$R/etc/fonts/local.conf"
install -D -m 0644 /src/config/default_wslg.pa "$R/etc/pulse/default_wslg.pa"
install -D -m 0644 /src/resources/linux.png   "$R/usr/share/icons/wsl/linux.png"
P=/src/src/pulseaudio-17.0+dfsg1
for f in GPL LGPL LICENSE NEWS README; do
    [ -f "$P/$f" ] && install -m 0644 "$P/$f" "$R/usr/share/doc/pulseaudio/$f"
done
install -m 0644 /src/work/weston/COPYING "$R/usr/share/doc/weston/COPYING"
install -m 0644 /src/src/freerdp3-3.33.1+dfsg/LICENSE "$R/usr/share/doc/FreeRDP/LICENSE"
cp -a /src/src/mesa-26.2.7/docs/. "$R/usr/share/doc/mesa/" 2>/dev/null || true
{
    printf "WSLg: %s\n" "1.0.79-forky"
    printf "Architecture: %s\n" "x86_64"
    printf "Built: %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf "OS: %s\n" "Debian GNU/Linux 14 (forky)"
    printf "\n"
    printf "%-16s %s\n" "wslg:" "'"$WSLG_COMMIT"'"
    printf "%-16s %s\n" "DirectX-Headers:" "1.620.2-1"
    printf "%-16s %s\n" "FreeRDP:" "3.33.1-3"
    printf "%-16s %s\n" "mesa:" "26.2.7-1"
    printf "%-16s %s\n" "pulseaudio:" "17.0+dfsg1-3"
    printf "%-16s %s\n" "weston:" "16.0.2-1"
} > "$R/etc/versions.txt"
cat "$R/etc/versions.txt"
'

log "building runtime image (named build context: artifacts=$R)"
docker build --network "$WSLG_DOCKER_NETWORK" -f "$W/docker/Dockerfile" \
    --build-arg "DEBIAN_MIRROR=${DEBIAN_MIRROR:-}" \
    --build-arg "DEBIAN_SECURITY_MIRROR=${DEBIAN_SECURITY_MIRROR:-}" \
    --build-context "artifacts=$R" \
    --target runtime \
    -t "$RUNTIME_IMG" "$W/docker" \
    2>&1 | tee "$LOG/$TS-runtime-image.log" | tail -20

log "exporting container rootfs to build/artifacts/system_x64.tar"
container=$(docker create "$RUNTIME_IMG")
tmp_tar="$W/build/artifacts/.system_x64.tar.$$"
trap 'docker rm -f "$container" >/dev/null 2>&1 || true; rm -f "$tmp_tar"' EXIT
docker export "$container" > "$tmp_tar"
mv -f "$tmp_tar" "$W/build/artifacts/system_x64.tar"
docker rm "$container" >/dev/null
trap - EXIT
ls -lh "$W/build/artifacts/system_x64.tar"
log "runtime image done"
