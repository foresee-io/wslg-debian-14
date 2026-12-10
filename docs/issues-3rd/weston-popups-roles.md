[← Back](README.md#summary)

<a id="popups-surface-reuse"></a>
## 1. Popups outlive their role; a reused surface keeps the previous owner's RAIL window

**Root cause.** Dismissing a Wayland popup leaves the `wl_surface` mapped without a live role, and reusing a `wl_surface` for a new popup or subsurface keeps the remote RAIL window tied to the previous owner.

**Fix.** `patches/weston/0003-rail-popup-unmap.patch` unmaps the popup surface on close/destroy; `patches/weston/0004-rail-subsurface-owner.patch` destroys stale remote windows on owner change or unmap, orders root windows before owned ones, and requests window icons on creation.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#243](https://github.com/microsoft/wslg/issues/243) | 2021-05-25 | Child windows and file dialogs stack and minimize incorrectly | ◐ oldest |
| [#1119](https://github.com/microsoft/wslg/issues/1119) | 2023-09-26 | **Firefox hamburger menu closes and the click does nothing**; works when the window is made small | ● patch comment names Firefox popup reuse |
| [#1203](https://github.com/microsoft/wslg/issues/1203) | 2024-02-16 | Firefox/Chrome hamburger and settings menus do not open | ◐ |
| [#1265](https://github.com/microsoft/wslg/issues/1265) | 2024-07-05 | `gnome-text-editor` popups do not disappear | ● 0003 |
| [#1390](https://github.com/microsoft/wslg/issues/1390) | 2025-11-06 | Wayland context and extension menus in Chromium/Firefox cannot be clicked | ● same family as #1119 |
| [#1439](https://github.com/microsoft/wslg/issues/1439) | 2026-04-15 | Popups and submenus stay on screen after closing | ● 0003 |
| [#1521](https://github.com/microsoft/wslg/issues/1521) | 2026-10-21 | Unmapped `wl_subsurface` borders stay on screen after maximizing | ◐ 0004 unmapped case |
| [#1522](https://github.com/microsoft/wslg/issues/1522) | 2026-10-21 | Qt `QComboBox` popup does not disappear after selecting an item | ● 0003 |

**Representative apps:** Firefox, Chromium, GNOME Text Editor, Qt combo boxes.

<a id="minimize-x11-role"></a>
## 7. Minimizing drops the X11 window role

**Root cause.** Minimizing transitioned the desktop surface to a `MINIMIZED` state that tore down its window role, so restoring created a fresh role and broke X11 move/resize tracking.

**Fix.** `patches/weston/0009-xwayland-minimize-role.patch` removes the `MINIMIZED` role state and lets the shell unmap the view while keeping the window role intact.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#1241](https://github.com/microsoft/wslg/issues/1241) | 2024-05-07 | **A minimized dialog is gone forever** | ◐ role dropped / restore path broken |

**Representative apps:** X11 dialogs (commit `fd7563f`).
