[← Back](README.md#summary)

<a id="xwayland-cap-ipc-owner"></a>
## 9. Xwayland lacks `CAP_IPC_OWNER`, breaking `0600` SysV MIT-SHM for non-1000 UIDs

**Root cause.** `WSLGd` runs `weston`/`Xwayland` as UID `1000` (`wslg`) without `CAP_IPC_OWNER` in the shared SysV IPC namespace, so `Xwayland`'s kernel `shmat()` fails with `EACCES` (`BadAccess`) on `0600` SysV SHM segments allocated by non-1000 UIDs (e.g., `root` UID `0`, or UID `1002` via Mesa 25 `egl_x11` `drisw` without fallback).

**Fix.** `patches/wslgd/0002-xwayland-cap-ipc-owner.patch` grants ambient `CAP_IPC_OWNER` to `weston` (inherited by `Xwayland`), allowing `shmat()` on `0600` segments while `Xwayland`'s `shm_access()` still enforces per-client UID ownership checks.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#989](https://github.com/microsoft/wslg/issues/989) | 2023-02-22 | **BombSquad fails on `X_ShmPutImage` (`BadShmSeg`) when run as `root` (UID 0); works as non-root UID 1000 user** | ● SysV MIT-SHM `0600` attach fails across UID 0 ↔ UID 1000 |
| [#1283](https://github.com/microsoft/wslg/issues/1283) | 2024-09-07 | **`gnome-font-viewer` logs `MESA: error: Failed to attach to x11 shm` and renders a transparent/blank box** | ◐ numeric UID not stated in report; non-1000 UID reproduces the exact error |

**Representative apps:** VLC (`egl_x11` on Mesa 25), `gnome-font-viewer`, apps run as `root` or non-1000 UIDs.
