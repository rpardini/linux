# kodi-cec-arc-pulse: what the daemon does

Read against the code at kodi-rockchip-deb `35f77cf` on 2027-01-01. The spec of 2026-12-16 was written before the code:
where they differ, the code is right (see "Where the code left the spec").

## Architecture

```
TV (LA0) ── CEC ──► /dev/cecN ◄── kodi-cec-arc-pulse (Playback LA4 + Audio System LA5)
TV ── ARC (pin 14/19) ──► HDPTX sideband ──► SPDIF_RXn ──► ALSA "rockchip-hdmiN-arc" (S24_LE)
PulseAudio (system, /run/pulse/native): alsa source tv_arc ──► module-loopback ("TV ARC") ──► USB sink ◄── Kodi, sendspin
daemon ── pulsectl ──► loads the source + loopback; volume/mute of that sink-input only
daemon ── JSON-RPC TCP :9090 ──► Kodi (screensaver/wake notifications in, Input.* out)
```

- Python asyncio. A reader thread polls the CEC fd; transmits and pulsectl calls each run in one worker thread.
- Modules (`src/kodi_cec_arc_pulse/`): `cec_uapi.py` (ctypes structs and ioctls), `cec_adapter.py`, `cec_msgs.py`,
  `core.py` (follower, ARC, System Audio), `claimwatch.py`, `portsel.py`, `audio.py`, `pulse.py`, `kodi.py`, `duties.py`.
- Tests need no hardware: `uv run --python 3.13 --group dev pytest`.

## What it relies on from the kernel (vendor 6.1, RK18)

The commits and the opt-in are in [RK18](../../kernel/rk-vendor-arc-not-earc/README.md).

