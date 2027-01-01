# kodi-cec-arc-pulse: TV audio (HDMI ARC) → PulseAudio → USB speakers, plus CEC for Kodi
<!-- todo: deploy the fixed image on rk3588ng (user), then check audio after a TV power-on -->

A daemon that owns the HDMI port's CEC adapter: it does the ARC handshake with the TV, loops the TV's audio to a USB sound card,
and takes over Kodi's CEC duties. Written 2026-12-16. It has no topic ID.

- Code: `le-media-kodi-vdec/kodi-rockchip-deb/kodi-cec-arc-pulse/` (its `README.md` has the env var table).
  - Always commit on `main` there, no feature branches; CI builds after the user pushes.
- Kernel / hardware side: topic [RK18](../../kernel/rk-vendor-arc-not-earc/README.md), not repeated here.
- The old spec is split into the files below. **Where the spec and the finished code differ, the code is right.**

## Resume here

State checked against kodi-rockchip-deb on 2027-01-01:

- Phases 1-4 are done and on `main`: CEC core, PulseAudio loopback, Kodi JSON-RPC, container image.
- Newest commit: `35f77cf` (2026-12-16), the claim watchdog and standby-mute fix; image `trixie-20261216-1607`.
  - **Not verified on the board**, as far as this note records.
- Phase 5 (rk3588ng Kubernetes), as recorded 2026-12-16: committed in kohntarkosz-clusters; deploying is the user's call.
  - The pod ran image `trixie-20261216-1527` on rk3588ng that day; the bump to `-1607` (`1a94e81`) was not deployed.
  - Open: what is deployed now. Not checked on 2027-01-01, that repo is on the user's machine.
