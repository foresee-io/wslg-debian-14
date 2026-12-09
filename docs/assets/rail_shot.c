#include <inttypes.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <freerdp/client.h>
#include <freerdp/client/channels.h>
#include <freerdp/client/cmdline.h>
#include <freerdp/client/rail.h>
#include <freerdp/client/rdpgfx.h>
#include <freerdp/freerdp.h>
#include <freerdp/gdi/gdi.h>
#include <freerdp/gdi/gfx.h>
#include <freerdp/rail.h>
#include <freerdp/settings.h>
#include <freerdp/window.h>
#include <winpr/synch.h>

#define MAX_WINDOWS 128
#define MAX_ZORDER 128
#ifndef WINDOW_LEVEL_SUPPORTED_EX
#define WINDOW_LEVEL_SUPPORTED_EX 0x00000002
#endif

typedef struct
{
	bool used;
	UINT32 windowId, style, extendedStyle, showState;
	BYTE taskbarButton;
	INT32 x, y;
	UINT32 width, height;
	UINT16 surfaceId;
	bool surfaceMapped;
} ProbeWindow;

typedef struct
{
	rdpClientContext common;
	RdpgfxClientContext* gfx;
	pthread_mutex_t lock;
	ProbeWindow windows[MAX_WINDOWS];
	UINT32 activeWindowId, zorderCount, zorderIds[MAX_ZORDER];
	uint64_t firstVisibleMs;
} ShotContext;

static uint64_t now_ms(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000ULL + (uint64_t)(ts.tv_nsec / 1000000ULL);
}

static ProbeWindow* find_win(ShotContext* s, UINT32 wid, bool create)
{
	int free_idx = -1;
	for (int i = 0; i < MAX_WINDOWS; i++)
	{
		if (s->windows[i].used && s->windows[i].windowId == wid)
			return &s->windows[i];
		if (!s->windows[i].used && free_idx < 0)
			free_idx = i;
	}
	if (create && free_idx >= 0)
	{
		memset(&s->windows[free_idx], 0, sizeof(s->windows[free_idx]));
		s->windows[free_idx].used = true;
		s->windows[free_idx].windowId = wid;
		return &s->windows[free_idx];
	}
	return NULL;
}

static BOOL on_win_state(rdpContext* ctx, const WINDOW_ORDER_INFO* oi, const WINDOW_STATE_ORDER* ws)
{
	ShotContext* s = (ShotContext*)ctx;
	UINT32 f = oi->fieldFlags;
	pthread_mutex_lock(&s->lock);
	ProbeWindow* w = find_win(s, oi->windowId, true);
	if (w)
	{
		if (f & WINDOW_ORDER_FIELD_STYLE) { w->style = ws->style; w->extendedStyle = ws->extendedStyle; }
		if (f & WINDOW_ORDER_FIELD_SHOW) w->showState = ws->showState;
		if (f & WINDOW_ORDER_FIELD_TASKBAR_BUTTON) w->taskbarButton = ws->TaskbarButton;
		if (f & WINDOW_ORDER_FIELD_WND_OFFSET) { w->x = ws->windowOffsetX; w->y = ws->windowOffsetY; }
		if (f & WINDOW_ORDER_FIELD_WND_SIZE) { w->width = ws->windowWidth; w->height = ws->windowHeight; }
		printf("Window id=0x%x style=0x%08x exStyle=0x%08x show=%u taskbar=%u pos=(%d,%d) size=%ux%u\n",
		       w->windowId, w->style, w->extendedStyle, w->showState, w->taskbarButton, w->x, w->y, w->width, w->height);
		fflush(stdout);
	}
	pthread_mutex_unlock(&s->lock);
	return TRUE;
}

static BOOL on_win_delete(rdpContext* ctx, const WINDOW_ORDER_INFO* oi)
{
	ShotContext* s = (ShotContext*)ctx;
	pthread_mutex_lock(&s->lock);
	ProbeWindow* w = find_win(s, oi->windowId, false);
	if (w) w->used = false;
	pthread_mutex_unlock(&s->lock);
	return TRUE;
}

