# Build configuration and porting changes

## Component versions

| component | forky version | build configuration |
|---|---|---|
| DirectX-Headers | 1.620.2-1 | `-Dbuild-test=false`, installs `wsl/stubs` headers |
| mesa | 26.2.7-1 | `-Dgallium-drivers=softpipe,d3d12 -Dvulkan-drivers= -Dllvm=disabled` (`swrast` was split upstream; `softpipe` is the non-LLVM swrast, preserving upstream's `-Dllvm=disabled` decision) |
| PulseAudio | 17.0+dfsg1-3 | `-Ddatabase=simple -Ddoxygen=false -Dgsettings=disabled -Dtests=false` + WSLg `src/modules/rdp` |
| FreeRDP | 3.33.1+dfsg-3 | server only, `-DWITH_SERVER=ON -DWITH_CHANNELS=ON -DWITH_SERVER_CHANNELS=ON -DCHANNEL_GFXREDIR=ON`, clients/X11/Wayland/proxy/shadow/sample off |
| weston | 16.0.2-1 | `-Dbackend-rdp=true -Dbackend-default=rdp -Drenderer-gl=false -Drenderer-vulkan=false -Dxwayland=true -Dshell-desktop=true -Dshell-rdprail=true -Dwslgd=true -Dsystemd=false`, other backends/shells off |
| rdpapplist | wslg own (2.0.0) | meson, freerdp3/winpr3 |
| WSLGd | wslg own | meson, winpr3 + libcap |

## Porting changes

- `patches/weston/0001-wslg-rail-on-forky.patch`:
  - The RAIL shell marks each output ready. Weston 16 builds its view and
    paint-node lists, processes FIFO commits, updates input focus, and
    dispatches frame callbacks. The RDP backend tracks surface damage and
    uses the public renderer readback API to copy the affected tiles. VAIL
    buffer acknowledgments and RDPGFX frame acknowledgments feed output
    completion. The surface extensions carry per-window state and labels.
  - **backend** (`libweston/backend-rdp/`): adds `rdprail.c` (RAIL /
    VAIL window remoting over gfxredir and shared memory), window IDs backed
    by Weston’s shared hash table, shared-memory helpers in `rdputil.c`, rail hooks in `rdp.c`, rail API in
    `include/libweston/backend-rdp.h`, `wslgd-notify.so` module, meson options
    `wslgd` / `shell-rdprail`.
  - The shell patch copies Weston’s `desktop-shell/shell.c`, `shell.h` and
    `input-panel.c` into `rdprail-shell/`. Only the first two carry changes.
    These implement RAIL window state, placement, focus, close, application
    identity, geometry and size limits. The RAIL shell starts its focus helper.
  - **teardown fix**: `rdp_rail_destroy()` no
    longer destroys its debug bindings — the compositor owns and frees all
    binding lists in `weston_compositor_shutdown()`, which runs *before*
    `backend->destroy()`.  Releasing the bindings again during backend teardown would double-free them.
- **RAIL shell app list**: `app-list.c` + `img-load.c` ported onto
  the new shell, `start_app_list_update()`/`stop_app_list_update()` wired to
  `app_list_start_backend_update()`, `app_list_find_image_name()` used for
  window↔app association; `load_image()` → forky `weston_image_load()`; meson
  deps `librsvg-2.0`, `glib-2.0`, `winpr3`, `lib_cairo_shared`.
- **X11 window-icon pipeline** (restored, never upstreamed): `_NET_WM_ICON`
  reader in the XWM + atom-name handling, `weston_xwayland_surface_api::
  trigger_set_window_icon`, `weston_desktop_api::set_window_icon` and its
  libweston-desktop forwarding, and the shell-side priority chain (X11 icon →
  .desktop icon → WM_CLASS icon → WSL default icon; overlay pre-blended for the
  taskbar).
- **Focus proxy / shell helper client**: the `weston_rdprail_shell` protocol
  global with `set_focus_proxy`, the `weston-rdprail-shell` helper client
  (built + installed to `/usr/libexec`), autostart from the rail shell, and the
  backend `notify_window_proxy_surface` wiring (including the "release stuck
  keys" behaviour when the proxy gets the focus).
- **RAIL window state machine**: saved show-state for minimize/unminimize,
  saved geometry for maximize/unmaximize, snap state (`isWindowSnapped`),
  drag-out-of-snap / drag-out-of-maximized grabs, deferred maximize during a
  local move, output selection from the last grab position, `MINMAXINFO`
  updates, and work-area handling with window repositioning.
- **RAIL title label**: the shell label `top-level/child window 'title' of
  app_id` is exposed through `weston_surface::get_label`; the backend parses it
  for the Windows title and the taskbar-button heuristic, and metadata changes
  invalidate the cached label.
- **Miscellaneous fidelity**: Alt+F4-to-close binding, `WESTON_RDPRAIL_SHELL_*`
  configuration variables, pre-blending of the WSL default app/overlay icons,
  and the distro name passed to the backend for window titles.
- **RDP frontend configuration**: the `WESTON_RDP_*` environment block that
  enables VAIL shared memory, RDPAppList, z-order sync, snap arrange, shadow
  remoting, hi-DPI scaling, clipboard redirection and the persistent rail seat
  (all default-on, as in the WSLg fork) is ported into `frontend/main.c`, with
  the matching `weston_rdp_backend_config_init()` defaults.
- **RDP audio**: `compositor/rdpaudio.c`/`.h` ported to `frontend/` (rdpsnd and audin dynamic virtual channels) and wired through
  `audio_out_setup`/`audio_in_setup`; it creates the
  `PULSE_AUDIO_RDP_SINK`/`PULSE_AUDIO_RDP_SOURCE` sockets that the patched
  PulseAudio modules connect to.
- **RAIL helper client**: `weston-rdprail-shell` (focus proxy) is built from
  `clients/rdprail-shell.c` and installed to `/usr/libexec`.
- **X11 maximize/restore**: MS `weston_xwayland_surface_api::set_maximized`
  restored (XWM `_NET_WM_STATE` + shell `maximized_requested`).
- **Frontend display policy** uses the RDP backend’s per-head scale for input,
  window geometry and output placement. The frontend arranges Weston outputs
  from the client’s monitor rectangles, including vertical and offset layouts.
- **Focus/focus-proxy robustness**: keyboard focus listener releases held keys
  through `notify_key`; the proxy surface teardown is safe.
- **Persistent rail seat** re-used across RAIL reconnects.
- **Client-positioned X11 toplevels** (`move_xwayland_position`) applied with
  the original title-bar clamp.
- **WSLGd launch contract**: `USE_VSOCK` handoff,
  `WESTON_DISABLE_ABSTRACT_FD`, `dbus-launch` + PulseAudio (`module-rdp-sink/
  source`, `/mnt/wslg/PulseServer`), `--xwayland` for X11 clients.
- **RAIL shell** disables the compositor idle timer (no fade/lock/sleep).
- **Audio capture** advertises the single upstream format (PCM mono 44100
  16-bit) and validates/down-mixes incoming data before the mono PulseAudio
  source.
- The later Weston patches cover X11 edge cursors, Wayland popup dismissal
  and subsurface ownership. [Window and input behavior](02-interop-audit.md)

- `patches/pulseaudio/0001-wslg-rdp-modules.patch`: adds `src/modules/rdp/`
  (`module-rdp-sink`, `module-rdp-source`) + meson registration.
- `patches/wslgd/0001-winpr3-keysize.patch`: `IniFile_GetSectionKeyNames()` key
  count is `size_t` in winpr3 (was `int` in winpr2).
- The FreeRDP AUDIN patch selects the agreed index from the client’s format
  list. Weston requests mono PCM in its own `SendOpen` callback. Weston
  also opens the stock FreeRDP dynamic-channel manager after channel join.
  [AUDIN index correction](../patches/freerdp/0001-wslg-audin-format.patch)

## Runtime package selection

The port ships only what the GUI-interception path needs. Upstream's system
distro additionally installs container/time-sync tooling that is unrelated to
WSLg interop and is therefore not shipped here: `chrony`, `containerd`,
`runc`, `docker-cli`/`moby-engine`/`docker-buildx`, `dhcpcd`, `rpm`. If those
are needed for a specific deployment they can be added without touching the
WSLg components.

## Build outputs

The paths below describe the default x64 build. See the [build instructions](../README.md#tag-releases) for ARM64 outputs and release assets.

| Path | Contents |
|---|---|
| `build/rootfs/` | Staging tree for the component installs |
| `build/artifacts/sources.txt` | Source versions and provenance |
| `build/artifacts/system_x64.tar` | Debian system distro filesystem exported from the runtime image |
| `build/artifacts/system_x64.vhd` | Fixed VHD containing the ext4 filesystem |

For the build sequence, see the [README](../README.md). Build options are in
the [component build driver](../scripts/in-container-build.sh), and Debian
source revisions are in the [source lock file](../config/sources.lock.json).
