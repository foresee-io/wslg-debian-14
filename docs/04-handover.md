# Current handover — wslg-debian-14 repository

Run `./scripts/build-all.sh` from a fresh checkout to produce the Debian 14
system distro tar and VHD. Maintain the port in `patches/`. The build creates
`src/` and `work/`. For host requirements and environment variables, see the
[README](../README.md).

## Build inputs and outputs

The build uses five exact Debian component versions from
`config/sources.lock.json`. The source fetch checks archive SHA-256 by default;
`WSLG_VERIFY_SOURCE_CHECKSUMS=0` bypasses those comparisons without changing
version selection. WSLGd and rdpapplist come from the [vendored WSLg revision](../third_party/wslg/SOURCE_REVISION).

`build/artifacts/system_x64.tar` and `system_x64.vhd` are the release outputs.
`build/artifacts/sources.txt` records the source inputs for each build.
The numbered scripts support incremental builds. `scripts/15-prepare-work.sh`
regenerates `work/` from `src/`, `third_party/wslg/` and the ordered patches.

## Verification

Inspect the exported filesystem for `/etc/wsl.conf`, WSLGd, the Weston RDP
backend and RAIL shell, and the PulseAudio modules. The VHD converter runs
`e2fsck` before writing the fixed VHD. [Conversion script](../scripts/in-container-vhd.sh)

For end-to-end verification, boot the VHD with WSL on Windows. Open an X11
application such as `xclock` and a native Wayland application. Check window
updates, input focus and the handling of transient menus. [Interoperability checks](02-interop-audit.md)
