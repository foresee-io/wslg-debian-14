# WSLg system-distro build environment on Debian 14 (forky)
# ----------------------------------------------------------------
# Replaces WSLg's Azure Linux 3.0 base image with Debian 14 "forky".
#
# Build properties:
#   * stock Debian repository URLs are retained unless build args override them
#   * /etc/apt/apt.conf.d/docker-* are all removed
#   * /var/cache/apt is a shared volume in component build containers
#   * `eatmydata` wraps package and component builds after APT bootstrap
#
# The image only provides the *toolchain + libraries*.  Component sources are
# fetched inside the shared /src volume so the provenance
# stays auditable (see scripts/20-fetch.sh and build/artifacts/sources.txt).

FROM debian:forky AS apt-base

ARG DEBIAN_MIRROR=
ARG DEBIAN_SECURITY_MIRROR=

ENV DEBIAN_FRONTEND=noninteractive \
    LC_ALL=C.UTF-8 \
    LANG=C.UTF-8

# --- 1. Source packages and optional mirror overrides -----------------------
COPY configure-apt-sources.sh /usr/local/bin/configure-apt-sources
COPY bootstrap-apt.sh /usr/local/bin/bootstrap-apt
RUN sh /usr/local/bin/bootstrap-apt

# Both images inherit the same configured Debian sources and package indexes.
FROM apt-base AS build-env

# --- 2. eatmydata first (all later apt operations are wrapped) ---------------
RUN apt-get install -y -q --no-install-recommends eatmydata

# --- 3. Toolchain -------------------------------------------------------------
RUN eatmydata apt-get install -y -q --no-install-recommends \
        build-essential gcc g++ \
        meson ninja-build cmake pkg-config \
        git patch diffutils file tar unzip xz-utils wget curl openssl \
        golang-go e2fsprogs \
        python3 python3-mako python3-markupsafe python3-yaml python3-setuptools \
        bison flex gawk sed gettext autoconf automake libtool intltool \
        libcap-dev zlib1g-dev libexpat1-dev libzstd-dev libelf-dev \
        libffi-dev libssl-dev

# --- 4. Wayland / input / X11 / font stack -----------------------------------
RUN eatmydata apt-get install -y -q --no-install-recommends \
        libwayland-dev wayland-protocols libxkbcommon-dev libxkbcommon-x11-dev \
        libdrm-dev libpixman-1-dev libxshmfence-dev \
        libinput-dev libevdev-dev libudev-dev \
        libx11-dev libxext-dev libxrandr-dev libxfixes-dev libxcursor-dev \
        libxdamage-dev libxi-dev libxrender-dev libxtst-dev libxxf86vm-dev \
        libxinerama-dev libxv-dev libxkbfile-dev \
        libxcb1-dev libxcb-shm0-dev libxcb-randr0-dev libxcb-xfixes0-dev \
        libxcb-shape0-dev libxcb-dri3-dev libxcb-present-dev libxcb-sync-dev \
        libxcb-xkb-dev libxcb-xinerama0-dev libxcb-glx0-dev libxcb-dri2-0-dev \
        libxcb-icccm4-dev libxcb-image0-dev libxcb-keysyms1-dev libxcb-render-util0-dev \
        libpango1.0-dev libcairo2-dev libjpeg-dev libwebp-dev \
        libfreetype-dev libfontconfig1-dev libharfbuzz-dev librsvg2-dev libglib2.0-dev \
        xkb-data x11-xkb-utils xcursor-themes

# --- 5. PulseAudio / FreeRDP / misc deps --------------------------------------
RUN eatmydata apt-get install -y -q --no-install-recommends \
        libsndfile1-dev libasound2-dev libglib2.0-dev libdbus-1-dev libtdb-dev \
        libltdl-dev libsystemd-dev libsoxr-dev libspeexdsp-dev liborc-0.4-dev \
        libgudev-1.0-dev libpulse-dev libicu-dev libjson-c-dev libcjson-dev \
        libpcsclite-dev libkrb5-dev libx11-xcb-dev libsm-dev libice-dev libfuse3-dev libpam0g-dev libusb-1.0-0-dev \
        libavcodec-dev libavutil-dev libswscale-dev libswresample-dev \
        libcups2-dev libssl-dev liblzma-dev libbz2-dev

# --- 6. Runtime-side helper tools used by the audit ---------------------------
RUN eatmydata apt-get install -y -q --no-install-recommends \
        binutils strace ltrace socat net-tools procps \
        dbus dbus-bin pulseaudio-utils jq

# --- 7. Full Debian build dependencies for the components we rebuild ----------
# Deliberately the *complete* Debian build-dependency sets (not a hand-picked
# subset): the goal is that each forky source package can be configured with
# every option forky itself enables.  This pulls LLVM etc. for mesa on purpose.
RUN eatmydata apt-get build-dep -y         weston mesa pulseaudio freerdp3 directx-headers

# --- 8. Verify the container contract -----------------------------------------
RUN set -e; \
    echo "== apt sources =="; grep -h '^URIs\|^Suites' /etc/apt/sources.list.d/debian.sources; \
    echo "== docker-* apt hooks (must be empty) =="; ls /etc/apt/apt.conf.d/ | grep '^docker-' || echo "(none)"; \
    echo "== eatmydata =="; command -v eatmydata; \
    echo "== apt cache dir =="; ls -ld /var/cache/apt/archives

WORKDIR /src
VOLUME ["/var/cache/apt", "/src"]
CMD ["/bin/bash"]

