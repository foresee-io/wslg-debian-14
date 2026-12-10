[← Back](README.md#summary)

<a id="fractional-scale"></a>
## 2. Fractional scale never reaches clients; X11 buffers are rescaled instead of remoted 1:1

**Root cause.** Weston 16 only exposed integer `wl_output` scales and sent incomplete `xdg-output` updates, while Xwayland received logical dimensions and `96` DPI instead of physical monitor geometry and host `Xft.dpi`.

**Fix.** `patches/weston/0005-fractional-scale.patch` advertises `wp_fractional_scale_v1`, completes `xdg-output` v2 updates, gives Xwayland physical geometry and `Xft.dpi`, and remotes X11 buffers 1:1; `patches/weston/0006-desktop-scale-policy.patch` applies modes after monitor topology and desktop scale are resolved.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#3](https://github.com/microsoft/wslg/issues/3) | 2021-04-01 | **Electron** apps are pixelated at 200% | ◐ integer HiDPI family, oldest |
| [#23](https://github.com/microsoft/wslg/issues/23) | 2021-04-21 | **WSLg only supports 100%/200%, no fractional scaling** | ● the core issue |
| [#402](https://github.com/microsoft/wslg/issues/402) | 2021-08-06 | Apps ignore the per-monitor Windows zoom setting | ◐ |
| [#510](https://github.com/microsoft/wslg/issues/510) | 2021-10-15 | **IntelliJ IDEA font rendering is blurry** | ● `xdg-output` completion feeds the JBR integer scale |
| [#590](https://github.com/microsoft/wslg/issues/590) | 2021-11-29 | Apps look like postage stamps; DPI cannot be set independently | ◐ |
| [#935](https://github.com/microsoft/wslg/issues/935) | 2022-12-23 | Wayland cursor offset; **X11 apps are blurry** | ◐ native pixels |
| [#1335](https://github.com/microsoft/wslg/issues/1335) | 2025-05-24 | Even 200% integer scaling is ignored | ◐ |
| [#1374](https://github.com/microsoft/wslg/issues/1374) | 2025-09-23 | Scaling drifts between desktop and laptop | ◐ |
| [#1402](https://github.com/microsoft/wslg/issues/1402) | 2025-12-18 | **XWayland reports 0mm×0mm and a hard-coded 96 DPI** | ● `Xft.dpi` and native geometry |
| [#1416](https://github.com/microsoft/wslg/issues/1416) | 2026-01-28 | **Android Studio** gets the wrong scale on the primary monitor with mixed-resolution displays (named in commit) | ● |
| [#1432](https://github.com/microsoft/wslg/issues/1432) | 2026-03-30 | **IntelliJ 2026.1** Wayland maximize/restore and edge resize (named in commit) | ◐ 0006 supplies scale; geometry is [RAIL geometry](#rail-geometry) |
| [#1461](https://github.com/microsoft/wslg/issues/1461) | 2026-06-03 | Cursor is offset upward on dual screens | ◐ |
| [#1478](https://github.com/microsoft/wslg/issues/1478) | 2026-06-30 | Java Swing dialogs render blank with `-Dsun.java2d.uiScale=2` | ◐ |
| [#1504](https://github.com/microsoft/wslg/issues/1504) | 2026-09-04 | **HiDPI scale lost on suspend: `desktopScaleFactor:0` treated as 100%** (named in commit) | ● 0006 scale policy |

**Representative apps:** Android Studio, JetBrains IDEs, Electron, X11 clients.

<a id="rail-geometry"></a>
## 3. RAIL geometry mixes coordinate spaces; restored/maximized windows get the wrong size

**Root cause.** RAIL window clipping mixed window-relative and screen coordinates with `0,0` offsets, restoring maximized `xdg-toplevel` surfaces sent size `0`, and floating windows were not refit when the work area shrank.

**Fix.** `patches/weston/0007-rail-window-bounds.patch` separates window vs. screen coordinate offsets on create/update/move, restores the saved pre-maximize size, and fits floating windows to a shrinking work area.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#389](https://github.com/microsoft/wslg/issues/389) | 2021-07-28 | **PhpStorm does not remember the window size; the grab position is wrong** | ● saved size and client coordinates |
| [#1015](https://github.com/microsoft/wslg/issues/1015) | 2023-03-24 | Borderless maximized window does not fill the work area | ◐ work area |
| [#1226](https://github.com/microsoft/wslg/issues/1226) | 2024-04-03 | Menus and sub-windows jump to the far left with two 3440×1440 monitors | ◐ clipping/offset coordinates |
| [#1281](https://github.com/microsoft/wslg/issues/1281) | 2024-08-26 | After a resolution change, maximized windows keep the old screen size (named in commit) | ● work-area fit |
| [#1432](https://github.com/microsoft/wslg/issues/1432) | 2026-03-30 | IntelliJ keeps the wrong size and a dark area after maximize/restore; edge resize does nothing | ● saved size on restore |
| [#1515](https://github.com/microsoft/wslg/issues/1515) | 2026-09-30 | Some X11 windows stop updating after a monitor reconnect until resized | ◐ |

**Representative apps:** IntelliJ 2026.1, PhpStorm, maximize/restore in general.