static BOOL on_monitored_desktop(rdpContext* ctx, const WINDOW_ORDER_INFO* oi, const MONITORED_DESKTOP_ORDER* md)
{
	ShotContext* s = (ShotContext*)ctx;
	pthread_mutex_lock(&s->lock);
	if (oi->fieldFlags & WINDOW_ORDER_FIELD_DESKTOP_ACTIVE_WND)
		s->activeWindowId = md->activeWindowId;
	if (oi->fieldFlags & WINDOW_ORDER_FIELD_DESKTOP_ZORDER)
	{
		s->zorderCount = md->numWindowIds < MAX_ZORDER ? md->numWindowIds : MAX_ZORDER;
		for (UINT32 i = 0; i < s->zorderCount; i++)
			s->zorderIds[i] = md->windowIds[i];
	}
	printf("MonitoredDesktop activeWindowId=0x%x zorder=[", s->activeWindowId);
	for (UINT32 i = 0; i < s->zorderCount; i++)
		printf("%s0x%x", i ? "," : "", s->zorderIds[i]);
	printf("]\n");
	fflush(stdout);
	pthread_mutex_unlock(&s->lock);
	return TRUE;
}

static BOOL noop_icon(rdpContext* c, const WINDOW_ORDER_INFO* o, const WINDOW_ICON_ORDER* x) { (void)c; (void)o; (void)x; return TRUE; }
static BOOL noop_cicon(rdpContext* c, const WINDOW_ORDER_INFO* o, const WINDOW_CACHED_ICON_ORDER* x) { (void)c; (void)o; (void)x; return TRUE; }
static BOOL noop_ni(rdpContext* c, const WINDOW_ORDER_INFO* o, const NOTIFY_ICON_STATE_ORDER* x) { (void)c; (void)o; (void)x; return TRUE; }
static BOOL noop_oid(rdpContext* c, const WINDOW_ORDER_INFO* o) { (void)c; (void)o; return TRUE; }

static UINT on_map_window(RdpgfxClientContext* gfx, UINT16 surfaceID, UINT64 windowID)
{
	rdpGdi* gdi = (rdpGdi*)gfx->custom;
	ShotContext* s = (ShotContext*)gdi->context;
	pthread_mutex_lock(&s->lock);
	ProbeWindow* w = find_win(s, (UINT32)windowID, false);
	if (w)
	{
		w->surfaceId = surfaceID;
		w->surfaceMapped = true;
		if (!s->firstVisibleMs && w->width > 0 && w->height > 0)
			s->firstVisibleMs = now_ms();
	}
	pthread_mutex_unlock(&s->lock);
	return CHANNEL_RC_OK;
}

static UINT on_unmap_window(RdpgfxClientContext* gfx, UINT64 windowID)
{
	rdpGdi* gdi = (rdpGdi*)gfx->custom;
	ShotContext* s = (ShotContext*)gdi->context;
	pthread_mutex_lock(&s->lock);
	ProbeWindow* w = find_win(s, (UINT32)windowID, false);
	if (w) w->surfaceMapped = false;
	pthread_mutex_unlock(&s->lock);
	return CHANNEL_RC_OK;
}

static UINT on_update_area(RdpgfxClientContext* g, UINT16 id, UINT32 n, const RECTANGLE_16* r)
{
	(void)g; (void)id; (void)n; (void)r;
	return CHANNEL_RC_OK;
}

static void on_chan_conn(void* ctx, const ChannelConnectedEventArgs* e)
{
	ShotContext* s = (ShotContext*)ctx;
	if (strcmp(e->name, RDPGFX_DVC_CHANNEL_NAME) == 0)
	{
		s->gfx = (RdpgfxClientContext*)e->pInterface;
		gdi_graphics_pipeline_init_ex(s->common.context.gdi, s->gfx, on_map_window, on_unmap_window, on_update_area);
	}
	else if (strcmp(e->name, RAIL_SVC_CHANNEL_NAME) != 0)
	{
		freerdp_client_OnChannelConnectedEventHandler(&s->common, e);
	}
}