# =============================================================================
# Runtime stage: the WSLg *system distro* root filesystem on Debian forky.
# The built artifacts (weston + RAIL backend, WSLGd, FreeRDP3, PulseAudio with
# the RDP modules, Mesa, DirectX-Headers, rdpapplist) are supplied as a named
# build context ("artifacts") produced by scripts/40-runtime.sh.
# =============================================================================
FROM apt-base AS runtime

RUN apt-get install -y -q --no-install-recommends eatmydata

# WSLg runtime dependency set (Azure Linux list mapped to forky).
RUN eatmydata apt-get install -y -q --no-install-recommends \
        dbus dbus-bin dbus-x11 libdbus-1-3 libdbus-glib-1-2 \
        libcairo2 libpango-1.0-0 libpangocairo-1.0-0 librsvg2-2 libsndfile1 \
        libwayland-client0 libwayland-server0 libwayland-cursor0 libwayland-egl1 \
        libxcursor1 libxkbcommon0 libxrandr2 libinput10 libevdev2 \
        libjpeg62-turbo libwebp7 libpng16-16 libltdl7 libicu78 \
        fonts-freefont-ttf xcursor-themes xwayland x11-xserver-utils \
        xkb-data x11-xkb-utils tzdata procps iproute2 kmod \
        iptables nftables e2fsprogs gzip tar util-linux sed \
        libdrm2 libexpat1 libzstd1 zlib1g libxshmfence1 libxxf86vm1 \
        libxfixes3 libxdamage1 libx11-6 libxext6 libxcb1 libxcb-shm0 \
        libxcb-randr0 libxcb-xfixes0 libxcb-shape0 libxcb-render0 libxcb-sync1 \
        libxcb-xkb1 libxcb-glx0 libxcb-dri2-0 libxcb-dri3-0 libxcb-present0 \
        libxcb-composite0 libxcb-xinerama0 libxcb-icccm4 libxcb-image0 \
        libxcb-keysyms1 libxcb-render-util0 \
        libgl1 libegl1 libgles2 libgbm1 \
        libssl3t64 libcjson1 libpcsclite1 libkrb5-3 libcups2t64 \
        libasound2t64 libsoxr0 libspeexdsp1 liborc-0.4-0 libgudev-1.0-0 \
        libcap2 libatomic1 libsystemd0 libudev1 \
        libfontconfig1 libfreetype6 libharfbuzz0b libxml2-16 libglib2.0-0 \
        libasyncns0 libwrap0 liburiparser1 libjson-c5 libdisplay-info3 \
        libgstreamer1.0-0 libgstreamer-plugins-base1.0-0 libsbc1 \
        libwebrtc-audio-processing-1-3 libjack-jackd2-0 libfftw3-single3 \
        libxtst6 liblirc-client0t64 \
        busybox-static

RUN /bin/busybox --install -s

# The staged rootfs (usr/, etc/) comes from the build pipeline. Copy the two
# trees explicitly: Debian is usr-merged (/lib is a symlink), so copying "/"
# wholesale trips the buildkit export.
COPY --from=artifacts /usr /usr
COPY --from=artifacts /etc /etc

RUN eatmydata ldconfig

# Prune components WSLg does not run inside the system distro (upstream does the
# same with rpm -e): the systemd tool set and its private shared library, docs,
# and package-manager leftovers.
RUN rm -rf /usr/lib/systemd /usr/lib/*-linux-gnu/systemd \
           /usr/bin/systemd-* /usr/bin/networkctl /usr/bin/varlinkctl \
           /usr/bin/busctl /usr/bin/loginctl /usr/bin/systemctl \
           /usr/bin/journalctl /usr/bin/systemd-analyze \
           /usr/bin/timedatectl /usr/bin/hostnamectl /usr/bin/localectl \
           /usr/bin/kernel-install \
           /usr/lib/*-linux-gnu/libsystemd-shared-*.so /usr/lib/tmpfiles.d

# WSLg user, matching upstream's uid/gid.
RUN useradd -u 1000 --create-home wslg \
 && mkdir -p /home/wslg/.config /mnt/wslg \
 && chmod 777 /mnt/wslg
COPY --from=artifacts /home/wslg/.config/weston.ini /home/wslg/.config/weston.ini
RUN chown -R wslg:wslg /home/wslg && chmod 755 /home/wslg/.config

# PulseAudio WSLg settings appended to default.pa (upstream behaviour).
RUN if [ -f /etc/pulse/default_wslg.pa ]; then \
        cat /etc/pulse/default_wslg.pa >> /etc/pulse/default.pa && \
        rm /etc/pulse/default_wslg.pa; \
    fi

# Strip build-only material to keep the image lean, mirroring upstream.
RUN rm -rf /usr/include /usr/share/man /usr/share/info /usr/share/gtk-doc \
 && rm -rf /var/cache/apt/* /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Validate the staged binaries and modules in the final runtime filesystem.
RUN set -eu; \
    for binary in /usr/bin/WSLGd /usr/bin/weston /usr/bin/Xwayland /usr/bin/pulseaudio \
        /usr/lib/*-linux-gnu/libweston-*/rdp-backend.so \
        /usr/lib/*-linux-gnu/libweston-*/xwayland.so \
        /usr/lib/*-linux-gnu/weston/rdprail-shell.so \
        /usr/lib/*-linux-gnu/weston/wslgd-notify.so \
        /usr/lib/*-linux-gnu/pulseaudio/modules/module-rdp-*.so; do \
        dependencies=$(LC_ALL=C ldd "$binary"); \
        if printf '%s\n' "$dependencies" | grep -F 'not found'; then \
            printf 'Missing runtime dependencies for %s\n' "$binary" >&2; \
            exit 1; \
        fi; \
    done

CMD ["/usr/bin/WSLGd"]
