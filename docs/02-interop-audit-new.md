# Checks for repository additions

## 1. Window and input behavior

- **Windows display scale propagation.** Set the Windows primary display to 125%.
  Run a Wayland app that supports `wp_fractional_scale_v1` with
  `WAYLAND_DEBUG=client` and open an X11 app that reads `Xft.dpi` at
  startup. Change the display to 150% while keeping the resolution fixed
  and both windows open.

  Check for `preferred_scale(150)` at 125% and `preferred_scale(180)`
  at 150% on the same Wayland window. Check the pointer and maximized
  window bounds against the monitor and taskbar. Move the window between
  adjacent 100% and 125% displays and check that its preferred scale
  follows the output.

  Run `xrdb -query | grep '^Xft\.dpi:'` before and after the scale change.
  Check that a new X11 process reads 144 DPI, the first app keeps its
  cached 120 DPI, and the Xwayland PID stays the same.
  [Fractional scale patch](../patches/weston/0005-rail-scaling-fractional.patch) and
  [RAIL bounds patch](../patches/weston/0006-rail-scaling-rail-bounds.patch)
- **Xwayland pixel mapping.** At 125% and 150% Windows display scaling,
  compare the same DPI-aware app under Wayland and Xwayland. Check that the
  X11 content stays sharp and is displayed at the size rendered by the app.
  Check pointer alignment and menus near the edges of the X11 window.
  [Xwayland pixel mapping patch](../patches/weston/0005-rail-scaling-fractional.patch)
