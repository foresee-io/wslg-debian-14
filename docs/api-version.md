# Weston plugin API versions

The system image ships Weston and its modules from one build. The lookup
keys select callback tables inside the Weston process. The `Registered
plugin API` lines in `weston.log` show which keys the image uses.

Assign versions only to interfaces with callers in the build. When the
port changes an interface from WSLg's Weston fork, use the upstream
version plus one and keep that suffix across repository patches. Interfaces
inherited from Forky's Weston keep their upstream keys.
[WSLg RDP header](https://github.com/microsoft/weston-mirror/blob/working/include/libweston/backend-rdp.h)
and [WSLg Xwayland header](https://github.com/microsoft/weston-mirror/blob/working/include/libweston/xwayland-api.h)

## RAIL window API

`weston_rdprail_api_v2` passes move and snap positions as
`weston_coord_global` values. `notify_window_minimized` lets the backend
send the minimize order without waiting for a repaint.
