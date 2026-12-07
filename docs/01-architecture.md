# WSLg architecture and component relationships

## 1. Data flow

```
 user distro (any Linux)                     system distro (this project)            Windows host
 ───────────────────────                     ────────────────────────────            ─────────────
 GUI app ── wayland socket ──┐               weston (rdp-backend.so)                 mstsc.exe / msrdc.exe
 X11 app ── X socket ────────┼── /mnt/wslg ── xwayland ── wayland ── weston ──RDP──►  (RAIL/VAIL) ──► per-app
 pulse client ─ PulseServer ─┘               pulseaudio + module-rdp-{sink,source}   windows on the desktop
                                             WSLGd (init) ── /init ── mstsc.exe
```

- The system distro is a **container/VHD**, read-only, launched by WSL's own
  init; `/etc/wsl.conf [boot] command=/usr/bin/WSLGd` starts the daemon.
- `/mnt/wslg` is the shared folder projected into the user distro: it carries
  the Wayland socket, `.X11-unix`, `PulseServer`, runtime dir, logs, versions.
- RDP transport is **not TCP** in WSLg: WSLGd binds an `AF_VSOCK` (Hyper-V
  socket) listener and passes the fd to weston (`USE_VSOCK=<fd>`); mstsc is
  launched with `/hvsocketserviceid:<sid>` computed from the port.
- Pixels: **VAIL** — per-window surfaces are moved to Windows through a custom
  `gfxredir` RDP virtual channel backed by a virtiofs DAX share
  (`mount("wslg", /mnt/shared_memory, "virtiofs", 0, "dax")`); RAIL (RDP
  transport) exists as fallback.

## 2. WSLGd startup

WSLGd starts and supervises the following services. [Daemon source](../third_party/wslg/WSLGd/main.cpp)

1. set env: `HOME/USER/LOGNAME/SHELL/PATH`, `XDG_RUNTIME_DIR=/mnt/wslg/runtime-dir`,
   `WAYLAND_DISPLAY=wayland-0`, `DISPLAY=:0`, `XCURSOR_*`,
   `PULSE_SERVER=/mnt/wslg/PulseServer`, `PULSE_AUDIO_RDP_SINK/SOURCE`,
   `WSL2_DEFAULT_APP_ICON`.
2. `wslinfo --vm-id -n` (WSL-provided binary) → VM id for the RDP client
   (`/v:<vmId>`).
3. bind-mount `/etc/versions.txt` → `/mnt/wslg/versions.txt`,
   `/usr/share/doc` → `/mnt/wslg/doc` (read-only).
4. create `/var/run/dbus` 0777, `/mnt/wslg/.X11-unix` 0777,
   `/mnt/wslg/runtime-dir` owned by user `wslg`.
5. if `WSL2_SHARED_MEMORY_OB_DIRECTORY` is set: mount virtiofs `wslg` at
   `/mnt/shared_memory` (dax), `WSL2_SHARED_MEMORY_MOUNT_POINT` exported.
6. bind `AF_VSOCK` port in 1..1023; export `USE_VSOCK=<fd>` and
   `WSLG_SERVICE_ID=<%08X-FACB-11E6-BD58-64006A7986D3>`.
7. launch weston as user `wslg` with caps `CAP_SYS_ADMIN,CAP_SYS_CHROOT,CAP_SYS_PTRACE`:
   `weston --backend=rdp-backend.so --modules=wslgd-notify.so --xwayland
   --socket=wayland-0 --shell=rdprail-shell.so --log=/mnt/wslg/weston.log
   --logger-scopes=log,rdp-backend`, env `WSLGD_NOTIFY_SOCKET`,
   `WESTON_DISABLE_ABSTRACT_FD=1`.
8. wait for `wslgd-notify.so` to connect to `/mnt/wslg/weston-notify.sock`;
   then start font monitor (user distro fonts at `/mnt/wslg/distro/usr/share/fonts`).
9. launch `/init <msrdc|mstsc> /wslg /silent /v:<vmId> /hvsocketserviceid:<sid>
   /plugin:WSLDVC [/wslgsharedmemorypath:<p>] <wslInstallPath>\wslg.rdp`.
10. launch `/usr/bin/dbus-daemon --system` (caps SETGID/SETUID).
11. launch pulseaudio through `dbus-launch` with
    `--load=module-rdp-sink --load=module-rdp-source
    --load=module-native-protocol-unix socket=/mnt/wslg/PulseServer auth-anonymous=true`.
12. supervise all children, restart on error.

The WSLg startup path also uses the following host interfaces and runtime settings:
`/usr/bin/wslinfo`, `/init` interop, `AF_VSOCK`, virtiofs "wslg" with dax,
`CAP_*` set, `/dev/kmsg` optional, user `wslg` uid 1000, `/var/run/dbus` 0777,
X11 socket dir 0777, `WESTON_DISABLE_ABSTRACT_FD`, font monitor `xset`.

## 3. Weston fork vs forky weston 16.0.2

Vendor tree = `microsoft/weston-mirror` branch `working`, based on **weston
9.0.0** + WSLg patches.

Forky's Weston 16 provides the RDP clipboard, display-control channel and
backend helpers. The port adds the following per-window components.

