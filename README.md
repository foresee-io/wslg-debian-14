# wslg-debian-14

WSLg's system distro rebuilt on Debian 14 **forky**, with Weston 16, FreeRDP 3,
PulseAudio RDP modules, Mesa, DirectX-Headers, WSLGd, and the RDP app list.

## Build from a fresh checkout

The default target is x64. Run the following command on a Linux or WSL host
with Docker, network access, and enough disk space for the build and exports.

```bash
# NOT necessary to set these variables IF you are not in Mainland China.
GOPROXY=https://goproxy.cn \
DEBIAN_MIRROR=http://mirrors.cernet.edu.cn/debian \
DEBIAN_SECURITY_MIRROR=http://mirrors.cernet.edu.cn/debian-security \
./scripts/build-all.sh
```

For available environment variables, see [build-options] for details.

No sibling `upstream/` checkout, prebuilt rootfs, host Go installation, or
`sudo` is required. VHD conversion uses hcsshim's `tar2ext4` v0.13.0 and
`e2fsck` inside the build image.

## Contents

- `patches/` contains the port and repository additions as ordered patches.
  The generated `work/` trees must never be the only home of a change.
- `third_party/wslg/`: the two small WSLg-owned components needed to build
  independently, plus Microsoft's MIT license and the source revision.
- `config/`, `resources/`, `docker/`, `scripts/`: runtime settings, icon,
  container recipes, and build tools. The exact Debian source versions
  and optional hashes live in `config/sources.lock.json`.
- `src/`, `work/`, `build/`, `cache/`, `logs/`, `refs/`, and `.local/`:
  ignored local state. Fetch and build scripts recreate the needed directories.

To verify Windows integration, boot the VHD on a Windows/WSL host and open an
X11 or Wayland application. Check that its window appears, updates, and
receives input. See the [interop-audit] and [new-feature-audit].

[build-options]: docs/build-options.md#build-settings
[interop-audit]: docs/02-interop-audit.md
[new-feature-audit]: docs/02-interop-audit-new.md
