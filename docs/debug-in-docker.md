# Quick-Start: Running `gtk3-widget-factory` in Headless Docker Weston and Capturing a Screenshot

This guide starts from scratch, i.e., a fresh checkout of this repo.

> **Note:** This guide is a **quick-start workflow**, not a strictly linear procedure. Jump directly to any step whose prerequisite images or artifacts already exist in your workspace.

## Contents

- [Quick-Start: Running `gtk3-widget-factory` in Headless Docker Weston and Capturing a Screenshot](#quick-start-running-gtk3-widget-factory-in-headless-docker-weston-and-capturing-a-screenshot)
  - [Contents](#contents)
  - [1. Build Base Images and Staged Rootfs](#1-build-base-images-and-staged-rootfs)
  - [2. Prepare a Runtime Image with `gtk3-widget-factory`](#2-prepare-a-runtime-image-with-gtk3-widget-factory)
  - [3. Compile the Headless RAIL + RDPGFX Screenshot Client](#3-compile-the-headless-rail--rdpgfx-screenshot-client)
  - [4. Start Headless Weston and Launch `gtk3-widget-factory`](#4-start-headless-weston-and-launch-gtk3-widget-factory)
  - [5. Capture the Screenshot (`PPM` → `PNG`)](#5-capture-the-screenshot-ppm--png)
  - [6. Fast Patch Iteration \& Cleanup](#6-fast-patch-iteration--cleanup)

---

<a id="build"></a>
## 1. Build Base Images and Staged Rootfs

Assuming Docker is available and you have a clean checkout of this repository, build `wslg-forky-build:env`, `build/rootfs`, and `wslg-debian-14:forky`:

```bash
./scripts/10-image.sh
./scripts/20-fetch.sh
./scripts/15-prepare-work.sh
./scripts/30-build.sh
./scripts/40-runtime.sh
```

> If needed, set `DEBIAN_MIRROR` / `DEBIAN_SECURITY_MIRROR` (see [README.md](../README.md)) or run `./scripts/build-all.sh` to also export VHD/tar artifacts.

---

<a id="runtime-image"></a>
## 2. Prepare a Runtime Image with `gtk3-widget-factory`

Add `gtk-3-examples` and `fonts-dejavu-core` on top of `wslg-debian-14:forky`:

```bash
docker build --network host -t wslg-debug:gtk - <<'EOF'
FROM wslg-debian-14:forky
RUN apt-get update && apt-get install -y --no-install-recommends \
    gtk-3-examples fonts-dejavu-core && \
    rm -rf /var/lib/apt/lists/*
EOF
```

> Do not install `libfreerdp-client3-3` in this image (`apt` pulls FreeRDP 3.34+ while `build/rootfs` carries 3.33.1). Run the FreeRDP probe client from `wslg-forky-build:env` instead.

---

<a id="rail-client"></a>
## 3. Compile the Headless RAIL + RDPGFX Screenshot Client

Stock `xfreerdp3` aborts on Weston's RAIL orders (`Window order 0400000a not supported!`) unless `FreeRDP_AllowUnanouncedOrdersFromServer=TRUE` and `FreeRDP_RemoteWndSupportLevel=WINDOW_LEVEL_SUPPORTED_EX` (`0x2`) are set, and fails if `hidef:on` is omitted.

Copy [a file](./assets/rail_shot.c) to `/tmp/wslg-debug/rail_shot.c`.

Compile inside `wslg-forky-build:env` against the container's system FreeRDP 3 headers/libraries (do **not** add `build/rootfs` to `PKG_CONFIG_PATH`, or `libpulse.so.0` will fail linking):

```bash
docker run --rm -v /tmp/wslg-debug:/scratch wslg-forky-build:env bash -lc \
  'gcc -O2 /scratch/rail_shot.c -o /scratch/rail_shot $(pkg-config --cflags --libs freerdp3 freerdp-client3 winpr3) -lpthread'
```

---

<a id="run-weston"></a>
## 4. Start Headless Weston and Launch `gtk3-widget-factory`

Run a detached ephemeral container with `build/rootfs` and `config/weston.ini` mounted, start `weston` (`rdp-backend.so` + `rdprail-shell.so` + `--xwayland`), and launch `gtk3-widget-factory` on `WAYLAND_DISPLAY=wayland-0`:

```bash
docker run -d --rm --name wslg-debug-weston --shm-size=2g \
  -v "$PWD/build/rootfs:/staged:ro" \
  -v "$PWD/config/weston.ini:/etc/xdg/weston/weston.ini:ro" \
  --entrypoint bash wslg-debug:gtk -lc '
set -e
cp -a /staged/usr/. /usr/
ldconfig

export XDG_RUNTIME_DIR=/tmp/xdg HOME=/tmp/home
mkdir -p "$XDG_RUNTIME_DIR" /tmp/empty-apps "$HOME"
chmod 700 "$XDG_RUNTIME_DIR"
eval $(dbus-launch --sh-syntax)

openssl req -x509 -newkey rsa:2048 -keyout /tmp/rdp.key -out /tmp/rdp.crt \
  -days 1 -nodes -subj "/CN=localhost" 2>/dev/null

WSL2_DISTRO_NAME=Debian \
WESTON_RDPRAIL_SHELL_APP_LIST_PATH=/tmp/empty-apps \
WESTON_RDP_DEBUG_LEVEL=4 \
WESTON_RDPRAIL_SHELL_DEBUG_LEVEL=4 \
weston --backend=rdp-backend.so \
  --rdp-tls-cert=/tmp/rdp.crt --rdp-tls-key=/tmp/rdp.key \
  --port=3389 --xwayland --socket=wayland-0 --shell=rdprail-shell.so \
  --log=/tmp/weston.log --logger-scopes=log,rdp-backend,rdprail-shell \
  >/tmp/weston.out 2>&1 &

for i in $(seq 1 30); do
  [ -S "$XDG_RUNTIME_DIR/wayland-0" ] && break
  sleep 0.2
done

WAYLAND_DISPLAY=wayland-0 GDK_BACKEND=wayland gtk3-widget-factory >/tmp/gtk.log 2>&1 &
wait
'
```

> `WSL2_DISTRO_NAME` must be non-empty or `rdprail-shell/app-list.c` aborts (`append_string: Assertion 's' failed`).

---

<a id="capture-screenshot"></a>
## 5. Capture the Screenshot (`PPM` → `PNG`)

Connect `rail_shot` via `wslg-forky-build:env` sharing the Weston container's network namespace, save `/scratch/shot.ppm`, and convert it to `/scratch/shot.png` with Python's standard library:

```bash
docker run --rm --network container:wslg-debug-weston \
  -v /tmp/wslg-debug:/scratch wslg-forky-build:env bash -lc '
set -e
/scratch/rail_shot /scratch/shot.ppm \
  /v:127.0.0.1:3389 /u:user /p:pass /sec:tls /cert:ignore /gfx /app:program:dummy,hidef:on /size:1920x1080

python3 - <<'PY'
import struct, zlib
with open("/scratch/shot.ppm", "rb") as f:
    assert f.readline().strip() == b"P6"
    w, h = map(int, f.readline().split())
    f.readline()
    rgb = f.read()
def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
raw = b"".join(b"\x00" + rgb[y * w * 3 : (y + 1) * w * 3] for y in range(h))
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
with open("/scratch/shot.png", "wb") as f:
    f.write(png)
print(f"Saved /scratch/shot.png ({w}x{h})")
PY
'
```

Inspect `/tmp/wslg-debug/shot.png` directly on the host (e.g., open it with your file/image viewer). Note that if `gtk3-widget-factory` starts before `rail_shot` connects, you can inspect both its RAIL metadata logged on stdout and its rendered pixels in `shot.png`.

---

<a id="iterate-cleanup"></a>
## 6. Fast Patch Iteration & Cleanup

After editing a Weston patch in `patches/weston/`, rebuild only `weston` into `build/rootfs` and re-run Steps [4](#run-weston)–[5](#capture-screenshot):

```bash
./scripts/15-prepare-work.sh
./scripts/30-build.sh weston
```

Clean up the running debug container and temporary files when finished:

```bash
docker stop wslg-debug-weston
rm -rf /tmp/wslg-debug
# Optional: docker rmi wslg-debug:gtk
```