- ALSA card `rockchip-hdmiN-arc`, id `rockchiphdmiNar` (cut to 15 chars). Use the id, card index numbers vary.
- Capture only, 2 ch, `S24_LE` only (24 bit right-justified in 32; the upper byte is 0, not sign-extended; ALSA/PA don't care).
  - RK3588 SPDIF_RX0 IP version `0x00000100`, logged with dev_dbg. 8000-192000 Hz advertised; the TV sent 48000.
  - Before the S24_LE fix (`d07f21ba5446a`), S16/S32 captures were garbage or quiet.
- Controls, all `iface=PCM` (`amixer -c rockchiphdmi0ar cget iface=PCM,name='RK SPDIFRX SYNC STATUS'`):
  - `RK SPDIFRX SYNC STATUS` (0/1), `SAMPLE RATE` (2 values), `SAMPLE WIDTH`, `LINER PCM` (1 = LPCM, 0 = compressed)
  - `DEBOUNCE TIME` and `USYNC THRESHOLD CNT` (MIXER)
- **Open: SYNC STATUS seems unreliable or cached while no capture runs.** It read 1 while captures failed with EIO, and 0
  during the CEC ping-pong. Don't use it as the only "signal present" indicator without re-testing.
- No signal, two cases seen:
  - ARC not (or no longer) initiated by the TV: reads fail with `EIO` after a timeout and the stream stops.
  - ARC initiated but nothing playing: SYNC STATUS 0, yet `arecord` returned all zeros for the full 5 s, no EIO.
- The vendor `rockchip_spdifrx` driver has its own FS-change / xrun logic. If xruns show up in long runs, cherry-pick from 6.12:
  - `60a01eeeaa68b` (cdr count/fifo), `8fc8392266a99` (spurious xrun kcontrol), `581a6f3ec5ddf` (timers → delayed works)
  - also `cdb007ff0ceeb`, `d75d18f67bb53`, `70d3a43455810`
- The PHY sideband and GRF route come up on every HDMI enable; there is no `ARC: active` / `ARC: off` kernel line.
- The kernel does no CEC. Off switch `rockchipdrm.hdmi_arc` (default Y); the daemon doesn't need it.
- PHY debugging goes through `/sys/kernel/debug/dri/0/hdmi<N>/phy` (`arc`, `sboff`), never `devmem`.

## CEC

- uAPI only, no libcec: `include/uapi/linux/cec.h`, `cec-funcs.h`, `Documentation/userspace-api/media/cec/`.
- Mode: exclusive initiator + exclusive follower (not passthru). Kodi's libcec then fails with EBUSY.
  - The kernel core still answers `GET_CEC_VERSION`, `GIVE_PHYSICAL_ADDR`, `GIVE_DEVICE_VENDOR_ID`, `GIVE_OSD_NAME`,
    `GIVE_FEATURES`, `ABORT`.
  - It does **not** answer `GIVE_DEVICE_POWER_STATUS`: the daemon must (the TV repeats it until someone does).
- Claim: clears the adapter's old configuration, then one `CEC_ADAP_S_LOG_ADDRS` with Playback and/or Audio System.
  - CEC 2.0 by default, "Source Supports ARC Rx" on the audio system, no `ALLOW_RC_PASSTHRU`.
- A PA of `f.f.f.f` (HPD low; the TV cycles HPD at standby and power-on) unconfigures; the kernel re-claims on the next PA.
- Claim watchdog: a valid PA with a wanted address missing → re-claim after 3 s, then 10 s, 30 s, every 60 s; 60 s self-check.
  - The kernel core gives up for good when a claim poll times out (`cec_config_thread_func()` → `cec_config_log_addr()`
    -EINTR → unconfigure). A partial claim (LA5 held elsewhere) is logged as an error.
- At (re)configuration: ask the TV's power status and the active source; send `INITIATE_ARC` if the TV is on.
  - No `CEC_TRANSMIT` reply-wait there: it held the transmit thread and delayed other answers by up to 2 s.

| Message | What the daemon does |
|---|---|
| `GIVE_DEVICE_POWER_STATUS` 0x8f | reports "on", always |
| `REQUEST_ARC_INITIATION` 0xc3 (to LA5) | `INITIATE_ARC` 0xc0; this is the re-claim at TV power-on |
| `REQUEST_ARC_TERMINATION` 0xc4 | `TERMINATE_ARC` 0xc5 |
| `REPORT_ARC_INITIATED` 0xc1 / `TERMINATED` 0xc2 | state, which drives the loopback |
| `SYSTEM_AUDIO_MODE_REQUEST` 0x70 | broadcasts `SET_SYSTEM_AUDIO_MODE` 0x72: on with a PA operand, off without |
| `SET_SYSTEM_AUDIO_MODE` from others | warns: a second audio system? |
| `GIVE_SYSTEM_AUDIO_MODE_STATUS` 0x7d | `SYSTEM_AUDIO_MODE_STATUS` 0x7e |
| `REQUEST_SHORT_AUDIO_DESCRIPTOR` 0xa4 | LPCM 2ch SAD (0xa3) if LPCM is asked, else `FEATURE_ABORT` invalid operand |
| `GIVE_AUDIO_STATUS` 0x71 | `REPORT_AUDIO_STATUS` 0x7a (bit 7 mute, 6-0 volume) |
| `USER_CONTROL_PRESSED` 0x44 to LA5 | volume up 0x41, down 0x42, mute 0x43, functions 0x65/0x66; then reports status |
| `USER_CONTROL_PRESSED` to LA4 | key → Kodi |
| `ACTIVE_SOURCE` 0x82, `ROUTING_CHANGE` 0x80, `ROUTING_INFORMATION` 0x81 | track the active path; mute if it is ours |
| `SET_STREAM_PATH` 0x86 | same; if it names our PA, answers `ACTIVE_SOURCE` |
| `REQUEST_ACTIVE_SOURCE` 0x85 | `ACTIVE_SOURCE` only if we are active |
| `STANDBY` 0x36 | notes TV standby; **the board never suspends** |
| `GIVE_DECK_STATUS` 0x1a, `MENU_REQUEST` 0x8d (to LA4) | deck status from Kodi's player; menu activated |
| `REPORT_POWER_STATUS` 0x90 from the TV | TV power state |
| anything else directed to us | `FEATURE_ABORT` unrecognized opcode; never for broadcasts or replies |

- SAD for LPCM 2ch: `0x09 0x07 0x07` (format 1 + 2 ch; 32/44.1/48 kHz; 16/20/24 bit).
- A request for ARC or system audio from a TV believed to be in standby marks it on.
- Mute: at TV standby → on, the daemon clears the mute and ignores the TV's mute toggles for 10 s (user's choice).
- 6 or more System Audio Mode changes within 60 s are logged as a likely ping-pong.

## Kodi

- Raw JSON-RPC TCP :9090, reconnecting forever; needs "Allow remote control from applications" on
  (`services.esenabled` / `services.esallinterfaces`). The test boards' webserver is user `kodi` / password `kodi`; :9090 needs no auth.
- Wake (`GUI.OnScreensaverDeactivated`, `GUI.OnDPMSDeactivated`, `System.OnWake`, or Kodi coming back after a lost connection):
  - if the TV isn't on: `IMAGE_VIEW_ON`, poll its power status up to `KCAP_TV_POWERON_TIMEOUT_S`;
  - then `ACTIVE_SOURCE` with our PA, up to `KCAP_ACTIVE_SOURCE_RETRIES`, until the TV sends a routing message naming us.
  - The daemon's own first connection doesn't wake the TV.
- Standby: screensaver/DPMS on (also if already on at connect) starts the timer; wake or Kodi going away cancels it.
  - `STANDBY` is **directed to LA0**, not broadcast: a broadcast would also put the Fire TV etc. to sleep.
  - Skipped if the TV is already in standby, or (default) shows another source.
- Keys: `Input.ButtonEvent` on the `R1` keymap, following Kodi's `PeripheralCecAdapter.cpp` `PushCecKeypress()`.
  Power and volume keys are not forwarded.
