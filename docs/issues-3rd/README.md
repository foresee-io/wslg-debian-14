<a id="top"></a>
# What the post-0001 patches fix in WSLg

Baseline: **Debian forky port (`weston 16.0.2 + 0001`, `WSLGd + 0001`, `pulseaudio 17.0 + 0001`)**.
Data as of **2026-12-10**. Lists only **open** `microsoft/wslg` issues directly explained by
post-`0001` patches (`●` unambiguous 1:1 mechanism/commit match; `◐` same root-cause family).

<a id="summary"></a>
## Summary

| Problem in the baseline | Fixed by | Oldest open issue | Newest open issue |
|---|---|---|---|
| [Popups outlive their role; a reused surface keeps the previous owner's RAIL window](weston-popups-roles.md#popups-surface-reuse) | `weston/0003, 0004` | #243 (2021-05-25) | #1521, #1522 (2026-10-21) |
| [Fractional scale never reaches clients; X11 buffers are rescaled instead of remoted 1:1](weston-scaling-geometry.md#fractional-scale) | `weston/0005, 0006` | #3 (2021-04-01), #23 (2021-04-21) | #1504 (2026-09-04) |
| [RAIL geometry mixes coordinate spaces; restored/maximized windows get the wrong size](weston-scaling-geometry.md#rail-geometry) | `weston/0007` | #389 (2021-07-28) | #1515 (2026-09-30) |
| [X11 resize edges are ignored and a stale client cursor survives focus loss](weston-input-focus.md#x11-resize-cursor) | `weston/0002` | #354 (2021-07-09) | #1432 (2026-03-30) |
| [Non-activatable windows take activation; the active window is derived from z-order](weston-input-focus.md#activation-zorder) | `weston/0008` | #443 (2021-09-09) | #1294 (2024-10-25) |
| [A 1×1 ShapeInput stub makes large override-redirect windows click-through](weston-input-focus.md#shapeinput-stub) | `weston/0008` | #524 (2021-10-20) | #1493 (2026-08-11) |
| [Minimizing drops the X11 window role](weston-popups-roles.md#minimize-x11-role) | `weston/0009` | #1241 (2024-05-07) | #1241 (2024-05-07) |
| [Uncommitted desktop transform parents crash Weston; WinPR 3 `HashTable` double-free crash-loops on reconnect](weston-interop-crashes.md#weston-interop-crashes) | `weston/0010` | — | — (Weston 16 / WinPR 3 port bugs) |
| [Xwayland lacks `CAP_IPC_OWNER`, breaking `0600` SysV MIT-SHM for non-1000 UIDs](wslgd-xwayland-shm.md#xwayland-cap-ipc-owner) | `wslgd/0002` | #989 (2023-02-22) | #1283 (2024-09-07) |
| [PulseAudio RDP sink reports step-jumping ack latency and leaves a 10 s latency range, causing audio stutter](pulseaudio-rdp-sink.md#rdp-sink-timing) | `pulseaudio/0002` | #607 (2021-12-09) | #1429 (2026-03-14) |

<a id="appendix"></a>
## Appendix

```bash
ls patches/weston/00*.patch patches/wslgd/0002*.patch patches/pulseaudio/0002*.patch
git log --format='%B' -1 e40a415
gh api -X GET search/issues -f q='repo:microsoft/wslg <query>' -f per_page=100 \
  --jq '.items[]|"\(.number)\t\(.created_at[0:10])\t\(.state)\t\(.title)"'
```

Confidence: **●** commit/comment names the issue or code path matches 1:1; **◐** same root-cause family, second cause possible.
