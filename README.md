# wslg-debian-14

WSLg's system distro rebuilt on Debian 14 **forky**, with Weston 16, FreeRDP 3,
PulseAudio RDP modules, Mesa, DirectX-Headers, WSLGd, and the RDP app list. The
interop changes are maintained as a patch series in `patches/`; generated source
and build trees are not part of the repository.

## Build from a fresh checkout

On an x86-64 Linux or WSL host with Docker, network access, and enough free
space for the build image and two system-distro exports, run:

```bash
./scripts/build-all.sh
```

The command builds the Debian build environment, downloads the locked component
sources, applies all patches, builds the components and runtime image, exports
`build/artifacts/system_x64.tar`, and converts it to `build/artifacts/system_x64.vhd`.
The source record is written to `build/artifacts/sources.txt`. Docker runs use
host networking by default. Set `WSLG_DOCKER_NETWORK` to select another mode.
No sibling `upstream/` checkout, prebuilt rootfs, host Go installation, or
`sudo` is required. VHD conversion uses hcsshim's `tar2ext4` v0.13.0 and
`e2fsck` inside the build image.

### Build settings

| Variable | Default when unset | Purpose |
|---|---|---|
| `DEBIAN_MIRROR` | Stock `debian:forky` main repository | Optional main Debian mirror URL. |
| `DEBIAN_SECURITY_MIRROR` | Stock `debian:forky` security repository | Optional security mirror URL; independent of the main URL. |
| `WSLG_VERIFY_SOURCE_CHECKSUMS` | Explicitly set to `1` at script initialization | `1` checks downloaded archives against `config/sources.lock.json`; `0` skips those hash comparisons. Other values fail. |
| `JOBS` | Available processor count | Parallel build jobs. |
| `GOPROXY` | `https://proxy.golang.org,direct` | Go module proxy used for VHD conversion. |
| `TAR2EXT4` | Docker conversion | Optional path to an existing **host** converter; this also requires host `e2fsck`. |
| `WSLG_DOCKER_NETWORK` | `host` | Docker networking mode for builds. |

For example, a CI job can use a mirror without changing tracked files:

```bash
DEBIAN_MIRROR=http://mirrors.cernet.edu.cn/debian \
DEBIAN_SECURITY_MIRROR=http://mirrors.cernet.edu.cn/debian-security \
./scripts/build-all.sh
```

When mirror variables are empty, the Dockerfile preserves the base image's
repository URLs and enables `deb-src` so Debian build dependencies and source
packages are accessible. APT bootstrap uses the selected mirror when one is
provided. The five component **versions** remain fixed even when
`WSLG_VERIFY_SOURCE_CHECKSUMS=0`; that switch only bypasses the repository's
archive hash comparisons. If a selected mirror no longer carries a locked
version, fetching tries that mirror's package pool. With stock Debian URLs it
also tries the USTC pool, then the corresponding Debian Snapshot archive. A
custom `DEBIAN_MIRROR` is not silently replaced with USTC.

## Contents and maintenance

- `patches/`: the ported changes. Weston has several ordered patches; FreeRDP has
  two; PulseAudio and WSLGd have one each. The generated `work/` trees must
  never be the only home of a change.
- `third_party/wslg/`: the two small WSLg-owned components needed to build
  independently, plus Microsoft's MIT license and the source revision.
- `config/`, `resources/`, `docker/`, `scripts/`: runtime settings, icon,
  container recipes, and build tools. The exact Debian source versions
  and optional hashes live in `config/sources.lock.json`.
- `src/`, `work/`, `build/`, `cache/`, `logs/`, `refs/`, and `.local/`:
  ignored local state. Fetch and build scripts recreate the needed directories.

For an incremental rebuild, run the numbered scripts in order:
`10-image.sh`, `20-fetch.sh`, `15-prepare-work.sh`, `30-build.sh`,
`40-runtime.sh`, and `45-vhd.sh`. `30-build.sh weston` and other component names can build a
single component after its dependencies are staged; follow a component rebuild
with the runtime and VHD steps. The prepare step replaces `work/`, so
export edits into `patches/` before rerunning it.

To verify Windows integration, boot the VHD on a Windows/WSL host and open an
X11 or Wayland application. Check that its window appears, updates, and
receives input. See the [interoperability checks](docs/02-interop-audit.md).