| Component | Role |
|---|---|
| `libweston/backend-rdp/rdprail.c` | RAIL/VAIL window remoting, graphics redirection, window state, z-order, DPI and snap |
| `libweston/backend-rdp/hash.c` and RDP backend hooks | Window identifiers, peer lifecycle, repaint and the persistent RAIL seat |
| `rdprail-shell/` | Window policy, application lists, icons and input panels |
| `wslgd-notify.so` | Signals compositor readiness to WSLGd |
| `protocol/weston-rdprail-shell.xml` | Connects the shell to its focus-proxy helper |
| libweston surface and layer changes | Per-surface backend state, repaint notifications, popup stacking and surface content copying |

## 4. FreeRDP fork vs forky freerdp3 3.33.1

Vendor = `microsoft/FreeRDP-mirror` `working`, based on **FreeRDP 2.4.0**
(`set(RAW_VERSION_STRING "2.4.0")`).

Relevant server-side pieces (client-only urbdrc/X11 hunks ignored):

| delta | note |
|---|---|
| `channels/gfxredir/` + `include/freerdp/{channels,server}/gfxredir.h` | VAIL shared-memory pixel transport channel (custom server VChannel) |
| `channels/rdpsnd/server/rdpsnd_main.c` | `use_dynamic_virtual_channel` → open `AUDIO_PLAYBACK_DVC` dynamic channel instead of static `rdpsnd` |
| `channels/disp/server/disp_main.c` | `header.length = DISPLAY_CONTROL_HEADER_LENGTH + length` fix |
| `channels/server/channels.c` | register `gfxredir` context |
| `include/freerdp/rail.h` | `TS_RAIL_CLIENTSTATUS_GET_APPID_RESPONSE_EX_SUPPORTED` |
| `include/freerdp/types.h` | `RECTANGLE_32` |
| `libfreerdp/core/{nego,listener,update}.c` | mstsc interop fixes (`Cookie: msts=`, extra 36-byte nego field, AF_VSOCK listener, order offset) |
| `config.h.in` | `WITH_CHANNEL_GFXREDIR`, `*_RDPAPPLIST` defines |

forky ships freerdp **3.33.1**, whose server API is a generation newer. The
original WSLg `nego/listener/update/disp`, gfxredir and rdpsnd server deltas are
already present. The audin patch selects the agreed client-list index and
capture format in the Open PDU. The DRDYNVC patch retries the early channel
open when the peer becomes active. [FreeRDP patch series](../patches/freerdp/)

## 5. PulseAudio fork vs forky pulseaudio 17.0

The WSLg fork and the Debian source package both use PulseAudio 17. The
port adds the RDP sink and source modules and registers them with Meson.
[PulseAudio patch](../patches/pulseaudio/0001-wslg-rdp-modules.patch)

## 6. Mesa and DirectX-Headers

Mesa provides EGL, GLES and GLX for Xwayland. The build enables the `d3d12`
Gallium driver for acceleration through `/dev/dxg` and `softpipe` for software
rendering. DirectX-Headers supplies the headers used to build the D3D12 driver.
[Component build options](../scripts/in-container-build.sh)

## 7. Application list integration

Weston's RAIL shell reads application entries from the user distro and
associates windows with their names and icons. The rdpapplist server channel
sends application metadata to the Windows plugin for Start Menu integration.
[RAIL shell patch](../patches/weston/0001-wslg-rail-on-forky.patch) and [rdpapplist sources](../third_party/wslg/rdpapplist/)

## 8. Frontend configuration and audio

The WSLg weston fork keeps the RDP feature set **outside** the backend: the
compositor frontend (`compositor/main.c`) reads `WESTON_RDP_*` environment
variables and fills `struct weston_rdp_backend_config` before the backend is
loaded.  The defaults are "all on" (VAIL shared memory, RDPAppList, hi-DPI,
z-order sync, snap arrange, shadow remoting, persistent rail seat, clipboard
redirection, audio playback/capture); WSLGd does not need to pass any command
line option.

Upstream forky's frontend has neither this block nor the audio channel code, so
a straight port silently disables all of these features.  The port therefore
restores:

- `frontend/main.c`: `read_rdp_config_bool/int()` + the full `WESTON_RDP_*`
  block (same names/defaults as the WSLg fork) and the matching defaults in
  `weston_rdp_backend_config_init()`.
- `frontend/rdpaudio.c` (playback, rdpsnd DVC): creates the
  `$PULSE_AUDIO_RDP_SINK` UNIX socket and copies negotiated audio frames to the
  PulseAudio `module-rdp-sink`.
- `frontend/rdpaudioin.c` (capture, audin DVC): adapted to FreeRDP 3.33's
  reworked server API (`audin_server_set_formats()` + `Data` callback with a
  `wStream`), creates the `$PULSE_AUDIO_RDP_SOURCE` socket and forwards the
  client's microphone frames to `module-rdp-source`. It advertises mono
  PCM/44.1-kHz/S16; the FreeRDP patch makes the client capture that agreed
  format. A legacy stereo-sized payload is down-mixed using a per-peer buffer
  and warning flag, both cleaned up on normal teardown
  (`frontend/rdpaudioin.c:343-368,546-604`).

This is the layer that turns the rail shell's per-window mechanisms (icons,
app list, z-order, snap) into actually negotiated RDP channels.
