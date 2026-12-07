# Interoperability checks

## 1. System image and host interfaces

| Interface | What to check |
|---|---|
| System distro boot | `/etc/wsl.conf` selects `/usr/bin/WSLGd` and the `wslg` user. The image includes Weston, Xwayland, PulseAudio, D-Bus and their shared-library dependencies. |
| Compositor startup | WSLGd passes the listening socket in `USE_VSOCK`. Weston loads the RDP backend, RAIL shell, Xwayland and `wslgd-notify.so`. The readiness notification precedes the Windows RDP client launch. |
| User distro integration | Native Wayland and X11 clients connect to their respective display sockets. PulseAudio clients connect to `/mnt/wslg/PulseServer`. |
| Graphics transport | A mapped window receives a nonzero size. Submit two different frames and check that the receiving peer gets the corresponding pixels and acknowledges the presentations. |
| Audio | PulseAudio loads the RDP sink and source. Check playback and microphone capture through the negotiated dynamic channels, including the capture format and channel count. |
| Window management | Check titles, app IDs, icons, stacking, work areas, snap, minimize, maximize and restore. Check focus when switching between Windows and a Linux application. |
| Session lifecycle | Exercise peer attachment, detachment and reactivation. The backend must tolerate windows being unmapped or destroyed during those transitions. |

The system distro supplies the services and modules. WSL supplies the Hyper-V
socket transport, Windows interop through `/init`, the VM identity, and
`/dev/dxg` for accelerated graphics. Cross-VM access to the graphics buffer
and composition by `msrdc` require a Windows/WSL host.

## 2. Window and input behavior

- **X11 window updates.** Window creation, visibility, and presentation of
  changed pixels are separate steps. Check all three on the same window.
  On a RAIL-only output the backend follows committed buffers and completes
  frame callbacks on its refresh timer. [Committed-frame handling](../patches/weston/0002-rail-present-committed-frames.patch)
- **Focus and input.** After switching focus to Windows, click the Linux
  window, scroll and type. Also switch back using keyboard-only activation.
  The RAIL update synchronizes the input scene with the current stacking
  order. [Input scene updates](../patches/weston/0003-rail-update-input-scene.patch)
- **X11 resize cursors.** At fractional display scales, check the cursor
  hotspot on each edge and corner. A stationary click should preserve the
  window size. Dragging a visible border should resize along the indicated
  axes. Moving into the outer shadow should restore the default pointer.
  [X11 resize handling](../patches/weston/0004-rail-cursor-and-x11-resize.patch) and [shadow cursor handling](../patches/weston/0005-rail-reset-cursor-over-shadow.patch)
- **Wayland popups.** Open a menu, dismiss it, move the parent and reopen the
  menu. Check visibility, stacking and position. For clients that reuse a
  content subsurface under a new popup, verify that the second menu displays
  its pixels and accepts a selection. The backend retires the remote content
  window before deleting its owner and creates a new window on reattachment.
  [Popup unmapping](../patches/weston/0006-rail-popup-unmap.patch) and [subsurface ownership](../patches/weston/0007-rail-subsurface-owner-lifetime.patch)

## 3. Channel negotiation

During startup the dynamic channel manager can receive a peer event before
the MCS channel list is ready. Check that a later active peer can open its
RAIL and audio channels. For microphone input, check the format index sent
to the client as well as the format received by the PulseAudio source.
[FreeRDP patches](../patches/freerdp/)
