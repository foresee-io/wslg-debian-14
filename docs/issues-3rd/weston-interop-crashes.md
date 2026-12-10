[← Back](README.md#summary)

<a id="weston-interop-crashes"></a>
## 8. Uncommitted desktop transform parents crash Weston; WinPR 3 `HashTable` double-free crash-loops on reconnect

**Root cause:**

<a id="uncommitted-transform-parent"></a>
1. Uncommitted desktop transform parent.** When a transient/relative desktop child attaches before committing while its parent commits first, `weston_desktop_surface_update_view_position()` dereferences `wv->geometry.parent == NULL`, segfaulting Weston 16 (`libweston-16`).

<a id="winpr3-hashtable-double-free"></a>
2. WinPR 3 `HashTable` double-free.** Under WinPR 3 (`freerdp3 3.33.1`), `HashTable_SetItemValue()` already frees replaced entries via `free_app_entry` and returns `BOOL` (like `HashTable_Insert()`), so `rdprail-shell/app-list.c` double-frees `entry_old` during locale-triggered reconnect rescans (`en_US -> zh_CN`), hitting WSLGd's 10-crashes-in-60s cutoff.

**Fix.** `patches/weston/0010-interop-bug.patch` sets `weston_view_set_transform_parent()` when linking desktop views, guards `wv->geometry.parent == NULL`, and under `WINPR_VERSION_MAJOR >= 3` checks `BOOL` returns without calling `free_app_entry(entry_old)` again.

**Open issues.** None — both are Debian 14 port regressions (`weston 16` / `WinPR 3`; upstream `microsoft/wslg` ships Weston 9/10 and WinPR 2).
