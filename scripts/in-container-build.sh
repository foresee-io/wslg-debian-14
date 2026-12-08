#!/bin/bash
# In-container build driver for the WSLg-on-forky system distro.
# Usage: in-container-build.sh <step> [<step> ...]
#   steps: directx mesa pulseaudio freerdp rdpapplist weston wslgd
# Every step installs into $DESTDIR (default /src/build/rootfs) with prefix /usr.
set -euo pipefail

DESTDIR=${DESTDIR:-/src/build/rootfs}
PREFIX=/usr
LIBDIR=lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)
JOBS=${JOBS:-$(nproc)}
SRC=/src/src
WORK=/src/work
LOGS=/src/logs
BUILDTYPE=${BUILDTYPE:-release}

# Upstream WSLg's Dockerfile trick: pkg-config files keep prefix=/usr, and we
# point the compiler/linker search paths into the staging root instead.
export PKG_CONFIG_PATH="$DESTDIR$PREFIX/$LIBDIR/pkgconfig:$DESTDIR$PREFIX/share/pkgconfig:${PKG_CONFIG_PATH:-}"
export C_INCLUDE_PATH="$DESTDIR$PREFIX/include${C_INCLUDE_PATH:+:$C_INCLUDE_PATH}"
export CPLUS_INCLUDE_PATH="$C_INCLUDE_PATH"
# PulseAudio keeps libpulsecommon in a RUNPATH-only subdirectory.  At runtime
# libpulse.so.0 finds it there; at link time ld does not follow DT_RUNPATH, so
# the directory must also be on LIBRARY_PATH (otherwise executables that link
# the staged libpulse fail with an undefined pa_in_valgrind).
export LIBRARY_PATH="$DESTDIR$PREFIX/$LIBDIR/pulseaudio:$DESTDIR$PREFIX/$LIBDIR:$DESTDIR$PREFIX/lib${LIBRARY_PATH:+:$LIBRARY_PATH}"
export LD_LIBRARY_PATH="$LIBRARY_PATH"
export PKG_CONFIG_SYSROOT_DIR=

mkdir -p "$DESTDIR" "$LOGS"
step_log() { echo "== $* =="; }

meson_setup() { # dir buildargs...
    local dir=$1; shift
    ( cd "$dir" && rm -rf build-wslg && \
      eatmydata meson setup build-wslg --prefix="$PREFIX" --libdir="$LIBDIR" \
              --buildtype="$BUILDTYPE" "$@" )
}
meson_install() { # dir
    ( cd "$1" && DESTDIR="$DESTDIR" eatmydata ninja -C build-wslg -j"$JOBS" install )
}

do_directx() {
    step_log "DirectX-Headers $(grep -m1 "version" "$SRC"/directx-headers-*/meson.build | head -1)"
    meson_setup "$SRC/directx-headers-1.620.2" -Dbuild-test=false
    meson_install "$SRC/directx-headers-1.620.2"
}

do_mesa() {
    step_log "mesa 26.2.7 (WSLg flags: swrast,d3d12; llvm=disabled)"
    meson_setup "$SRC/mesa-26.2.7" \
        -Dgallium-drivers=softpipe,d3d12 \
        -Dvulkan-drivers= \
        -Dllvm=disabled \
        -Dplatforms=x11,wayland \
        -Dgbm=enabled \
        -Dglx=dri \
        -Dgles1=disabled \
        -Dgles2=enabled \
        -Dopengl=true \
        -Degl=enabled \
        -Dvideo-codecs= \
        -Dbuild-tests=false
    meson_install "$SRC/mesa-26.2.7"
}

do_pulseaudio() {
    step_log "pulseaudio 17.0 + WSLg modules/rdp"
    meson_setup "$WORK/pulseaudio" \
        -Ddatabase=simple \
        -Ddoxygen=false \
        -Dgsettings=disabled \
        -Dtests=false
    meson_install "$WORK/pulseaudio"
}