static void on_chan_disc(void* ctx, const ChannelDisconnectedEventArgs* e)
{
	ShotContext* s = (ShotContext*)ctx;
	if (strcmp(e->name, RDPGFX_DVC_CHANNEL_NAME) == 0)
	{
		gdi_graphics_pipeline_uninit(s->common.context.gdi, (RdpgfxClientContext*)e->pInterface);
		s->gfx = NULL;
	}
	else if (strcmp(e->name, RAIL_SVC_CHANNEL_NAME) != 0)
	{
		freerdp_client_OnChannelDisconnectedEventHandler(&s->common, e);
	}
}

static BOOL pre_connect(freerdp* inst)
{
	rdpSettings* st = inst->context->settings;
	if (!freerdp_settings_set_bool(st, FreeRDP_RemoteApplicationMode, TRUE) ||
	    !freerdp_settings_set_bool(st, FreeRDP_HiDefRemoteApp, TRUE) ||
	    !freerdp_settings_set_bool(st, FreeRDP_SupportGraphicsPipeline, TRUE) ||
	    !freerdp_settings_set_bool(st, FreeRDP_SupportMonitorLayoutPdu, TRUE) ||
	    !freerdp_settings_set_bool(st, FreeRDP_AllowUnanouncedOrdersFromServer, TRUE) ||
	    !freerdp_settings_set_uint32(st, FreeRDP_RemoteWndSupportLevel, WINDOW_LEVEL_SUPPORTED_EX) ||
	    !freerdp_settings_set_uint32(st, FreeRDP_RemoteAppFeatureFlags,
	        TS_RAIL_CLIENTSTATUS_ALLOWLOCALMOVESIZE | TS_RAIL_CLIENTSTATUS_ZORDER_SYNC) ||
	    !freerdp_settings_set_uint32(st, FreeRDP_RemoteApplicationSupportMask,
	        RAIL_LEVEL_SUPPORTED | RAIL_LEVEL_HANDSHAKE_EX_SUPPORTED))
		return FALSE;
	PubSub_SubscribeChannelConnected(inst->context->pubSub, on_chan_conn);
	PubSub_SubscribeChannelDisconnected(inst->context->pubSub, on_chan_disc);
	return TRUE;
}

static BOOL post_connect(freerdp* inst)
{
	if (!gdi_init(inst, PIXEL_FORMAT_BGRA32))
		return FALSE;
	freerdp_settings_set_bool(inst->context->settings, FreeRDP_AllowUnanouncedOrdersFromServer, TRUE);
	freerdp_settings_set_uint32(inst->context->settings, FreeRDP_RemoteWndSupportLevel, WINDOW_LEVEL_SUPPORTED_EX);
	rdpWindowUpdate* wu = inst->context->update->window;
	wu->WindowCreate = on_win_state;
	wu->WindowUpdate = on_win_state;
	wu->WindowDelete = on_win_delete;
	wu->WindowIcon = noop_icon;
	wu->WindowCachedIcon = noop_cicon;
	wu->NotifyIconCreate = noop_ni;
	wu->NotifyIconUpdate = noop_ni;
	wu->NotifyIconDelete = noop_oid;
	wu->MonitoredDesktop = on_monitored_desktop;
	wu->NonMonitoredDesktop = noop_oid;
	return TRUE;
}

static void post_disconnect(freerdp* inst)
{
	if (!inst || !inst->context) return;
	PubSub_UnsubscribeChannelConnected(inst->context->pubSub, on_chan_conn);
	PubSub_UnsubscribeChannelDisconnected(inst->context->pubSub, on_chan_disc);
	gdi_free(inst);
}

static BOOL client_new(freerdp* inst, rdpContext* ctx)
{
	pthread_mutex_init(&((ShotContext*)ctx)->lock, NULL);
	inst->PreConnect = pre_connect;
	inst->PostConnect = post_connect;
	inst->PostDisconnect = post_disconnect;
	return TRUE;
}

static void client_free(freerdp* inst, rdpContext* ctx) { (void)inst; pthread_mutex_destroy(&((ShotContext*)ctx)->lock); }
static int client_start(rdpContext* ctx) { (void)ctx; return 0; }
static int client_stop(rdpContext* ctx) { (void)ctx; return 0; }

