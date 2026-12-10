[← Back](README.md#summary)

<a id="rdp-sink-timing"></a>
## 10. PulseAudio RDP sink reports step-jumping ack latency and leaves a 10 s latency range, causing audio stutter

**Root cause.** `module-rdp-sink.c` reported step-jumping RDP `ConfirmBlock` ack latency (`0 us` -> `~70–88 ms` after start or `IDLE`/`SUSPENDED` reset) instead of monotonic render-clock latency, poisoning `pa_smoother_2` for timing-interpolated clients like VLC (Chromium uses `minreq` writes and is unaffected), left the default `500 us`–`10 s` latency range unset, and over-rendered `max_request` per loop.

**Fix.** `patches/pulseaudio/0002-rdp-sink-timing.patch` reports `(int64_t)u->timestamp - (int64_t)now` in `PA_SINK_MESSAGE_GET_LATENCY`, sets `5 ms`–`50 ms` via `pa_sink_set_latency_range()`, clamps `process_render()` requests to remaining latency/`max_request`, and moves `reset_latency()` cleanly into `sink_set_state_in_io_thread()`.

| Issue | Date | Symptom | Confidence |
|---|---|---|---|
| [#607](https://github.com/microsoft/wslg/issues/607) | 2021-12-09 | `sox -q -d -d` audio delayed up to 10 seconds ("only starts once a buffer has reached a certain (much too large) size") | ◐ oldest; default 10 s `max_latency` |
| [#908](https://github.com/microsoft/wslg/issues/908) | 2022-11-28 | **VLC playback is very choppy ("can hear sound every other second or so")** | ● flush/silence cycle from step-jumping latency |
| [#1113](https://github.com/microsoft/wslg/issues/1113) | 2023-09-19 | **VLC MP3 playback alternates "1 second of audio / 1-second blank"** | ● matches 1 s play/silence loop directly |
| [#1257](https://github.com/microsoft/wslg/issues/1257) | 2024-06-17 | **`cvlc sample-15s.mp3` sound stutters continuously** | ● |
| [#1342](https://github.com/microsoft/wslg/issues/1342) | 2025-06-08 | VLC audio lags progressively until silent | ◐ thread also reports Chromium tab-switch lag |
| [#1429](https://github.com/microsoft/wslg/issues/1429) | 2026-03-14 | `RDPSink` underruns and crackling under OpenAL-Soft | ◐ missing latency range / over-rendering; `module-loopback` also involved |

**Representative apps:** VLC (`cvlc`), `sox`. (Pause/resume deadlock/hang issues `#1315`, `#1376`, `#1392`, `#1468`, `#1508` have a separate Weston `audioSem` / socket cause.)