- Next (user's call): deploy the fixed image, then check on the board that audio works after a TV power-on.

## Open

- The compose stacks load `module-udev-detect` (repo `pulseaudio/system.pa`), which may grab the ARC card before the daemon does.
  - The spec said to keep udev-detect off that card; the code and compose files don't. Not tested.
- Only RK3588's two HDMI controller addresses are known to port selection.
  - RK3576 would need `KCAP_CEC_DEVICE` + `KCAP_ARC_ALSA_CARD`, or a code change.
- The mute model is a toggle; the fix in `35f77cf` covers the TV's power-on toggle but is untested on the board.
- SYNC STATUS kcontrol reliability and end-to-end latency (lip-sync) were never settled; see [spec.md](spec.md).
- Kodi filling in defaults for a `cec__dev_cecN.xml` that has only `enabled` is unverified: watch the first start.
- Remote keys sent to the Playback address were never tested: the user's TV remote doesn't send them.
- The code's `core.py` docstring still names this note by its old path (`notes/media/kodi-cec-arc-pulse.md`).

## Safety and rules

- **The reComputer (`root@192.168.66.178`) is a production k8s node: ask the user before every write or test on it.**
- **rk3588ng is production: even read-only cluster access needs the user's approval, per action.**
  - Deploying is the user's call.
- **blade3a is OFF-LIMITS for this work** (user, 2026-12-16).
  - This replaces the older test plan and hardware notes that used blade3a.
- **All board tests run on the reComputer** (TX1, `/dev/cec1`, `rockchiphdmi1ar`), with the user's OK before every run or write.
- **Never `devmem` the HDMI/eARC blocks:** it panics the board (SError). Use the debugfs files.
- Never run `cec-follower` next to the daemon, and never broadcast System Audio Mode by hand (endless TV on/off loop).
  - The daemon only answers the TV's `SYSTEM_AUDIO_MODE_REQUEST`; it never broadcasts it on its own. One CEC owner only.
- Only one Audio System can exist on a CEC bus: a leftover `cec-ctl` setup on another device blocks the daemon.
- The daemon is ARC-only. It must never expect eARC.
- **Kodi display sleep / DPMS must be OFF:** ARC lives in the HDMI PHY and dies when the output is switched off.
- More traps for board work: [tv-cec.md](tv-cec.md#pitfalls-already-hit).

## Decisions (user, 2026-12-16)

Goal: an RK3588 board next to the TV, with big speakers on a USB sound card.

- Boards: Mixtile Blade 3 then; a Meko R58X-Pro is a candidate (no schematic, test its ARC wiring later).
- The board runs kodi-rockchip-gbm + PulseAudio (system mode) + sendspin in containers (compose now, Kubernetes too).
  - It is a k8s node, always on, never suspends, always ready to play sendspin audio.
- HDMI is video only. Kodi and sendspin play to PulseAudio → USB speakers.
- The TV's own audio (apps, other inputs such as the Fire TV on HDMI1) comes back over ARC to the same speakers.
- Stereo LPCM only: no Dolby/DTS passthrough, no IEC61937. Announce LPCM 2ch only.

| # | Topic | Decision |
|---|---|---|
| A | CEC ownership | One daemon owns the CEC adapter (Playback + Audio System). Kodi's own CEC is off; the daemon does its duties |
| A+ | Extra duties | TV off after X min of screensaver; TV on and **reliably switched to HDMI3** on Kodi wake; forward TV remote keys |
| B | Board lifecycle | Always on, never suspends. Kodi waking powers on the TV and switches to HDMI3 |
| 1b | Kodi's own audio | Straight to USB. The ARC loopback is muted while the board is the TV's active source (the TV echoes it) |
| C | PulseAudio | kodi-rockchip-deb's container, `--system`, socket `/run/pulse/native`, plus anonymous TCP |
| D | TV-remote volume | Only the ARC loopback stream, not the sink. The Kodi remote changes Kodi's own stream |
| E | Kernel | Automatic ARC with a DT opt-in and an off switch; userspace does only CEC |
| F | Where / language | kodi-rockchip-deb, own Dockerfile; Python via uv; direct CEC ioctls (no libcec); pulsectl; Kodi JSON-RPC |
| G | Name | `kodi-cec-arc-pulse`: image, Dockerfile suffix, compose service, GHA workflow |
| 3 | Standby rule | X configurable; "only when the board is the active source" configurable, default on |
| 4 | Remote keys | Forward now, through the daemon → Kodi JSON-RPC (not the kernel's rc-cec passthrough) |
| 5 | Kodi's CEC off | The user turns it off later; on the cluster, a toggle in the cluster YAML does it ([cluster.md](cluster.md)) |
| 7 | TV power-on | Re-claim ARC. **No** power-off of the USB amp/speakers |
| 8 | Audio format | LPCM 2ch only in the Short Audio Descriptors, then test what the TV sends |
| 6 | Order | Kernel first (done), then the daemon |

- Env var prefix: `KCAP_` (final).
- `--dry-run` = exclusive open, claim both addresses, log what would be sent, transmit nothing.
- ARC source and loopback are loaded only while ARC is up.
- Volume mapping is cubic (PA's own percentages). Volume persists in the host's `/run`; mute is not persisted.
- Kodi's display sleep off, rather than keeping the PHY sideband powered with TMDS off (rejected: too much PHY work).
  - Kodi uses a black screensaver and the daemon turns the TV off. Put this in the README.
- CI builds on push to `main` too, besides weekly and manual.
- rk3588ng: `KCAP_HDMI_PORT=1`, `KCAP_STANDBY_AFTER_SCREENSAVER_MIN=5`, Kodi's own CEC off by default with the daemon.
- The test leftovers on the reComputer stay (list in [boards.md](boards.md)).

## Files

- [`spec.md`](spec.md): what the code does (CEC messages, Kodi, PulseAudio, config) and where it left the spec.
- [`tv-cec.md`](tv-cec.md): the TCL TV's facts and CEC behaviour, pitfalls.
- [`boards.md`](boards.md): boards, HDMI port selection, the reComputer's PulseAudio stack and USB card.
- [`cluster.md`](cluster.md): Kubernetes deployment on rk3588ng.
- [`log.md`](log.md): history, test results.
