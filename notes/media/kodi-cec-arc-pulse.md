# kodi-cec-arc-pulse: TV audio (HDMI ARC) → PulseAudio → USB speakers, plus CEC for Kodi

Design notes for continuing later. Written 2026-12-16, after the vendor-kernel ARC work on blade3a.
This file is the spec; the code lives in `kodi-rockchip-deb/kodi-cec-arc-pulse/` (since 2026-12-16).

- **Kernel / hardware side:** `notes/kernel/rk-vendor-arc-not-earc/` (topic RK18). It covers research, TRM register facts, debug history, and the "Automatic ARC in the vendor kernel" / "Product goal and design" sections.
- **kodi-rockchip-deb repo:** `le-media-kodi-vdec/kodi-rockchip-deb/`. Always commit on `main` there, no feature branches; CI builds after the user pushes.
- **Media project notes:** `notes/media/`.

## Resume here

- **State (checked against kodi-rockchip-deb on 2027-01-01):**
  - Phases 1-4 are done: CEC core, PulseAudio loopback, Kodi JSON-RPC, container image. All of it is on `main`.
    - Ignore "not pushed" in the 2026-12-16 entries below: it's outdated.
  - Newest commit: `35f77cf` (2026-12-16), the claim watchdog and standby-mute fix; image `trixie-20261216-1607`.
    - **Not verified on the board**, as far as this note records.
  - Phase 5 (rk3588ng Kubernetes): committed in kohntarkosz-clusters, deploying is the user's call.
    - Not checked on 2027-01-01: that repo is on the user's machine.
- **State before the daemon was written (2026-12-16, end of the ARC session):**
  - **Kernel:** done; history consolidated locally on 2026-12-16 into 6 commits (see the table; branch `nyanmisaka-rk-6.1-rkr7.2-fixes`, backup `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216` = old HEAD `29e11d407bdf4`). Legacy ARC comes up automatically (PHY sideband + GRF route); eARC is dropped for good.
  - **Boards proven:** blade3a (TX0, `/dev/cec0`, `rockchiphdmi0ar`) and the reComputer RK3588 (TX1, `/dev/cec1`, `rockchiphdmi1ar`; its TX0 has no EDID).
  - **CEC handshake:** proven by hand with cec-ctl.
  - **PulseAudio loopback:** proven by hand on the reComputer's k8s pulse pod, about 58 ms, user heard it.
  - The sections from "Goal" on are the spec written then. Decisions are confirmed by the user unless marked **OPEN**.
- **Implementation (2026-12-16, session "arc-pulse-cec-daemon-implementation"):**
  - Phase 1 (CEC core) written: `kodi-rockchip-deb/kodi-cec-arc-pulse/` (`src/kodi_cec_arc_pulse/`: `cec_uapi.py` ctypes structs + ioctls, `cec_adapter.py`, `cec_msgs.py`, `core.py` follower/ARC/SAM logic, `portsel.py`, `config.py`, `main.py`). Stdlib only. 37 pytest tests (`uv run --python 3.13 --group dev pytest`).
  - Struct sizes / ioctl numbers checked against the kernel header with a C program: cec_msg 56, cec_log_addrs 92, cec_caps 76, cec_event 80.
  - **Dry run on the reComputer (2026-12-16 15:51, user's OK; log `runs/kcap-recomputer-dryrun-20261216-155128.log`):**
    - Auto-selection picked `/dev/cec1` (TX1, PA 3.0.0.0), cec0 untouched (PA f.f.f.f). Claimed LA4 + LA5.
    - The TV polls `GIVE_DEVICE_POWER_STATUS` to both LA4 and LA5 every 5 s until answered. The Fire TV (LA8) also polls LA4 and sends LA5 a `VENDOR_COMMAND` (0x10), which we abort.
    - TV standby: `ACTIVE_SOURCE 0.0.0.0`, `REQUEST_ARC_INITIATION`, then `REQUEST_ARC_TERMINATION` 120 ms later, then `STANDBY`. HPD dropped ~10 s later (PA f.f.f.f), and came back on TV power-on.
    - **On re-claim we only got LA4: LA5 was taken by blade3a** (PA 2.0.0.0, TV HDMI2): its `/dev/cec0` still holds the Audio System config from the manual cec-ctl test, and it re-claimed LA5 first. The TV then asks blade3a for ARC. **Only one Audio System can exist on a CEC bus (LA5 is its only address).**
    - Fix in the daemon: detect a partial claim, log an error, re-claim every 60 s.
    - Gotcha: an ssh without a tty doesn't SIGHUP the remote process; use `ssh -tt` for board runs (or SIGTERM the PID: the daemon then releases its LAs, checked).
  - blade3a's leftover config cleared with `cec-ctl -d0 --clear` (user's OK for exactly that command, 2026-12-16 15:54).
  - **Real run on the reComputer, PHASE 1 DONE (2026-12-16 15:54-15:58; logs `runs/kcap-recomputer-real-20261216-155425.log` and `-155845.log`):**
    - Start with the TV on: power query → `INITIATE_ARC` → `REPORT_ARC_INITIATED`. The TV then asks SAM status, SADs (AC-3/AAC/DTS/E-AC-3 → we abort), `REQUEST_ARC_INITIATION` (answered again), `SYSTEM_AUDIO_MODE_REQUEST [1.0.0.0]` → we broadcast SAM on, `GIVE_AUDIO_STATUS`.
    - TV standby → on (once): standby = `mute` UCP, `ACTIVE_SOURCE 0.0.0.0`, `REQUEST_ARC_INITIATION`, `REQUEST_ARC_TERMINATION`, `STANDBY`; two HPD cycles; power-on = full handshake again, **ARC re-initiated, SAM on**.
    - **4 `SET_SYSTEM_AUDIO_MODE` broadcasts in 4 min, all "on", each answering a TV request: no ping-pong.**
    - `arecord` 5 s S24_LE from `rockchiphdmi1ar` before and after the TV cycle: complete, sync 1, 48 kHz, peak 0.62/0.67 FS.
    - **TV remote volume keys arrive at LA5**: `USER_CONTROL_PRESSED` 0x41/0x42/0x43 + RELEASED; we report the volume each time.
    - **The TV toggles mute (0x43) right before standby and again after power-on.** The toggle model follows it (muted while off, unmuted after). Phase 2: user-mute is TV-driven; don't persist it as sticky.
    - The TV polls `GIVE_DEVICE_POWER_STATUS` to LA4 and LA5 every 5 s forever, even when answered (MediaTek keepalive?). Harmless.
    - Fixed after the first run: the startup power query used a CEC_TRANSMIT reply-wait, which held the single tx thread and delayed other answers by up to 2 s. Now the reply comes through the rx path (an event, 1.5 s timeout). Right after a claim the bus is busy (kernel announcements + Fire TV), so the first transmits still take ~0.3-1 s; steady state ~90 ms per reply.
    - Committed on kodi-rockchip-deb `main`: 856ddd7 (not pushed).
    - The daemon was left running on the reComputer from `/root/kcap-test` (tmux window `kcap-recomputer-real` here) until the user says otherwise.
- **New decisions (user, 2026-12-16):**
  - **blade3a is OFF-LIMITS** for this work (it was also moved to TV HDMI2: PA 2.0.0.0 now). **All board tests run on the reComputer** (`root@192.168.66.178`, TX1, `/dev/cec1`, `rockchiphdmi1ar`, host Python 3.13.5, cec-ctl installed), with the user's OK before every run or write.
  - `--dry-run` = exclusive open + claim LA4/LA5 (the kernel core still answers OSD name/PA/vendor/version), log every message and what would be sent, transmit nothing.
  - Remote keys: **daemon → Kodi JSON-RPC** (option 1). No `ALLOW_RC_PASSTHRU`.
  - Env prefix: **`KCAP_`** (final).
