## Build settings

| Variable | Default when unset | Purpose |
|---|---|---|
| `WSLG_ARCH` | `amd64` | Target architecture. Accepts `amd64` / `x64` / `x86_64` and `arm64` / `aarch64`. |
| `DEBIAN_MIRROR` | Stock `debian:forky` main repository | Optional main Debian mirror URL. |
| `DEBIAN_SECURITY_MIRROR` | Stock `debian:forky` security repository | Optional security mirror URL; independent of the main URL. |
| `WSLG_VERIFY_SOURCE_CHECKSUMS` | Explicitly set to `1` at script initialization | `1` checks downloaded archives against `config/sources.lock.json`; `0` skips those hash comparisons. Other values fail. |
| `JOBS` | Available processor count | Parallel build jobs. |
| `GOPROXY` | `https://proxy.golang.org,direct` | Go module proxy used for VHD conversion. |
| `GODEBUG` | `netedns0=0` | An explicit value replaces this default. Set `GODEBUG=''` to use Go's own defaults. |
| `TAR2EXT4` | Docker conversion | Optional path to an existing **host** converter; this also requires host `e2fsck`. |
| `WSLG_DOCKER_NETWORK` | `host` | Docker networking mode for builds. |

The five component **versions** remain fixed even when
`WSLG_VERIFY_SOURCE_CHECKSUMS=0`; that switch only bypasses the repository's
archive hash comparisons. If a selected mirror no longer carries a locked
version, fetching tries that mirror's package pool. With stock Debian URLs it
also tries the mirror pool, then the corresponding Debian Snapshot archive.

## Manual CI builds

Once the workflow is on the default branch, open **Actions → Build and release
WSLg VHDs → Run workflow** and choose a branch, or run
`gh workflow run release.yml --ref <branch>`. Both native builds run. Download
`system_x64.vhd` and `system_arm64.vhd` from the run's **Artifacts** section within
three days. GitHub Release publication is reserved for matching tag pushes.

## Tag releases

Pushing a new tag that matches `^[0-9]+(\.[0-9]+)+[-+a-z0-9]*$` starts
native x64 and ARM64 builds on GitHub Actions. For example, `1.2`,
`1.2.3-rc1` and `1.2+build7` qualify.
Once both jobs pass, the workflow publishes artifacts as GitHub Release assets.

## Local incremental build

Set the same `WSLG_ARCH` for each incremental step. ARM64 sources, work
trees, staging files and logs live under `build/arm64/` and its default
Docker image tags end in `-arm64`.

For an incremental rebuild, run the numbered scripts in order:
`10-image.sh`, `20-fetch.sh`, `15-prepare-work.sh`, `30-build.sh`,
`40-runtime.sh`, and `45-vhd.sh`. `30-build.sh weston` and other component names can build a
single component after its dependencies are staged; follow a component rebuild
with the runtime and VHD steps. The prepare step replaces `work/`, so
export edits into `patches/` before rerunning it.
