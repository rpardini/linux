# TCL TV: facts and CEC behaviour

Observed 2026-12-16 with `cec-ctl -M`, `cec-follower` and the daemon. More in
[RK18's bring-up](../../kernel/rk-vendor-arc-not-earc/bring-up.md).

## The TV

- TCL; EDID "Beyond TV", mfg "XXX"; OSD "Living room TV"; vendor 0x6d746b ("mtk", MediaTek SoC); **CEC 1.4**.
  - No CEC 2.0 `REPORT_FEATURES`: ARC support must be probed by trying.
- Topology then: TV 0.0.0.0 (LA 0); Fire TV Stick 1.0.0.0 (LA 8, vendor 0x000ce7, OSD "Fire TV Stick").
  - The board under test sat on HDMI3, the ARC-marked port, PA 3.0.0.0.
  - blade3a was later moved to HDMI2 (PA 2.0.0.0).
- Settings:
  - Sound output must be **"ARC"**: on "auto" it never sent ARC audio.
  - Output format was "auto" (not PCM); it sent 48 kHz PCM. The user can set it to "PCM".
  - eARC is a separate setting under Inputs. ARC works with it on or off.
  - There is an audio delay / lip-sync setting.
- EDID audio (sink side): LPCM 2ch 32/44.1/48 kHz 16/20/24 bit, AC-3 6ch, E-AC-3 6ch, MAT/TrueHD 8ch.
- Volume overlay: on volume keys it shows "Kodi" (our OSD name) with "+", "-" or a mute icon, **no value**.

## CEC sequences

- TV to standby: mute toggle, `GIVE_AUDIO_STATUS`, `ACTIVE_SOURCE 0.0.0.0`, `REQUEST_ARC_INITIATION`,
  `REQUEST_ARC_TERMINATION` to LA5 about 120 ms later, then `STANDBY` broadcast. HPD drops about 10 s later.
- While in standby it bounces HPD about once a minute.
- Power-on (two HPD cycles):
  - polls LA5; `GIVE_DEVICE_POWER_STATUS` to LA5, repeated while unanswered;
  - `GIVE_OSD_NAME`, `GIVE_DEVICE_VENDOR_ID`, `GIVE_PHYSICAL_ADDR` (the kernel answers these);
  - `SYSTEM_AUDIO_MODE_REQUEST`, `GIVE_SYSTEM_AUDIO_MODE_STATUS`, `REQUEST_SHORT_AUDIO_DESCRIPTOR`,
    **`REQUEST_ARC_INITIATION`**;
  - `ROUTING_CHANGE`, `SET_STREAM_PATH`, `REQUEST_ACTIVE_SOURCE`.
- Start with the TV already on: power query → `INITIATE_ARC` → `REPORT_ARC_INITIATED`, then SAM status, SADs,
  `REQUEST_ARC_INITIATION` again, `SYSTEM_AUDIO_MODE_REQUEST [1.0.0.0]`, `GIVE_AUDIO_STATUS`.
- SADs it asks for: AC-3, AAC LC, DTS, E-AC-3.
- It polls `GIVE_DEVICE_POWER_STATUS` to LA4 and LA5 every 5 s forever, even when answered. Harmless.
- Remote volume keys arrive at LA5 as `USER_CONTROL_PRESSED` 0x41/0x42/0x43 while system audio mode is on.
  - A held key repeats about every 200-500 ms (from the spec).
- The remote sends no keys to playback devices (LA4).
- **Mute pattern:** before standby it mutes; at power-on it asks the audio status and, seeing "muted", mutes again to undo it.
  - If the user had muted before standby, the two toggles would leave it inverted.
- When the TV switches input because of `ACTIVE_SOURCE` while already on, it sends no `SET_STREAM_PATH` / `ROUTING_*`.
  - So all 5 attempts are sent. After a wake from standby it did confirm (attempt 4).
- MediaTek TVs are known to ignore Active Source right after waking.

## Other devices

- Fire TV Stick (LA 8) talks to LA5: `GIVE_SYSTEM_AUDIO_MODE_STATUS`, `GIVE_DEVICE_POWER_STATUS`, `GIVE_OSD_NAME`,
  vendor ID, physical address, CEC version; `FEATURE_ABORT` when unhappy; `ACTIVE_SOURCE` when it becomes active.
  - It also polls LA4 and sends LA5 a `VENDOR_COMMAND` (0x10), which we abort.
- An unregistered device (initiator 15) now and then sends `FEATURE_ABORT` to LA5. Harmless.

## Pitfalls already hit

- **System Audio Mode ping-pong:** `cec-follower -d0 -s` plus a manual `cec-ctl --set-system-audio-mode sys-aud-status=on`
  drove the TV into an endless on/off loop: **184 toggles** in a few minutes, then `arecord` overruns and EIO.
  - With cec-follower killed and only `--initiate-arc`, the capture was clean.
  - Only answer the TV's request; never broadcast SAM on our own; one CEC owner only.
- `cec-follower` started with `timeout 60/900` disappears silently; ARC stops at the next TV event, nobody answers.
- When addresses are set but nothing follows, the kernel sends `FEATURE_ABORT` to `GIVE_DEVICE_POWER_STATUS`.
- A leftover `cec-ctl` audio-system setup re-claims LA5 first and the TV asks that device for ARC.
- `pkill -f <pattern>` inside `ssh host '...'` kills the ssh's own shell (exit 255). Use `pkill -x`, or a pattern that
  can't match itself.
- An ssh without a tty doesn't SIGHUP the remote process: use `ssh -tt` for board runs, or SIGTERM the PID
  (the daemon then releases its addresses).
- **devmem on RK3588 HDMI/eARC registers panics the board** (SError): use the debugfs files.
- ARC needs the TV's sound output set to "ARC".
