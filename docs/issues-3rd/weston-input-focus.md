[← Back](README.md#summary)

<a id="x11-resize-cursor"></a>
## 4. X11 resize edges are ignored and a stale client cursor survives focus loss

**Root cause.** RAIL shell ignored client-reported X11 resize edges, sent `0×0` resize sizes from mismatched grab coordinates, triggered double-click maximize on edges, and left client cursors active after pointer focus left onto shadow margins.

**Fix.** `patches/weston/0002-rail-cursor-handling.patch` honours client edges, tracks grabs in client pixels, avoids `0×0` Xwayland resizes and forwards matching releases, limits double-click maximize to title bars, and resets to the system pointer when unfocused.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#354](https://github.com/microsoft/wslg/issues/354) | 2021-07-09 | **Pointer is not visible or is offset outside a Linux window** | ● pointer-outside-client path |
| [#389](https://github.com/microsoft/wslg/issues/389) | 2021-07-28 | Grab hits the wrong control after maximize | ◐ client-pixel grab |
| [#1008](https://github.com/microsoft/wslg/issues/1008) | 2023-03-19 | **Resize cursor shows on all edges but only small spots work; the hit area shifts after each resize** | ● ignored edges plus mixed coordinates |
| [#1432](https://github.com/microsoft/wslg/issues/1432) | 2026-03-30 | Cursor changes but the window cannot be dragged | ◐ Wayland side; mostly [RAIL geometry](weston-scaling-geometry.md#rail-geometry) |

**Representative apps:** Firefox edge resize, X11 clients, pointer leaving a window.

<a id="activation-zorder"></a>
## 5. Non-activatable windows take activation; the active window is derived from z-order

**Root cause.** Non-activatable RAIL surfaces (popups, subsurfaces, override-redirect windows) used normal window styles, and the active window ID was taken from the topmost layer view instead of keyboard focus.

**Fix.** `patches/weston/0008-rail-focus.patch` marks non-activatable surfaces `WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW` (plus `WS_EX_TOPMOST` for above windows) and derives active window / taskbar state from keyboard focus.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#443](https://github.com/microsoft/wslg/issues/443) | 2021-09-09 | Windows keep losing focus and the title bar flickers | ◐ oldest |
| [#959](https://github.com/microsoft/wslg/issues/959) | 2023-01-19 | Focus is lost after Alt+Tab and needs a click | ◐ |
| [#1246](https://github.com/microsoft/wslg/issues/1246) | 2024-05-17 | Apps on different virtual desktops always lose focus | ◐ |
| [#1294](https://github.com/microsoft/wslg/issues/1294) | 2024-10-25 | **A window sent to the back with Alt+Esc comes to the front again** | ◐ activeWindowId used to be the topmost view |

**Representative apps:** Alt+Tab / virtual-desktop focus, windows sent to the back.

<a id="shapeinput-stub"></a>
## 6. A 1×1 ShapeInput stub makes large override-redirect windows click-through

**Root cause.** Electron/Chromium overlays (`setIgnoreMouseEvents(true, { forward: true })`) leave a `(0,0,1,1)` X11 `ShapeInput` stub that Weston neither subscribed to nor cleared when windows enlarged.

**Fix.** `patches/weston/0008-rail-focus.patch` selects X11 Shape events on override-redirect windows and clears the 1×1 stub once bounds grow past 1×1 while preserving genuinely empty input shapes.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#524](https://github.com/microsoft/wslg/issues/524) | 2021-10-20 | Chrome started through Selenium shows a transparent, click-through window | ◐ oldest |
| [#1493](https://github.com/microsoft/wslg/issues/1493) | 2026-08-11 | **MATLAB/Simulink CEF popup clicks land on the canvas behind it**; only the part outside the parent window is clickable | ◐ large override-redirect window with a mismatched input shape (XWayland) |

**Representative apps:** Electron/Chromium overlays and CEF popups.