- **TV volume overlay (user, 2026-12-16):** on volume keys the TV shows an overlay "Kodi" (our OSD name) with "+", "-" or a mute icon, **no value**.
- **Phase 2 decisions (user, 2026-12-16):**
  - ARC source + loopback are loaded **only while ARC is up**: after `REPORT_ARC_INITIATED` (+ a short delay), unloaded on ARC termination / TV standby / HPD loss.
  - Volume mapping **cubic** (PA's own percentages, like pavucontrol: pulsectl flat value = CEC volume / 100).
  - Volume persisted in **host `/run`**: `/run/kodi-cec-arc-pulse/state.json` (survives container restarts, reset on reboot). Mute is not persisted (the TV drives it, see above).
  - The reComputer host has no libpulse and no python venv/ensurepip: a phase 2 board test needs the container image or a host package (ask).
- **PHASE 2 DONE (2026-12-16 16:05-16:08, reComputer; log `runs/kcap-recomputer-real-20261216-160541.log`):**
  - The user installed `python3-pulsectl` (24.12.0, pulls libpulse0) on the reComputer host for the test.
  - ARC initiated → 1 s → `module-alsa-source` + `module-loopback` loaded into the k8s pulse pod (modules #5/#6); source `tv_arc` RUNNING; sink-input "TV ARC" ~29 + 25 ms ≈ 54 ms latency. **The user heard the TV on the USB speakers: "all works".**
  - Volume keys 50→96→82…, mute/unmute: the sink-input followed every key; state file written.
  - TV standby: unloaded on `REQUEST_ARC_TERMINATION`; power-on: re-loaded 1 s after `REPORT_ARC_INITIATED` (modules #7/#8). It loaded muted (the TV's pre-standby mute toggle), then the TV's post-power-on mute toggle unmuted it.
    - **Edge case (not handled):** the mute model is a toggle. If the user had muted before standby, the TV's two toggles leave it inverted (unmuted while off, muted after power-on). The TV sends `GIVE_AUDIO_STATUS` afterwards, so it knows our state. Revisit if it bites.
  - PA log: only 2 debug-level "Found underrun" lines on the USB sink around load/unload.
  - Committed on kodi-rockchip-deb `main`: 58b767a (not pushed).
- **Phase 3 (Kodi JSON-RPC) written 2026-12-16, not board-tested yet:** `kodi.py` (raw TCP :9090 client, raw_decode framing, reconnect, one log line per outage), `duties.py` (wake: IMAGE_VIEW_ON → poll power → ACTIVE_SOURCE until the TV confirms with SET_STREAM_PATH/ROUTING_* to our PA, up to N tries; standby after N min of screensaver, directed to LA0, only-if-active-source; TV keys to LA4 → `Input.ButtonEvent` keymap `R1` with Kodi's own CEC mapping (power + volume not forwarded); deck status from Player.* notifications). Kodi (re)start wakes the TV, but the daemon's own first connection doesn't. 54 tests.
  - The user scaled Kodi up on rk3588ng (2026-12-16 ~16:12): `kodi-gbm` listens on 8080/9090 on the node.
- **Kodi peripheral_data (read-only look on the reComputer's Kodi, 2026-12-16):**
  - Files: `application_Keyboard.xml`, `application_Mouse.xml`, **`cec__dev_cec0.xml`**. The name is `cec_` + the adapter's location with `/` → `_`, ie. `cec__dev_cec<N>.xml`.
  - **Kodi registered only ONE CEC adapter, `/dev/cec0`** (log: "new cec device registered on cec->Linux: CEC Adapter (0000:0000)"), and that is TX0 with no sink on this board. So Kodi's own CEC never touched cec1 (the TV port) here, and it didn't collide with the daemon's exclusive hold.
  - Contents: `<setting id="enabled" value="1"/>` among ~27 settings (`device_type` 36051, `cec_hdmi_port` 3, `physical_address` 3000, `wake_devices` 36037, `standby_devices` 231, `cec_standby_screensaver` 0, `cec_wake_screensaver` 1, ...).
  - **For option B:** the initContainer must set `enabled` in **every** `userdata/peripheral_data/cec_*.xml`, and create `cec__dev_cec<N>.xml` (with just the `enabled` setting; Kodi fills in defaults, CHECK) for each `/dev/cec<N>` on the node when it's missing, because which adapter Kodi picks depends on the board.
- **Next:**
  1. ~~Test the CEC core on the reComputer~~ done (see above).
  2. ~~PulseAudio~~ done (see above).
  3. ~~Board-test phase 3~~ done (see below).
  4. ~~Packaging~~ done (see below).
  5. ~~Kubernetes via the peer~~ implemented by `kubernetes-clusters-remote`, **uncommitted in its working tree; committing and deploying are the user's call** (see "Peer report" below).
- **Push + image (2026-12-16, user's OK):** kodi-rockchip-deb `main` pushed 8773f81..7273fe7. GHA run 49832821223 (push trigger) green for trixie + forky. First tag **`ghcr.io/armsurvivors/kodi-rockchip-deb/kodi-cec-arc-pulse:trixie-20261216-1527`** (+ `trixie-latest`); anonymous pull works (public).
- **rk3588ng values (user, 2026-12-16):** `KCAP_HDMI_PORT=1`, **`KCAP_STANDBY_AFTER_SCREENSAVER_MIN=5`**, Kodi's own CEC off by default when the daemon is enabled. Test leftovers on the reComputer: keep (user).
- **Phase 5 request sent to `kubernetes-clusters-remote` (2026-12-16 ~16:35):** cluster rk3588ng; image/tags + versions/varsFromVersions entry; privileged + hostNetwork, `/dev` + `/run` hostPaths, wait-for-pulse initContainer, 64Mi "a guess" memory request; DaemonSet pinned like pulse behind `KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED`; env mapping from `KODI_ROCKCHIP_*`; option-B Kodi-CEC toggle step (every `cec_*.xml` + create `cec__dev_cec<N>.xml` per adapter, hash annotation); groovy test in `066.tests/rk3588ng/`; validate with `./run.sh test`. Told explicitly: no deploy / upgrade (user's call).
- **PHASE 3 board test (2026-12-16 16:16-16:20, reComputer + Kodi on rk3588ng; log `runs/kcap-recomputer-real-20261216-161619.log`; test env `KCAP_STANDBY_AFTER_SCREENSAVER_MIN=1`):**
  - Connected to Kodi :9090; screensaver already on at connect → timer started; no wake on the daemon's first connection (by design).
  - Timer expired while the Fire TV (1.0.0.0) was on screen → "not putting it to standby" (only-if-active-source works).
  - Screensaver off (JSON-RPC `Input.ExecuteAction noop`) → ACTIVE_SOURCE 3.0.0.0; **the TV switched to Kodi (user confirmed)**; the loopback was muted (we are the active source).
  - **This TV sends no SET_STREAM_PATH/ROUTING_* when it switches because of Active Source** (TV already on): all 5 attempts are always sent (harmless). After a wake from standby it did confirm (attempt 4).
  - `GUI.ActivateScreensaver` → 1 min → directed `STANDBY` → the TV did its standby sequence (mute toggle, ACTIVE_SOURCE 0.0.0.0, ARC request/termination, STANDBY broadcast); the loopback unloaded.
  - Screensaver off with the TV in standby → `IMAGE_VIEW_ON`, TV on 2 s later, ACTIVE_SOURCE ×5 (confirmed at #4), the TV re-did the ARC handshake + SAM on; the loopback re-loaded muted (Kodi on screen).
  - Remote keys to LA4 not tested: the user's TV remote doesn't send CEC keys to playback devices.
  - The user chose to STOP the test daemon afterwards (16:22:59; LAs released, PA back to 3 base modules). Before that, Kodi's own screensaver kicked in again and the 1-min test timer put the TV into standby at 16:22:07.
  - Leftovers on the reComputer: `/root/kcap-test/` (source copy), `/run/kodi-cec-arc-pulse/state.json`, host package `python3-pulsectl` (+ libpulse0), installed by the user for the test.
- **PHASE 4 DONE (2026-12-16), kodi-rockchip-deb `main` 7273fe7 (not pushed):**
  - `Dockerfile.kodi-cec-arc-pulse` (trixie, libpulse0 + pactl/arecord/cec-ctl, uv CPython 3.13, unit tests run during the build); local arm64 build OK, 340 MB.
  - `.github/workflows/kodi-cec-arc-pulse-latest.yml`: tags `<distro>-latest` + `<distro>-YYYYMMDD-HHMM` (trixie + forky), weekly cron (Tue 00:55), manual, **and on push to main** for `kodi-cec-arc-pulse/**`, the Dockerfile and the workflow (user's choice).
  - Compose: service `kodi-cec-arc-pulse` in both pulse stacks (`/dev`, `run-pulse:/run/pulse`, bind `/run/kodi-cec-arc-pulse`), `KCAP_*` in the `.env.example`s.
  - READMEs: companion image entry; requirements section (kernel + DT, Kodi CEC off, **Kodi display sleep/DPMS off**, TV sound output ARC + PCM).
  - kodi-rockchip-deb commits so far: 856ddd7 (phase 1), 58b767a (phase 2), 418eb01 (phase 3), 7273fe7 (phase 4). The image only exists after the user pushes (push trigger builds it).
  - Committed on kodi-rockchip-deb `main` (not pushed).
  2. Add PulseAudio (loopback + ARC volume + mute-when-active-source).
  3. Add Kodi JSON-RPC (wake/HDMI3, standby after screensaver, remote keys).
  4. Packaging in kodi-rockchip-deb (`main` branch): Dockerfile, GHA with `trixie-YYYYMMDD-HHMM` tags, compose.
  5. Then the rk3588ng k8s pieces in kohntarkosz-clusters, which the user deploys.
- **Board rules:**
  - The **reComputer (`192.168.66.178`) is a production k8s node**: ask the user before every write or test on it.
  - Never `devmem` the HDMI blocks.
  - Never run `cec-follower` next to the daemon, and never broadcast System Audio Mode by hand (ping-pong pitfall).

## Goal (user, 2026-12-16)

- An RK3588 board sits next to the TV: Mixtile Blade 3 now. A Meko R58X-Pro is a candidate, but it has no schematic; test its ARC wiring later.
- A USB sound card on the board drives big speakers.
- The board runs **kodi-rockchip-gbm** + **PulseAudio (system mode)** + **sendspin**, all in containers (docker compose now, Kubernetes too: the board is a k8s node). It is always on, never suspends, and is always ready to play sendspin audio.
- **HDMI is video only.** Kodi and sendspin play to PulseAudio, and PulseAudio outputs to the USB speakers.
- **New:** the TV's own audio (YouTube / Netflix / whatever runs on the TV or on its other inputs, eg. the Fire TV Stick on HDMI1) must come out of the big speakers too. Path: TV → HDMI ARC (back over the Blade's HDMI TX cable) → SoC SPDIF_RX0 → ALSA capture card → PulseAudio loopback → USB sink.
- **Stereo only.** The user only cares about 2ch; LPCM is enough. No Dolby/DTS passthrough, no IEC61937.

## Decisions (user answers, 2026-12-16)

| # | Topic | Decision |
|---|---|---|
| A | CEC ownership | **Option 1:** one daemon owns `/dev/cec0`, with Playback + Audio System addresses. Kodi's own CEC is switched off and the daemon takes over Kodi's CEC duties |
| A+ | Extra CEC duties | Turn the TV **off** after Kodi's screensaver has been on for X minutes. Turn the TV **on** when Kodi wakes / the screensaver stops, AND **reliably switch the TV to HDMI3** (the Blade's input). Forward the TV remote's CEC keys to Kodi (the user's remote doesn't send CEC keys, but some users' do) |
| B | Board lifecycle | Always on, k8s node, never suspends. Kodi waking powers on the TV + switches to HDMI3 (standard Kodi CEC behaviour, now done by the daemon) |
| 1b | Kodi's own audio | Kodi plays straight to PulseAudio → USB. The TV echoes the active input's audio back over ARC, so when the Blade is the TV's **active source**, the ARC loopback must be **muted**, or Kodi's sound plays twice (direct + delayed via ARC) |
| C | PulseAudio | The PulseAudio container from kodi-rockchip-deb (`Dockerfile.pulseaudio`), `--system` mode, native socket `/run/pulse/native`, shared via the `run-pulse` volume, plus TCP anonymous (`module-native-protocol-tcp auth-anonymous=1` in `pulseaudio/system.pa`) |
| D | TV-remote volume | **Only the ARC loopback stream's volume**, not the whole USB sink. The Kodi remote changes Kodi's own stream; the TV remote changes the TV audio stream |
| E | Kernel | Automatic ARC enablement with a DT opt-in; an off switch; userspace does only CEC. **Done** (see "Kernel interface") |
| F | Where / language | In **kodi-rockchip-deb**, separate `Dockerfile.kodi-cec-arc-pulse`. **Python, installed with uv** like `Dockerfile.sendspin`. CEC through direct ioctls on `/dev/cec0` (no libcec). PulseAudio through `pulsectl`. Kodi through raw JSON-RPC TCP :9090. **All configuration through environment variables** (docker compose + k8s) |
| G | Name | **`kodi-cec-arc-pulse`**: image, Dockerfile suffix, compose service, GHA workflow |
| 3 | Standby rule | X minutes configurable. "Only standby the TV when the Blade is the TV's active source" is **configurable** too. Default on: don't kill the TV while someone watches Netflix on it with Kodi's screensaver running in the background |
| 4 | Remote keys | Forward now (not later) |
| 5 | Kodi's CEC off | The user turns it off later. Explained: the daemon holds `/dev/cec0` exclusively, so Kodi's libcec gets EBUSY and logs an error. Harmless, but it must be off for a clean log (see "Kodi CEC must be disabled") |
| 7 | TV standby / power-on | Re-claim ARC when the TV powers on. **No** power-off of the USB amp/speakers |
| 8 | Audio format | Announce **LPCM 2ch only** in Short Audio Descriptors. Then test what the TV actually sends. With TV output format "auto" it sent 48 kHz PCM. The user can set the TV's output format to "PCM" |
| 6 | Order | Kernel first (done), then the daemon |

## Hardware / TV facts (blade3a + TCL TV)

- **Board:** blade3a = Mixtile Blade 3, `root@192.168.66.145`.
  - Armbian trixie, vendor kernel `6.1.172-vendor-rk35xx` on NVMe, mainline U-Boot on eMMC.
  - The kernel on it is a hand-built debug+ARC kernel from `kernel-rk61-fixes/.build-blade3`. The original Armbian kernel/dtb are kept as `/boot/vmlinuz-6.1.172-vendor-rk35xx.orig` and `/boot/dtb/rockchip/rk3588-mixtile-blade3.dtb.orig`. The next Armbian build from the pushed fork branch replaces this hand-built kernel.
- **HDMI:** HDMI0 is the only HDMI TX. ARC pins 14/19 are AC-coupled to the HDPTX0 sideband (C440/C441, which are fitted, proven by working ARC).
- **TV:** TCL; EDID "Beyond TV", mfg "XXX"; CEC OSD "Living room TV", vendor ID 0x6d746b ("mtk", MediaTek SoC), **CEC 1.4**.
  - It gives no CEC 2.0 `REPORT_FEATURES`, so ARC support must be probed by trying.
- **Topology:** TV = 0.0.0.0 (LA 0). Fire TV Stick = 1.0.0.0 (LA 8, Playback Device 2, vendor 0x000ce7 "Toshiba" ID, OSD "Fire TV Stick"). **Blade = 3.0.0.0** (TV HDMI3, the ARC-marked port).
- **TV settings:**
  - Sound output: was "auto", now forced to **"ARC"** (on "auto" it never sent ARC audio).
  - Output format "auto" (not PCM).
  - eARC on/off is a separate setting under Inputs. ARC works with TV eARC **on or off**: the TV falls back to ARC.
  - The TV has an audio delay / lip-sync setting (user).
- **EDID audio** (sink capabilities, not relevant for ARC RX but logged): LPCM 2ch 32/44.1/48 kHz 16/20/24 bit, AC-3 6ch, E-AC-3 6ch, MAT/TrueHD 8ch.
- **The TV's CEC sequences, observed with `cec-ctl -M`:**
  - TV going to **standby**: `REQUEST_ARC_TERMINATION` (0xc4) to LA 5, then `STANDBY` (0x36) broadcast.
  - TV **power-on**:
    - polls LA 5, `GIVE_DEVICE_POWER_STATUS` (0x8f) to 5, repeated while unanswered;
    - `GIVE_OSD_NAME` / `GIVE_DEVICE_VENDOR_ID` / `GIVE_PHYSICAL_ADDR` (the kernel answers these);
    - `SYSTEM_AUDIO_MODE_REQUEST` (0x70), `GIVE_SYSTEM_AUDIO_MODE_STATUS` (0x7d), `REQUEST_SHORT_AUDIO_DESCRIPTOR` (0xa4), **`REQUEST_ARC_INITIATION` (0xc3)**;
    - `ROUTING_CHANGE` (0x80), `SET_STREAM_PATH` (0x86), `REQUEST_ACTIVE_SOURCE` (0x85).
  - The **Fire TV (LA 8)** also talks to LA 5: `GIVE_SYSTEM_AUDIO_MODE_STATUS`, `GIVE_DEVICE_POWER_STATUS`, `GIVE_OSD_NAME` / `VENDOR_ID` / `PHYSICAL_ADDR` / `GET_CEC_VERSION`. It sends a `FEATURE_ABORT` when unhappy, plus `ACTIVE_SOURCE` broadcasts (1.0.0.0) when it becomes active.
  - The first `cec-follower` session (as audio system): the TV requested SADs for **AC-3, AAC LC, DTS, E-AC-3**, and ARC initiation was requested and completed ("ARC is initiated").
  - **TV remote volume keys arrive as CEC `USER_CONTROL_PRESSED` volume-up/down/mute to LA 5** while system audio mode was on (seen by cec-follower: "Button press: volume-up", "Volume: 51"; plus "mute").

## Kernel interface (what the daemon can rely on)

Kernel tree: `kernel-rk61-fixes/` worktree, branch `nyanmisaka-rk-6.1-rkr7.2-fixes` (the Armbian vendor 6.1 source via `userpatches/common-rpardini.conf` → KERNELBRANCH). Fork remote `kernel-rpardini-armbian-linux-rockchip-rk3588` = github.com/rpardini/armbian-linux-rockchip-rk3588.

**Commits (consolidated 2026-12-16, on top of `746a1a622a0c8`; the user PRs them separately later):**

| Subject | Notes |
|---|---|
| ASoC: rockchip: spdifrx: only offer S24_LE without DAT_JOIN | RK3588 SPDIF_RX0 IP version `0x00000100` (< `SPDIFRX_VER_2312`): **capture format is S24_LE only**; version logged with dev_dbg |
| phy: rockchip: samsung-hdptx: bring up the sideband for HDMI ARC | DT `rockchip,hdmi-arc` on the PHY node → `rk_hdptx_hdmi_arc_init()` after every HDMI power-on (ARC only, no eARC branch; warns only on sb_rdy timeout) |
| drm/rockchip: dw_hdmi_qp: route HDMI ARC to SPDIF_RX on rockchip,hdmi-arc | GRF `VO1_CON4/7[7:6]=1` (PHY ARC data → SPDIF_RXn); eARC controller idle; module param **`rockchipdrm.hdmi_arc`** |
| arm64: dts: rockchip: rk3588-mixtile-blade3: enable HDMI0 ARC | `rockchip,hdmi-arc` on `&hdmi0` + `&hdptxphy0`, `&spdif_rx0`, card **`rockchip-hdmi0-arc`** |
| arm64: dts: rockchip: rk3588-recomputer-rk3588-devkit: enable HDMI1 ARC | **HDMI1 only** (user, 2026-12-16: no HDMI0 ARC): `&hdmi1` + `&hdptxphy1`, `&spdif_rx1`, card **`rockchip-hdmi1-arc`** |
| phy: rockchip: samsung-hdptx: DEBUG: ARC sideband control via debugfs | `/sys/kernel/debug/dri/0/hdmi<N>/phy` accepts `arc` / `sboff` (plus vendor "reg val" writes) |

The bridge `earc` debugfs, PHY `earc` command and the dw-hdmi-qp discovery/H14BARC code are gone (eARC controller only); old commits are on the backup branch.

- **ALSA:** card **`rockchip-hdmi<N>-arc`** per HDMI TX port N, ALSA id `rockchiphdmi<N>ar` (blade3a: `rockchiphdmi0ar`, card 1; reComputer: `rockchiphdmi1ar` only since the consolidation). Index numbers vary: always use the id, eg. `hw:CARD=rockchiphdmi1ar,DEV=0`. See "Boards, multiple HDMI ports".
  - Capture only; `S24_LE` only (24-bit right-justified in 32-bit; the upper byte is 0, not sign-extended, which ALSA/PA ignore); 2 ch; rates 8000-192000 advertised. The TV sent 48000.
  - Controls (the vendor driver's), all `iface=PCM` (amixer: `amixer -c rockchiphdmi0ar cget iface=PCM,name='RK SPDIFRX SYNC STATUS'`):
    - `RK SPDIFRX SYNC STATUS` (0/1)
    - `RK SPDIFRX SAMPLE RATE` (2 values)
    - `RK SPDIFRX SAMPLE WIDTH`
    - `RK SPDIFRX LINER PCM` (1 = LPCM, 0 = compressed)
    - `RK SPDIFRX DEBOUNCE TIME` (MIXER)
    - `RK SPDIFRX USYNC THRESHOLD CNT` (MIXER)
  - **OPEN: SYNC STATUS seems unreliable or cached while no capture runs.** It read 1 while captures failed with EIO, and 0 during the CEC ping-pong. Don't use it as the only "signal present" indicator without re-testing; maybe it only updates while the stream runs.
  - **No ARC signal** (TV off, ARC not initiated, TV output not ARC): reads fail with **`EIO`** after a timeout (`arecord: pcm_read: read error: Input/output error`), and the stream stops. The PulseAudio source will see errors: see "PulseAudio" below.
  - Capture goes through the vendor `rockchip_spdifrx` driver (`sound/soc/rockchip/rockchip_spdifrx.c`), which has its own FS-change / xrun logic. 6.12 has more fixes for it (60a01eeeaa68b cdr count/fifo, 8fc8392266a99 spurious xrun kcontrol, 581a6f3ec5ddf timers → delayed works, cdb007ff0ceeb, d75d18f67bb53, 70d3a43455810). Cherry-pick them if xruns show up in long runs.
- **Automatic behaviour:**
  - On every HDMI enable (PHY power-on), the kernel brings the ARC receive path up: the PHY sideband comes up in ARC mode (silent; `ARC: sideband not ready` warning only on failure, `GRF_HDPTX_STATUS` via dev_dbg), and the glue sets the GRF route. There is **no `ARC: active` / `ARC: off` line** (that came from the dropped controller code).
  - Mode changes and TV HPD cycles re-run it (tested with the controller version: modetest 4K→1080p→4K, TV standby→on; re-tested after a fresh boot with the simplified version).
  - **The kernel does NOT do any CEC.** ARC audio only flows after the CEC handshake (TV ↔ Audio System), which the daemon must do.
- **Off switch:** `/sys/module/rockchipdrm/parameters/hdmi_arc` (bool, default Y), applied at the next HDMI enable. The daemon doesn't need it.
- **Debug, while the DEBUG commits are in:**
  - `/sys/kernel/debug/dri/0/hdmi0/phy` for the PHY registers (sideband 0x400-0x4a4); `echo arc` / `echo sboff` into it re-inits / turns off the ARC sideband.
  - The `earc` debugfs file is gone since the 2026-12-16 consolidation.
  - **Never `devmem` the HDMI/eARC block** (two SError panics on 2026-12-16).
- **eARC:** doesn't work and is parked for good: discovery always times out with bad CMDC packets, and the vendor uses an external ITE IT6621 for eARC. **The daemon is ARC-only.** It must never expect eARC.
- **Kernel simplification: done** and consolidated 2026-12-16 (one DEBUG commit left: PHY debugfs `arc`/`sboff`). Legacy ARC works with the eARC controller idle (`CMDC_CONTROL=0x10`, h14arc 0).
- **ARC lives in the HDMI PHY: when the HDMI output is disabled, the PHY powers off and ARC dies.** So **Kodi's display sleep / DPMS ("put display to sleep when idle") must be OFF** (user, 2026-12-16: option (a)). Kodi uses a (black) screensaver, and the daemon turns the TV off over CEC after X minutes of screensaver. TV standby itself is fine: the DRM connector stayed connected and the PHY stayed powered in the test. The alternative (b), keeping the PHY sideband powered while TMDS is off, was rejected as too much PHY work. Put this in the README.

## Boards, multiple HDMI ports, port selection (added 2026-12-16)

**Boards with working ARC on the vendor 6.1 kernel:**

| Board | Host | HDMI TX ports | Port with ARC | Notes |
|---|---|---|---|---|
| Mixtile Blade 3 (blade3a) | `root@192.168.66.145` | 1 (TX0) | TX0 | `/dev/cec0`, card `rockchiphdmi0ar` |
| Seeed reComputer RK3588 devkit | `root@192.168.66.178`, **k8s node: changes only with the user's OK** | 2 (TX0, TX1) | **TX1** (TX0's DDC is dead on this unit: no EDID → CEC PA f.f.f.f) | `/dev/cec1` + card `rockchiphdmi1ar`; both cards exist. ARC worked on TX1 (DT 80fdc2a164cae + 29e11d407bdf4) |
| Meko R58X-Pro | - | ? | ? | untested, no schematic |

- **One CEC adapter, one ARC card and one PA per HDMI TX port.** The daemon must use **the same port** for all three, plus Kodi's display:
  - **CEC adapter ↔ HDMI controller:** `/dev/cecN` → `readlink -f /sys/dev/char/<major>:<minor>` → `/sys/devices/platform/<addr>.hdmi/cecN`. There is no `/sys/class/cec`; `cec-ctl` shows `Connector Info: None` (the vendor driver doesn't fill in CEC connector info), and the adapter name is always `dw_hdmi_qp`.
  - RK3588: `fde80000.hdmi` = HDMI TX0, `fdea0000.hdmi` = HDMI TX1. RK3576 has one TX (`27da0000.hdmi`?): check when it matters.
  - **ARC card ↔ port:** by DT naming convention only. The card name is `rockchip-hdmi<N>-arc` (ALSA id `rockchiphdmi<N>ar`; the id is truncated to 15 chars); the platform device is `hdmi<N>-arc-sound`. There is no machine-readable link from the card to the HDMI controller; spdif_rx0/1 are hard-wired to TX0/TX1 on RK3588.
  - **DRM connector:** `card0-HDMI-A-1` / `-2` follow probe order (A-1 = TX0, A-2 = TX1 on both boards). Kodi displays on whichever is connected.
- **Auto-selection** (proposal):
  1. List `/dev/cec*`, resolve each to its HDMI controller → port N.
  2. Keep ports whose ARC card `rockchiphdmi<N>ar` exists (DT opt-in).
  3. Keep adapters with a valid PA (`CEC_ADAP_G_PHYS_ADDR` != 0xffff, ie. a sink with an EDID is connected).
  4. If exactly one is left, use it; if none, wait and re-check on `CEC_EVENT_STATE_CHANGE` (hot-plug / cable moved); if several, require `KCAP_HDMI_PORT`.
  - Overrides: `KCAP_HDMI_PORT=auto|0|1`, or explicit `KCAP_CEC_DEVICE` + `KCAP_ARC_ALSA_CARD`.
  - Re-run the selection when the PA changes (STATE_CHANGE), because the user may move the cable (the reComputer test moved the TV from TX0 to TX1).
  - The non-selected adapters stay untouched: never claim LAs on them.
- **Kodi's display = the TV port.** "Active Source" must carry the PA of the port Kodi actually shows on. If the TV sits on TX1 while TX0 drives another monitor, Kodi must output on TX1 (Kodi's own display setting); the daemon only uses the PA of the selected adapter.
- **No-signal behaviour differs by case** (both seen):
  - blade3a with ARC not (or no longer) initiated by the TV: arecord **EIO** after a timeout;
  - reComputer with ARC initiated but **nothing playing** on the TV: SYNC STATUS 0, yet arecord returned **all-zero frames for the full 5 s**, no EIO.

  The PA source must survive both: zeros are harmless; EIO needs the reload/recovery handling (see PulseAudio).
- **When nobody follows CEC** (`cec-ctl` sets addresses but no follower runs), the kernel core sends `FEATURE_ABORT` to the TV's `GIVE_DEVICE_POWER_STATUS`. The daemon, as exclusive follower, receives such messages instead and **must** answer power status (already in the opcode table).

## reComputer RK3588: real deployment facts (read-only survey, 2026-12-16)

The user's actual stack on the reComputer (pulse + avahi + sendspin + kodi-rkmpp) "works great". At the time of the survey only pulse/dbus/avahi were running; Kodi and sendspin were stopped.

- **k8s, not compose:** namespace `kodi-rockchip`, pods `kodi-rockchip-pulse-*` (container `pulse`) and `kodi-rockchip-avahi-*` (containers `dbus` + `avahi`). Seen with `crictl ps` / `crictl inspect` on the node. `kubectl` on the node has no kubeconfig, and the manifests live elsewhere (ask the user where).
- **PulseAudio container:**
  - Image `ghcr.io/armsurvivors/kodi-rockchip-deb/pulseaudio:trixie-20261208-1115`, PulseAudio **17.0**.
  - Args: `pulseaudio --system --disallow-exit --exit-idle-time=-1 --disable-shm --enable-memfd --realtime --log-target=stderr --log-level=debug --log-time=1 --log-meta=1`.
  - Mounts: `/dev` (rw), **host `/run` (rw), so the socket is host `/run/pulse/native`** (owner pulse, mode srwxrwxrwx); `/etc/pulse` ← ConfigMap **`pulse-config`** (`system.pa` + `client.conf` + `daemon.conf`; the last two had no active lines when I grepped).
  - Default sample spec s16le 2ch 44100 Hz; the sink runs at 48000.
- **`system.pa` (k8s ConfigMap), NOT the repo's udev-detect one:**
  ```
  load-module module-alsa-card device_id="CODEC" name="my-usb-soundcard" card_name="alsa_card.my-usb-soundcard" namereg_fail=false tsched=yes fixed_latency_range=no ignore_dB=no deferred_volume=yes use_ucm=yes
  set-card-profile alsa_card.my-usb-soundcard output:analog-stereo
  set-default-sink alsa_output.my-usb-soundcard.analog-stereo
  set-sink-volume alsa_output.my-usb-soundcard.analog-stereo 65536
  set-sink-mute alsa_output.my-usb-soundcard.analog-stereo 0
  load-module module-native-protocol-unix auth-anonymous=1
  load-module module-native-protocol-tcp auth-anonymous=1
  ```
  - **No module-udev-detect: PulseAudio does NOT see the ARC card.** So the daemon must load the ARC source itself (no conflict with an auto-created one).
  - There is no `module-suspend-on-idle`, `module-stream-restore` or `module-default-device-restore` either. The USB sink is never suspended (ALSA `stream0` shows `Status: Running` at 48 kHz while PA is idle), and **sink-input volumes are not restored across restarts**: the daemon must persist and re-apply the ARC loopback volume itself.
  - Sink `alsa_output.my-usb-soundcard.analog-stereo`: s16le 2ch 48 kHz, 100 % / 0 dB, unmuted. Idle latency 1.15 s (tsched, configured 1.84 s; PA shrinks it when a low-latency stream connects). Source `....monitor`. Only card `alsa_card.my-usb-soundcard`.
- **USB sound card:**
  - **TI PCM2900C** (`08bb:29c0`, "BurrBrown from Texas Instruments USB AUDIO CODEC"), `snd-usb-audio`, ALSA id **`CODEC`**, on `usb-xhci-hcd.12.auto-1.4` (USB 1.1 full speed, 12M).
  - `/dev/snd/by-id/usb-BurrBrown_from_Texas_Instruments_USB_AUDIO_CODEC-00`.
  - Playback **S16_LE only** (also S8 / mono altsets), **32/44.1/48 kHz**, **ADAPTIVE** endpoint (it follows the board's USB clock). Mixer `PCM`.
- **Clock domains:** ARC audio arrives on the TV's clock (S/PDIF recovered by SPDIF_RX); the USB sink runs on the board's clock. They drift, so `module-loopback`'s adaptive resampling is required (it's the default; keep `adjust_time` enabled).
- **Format path:** ARC ALSA S24_LE (= PA **`s24-32le`**) 48 kHz → PA resample/convert → USB s16le 48 kHz. Same rate: only bit-depth conversion plus drift correction.
- **ARC source module, for this deployment:** `load-module module-alsa-source device=hw:CARD=rockchiphdmi1ar,DEV=0 source_name=tv_arc format=s24-32le rate=48000 channels=2 tsched=yes`. The pulse container already has `/dev` mounted, so it sees the ARC card. Then `module-loopback source=tv_arc sink=alsa_output.my-usb-soundcard.analog-stereo latency_msec=... source_dont_move=true sink_dont_move=true`.
  - **TESTED through PA on the reComputer (2026-12-16, with the user's OK): works, and the user heard the TV audio on the USB speakers ("awesome. works.").**
    - Loaded into the running pulse pod with `crictl exec <pulse> pactl load-module ...`:
      - `module-alsa-source device=hw:CARD=rockchiphdmi1ar,DEV=0 source_name=tv_arc format=s24-32le rate=48000 channels=2 tsched=yes`
      - `module-loopback source=tv_arc sink=alsa_output.my-usb-soundcard.analog-stereo latency_msec=60 source_dont_move=true sink_dont_move=true sink_input_properties=media.name=TV-ARC`
    - Source `tv_arc` s24-32le 2ch 48 kHz RUNNING; the sink-input carries s24-32le, and PA converts to the s16le sink.
    - **Latency, stable over 60 s:** buffer about 35 ms + sink about 22-23 ms = **about 57-59 ms end to end** (latency_msec=60). The first sample was 28.6 + 25.7 ms.
    - **Only 1 `Overrun!`** on the alsa-source, right at start (`check_left_to_record()`), then none.
    - Unloaded afterwards; PA is back to its 3 base modules and the sink is IDLE.
    - Gotcha: `pactl list short sink-inputs` has no module column (index, sink, client, driver, spec). To find the loopback's sink-input, match `Owner Module: <idx>` in `pactl list sink-inputs`, or use pulsectl.
    - The loopback ran at 100 % volume (my set-volume failed because of that gotcha); level was fine with the sink at 100 %.
- **Also on the box:** a TopSeed eHome IR receiver (`1784:0008`, MCE), used by the irkeymap container. `/dev/cec0` + `/dev/cec1` are visible inside the pulse container through `/dev` (irrelevant to PA, but the daemon's container will look the same).
- **Daemon deployment on this cluster:**
  - a pod in `kodi-rockchip`, hostPath `/dev` (cec + snd for the SYNC STATUS kcontrol) and hostPath `/run/pulse` (or `/run`);
  - `PULSE_SERVER=unix:/run/pulse/native`;
  - Kodi JSON-RPC on the node IP / localhost:9090, so hostNetwork, or reach the Kodi pod via its service.
  - Ask the user how Kodi's pod networking is set up.

## Deployment on cluster rk3588ng (from the `kubernetes-clusters-remote` session, 2026-12-16)

Answers from repo files only: rk3588ng is **production**, and even read-only cluster access needs the user's own per-action approval.

- **Repo:** `kohntarkosz-clusters` (`~/projects/oldskool/kohntarkosz-clusters` on the user's machine), deployed by **kohntarkosz-v2** (the user's Java deployer: FreeMarker templates → helm). No Argo/Flux for this app.
  - Cluster def `kohntarkosz.rk3588ng.yaml`, phase `kodi-rockchip` (around line 772): `kodi-rockchip/skeleton-secret.yaml.ftl` + `{ helm: kodi-rockchip, chart: app-template }` (**bjw-s app-template**, one release with all controllers).
  - Values: `kodi-rockchip/kodi-rockchip-helm-values.yaml.ftl`. `configMaps.pulse-config` is inline there. The ALSA device_id comes from var `KODI_ROCKCHIP_ALSA_DEVICE_ID` ("CODEC"); profile/volume/log level from `KODI_ROCKCHIP_*` vars (cluster yaml around line 325).
  - Ignore `gitops/repos/std/charts/bootstrap-helm-external/apps/kodi-rockchip.yaml` (old ArgoCD era, cm3588 selectors).
  - Tests: `066.tests/rk3588ng/kodi_*.groovy` (placement, ir, sendspin, skeleton). **Add one for the new component.** Validate offline with `./run.sh test`.
- **Workloads:**
  - pulse = DaemonSet; avahi = DaemonSet (dbus + avahi).
  - kodi = Deployment (Recreate, replicas `STORAGE_CONSUMER_REPLICAS_KODI`, RWO Longhorn PVC); sendspin = Deployment (Recreate, same var, own RWO PVC).
  - `STORAGE_CONSUMER_REPLICAS_KODI` is currently **"0"** on rk3588ng, on purpose; that's why kodi/sendspin were stopped.
  - **kodi-cec-arc-pulse owns no PVC → DaemonSet**, like pulse.
- **Pinning:** `defaultPodOptions.nodeSelector` from `KODI_ROCKCHIP_NODE_SELECTOR` = `{ "topology.kubernetes.io/zone": "rek3588" }`. No tolerations. All pods must share the node, since they share host `/run`.
- **Networking:**
  - `defaultPodOptions`: **hostNetwork: true**, `dnsPolicy: ClusterFirstWithHostNet` for every controller.
  - Kodi ports on the node: 8080 (HTTP/JSON-RPC), **9090 (JSON-RPC TCP)**, 9777/udp (EventServer). **The daemon uses `127.0.0.1:9090`** and must retry: Kodi is often absent (replicas 0, restarts).
  - A Cilium BGP LB Service `kodi-rockchip-lb-bgp` exists, for LAN remotes only.
  - hostNetwork port rule (cluster AGENTS.md): no clashes. 10443/10080 = k8s API proxy, Kodi 8080/9090/9777, pulse TCP 4713. If the daemon ever listens (eg. metrics/health), pick something else.
- **Privileges / mounts:**
  - All containers `securityContext: { privileged: true }` (no device plugins).
  - `persistence`: hostPath `/dev`→`/dev` and `/run`→`/run` as **globalMounts (rw)** for every container. Pulse socket `/run/pulse/native`; avahi bus `/run/avahi/bus`.
  - Copy the initContainer that kodi/sendspin use to wait for pulse: `until [ -S /run/pulse/native ]; do sleep 1; done`.
- **Kodi data / disabling Kodi's CEC:**
  - `/root/.kodi` is PVC `kodi-rockchip` (persistence "kodi-data", forceRename, longhorn, `KODI_ROCKCHIP_DATA_SIZE` = 15Gi, RWO), mounted only in kodi + its seed-skeleton initContainer. **The daemon can't mount it.**
  - The repo-native way: the **userdata skeleton** `kodi-rockchip/skeleton/userdata/...` → Secret `kodi-skeleton` → copied by the `seed-skeleton` initContainer.
  - But it's **only seeded when `userdata/` doesn't exist**, unless `KODI_ROCKCHIP_SKELETON_OVERWRITE=true`, which makes Jellyfin rescan everything.
  - **DECIDED (user, 2026-12-16): option B.** A step in the kodi pod (initContainer, next to seed-skeleton, mounting the kodi-data PVC) **turns Kodi's own CEC off or on according to a user toggle in the main cluster YAML**, eg. `KODI_ROCKCHIP_KODI_CEC_ENABLED: "false"` (default off when `KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED` is true).
    - It edits/creates `userdata/peripheral_data/<cec adapter file>.xml`, setting `<setting id="enabled" value="false|true" />`, on every pod start (idempotent), so existing installs get it too.
    - Find the exact file name of the Linux CEC adapter's peripheral_data on a real install first (Kodi names it after the bus/vendor/product, eg. `cec_CEC_Adapter.xml`).
    - Add the hash of the toggle to the pod annotations so a change restarts kodi.
- **Conventions (kohntarkosz-clusters/AGENTS.md):**
  - Pod label `app.kubernetes.io/app: <name>` (Hubble flow naming).
  - `resources.requests.memory` with a basis comment ("24h peak working set +25% (date)" or "a guess, not measured yet").
  - `env TZ: "${DEFAULT_TIMEZONE}"`.
  - **Images:**
    - a top-level `versions:` entry, eg. `kodi-rockchip-cec-arc-pulse: { type: image, source: ghcr.io/armsurvivors/kodi-rockchip-deb/kodi-cec-arc-pulse, version: trixie-YYYYMMDD-HHMM, include: [ '^trixie-\d{8}-\d{4}$' ] }`;
    - plus `varsFromVersions` `KODI_ROCKCHIP_<X>_IMAGE_REPOSITORY` / `_IMAGE_TAG`;
    - never hardcode tags;
    - updates via `./run.sh check-update rk3588ng` / `./run.sh upgrade rk3588ng` + the user's yaml diff review.
    - So the GHA workflow must publish **`trixie-YYYYMMDD-HHMM`** tags like the other images, not only `trixie-latest`.
  - No imagePullSecrets (public ghcr).
  - Node-specific settings become `KODI_ROCKCHIP_*` vars (with an `@ftlvariable` header in the .ftl), plus an enable gate var like `KODI_ROCKCHIP_SENDSPIN_ENABLED` → eg. **`KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED`**. The daemon's `KCAP_*` env vars get their values from those.
  - FreeMarker: no dollar-brace in shell inside values; use `$VAR`.
  - Restart policy = chart default; config changes that should restart pods use a hash annotation (see kodi's skeleton-hash).
  - **Deploying = the user's call** (production via kohntarkosz-v2).
- **Board-specific values for rk3588ng:** `KCAP_HDMI_PORT=1` (or auto: TX0 has no EDID), ARC card `rockchiphdmi1ar`, `/dev/cec1`, sink `alsa_output.my-usb-soundcard.analog-stereo`, `PULSE_SERVER=unix:/run/pulse/native`, Kodi `127.0.0.1:9090`.

## Architecture

```
TV (LA0) ── CEC ──► /dev/cec0 ◄── kodi-cec-arc-pulse (Playback LA4 + Audio System LA5)
TV ── ARC (pin14/19) ──► HDPTX0 sideband ──► SPDIF_RX0 ──► ALSA "rockchip-hdmi0-arc" (S24_LE)
                                                               │
PulseAudio (system, /run/pulse/native): alsa source ──► module-loopback (sink-input "TV ARC") ──► USB sink ◄── Kodi, sendspin
kodi-cec-arc-pulse ── pulsectl ──► loads/owns the loopback; volume/mute of that sink-input only
kodi-cec-arc-pulse ── JSON-RPC TCP :9090 ──► Kodi (screensaver/wake notifications in, Input.* out)
```

### Threads / event loop

- Python asyncio: a CEC reader on the fd (`select`/`poll` on `/dev/cec0` for `POLLIN` = message, `POLLPRI` = event), the Kodi JSON-RPC TCP client (reconnecting), PulseAudio (pulsectl is sync: run it in an executor, or use `pulsectl-asyncio`), and timers (screensaver standby, power-on retries, ARC re-initiate).
- A single state object: TV power status, active source physical address, ARC state (`idle` / `requested` / `initiated` / `terminated`), system audio mode, loopback present / muted, volume (0-100) + mute, Kodi screensaver state + since-when.

## CEC: Linux uAPI details (no libcec)

Reference: `include/uapi/linux/cec.h` + `cec-funcs.h` (message builders/parsers in C: a good model for a Python port). Docs: `Documentation/userspace-api/media/cec/*.rst` (kernel tree). `v4l-utils` `cec-ctl` / `cec-follower` / `cec-compliance` are installed on blade3a for comparison.

- **ioctls** (type 'a'):

  | ioctl | Encoding |
  |---|---|
  | `CEC_ADAP_G_CAPS` | `_IOWR('a',0,struct cec_caps)` |
  | `CEC_ADAP_G_PHYS_ADDR` | `_IOR('a',1,__u16)` |
  | `CEC_ADAP_G_LOG_ADDRS` | `_IOR('a',3,struct cec_log_addrs)` |
  | `CEC_ADAP_S_LOG_ADDRS` | `_IOWR('a',4,struct cec_log_addrs)` |
  | `CEC_TRANSMIT` | `_IOWR('a',5,struct cec_msg)` |
  | `CEC_RECEIVE` | `_IOWR('a',6,struct cec_msg)` |
  | `CEC_DQEVENT` | `_IOWR('a',7,struct cec_event)` |
  | `CEC_G_MODE` / `CEC_S_MODE` | `_IOR`/`_IOW('a',8/9,__u32)` |
  | `CEC_ADAP_G_CONNECTOR_INFO` | `_IOR('a',10,...)` |

- **`struct cec_msg`:** `u64 tx_ts, u64 rx_ts, u32 len, u32 timeout, u32 sequence, u32 flags, u8 msg[16], u8 reply, rx_status, tx_status, tx_arb_lost_cnt, tx_nack_cnt, tx_low_drive_cnt, tx_error_cnt`. That's 55 bytes, padded to 56. Compute ioctl numbers in Python with the `_IOC` formula (dir<<30 | size<<16 | type<<8 | nr), or get sizes with `ctypes.sizeof`.
- **`struct cec_log_addrs`:** `log_addr[4], log_addr_mask(u16), cec_version, num_log_addrs, vendor_id(u32), flags(u32), osd_name[15], primary_device_type[4], log_addr_type[4], all_device_types[4], features[4][12]`. Check the exact layout and padding against the header with ctypes.
- **Mode:** `CEC_S_MODE` with `CEC_MODE_EXCL_INITIATOR (0x2) | CEC_MODE_EXCL_FOLLOWER (0x2<<4)`.
  - Non-passthru follower: **the kernel CEC core still answers** `GET_CEC_VERSION`, `GIVE_PHYSICAL_ADDR`, `GIVE_DEVICE_VENDOR_ID`, `GIVE_OSD_NAME`, `GIVE_FEATURES`, `ABORT` (`drivers/media/cec/core/cec-adap.c` `cec_receive_notify()`).
  - `GIVE_DEVICE_POWER_STATUS` is **not** answered by the core: the daemon must reply (the TV kept repeating it when nobody did).
  - `EXCL_FOLLOWER_PASSTHRU` would hand the core's replies to us too; there's no need.
  - Exclusive modes make Kodi's libcec fail with EBUSY (`cec-ioc-g-mode.rst`, `cec-ioc-adap-g-log-addrs.rst`).
- **Logical addresses:** claim 2 with one `CEC_ADAP_S_LOG_ADDRS`:
  - `num_log_addrs=2`;
  - `log_addr_type = {CEC_LOG_ADDR_TYPE_PLAYBACK(3), CEC_LOG_ADDR_TYPE_AUDIOSYSTEM(4)}`;
  - `primary_device_type = {CEC_OP_PRIM_DEVTYPE_PLAYBACK(4), CEC_OP_PRIM_DEVTYPE_AUDIOSYSTEM(5)}`;
  - `all_device_types` matching (`CEC_OP_ALL_DEVTYPE_*`);
  - `cec_version = CEC_OP_CEC_VERSION_2_0` or 1.4;
  - `vendor_id`: some choice (cec-ctl used 0x000c03);
  - `osd_name` from env;
  - `features[1]`: "Source Supports ARC Rx" (CEC 2.0 `CEC_OP_FEAT_DEV_SOURCE_HAS_ARC_RX`); cec-ctl did this with `--feat-source-has-arc-rx`.
  - The adapter allows 4 (`Available Logical Addresses: 4`). The result arrives as an `EVENT_STATE_CHANGE`; then read the claimed LAs back (expected LA4 + LA5).
  - **`CEC_LOG_ADDRS_FL_ALLOW_RC_PASSTHRU`:** see "Remote keys". With it, the core also feeds `USER_CONTROL_PRESSED` to the kernel rc device (`rc-cec` keymap, input "dw_hdmi_qp" on blade3a) **for any destination LA**, including volume keys to LA5.
- **Events:**
  - `CEC_EVENT_STATE_CHANGE`: PA / LA changes. The PA becomes `f.f.f.f` when HPD drops: the daemon must handle the adapter becoming unconfigured and reconfigured (the TV HPD cycles at standby/power-on), and re-announce.
  - `CEC_EVENT_LOST_MSGS`.
- **Opcodes the daemon must handle** (from LA 0 / other devices; values from `cec.h`):

  | Message | Action |
  |---|---|
  | `GIVE_DEVICE_POWER_STATUS` 0x8f (to 4 or 5) | `REPORT_POWER_STATUS` 0x90, operand `CEC_OP_POWER_STATUS_ON` (0) |
  | `REQUEST_ARC_INITIATION` 0xc3 (to 5) | `INITIATE_ARC` 0xc0 to 0; expect `REPORT_ARC_INITIATED` 0xc1. **This is the TV power-on "re-claim"** |
  | `REQUEST_ARC_TERMINATION` 0xc4 | `TERMINATE_ARC` 0xc5; expect `REPORT_ARC_TERMINATED` 0xc2 |
  | `REPORT_ARC_INITIATED` 0xc1 / `REPORT_ARC_TERMINATED` 0xc2 | update state |
  | `SYSTEM_AUDIO_MODE_REQUEST` 0x70 (to 5) | operand = PA of the source → broadcast `SET_SYSTEM_AUDIO_MODE` 0x72 **on**; no operand → **off**. **Answer the request, never initiate** (ping-pong pitfall) |
  | `GIVE_SYSTEM_AUDIO_MODE_STATUS` 0x7d | `SYSTEM_AUDIO_MODE_STATUS` 0x7e (current state) to the requester |
  | `REQUEST_SHORT_AUDIO_DESCRIPTOR` 0xa4 | `REPORT_SHORT_AUDIO_DESCRIPTOR` 0xa3 with **LPCM only**, for the LPCM entry of the request; `FEATURE_ABORT` 0x00 (reason invalid operand 3) when only unsupported formats are asked (the TV asked for AC-3 / AAC / DTS / E-AC-3) |
  | `GIVE_AUDIO_STATUS` 0x71 | `REPORT_AUDIO_STATUS` 0x7a: bit7 mute, bits 6-0 volume 0-100 (0x7f unknown) |
  | `USER_CONTROL_PRESSED` 0x44 / `RELEASED` 0x45 to **LA5** | volume up 0x41 / down 0x42 / mute 0x43 (also mute function 0x65 / restore 0x66) → PulseAudio loopback volume, then `REPORT_AUDIO_STATUS` to the TV (it shows the volume bar). Key repeat: the TV resends PRESSED about every 200-500 ms while held |
  | `USER_CONTROL_PRESSED` to **LA4** | navigation keys → Kodi (see "Remote keys") |
  | `ACTIVE_SOURCE` 0x82 (broadcast, PA) | active PA = operand → loopback mute = (PA == our PA) |
  | `ROUTING_CHANGE` 0x80 (orig PA, new PA) / `ROUTING_INFORMATION` 0x81 | track the active path |
  | `SET_STREAM_PATH` 0x86 (PA) | if == our PA: become active source (broadcast `ACTIVE_SOURCE` with our PA from LA4), wake Kodi?, mute loopback |
  | `REQUEST_ACTIVE_SOURCE` 0x85 | reply `ACTIVE_SOURCE` only if Kodi is the active source (we believe we're active) |
  | `STANDBY` 0x36 (broadcast from the TV) | TV going off: keep running (always-on box). Note `tv_power=standby`. **Do not** suspend anything |
  | `GIVE_DECK_STATUS` 0x1a (to 4) | `DECK_STATUS` 0x1b (eg. stop/play from Kodi's player state) or `FEATURE_ABORT` |
  | `MENU_REQUEST` 0x8d | `MENU_STATUS` 0x8e activated |
  | `REPORT_POWER_STATUS` 0x90 from the TV | update TV power state (used by the wake logic) |
  | anything else directed to us | `FEATURE_ABORT` 0x00 with reason "unrecognized opcode" (0). Follower duty: in exclusive-follower mode the core doesn't do it for us |

- **SAD bytes for LPCM 2ch:** byte0 = (format code 1 << 3) | (channels-1 = 1) = `0x09`; byte1 = sample rates bitmap (32k bit0, 44.1k bit1, 48k bit2) = `0x07`; byte2 = sizes (16 bit0, 20 bit1, 24 bit2) = `0x07`. `REPORT_SHORT_AUDIO_DESCRIPTOR` carries up to 4 SADs of 3 bytes. Double-check against CEA-861 and `cec-follower`'s implementation (`utils/cec-follower/cec-processing.cpp` in v4l-utils) before relying on it.

### TV wake + "reliably switch to HDMI3"

When Kodi wakes (`GUI.OnScreensaverDeactivated`, `GUI.OnDPMSDeactivated`, `System.OnWake`, or Kodi start):
1. `IMAGE_VIEW_ON` 0x04 to LA0 (or `TEXT_VIEW_ON` 0x0d).
2. Poll `GIVE_DEVICE_POWER_STATUS` to LA0 until `REPORT_POWER_STATUS` = on (0). Skip "in transition standby→on" (2). Timeout from env (eg. 20 s).
3. Broadcast `ACTIVE_SOURCE` 0x82 with PA 3.0.0.0 from LA4.
4. Verify: broadcast `REQUEST_ACTIVE_SOURCE` and see who answers, or watch for `SET_STREAM_PATH`/`ROUTING_CHANGE` to our PA, or for a competing `ACTIVE_SOURCE` from the Fire TV (1.0.0.0). If another device wins or the TV ignored us, retry steps 3-4 N times with a delay (env).
   - MediaTek TVs are known to ignore Active Source right after waking, hence the retries.
5. On success: mute the loopback (Kodi is now on screen).

### TV standby on screensaver

- After `GUI.OnScreensaverActivated` (or `GUI.OnDPMSActivated`), start a timer of `X` minutes (env). On expiry:
  - if `STANDBY_ONLY_IF_ACTIVE_SOURCE` (default true) and our PA is not the active path: do nothing;
  - else send `STANDBY` 0x36 **directed to LA0** (not broadcast: a broadcast would also put the Fire TV etc. to sleep).
- Cancel the timer on screensaver deactivation.

### Remote keys (TV remote → Kodi)

Two possible mechanisms. **OPEN, decide when implementing:**
1. **Daemon → Kodi JSON-RPC:**
   - Map CEC UI command codes to Kodi:
     - `Input.Up/Down/Left/Right/Select/Back/Home/ContextMenu/Info/ShowOSD`;
     - `Input.ExecuteAction` (play/pause/stop/skip/rewind/fastforward/number keys);
     - or `Input.ButtonEvent {button, keymap:"R1"|"R2"|"KB"|"XG", holdtime}`.
   - Handles key repeat itself.
   - Kodi's own CEC mapping for reference: `xbmc/peripherals/devices/PeripheralCecAdapter.cpp` `PushCecKeypress()` (CEC user-control codes → `XINPUT_IR_REMOTE_*`), in `le-media-kodi-vdec/kodi/` (branch mediatek-piers).
   - Volume keys to LA5 must **not** go to Kodi.
2. **Kernel rc-cec passthrough:**
   - Set `CEC_LOG_ADDRS_FL_ALLOW_RC_PASSTHRU`: the CEC core emits Linux input events (rc-cec keymap) on the "dw_hdmi_qp" input device (`/dev/input/eventX`, rc0). Kodi reads it through libinput (the compose stack mounts `/run/udev` for that, and kodi-rockchip-deb already has a `kodi-keymap` ir-keytable container for IR remotes). Zero code.
   - **Problem:** it applies to all LAs, so the TV's volume keys to LA5 would also become KEY_VOLUMEUP in Kodi and change Kodi's volume. Conflicts with decision D unless Kodi's keymap ignores volume keys from that device.
   - **DECIDED (user, 2026-12-16): (1).**

## PulseAudio

- **Server:** container `kodi-rockchip-pulse`, `pulseaudio --system --disallow-exit --exit-idle-time=-1 --disable-shm --enable-memfd --realtime`; config `pulseaudio/system.pa` (udev-detect, native unix + TCP anonymous).
  - Socket `/run/pulse/native` on the `run-pulse` named volume. The daemon mounts it like Kodi and sendspin do; `PULSE_SERVER=unix:/run/pulse/native`.
- **ARC source:**
  - `module-udev-detect` will auto-create an ALSA card for `rockchip-hdmi0-arc`. Its source name will be something like `alsa_input.platform-hdmi0-arc-sound.*`: **check on the board**.
  - Alternatively, load `module-alsa-source device=hw:CARD=rockchiphdmi0ar,DEV=0 format=s24le rate=48000 channels=2 source_name=tv_arc` explicitly and keep udev-detect off that card (udev property `PULSE_IGNORE=1`, or a PA card profile `off`).
  - Format S24_LE only (PA "s24-32le" = S24_LE in 32-bit; PA should negotiate it automatically now that the driver advertises only S24_LE).
- **Loopback:** `module-loopback source=<arc source> sink=<usb sink> latency_msec=<env, eg. 40-80> source_dont_move=true sink_input_properties=media.name="TV ARC" sink_input_properties=application.name=kodi-cec-arc-pulse`.
  - The daemon loads it and keeps the module index. It controls **only that sink-input's volume and mute** (decision D) through pulsectl.
  - The USB sink is the default sink, or set through env (name / regex).
- **No signal** (TV off / ARC terminated): the capture returns EIO. PA's alsa-source will log errors and may suspend or recover. **OPEN, test it:** whether PA recovers by itself when ARC comes back, or whether the daemon must unload/reload the loopback (and/or source) on `REPORT_ARC_INITIATED` / TV power-on and on `REPORT_ARC_TERMINATED` / TV standby. Safest design: load the loopback after ARC is initiated (plus a small delay), unload it on termination or standby.
- **Volume mapping:** CEC volume 0-100 ↔ the PA sink-input volume (linear % or cubic: decide; PA's UI uses cubic). Step per key from env. Persist the last volume (file in a volume, or let `module-stream-restore` do it by `media.name`).
- **Mute for 1b:** mute the loopback sink-input when the active source is our PA; unmute when another PA becomes active (Fire TV, TV tuner = 0.0.0.0, apps on the TV itself typically also "0.0.0.0").
- **Latency / lip-sync:** capture + loopback adds tens of ms. The TV's audio-delay setting can only delay its audio, not its video, so the goal is to minimise loopback latency. **OPEN:** measure the real end-to-end delay. eARC would have `REPORT_AUDIO_LATENCY`; legacy ARC has nothing.

## Kodi integration

- **JSON-RPC:** raw TCP on port **9090** (host network; Kodi setting "Allow remote control from applications on this/other systems" must be on: `services.esenabled` / `services.esallinterfaces`). The Kodi webserver on the test boards is user `kodi` / password `kodi`; raw :9090 needs no auth.
  - Notifications (from `xbmc/interfaces/json-rpc/schema/notifications.json`): `GUI.OnScreensaverActivated`, `GUI.OnScreensaverDeactivated`, `GUI.OnDPMSActivated`, `GUI.OnDPMSDeactivated`, `System.OnWake`, `System.OnSleep`, `System.OnQuit`, `System.OnRestart`, `Player.OnPlay/OnPause/OnResume/OnStop/OnAVStart` (for `DECK_STATUS`), `Application.OnVolumeChanged`.
  - Methods (`methods.json`): `Input.Up/Down/Left/Right/Select/Back/Home/ContextMenu/Info/ShowOSD/ShowCodec/SendText`, `Input.ExecuteAction`, `Input.ButtonEvent`. Plus `XBMC.GetInfoBooleans` (`System.ScreenSaverActive`) for the initial state at connect.
  - Reconnect forever: Kodi restarts, and the containers start in any order.
- **Kodi CEC must be disabled:**
  - Kodi → Settings → System → Input → Peripherals → CEC adapter → "Enabled" off (`system/peripherals.xml` setting key `enabled`). Stored per adapter in `userdata/peripheral_data/*.xml`; **check the exact filename on the board** (KODI_DATA_DIR `/root/.kodi`).
  - The user does this later; the image could pre-seed it (user said "later").
  - Kodi's CEC settings the daemon replaces, for reference (same file): `wake_devices`, `standby_devices`, `standby_pc_on_tv_standby` (the box must never suspend), `device_type` (36051 playback).
- Kodi's upstream CEC volume/amp logic (`PeripheralCecAdapter.cpp`: `SetAmpControlsVolume`, `UpdateAudioSystemStatus`, recent upstream commits by Lars Op den Kamp: 59646a1c62 "let the TV handle volume when no amp does", 29b7205ae2 amp system audio mode) is irrelevant once Kodi's CEC is off. It's a useful reference for how Kodi treats an amp.

## Configuration (env vars, proposal; finalise when implementing)

| Var | Default | Meaning |
|---|---|---|
| `KCAP_HDMI_PORT` | `auto` | `auto` / `0` / `1`: selects the CEC adapter + ARC card pair (see "Boards, multiple HDMI ports") |
| `KCAP_CEC_DEVICE` | auto | explicit CEC adapter (overrides the port auto-selection) |
| `KCAP_ARC_ALSA_CARD` | auto | explicit ALSA card id, eg. `rockchiphdmi1ar` |
| `KCAP_OSD_NAME` | `Kodi` | OSD name (max 14 chars) |
| `KCAP_VENDOR_ID` | `0x000c03` | CEC vendor ID |
| `KCAP_CEC_VERSION` | `2.0` | 1.4 / 2.0 |
| `KCAP_ENABLE_ARC` | `true` | Audio System LA + ARC + loopback |
| `KCAP_ENABLE_PLAYBACK` | `true` | Playback LA + Kodi wake/standby/keys |
| `KCAP_TV_LA` | `0` | TV logical address |
| `KCAP_PULSE_SERVER` | `unix:/run/pulse/native` | |
| `KCAP_ARC_SOURCE` | auto (from the selected card) | PA source name, or ALSA device for module-alsa-source |
| `KCAP_SINK` | default sink | USB sink name / regex |
| `KCAP_LOOPBACK_LATENCY_MS` | `60` | module-loopback latency_msec |
| `KCAP_VOLUME_STEP` | `2` | % per CEC volume key |
| `KCAP_VOLUME_INITIAL` | `50` | if nothing restored |
| `KCAP_MUTE_WHEN_ACTIVE_SOURCE` | `true` | decision 1b |
| `KCAP_KODI_HOST` / `KCAP_KODI_PORT` | `127.0.0.1` / `9090` | JSON-RPC |
| `KCAP_WAKE_TV_ON_KODI_WAKE` | `true` | Image View On + Active Source |
| `KCAP_ACTIVE_SOURCE_RETRIES` / `_RETRY_DELAY_S` | `5` / `3` | "reliably switch to HDMI3" |
| `KCAP_TV_POWERON_TIMEOUT_S` | `20` | |
| `KCAP_STANDBY_AFTER_SCREENSAVER_MIN` | `0` (off) | X minutes |
| `KCAP_STANDBY_ONLY_IF_ACTIVE_SOURCE` | `true` | decision 3 |
| `KCAP_FORWARD_KEYS` | `true` | TV remote → Kodi |
| `KCAP_DRY_RUN` | `false` | log what it would send, don't transmit |
| `KCAP_LOG_LEVEL` | `INFO` | |

(Prefix `KCAP_` = Kodi-Cec-Arc-Pulse: confirmed by the user 2026-12-16. Also added: `KCAP_INITIATE_ARC_ON_START` (default true): at start / re-configuration, ask the TV's power status and send `INITIATE_ARC` if it's on.)

## Packaging (kodi-rockchip-deb conventions)

- **`Dockerfile.kodi-cec-arc-pulse`**, modelled on `Dockerfile.sendspin`:
  - `debian:trixie` base;
  - `apt-get install --no-install-recommends ca-certificates libpulse0 pulseaudio-utils alsa-utils v4l-utils` (cec-ctl for debugging);
  - `COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/`, then the uv-managed CPython 3.13;
  - project source in a new dir `kodi-cec-arc-pulse/` (pyproject.toml, deps: `pulsectl`), `uv tool install` or `uv sync`;
  - `ARG PACKAGE_VERSION`, OCI labels like sendspin's;
  - `ENTRYPOINT ["kodi-cec-arc-pulse"]`.
- **GHA:** `.github/workflows/kodi-cec-arc-pulse-latest.yml`, copied from `sendspin-latest.yml`. Image `ghcr.io/armsurvivors/kodi-rockchip-deb/kodi-cec-arc-pulse:trixie-latest`.
- **Compose:** a service in `deploy/docker-compose/kodi-avahi-dbus-pulse-irkeymap-sendspin/` and `kodi-pulse-irkeymap-sendspin/` (and the `.env.example`s):
  - `<<: *common` (host network, privileged, `/dev`);
  - `run-pulse:/run/pulse`;
  - `depends_on: pulse healthy`;
  - env from `.env`.
- **k8s (rk3588ng):** see "Deployment on cluster rk3588ng": a DaemonSet in the bjw-s app-template release of kohntarkosz-clusters `kodi-rockchip`, hostNetwork, privileged, global `/dev` + `/run` hostPaths, wait-for-pulse initContainer, versions/varsFromVersions image pinning, `KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED` gate, a groovy test.
- **README:** the env table, "disable Kodi's CEC", the TV settings (sound output ARC, format PCM), and the kernel requirement (vendor 6.1 with the fork commits + DT opt-in).

## Test plan

1. **CEC core only** (no PA, no Kodi), on blade3a (single port), then on the reComputer (two adapters: auto-selection must pick cec1/TX1; **ask the user first, it is a k8s node**); first stop any `cec-follower` / `cec-ctl -M`.
   - Claim LA4+5 and check them with `cec-ctl -d0` from another shell (non-exclusive read is OK).
   - TV standby → on: the daemon must answer power status, SAM, SAD, and `REQUEST_ARC_INITIATION` → `INITIATE_ARC`, and then see `REPORT_ARC_INITIATED`.
   - Verify audio with `arecord -D hw:CARD=rockchiphdmi0ar -f S24_LE -r 48000 -c 2 -d 5 x.wav`. No xruns expected; xruns mean a CEC loop (see Pitfalls).
   - Watch for SAM toggling: count `SET_SYSTEM_AUDIO_MODE` per minute; it must be ~0 in steady state.
2. **PulseAudio:** loopback to the USB sink (any USB card on blade3a, or the board's own output for a first test). TV remote volume → loopback volume; the TV shows the volume bar.
3. **Kodi:** screensaver → standby after X; wake → TV on + HDMI3 (from TV-off state and from TV-on-other-input state); remote keys; loopback muted while Kodi is the active source.
4. **Long run:** hours of YouTube on the TV; check xruns and drift (PA loopback adapts the rate).

## Pitfalls already hit

- **System Audio Mode ping-pong** (2026-12-16): `cec-follower -d0 -s` (emulating an audio system) together with a manual broadcast `cec-ctl --set-system-audio-mode sys-aud-status=on` drove the TV into an endless on/off loop: **184 toggles** in a few minutes. Each toggle disturbed ARC, giving `arecord` overruns, then EIO.
  - With cec-follower killed and only `--initiate-arc` sent, the capture was clean.
  - Rule: only answer the TV's `SYSTEM_AUDIO_MODE_REQUEST`, consistently; never broadcast SAM on our own initiative; one CEC owner only.
- `cec-follower` started with `timeout 60/900` silently disappears; ARC then stops after the next TV event, because nobody answers.
- `pkill -f <pattern>` inside `ssh host '...'` kills the ssh's own remote shell if the command line contains the pattern (exit 255). Use `pkill -x name`, or a pattern that can't match itself.
- **devmem on RK3588 HDMI/eARC registers panics the board** (SError): use the debugfs files.
- ARC needs the TV's **sound output set to "ARC"**: on "auto" the TV never sent ARC audio.
- The vendor spdifrx gives S24_LE data; before d07f21ba5446a, S16/S32 captures were garbage or quiet.

## Peer report: rk3588ng k8s implementation (kubernetes-clusters-remote, 2026-12-16)

Implemented in kohntarkosz-clusters, **uncommitted, nothing deployed, the cluster untouched**.

- **Files:** `kohntarkosz.rk3588ng.yaml` (versions entry `kodi-rockchip-cec-arc-pulse` = `trixie-20261216-1527`, include `^trixie-\d{8}-\d{4}$`; varsFromVersions `KODI_ROCKCHIP_CEC_ARC_PULSE_IMAGE_REPOSITORY/_IMAGE_TAG`; 4 vars), `kodi-rockchip/kodi-rockchip-helm-values.yaml.ftl` (@ftlvariable lines, controller `cec-arc-pulse`, kodi initContainer `set-kodi-cec`, kodi-data mount, kodi annotation), `066.tests/rk3588ng/kodi_cec_arc_pulse.groovy` (new).
- **Vars (rk3588ng):**
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED: true` (gate);
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_HDMI_PORT: "1"` → `KCAP_HDMI_PORT`;
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_STANDBY_MIN: "5"` → `KCAP_STANDBY_AFTER_SCREENSAVER_MIN`;
  - `KODI_ROCKCHIP_KODI_CEC_ENABLED: "false"` ("true"/"false"/""; "" = no init container, Kodi's files untouched). Repo rule "no defaults hidden in templates": set explicitly, not derived from the gate; its comment says "false while kodi-cec-arc-pulse owns CEC, true without it".
  - `KCAP_STANDBY_ONLY_IF_ACTIVE_SOURCE` hardcoded "true" in the template; all other KCAP_* left at image defaults.
- **DaemonSet:** controller `cec-arc-pulse`, forceRename → `kodi-cec-arc-pulse`, label `app.kubernetes.io/app: kodi-cec-arc-pulse`, hostNetwork + nodeSelector from defaultPodOptions (pinned like pulse), privileged, no command/args, 64Mi "a guess, not measured yet (2026-12-16)", env TZ + 3 KCAP_*, wait-for-pulse initContainer, `/dev` + `/run` via the existing hostPath globalMounts. No PVC/Service/ports.
- **Kodi-CEC toggle (option B):** kodi initContainer `set-kodi-cec` (kodi image, /bin/sh, **dependsOn seed-skeleton**: otherwise it would create `userdata/` on a fresh PVC and seed-skeleton would skip seeding), kodi-data at `/root/.kodi`, env `WANT=1|0`. Seds `enabled` in every `cec_*.xml` (inserts the line if missing), creates `cec__dev_cecN.xml` with only `enabled` for each `/dev/cec[0-9]*` without a file, `grep -H` for the log. Idempotent (checked locally with GNU sed; uses `0,/re/`, fine in the Debian kodi image). Restart on toggle: kodi pod annotation `kohntarkosz/kodi-cec-enabled: "<value>"`.
  - Kodi filling in defaults for a file with only `enabled`: unverified (the peer's understanding: peripherals.xml defaults, file ids override). **Watch the first start.**
- **Tests:** `./run.sh test rk3588ng`: 18 tests, 15 pass (incl. the new one, the app-template schema check and image_versions); **3 failures pre-existing** (checked before the change): `frigate.groovy`, `kodi_placement.groovy`, `kodi_skeleton.groovy`, stale (expect kodi on nanopct6lts / frigate on rek3588; the yaml now puts kodi on rek3588 and the vendor-kernel selector on blade3c). Left for the user.
- **Next deploy would change (namespace kodi-rockchip only):** new DaemonSet `kodi-cec-arc-pulse` on rek3588; kodi Deployment gets the init container + annotation → kodi restarts once, Kodi's CEC off in `cec__dev_cec0.xml`, `cec__dev_cec1.xml` created with enabled=0.
- **Commit split (their AGENTS.md):** 1) mechanism (template + test) with the controller disabled; 2) the rk3588ng vars that turn it on. Currently both live in the same uncommitted yaml. Commits + deploy = the user's call.

## Real rk3588ng run: no audio after a Fire TV wake (2026-12-16 16:48-17:02) and the fix

Log: `dumps/recomputer-rk3588/logs-arc-daemon/cec-arc-pulse-2026-12-16T15-59-47-658Z.log` (the k8s pod, image trixie-20261216-1527, standby 5 min).

- 16:48:50 screensaver standby worked (TV: mute toggle, ARC request + termination, STANDBY; loopback unloaded).
- While in standby **the TV bounces HPD about once a minute** (16:49:41, 16:50:46, ...); each time the kernel re-claimed LA4+LA5 fine.
- 16:57:20 **the user woke the Fire TV (not Kodi)**, which woke the TV. HPD bounced on a busy bus; dmesg `cec-dw_hdmi_qp: message 44 timed out` (16:57:31) = the claim poll for LA4. **The kernel CEC core unconfigures on a timed-out claim poll and never retries** (`cec_config_thread_func()` → `cec_config_log_addr()` -EINTR → `goto unconfigure`; only the next PA change re-claims). Left with PA 3.0.0.0 and no LAs (still so at 17:02, `cec-ctl -d1`). The TV's ARC request went to an unclaimed LA5 → no ARC → no audio.
- Also stale: `vol 56 muted (user)` from the TV's pre-standby mute. **The TV's mute pattern (from all logs):** before standby it sends mute, then GIVE_AUDIO_STATUS; at power-on it sends GIVE_AUDIO_STATUS and, seeing "muted", mute again to undo it. That power-on exchange was lost too.
- **Fix (user-approved, kodi-rockchip-deb 35f77cf, pushed; image `trixie-20261216-1607`):**
  - claim watchdog (`claimwatch.py`): valid PA but a wanted LA missing → re-claim after 3 s, then 10 s / 30 s / every 60 s; a 60 s self-check re-reads PA + LAs. After the re-claim the startup sequence asks the TV's power and sends INITIATE_ARC if it's on.
  - mute: at TV standby→on, clear the TV's mute and ignore TV mute toggles for 10 s (user's choice over "clear mute on standby"). ARC/SAM requests from a TV believed in standby mark it on.
  - 61 tests. **Not yet verified on the board.**
- The peer bumped the versions entry to `trixie-20261216-1607`, committed at the user's request as **1a94e81** in kohntarkosz-clusters (not pushed, not deployed) ( `./run.sh test rk3588ng` unchanged: 15/18, the same 3 stale tests fail). The DaemonSet itself is already committed in kohntarkosz-clusters at the user's request: **e7cef08** (added, switched off) + **7b2290f** (switched on for rk3588ng). Deploying = the user's call. The user chose to wait for the fixed image rather than restart the pod.
- Unrelated observation: `rx 15(Bcast) -> 5: FEATURE_ABORT [...]` from initiator 15 (an unregistered device) now and then. Harmless.