static void dump_ppm(ShotContext* s, const char* path)
{
	const int W = 1920, H = 1080;
	uint8_t* canvas = malloc((size_t)W * H * 3);
	for (int i = 0; i < W * H; i++) { canvas[i * 3] = 30; canvas[i * 3 + 1] = 30; canvas[i * 3 + 2] = 46; }
	if (s->gfx)
	{
		EnterCriticalSection(&s->gfx->mux);
		pthread_mutex_lock(&s->lock);
		for (int zi = (int)s->zorderCount - 1; zi >= 0; zi--)
		{
			ProbeWindow* w = find_win(s, s->zorderIds[zi], false);
			if (!w || !w->surfaceMapped || w->showState == WINDOW_HIDE || w->showState == WINDOW_SHOW_MINIMIZED)
				continue;
			gdiGfxSurface* g = (gdiGfxSurface*)s->gfx->GetSurfaceData(s->gfx, w->surfaceId);
			if (!g || !g->data) continue;
			for (UINT32 sy = 0; sy < g->mappedHeight && sy < g->height; sy++)
			{
				int dy = w->y + (int)sy;
				if (dy < 0 || dy >= H) continue;
				const uint8_t* row = g->data + (size_t)sy * g->scanline;
				for (UINT32 sx = 0; sx < g->mappedWidth && sx < g->width; sx++)
				{
					int dx = w->x + (int)sx;
					if (dx < 0 || dx >= W) continue;
					uint8_t b = row[sx * 4], gr = row[sx * 4 + 1], r = row[sx * 4 + 2], a = row[sx * 4 + 3];
					uint8_t* dst = &canvas[((size_t)dy * W + dx) * 3];
					if (a == 255) { dst[0] = r; dst[1] = gr; dst[2] = b; }
					else if (a > 0)
					{
						uint32_t inv = 255 - a;
						dst[0] = (uint8_t)((r * a + dst[0] * inv) / 255);
						dst[1] = (uint8_t)((gr * a + dst[1] * inv) / 255);
						dst[2] = (uint8_t)((b * a + dst[2] * inv) / 255);
					}
				}
			}
		}
		pthread_mutex_unlock(&s->lock);
		LeaveCriticalSection(&s->gfx->mux);
	}
	FILE* f = fopen(path, "wb");
	if (f) { fprintf(f, "P6\n%d %d\n255\n", W, H); fwrite(canvas, 1, (size_t)W * H * 3, f); fclose(f); }
	free(canvas);
}

int main(int argc, char* argv[])
{
	if (argc < 2) { fprintf(stderr, "Usage: %s <out.ppm> [freerdp args...]\n", argv[0]); return 2; }
	const char* out_ppm = argv[1];
	RDP_CLIENT_ENTRY_POINTS entry = {
		.Version = RDP_CLIENT_INTERFACE_VERSION, .Size = sizeof(RDP_CLIENT_ENTRY_POINTS_V1),
		.ContextSize = sizeof(ShotContext), .ClientNew = client_new, .ClientFree = client_free,
		.ClientStart = client_start, .ClientStop = client_stop,
	};
	rdpContext* ctx = freerdp_client_context_new(&entry);
	if (!ctx) return 1;
	int st = freerdp_client_settings_parse_command_line(ctx->settings, argc - 1, argv + 1, FALSE);
	if (st || freerdp_client_start(ctx) != 0 || !freerdp_connect(ctx->instance))
		return 1;

	ShotContext* s = (ShotContext*)ctx;
	uint64_t start_ms = now_ms();
	while (!freerdp_shall_disconnect_context(ctx))
	{
		HANDLE handles[MAXIMUM_WAIT_OBJECTS] = { 0 };
		DWORD n = freerdp_get_event_handles(ctx, handles, ARRAYSIZE(handles));
		if (n == 0 || WaitForMultipleObjects(n, handles, FALSE, 250) == WAIT_FAILED || !freerdp_check_event_handles(ctx))
			break;
		uint64_t t = now_ms();
		if ((s->firstVisibleMs && t - s->firstVisibleMs >= 1500) || (t - start_ms >= 10000))
			break;
	}
	dump_ppm(s, out_ppm);
	freerdp_disconnect(ctx->instance);
	freerdp_client_stop(ctx);
	freerdp_client_context_free(ctx);
	return 0;
}
