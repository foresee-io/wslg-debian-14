# WSLg on Debian 14 (forky)

## Objective

Build the WSLg system distro on Debian 14 using forky's versions of Weston,
FreeRDP, PulseAudio, Mesa and DirectX-Headers. Carry the WSLg interoperability
changes as an ordered patch series. WSLGd and rdpapplist come from the WSLg
revision recorded alongside their vendored sources.

## Component selection

| Component | WSLg upstream base | Debian forky | Decision |
|---|---|---|---|
| weston | 9.0.0 + MS `working` patches | **16.0.2-1** | use forky 16.0.2, port WSLg delta |
| mesa | 23.1.0 (stock) | **26.2.7-1** | use forky 26.2.7, upstream flags incl. `-Dllvm=disabled` |
| pulseaudio | 17.0 (MS `working`) | **17.0+dfsg1-3** | use forky 17.0, add `modules/rdp` |
| FreeRDP | 2.4.0 + MS `working` patches | **3.33.1+dfsg-3** | use forky’s server channels, correct the AUDIN client format index |
| DirectX-Headers | v1.608.0 | **1.620.2-1** | use forky 1.620.2 |
| rdpapplist | wslg own code | not shipped | build the vendored rdpapplist source |
| WSLGd | wslg own code | not shipped | build the vendored WSLGd source |

The Debian package versions and archive checksums used by the build are in
the [source lock file](../config/sources.lock.json). The vendored components
have a separate [upstream revision](../third_party/wslg/SOURCE_REVISION).

## Porting and acceptance

- Use the clipboard and display-control support in forky's Weston RDP backend.
  Port the per-window RAIL backend and shell to Weston 16, including window
  placement, application icons, focus and pointer input.
- Use the graphics-redirection and audio channels in FreeRDP 3. Correct the
  microphone format index in FreeRDP. Set the WSLg capture profile and
  open the dynamic-channel manager in Weston’s peer activation path.
- Build Mesa's `d3d12` and `softpipe` Gallium drivers with LLVM disabled.
  Build the RDP sink and source modules against forky's PulseAudio.
- Regenerate the component trees from locked sources and patches before
  packaging. Check that the exported filesystem contains WSLGd, its
  configuration, the Weston modules and their shared-library dependencies.
- Exercise the Windows integration through the WSL launch path. This covers
  Hyper-V socket handoff, cross-VM shared memory, and presentation of each
  application window on the Windows desktop.

See the [build instructions](../README.md), [component architecture](01-architecture.md)
and [interoperability checks](02-interop-audit.md).