do_freerdp() {
    step_log "FreeRDP 3.33.1 (server + gfxredir/VAIL)"
    cd "$WORK/freerdp"
    rm -rf build-wslg
    # Use the pinned FreeRDP release even when the enclosing WSLg repo has a tag.
    eatmydata cmake -G Ninja -B build-wslg \
        -DCMAKE_INSTALL_PREFIX="$PREFIX" \
        -DCMAKE_INSTALL_LIBDIR="$LIBDIR" \
        -DCMAKE_BUILD_TYPE=RelWithDebInfo \
        -DUSE_VERSION_FROM_GIT_TAG=OFF \
        -DBUILD_TESTING=OFF \
        -DWITH_ICU=ON \
        -DWITH_SERVER=ON \
        -DWITH_SERVER_INTERFACE=ON \
        -DWITH_CHANNELS=ON \
        -DWITH_SERVER_CHANNELS=ON \
        -DCHANNEL_GFXREDIR=ON \
        -DWITH_CLIENT=OFF \
        -DWITH_CLIENT_COMMON=OFF \
        -DWITH_CLIENT_CHANNELS=OFF \
        -DWITH_CLIENT_INTERFACE=OFF \
        -DWITH_CLIENT_SDL=OFF \
        -DWITH_LIBSYSTEMD=OFF \
        -DWITH_WAYLAND=OFF \
        -DWITH_X11=OFF \
        -DWITH_PROXY=OFF \
        -DWITH_SHADOW=OFF \
        -DWITH_SAMPLE=OFF \
        -DWITH_MANPAGES=OFF \
        -DWITH_SWSCALE=OFF \
        -DWITH_FFMPEG=OFF
    if [[ ! -s build-wslg/libfreerdp/freerdp3.pc ]]; then
        echo "FreeRDP configuration did not produce the expected freerdp3.pc" >&2
        return 1
    fi
    eatmydata ninja -C build-wslg -j"$JOBS"
    DESTDIR="$DESTDIR" eatmydata cmake --install build-wslg

}

do_rdpapplist() {
    step_log "rdpapplist 2.0.0 (WSLg app-list channel plugin)"
    meson_setup "$WORK/rdpapplist"
    meson_install "$WORK/rdpapplist"
}

do_weston() {
    step_log "weston 16.0.2 + WSLg RAIL patches"
    meson_setup "$WORK/weston" \
        -Dbackend-default=rdp \
        -Dbackend-rdp=true \
        -Dbackend-drm=false \
        -Dbackend-headless=false \
        -Dbackend-wayland=false \
        -Dbackend-x11=false \
        -Dbackend-vnc=false \
        -Dbackend-pipewire=false \
        -Drenderer-gl=false \
        -Drenderer-vulkan=false \
        -Dsystemd=false \
        -Dxwayland=true \
        -Dshell-desktop=true \
        -Dshell-ivi=false \
        -Dshell-kiosk=false \
        -Dshell-lua=false \
        -Dshell-rdprail=true \
        -Dwslgd=true \
        -Dcolor-management-lcms=false \
        -Dimage-jpeg=true \
        -Dimage-webp=true \
        -Dtools=[] \
        -Ddemo-clients=false \
        -Dsimple-clients=[] \
        -Dtests=false \
        -Dtest-junit-xml=false
    meson_install "$WORK/weston"

}

do_wslgd() {
    step_log "WSLGd (WSLg init daemon)"
    meson_setup "$WORK/WSLGd"
    meson_install "$WORK/WSLGd"
}

for step in "$@"; do
    case "$step" in
        directx)   do_directx ;;
        mesa)      do_mesa ;;
        pulseaudio) do_pulseaudio ;;
        freerdp)   do_freerdp ;;
        rdpapplist) do_rdpapplist ;;
        weston)    do_weston ;;
        wslgd)     do_wslgd ;;
        *) echo "unknown step: $step" >&2; exit 2 ;;
    esac
    if [[ ${WSLG_ARCH:-amd64} == amd64 && -f /src/scripts/audit/build-probes.sh ]]; then
        ( source /src/scripts/audit/build-probes.sh "$step" )
    fi
done
echo "ALL STEPS OK: $*"