- Deck status follows `Player.On*` notifications.
- References in `le-media-kodi-vdec/kodi/` (branch `mediatek-piers`): `xbmc/peripherals/devices/PeripheralCecAdapter.cpp`,
  `xbmc/interfaces/json-rpc/schema/` (`methods.json`, `notifications.json`), `system/peripherals.xml`.
  - Upstream `59646a1c62` and `29b7205ae2` show how Kodi treats an amp; irrelevant once Kodi's CEC is off.
- For CEC replies compare `utils/cec-follower/cec-processing.cpp` in v4l-utils.

### Kodi's own CEC must be off

- Settings > System > Input > Peripherals > CEC adapter > Enabled. Stored in `userdata/peripheral_data/cec__dev_cec<N>.xml`.
- Kodi registered only one adapter on the reComputer (`/dev/cec0`, TX0, no sink), with ~27 settings, among them
  `device_type` 36051, `cec_hdmi_port` 3, `physical_address` 3000, `wake_devices` 36037, `standby_devices` 231,
  `cec_standby_screensaver` 0, `cec_wake_screensaver` 1. Also `standby_pc_on_tv_standby`: the box must never suspend.
- Which adapter Kodi picks depends on the board, so every `/dev/cec<N>` needs the setting.

## PulseAudio

- The daemon loads, only while ARC is up:
  - `module-alsa-source device=hw:CARD=<card>,DEV=0 source_name=tv_arc format=s24-32le rate=48000 channels=2 tsched=yes`
  - `module-loopback source=tv_arc sink=<sink> latency_msec=60 source_dont_move=true sink_dont_move=true`
- Load is 1 s after `REPORT_ARC_INITIATED`; unload on ARC termination, TV standby or HPD loss.
- A 30 s check reconnects and re-loads after a PulseAudio restart; stale modules from an earlier run are unloaded.
- Volume and mute touch only that sink-input. Mute = TV-remote mute, or we are the active source.
- `sink-input` volumes are not restored by PA here, so the daemon saves the volume in `/run/kodi-cec-arc-pulse/state.json`.
- The ARC clock is the TV's, the sink's is the board's: `module-loopback`'s adaptive resampling is required (keep `adjust_time`).
- Open: real end-to-end delay. The TV's audio delay setting delays audio only, so keep loopback latency low.

## Configuration

The current table of `KCAP_*` variables is in the code's `README.md`; defaults live in `config.py`.

## Packaging

- `Dockerfile.kodi-cec-arc-pulse`: `debian:trixie`, libpulse0, pactl, arecord/amixer, cec-ctl; uv CPython 3.13; tests run in the build.
- `.github/workflows/kodi-cec-arc-pulse-latest.yml`: `<distro>-latest` and `<distro>-YYYYMMDD-HHMM` tags (trixie, forky);
  weekly (Tue 00:55), manual, and on push to `main` for the daemon's files (user's choice).
- Image `ghcr.io/armsurvivors/kodi-rockchip-deb/kodi-cec-arc-pulse` (public).
- Compose: service `kodi-cec-arc-pulse` in both pulse stacks (`/dev`, `run-pulse:/run/pulse`, `/run/kodi-cec-arc-pulse`).

## Where the code left the spec

- `KCAP_ARC_SOURCE` became `KCAP_ARC_SOURCE_NAME` (PA name only; the ALSA device comes from the card). `KCAP_SINK` is a name, no regex.
- Added: `KCAP_ENABLE_PULSE`, `KCAP_LOOPBACK_DELAY_MS`, `KCAP_STATE_FILE`, `KCAP_ENABLE_KODI`, `KCAP_WAKE_TV_ON_KODI_START`,
  `KCAP_INITIATE_ARC_ON_START`.
- The spec's `/dev/cec0` is now the selected port's `/dev/cecN`.
- No `TEXT_VIEW_ON` and no `REQUEST_ACTIVE_SOURCE` check after `ACTIVE_SOURCE`: the code waits for the TV's routing message.
- `SET_STREAM_PATH` naming us does not wake Kodi.
- The udev-detect alternative for the ARC source was dropped: the daemon loads `module-alsa-source` itself.
- Added: the claim watchdog and the mute handling after TV power-on.

## Test plan (from the spec)

The blade3a steps are void (off-limits); the reComputer is the only test board, and every run needs the user's OK.

1. CEC core alone (no PA, no Kodi), after stopping any `cec-follower` / `cec-ctl -M`.
   - `cec-ctl -d<N>` from another shell may read the claimed addresses.
   - TV standby → on: power status, System Audio Mode, SAD, ARC initiation must all be answered.
   - `arecord -D hw:CARD=rockchiphdmi1ar -f S24_LE -r 48000 -c 2 -d 5 x.wav`: no xruns (xruns mean a CEC loop).
   - Count `SET_SYSTEM_AUDIO_MODE` per minute: about 0 in steady state.
2. PulseAudio: loopback to the USB sink; TV remote volume moves it and the TV shows the overlay.
3. Kodi: standby after X min; wake from TV off and from another input; remote keys; muted while Kodi is on screen.
4. Long run (not done as far as recorded): hours of YouTube; check xruns and drift.
