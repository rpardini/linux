<!-- notes: excerpt of old text -->

# RK18: ARC bring-up on the boards, eARC attempt, product design (2026-12-16)

Removed: the title, the "Resume here" block, and the research that follows (now [`research.md`](research.md)).
Full text: `git show 9506d5f:notes/kernel/rockchip-hdmi-arc-earc.md`.

A session record. Commit hashes are pre-consolidation, and the `earc` debugfs and DEBUG bridge code are gone.
Its board access rules are superseded by the stricter ones in [`README.md`](README.md).

## blade3a vendor-kernel session (2026-12-16)

- Board: Armbian-armsurvivors trixie, `6.1.172-vendor-rk35xx` on NVMe, mainline U-Boot on eMMC. New host key.
- Installed on the board: v4l-utils (cec-ctl/cec-follower), edid-decode, alsa-utils, sox, i2c-tools. busybox `devmem` is there; `CONFIG_SND_SOC_ROCKCHIP_SPDIFRX=y`, `SND_SIMPLE_CARD=y`, `DUMMY_CODEC=y`, `STRICT_DEVMEM=y` (IO not strict).
- TV: EDID "Beyond TV", mfg "XXX"; CEC OSD "Living room TV", vendor 0x6d746b ("mtk", MediaTek TV SoC), **CEC 1.4**, so no CEC 2.0 feature bits for ARC. EDID audio: LPCM 2ch 32/44.1/48, AC-3 6ch, E-AC-3 6ch, MAT/TrueHD 8ch.
- Topology: TV 0.0.0.0; Fire TV Stick 1.0.0.0; **blade3a 3.0.0.0 (TV HDMI 3)**. CEC works (`cec-ctl --playback`, `-S`).
- `VO1_GRF_VO1_CON4` (0xfd5a8010) / `STS5` (0xfd5a8044) read 0 from devmem, but that is the gated GRF clock (see below), not real state.
  - Correction: the HDMITX0 eARC/ARC status bits are in **STS5** (0x44): h14arc_sel 28, dmac_phy_rcv_en 27, cmdc_rx_en 26, cmdc_dataout_drv_en 25, sb_rdy 24. Not in STS4/6.
- **Panics while poking with devmem (2026-12-16), two SErrors:**
  - panic-1 (`dumps/mixtile-blade3/uart/panic-1.txt`): **my bug, not eARC.** The address was passed as decimal and busybox devmem parsed it as hex (`x5 = 0x4259846000`), so it read past the end of RAM. **Always pass hex `0x...` addresses to busybox devmem.**
  - panic-2 (`panic-2.txt`): a real eARC-block fault.
    - Reads OK: 0x1800=0x07040004 (CMDC_CONFIG0), 0x1804=0x00d1d074, 0x1808=0x10 (CMDC_CONTROL: HEARTBEAT_LOSS_EN), 0x181c=0, 0x1820=0, 0x182c=0, 0x1c00=0.
    - 0x1828 failed; 0x1c08 was followed by an SError.
    - The vendor `hdmi_reg_table` (dw-hdmi-qp.c around line 4549) skips exactly those offsets (it lists 0x1800-0x1820, 0x182c, 0x1840-0x1940, 0x1960-0x1a60, 0x1b00, 0x1c00, ...). **Only read offsets from that table.** DMAC regs past 0x1c00 probably need the DMAC enabled first.
  - The `clk_hdmitx0_earc` clock **is** enabled at boot (held as "earc" by fde80000.hdmi).
- **VO1_GRF reads 0 and ignores writes from userspace:** its `pclk_vo1_grf` gate is enabled by syscon only around each regmap access. So `CON4`=0 / `STS5`=0 above mean nothing; read and write it from kernel code (or keep the clock on).

### Debug kernel on blade3a (2026-12-16)

- Code: uncommitted changes in `kernel-rk61-fixes/` (branch `nyanmisaka-rk-6.1-rkr7.2-fixes` @746a1a622a0c8), build dir `.build-blade3` (board `/boot/config`, `LOCALVERSION=-vendor-rk35xx`, `DTC_FLAGS=-@`). Installed as `/boot/vmlinuz-6.1.172-vendor-rk35xx` + `rk3588-mixtile-blade3.dtb`; originals kept as `*.orig`.
  - PHY (`phy-rockchip-samsung-hdptx.c`): the existing vendor debugfs `/sys/kernel/debug/dri/0/hdmi0/phy` (dump + raw "reg val" writes) also takes `arc` / `earc` / `sboff`. Sideband init in HDMI mode = `rk_hdptx_dp_aux_init()` minus AUX, plus ARC (SB_REG0104[3:2], SB_REG011F[0]) or eARC (Table 27-6: SB_REG0109=5, SB_REG0120[1:0], pwm_afc 0xc).
  - Bridge (`dw-hdmi-qp.c`): `/sys/kernel/debug/dri/0/hdmi0/earc`. Read = safe dump (vendor-table offsets only) + VO1 GRF CON4 / STS5 through syscon. Write = `sel N`, `selcru N`, `swinit`, `hpd N`, `h14arc N`, `discover`, `dmac [force]`, `off`. The eARC IRQ thread logs EARCRX_0_INT_STATUS.
  - DT: `&spdif_rx0` okay, plus card `rockchip-hdmi0-arc` (simple-audio-card, spdif_rx0 + rockchip,dummy-codec), ALSA card 1.
- Facts:
  - **In HDMI mode the vendor PHY never brings the sideband up** (SB_REG0104=0, sb_rdy=0). `echo arc > phy` brings it up: sb_rdy=1, video unaffected.
  - **`EARCRX_CMDC_CONTROL` bit 0 = `EARCRX_H14BARC_ACTIVE`** (TRM). Legacy ARC = sideband up + `sel 1` + discovery (timeout) + `h14arc 1`: STS5 then shows h14arc=1.
  - `discover` produced EARCRX_0_INT_STATUS 0x200 (DISCOVERY_TIMEOUT) almost immediately, with the TV's eARC setting unknown. The IRQ path works.
  - The vendor `dw_hdmi_qp_set_earc()` writes `EARCRX_CMDC_SWINIT_P` (BIT 27 of GLOBAL_SWRESET_REQUEST 0x40) into EARCRX_CMDC_CONFIG0: a vendor bug.
  - `RESET_MANAGER_STATUS0` (0x50) has the EARCRX clock-domain init bits (bit 20 = DMAC earc_bpclk). It reads 0 throughout. DMAC regs past 0x1c00 likely fault until it's 1.
  - CEC (`cec-ctl --audio --feat-source-has-arc-rx` + `cec-follower`, `--initiate-arc`): the TV requested SADs (AC-3, AAC, DTS, E-AC-3), "ARC is initiated", System Audio Mode on then off.
  - **But no S/PDIF lock**: SPDIFRX SYNC STATUS 0, and `arecord -D hw:1,0` fails with EIO. Unknown yet: is the TV transmitting (audio output setting, content playing), is the PHY RX right, are C440/C441 fitted.
- **LEGACY ARC WORKS on blade3a (2026-12-16)**, with the TV's sound output forced to "ARC" (it was "auto"; output format "auto"; eARC is a separate setting under Inputs, off) and the Fire TV playing YouTube. So C440/C441 are fitted.
  - SPDIFRX: SYNC STATUS 1, SAMPLE RATE 48000, LINER PCM 1. `arecord -D hw:1,0 -c 2 -r 48000` works.
  - Recipe (after boot):
    1. `echo arc > /sys/kernel/debug/dri/0/hdmi0/phy`
    2. `E=/sys/kernel/debug/dri/0/hdmi0/earc; echo "sel 1" > $E; echo discover > $E` (timeout), then `echo "h14arc 1" > $E`
    3. `cec-ctl -d0 --audio --osd-name blade3a --feat-source-has-arc-rx`, then `cec-follower -d0 -s &`, `cec-ctl -d0 -t0 --initiate-arc`, `cec-ctl -d0 -t15 --set-system-audio-mode sys-aud-status=on`
  - **Sample format:** the vendor spdifrx DMA delivers **24-bit right-justified in 32-bit** (`0x00XXXXXX`, low byte 0 for 16-bit sources) whatever format is asked for. Asking for S16_LE gives pairs of half-words. Sign-extend the low 24 bits to get real levels: peak 0.85 FS, RMS 0.106 FS.
  - Capture saved: `dumps/mixtile-blade3/arc/arc-capture-2026-12-16.wav` (8 s, 24-bit, 48 kHz stereo).
  - **The user listened to the WAV and confirmed it's the correct audio.**
  - Debug patches committed (local, not pushed) on `nyanmisaka-rk-6.1-rkr7.2-fixes`, subjects marked DEBUG, to clean up later: b95505d423e3b (PHY), 023b413decbb5 (bridge), a63d0144e269c (DT). Backup branch `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-arc-20261216`.
  - The user wants **stereo only** (2ch LPCM over ARC is enough), no Dolby/IEC61937. The TV's output format can be forced to "PCM".
  - **Legacy ARC still works with the TV's eARC setting ON** (the TV falls back to ARC): lock at 48k, real audio.
- **eARC (2026-12-16): no luck, parked.**
  - Setup: `echo earc > phy` (sb_rdy ok), `sel 0`, then `hpd 0` + `discover` re-armed every 2 s (`/root/earc-loop.sh`). The TV's eARC was switched on (HPD toggled around then).
  - Every discovery fails with DISCOVERY_TIMEOUT about 250 ms after arming. EARCRX_0_INT_STATUS is 0xe200 (sometimes 0x8200): bits 13-15 = CMDC RXPKT_BADPREAMBLE / BADSYNC / INCOMPLETE. The same happened **before** the TV's eARC was on, so it's probably line noise or our own echo, not TV traffic.
  - STS5 `cmdc_dataout_drv_en` was never 1: we may never drive the common-mode line.
  - No change with `selcru 1`, with SB_REG0105 |= 0x18 (ovrd + earc_cmtx_en), or with SB_REG0123 = 0xc3 (earc_rx_mode / dmac_en overrides).
  - RESET_MANAGER_STATUS0 (0x50) stays 0 throughout.
  - Hints that on-chip eARC isn't supported by Rockchip: the vendor 6.12 tree ships an **ITE IT6621** external eARC RX codec driver (`sound/soc/codecs/it6621/`) and has no on-chip eARC user; the Seeed RK3588 reference note says "Not support eARC, but supports ARC"; the Blade 3 HPD level shifter loads pin 19 (HEAC-).
  - Ideas if it's ever resumed: decode the CMDC packet errors with a scope on pins 14/19; find the IT6621 reference boards; ask Rockchip.

### Automatic ARC in the vendor kernel (2026-12-16)

- Commits on `nyanmisaka-rk-6.1-rkr7.2-fixes` (after the 3 DEBUG ones; the user PRs separately later):
  - d07f21ba5446a spdifrx: S24_LE only when the IP version is below 0x23123506. RK3588 SPDIF_RX0 reports version `0x00000100`.
  - 5f413c322922b PHY: `rockchip,hdmi-arc` → sideband ARC init after every HDMI power-on.
  - c4aa66f7769d2 bridge: `dw_hdmi_qp_arc_start/stop()`; the IRQ thread sets H14BARC on discovery timeout.
  - 0008452ce6fcd glue: `rockchip,hdmi-arc` on the hdmi node → GRF sel 1 + arc start after PHY on, stop before PHY off. Off switch `/sys/module/rockchipdrm/parameters/hdmi_arc`. Fixed a HIWORD_UPDATE() precedence bug: it doesn't parenthesize its value.
  - c76c90f43e225 Blade 3 DT opt-ins.
- Boot result: `ARC: active (legacy HDMI 1.4b ARC)` about 0.26 s after the sideband comes up, sao_sel 1, h14arc 1, with no debugfs writes. Only the CEC handshake (userspace) remains.
- **CEC pitfall: System Audio Mode ping-pong.** `cec-follower -s` plus my broadcast `--set-system-audio-mode on` sent the TV into an endless on/off loop (184 toggles). That made ARC unstable: arecord overruns, then EIO. With cec-follower killed and only `--initiate-arc`, a 6 s capture was clean. **The daemon must answer the TV's System Audio Mode requests consistently and never fight its state.**
- **Mode change** (modetest 4K → 1080p → 4K): each switch logs `ARC: off` → sideband init → `ARC: active` (about 0.3 s gap). The TV keeps ARC running; capture is fine afterwards.
- **TV standby → on** (2026-12-16, no cec-follower, only a `cec-ctl -M` monitor): the kernel saw one HDMI re-enable (`ARC: off` / `active`), re-armed by itself. The DRM connector stayed "connected".
  - CEC from the TV:
    - standby: `REQUEST_ARC_TERMINATION`, then `STANDBY` broadcast;
    - power-on: polls + `GIVE_DEVICE_POWER_STATUS` to 5, `GIVE_OSD_NAME` / `GIVE_DEVICE_VENDOR_ID` / `GIVE_PHYSICAL_ADDR`, `SYSTEM_AUDIO_MODE_REQUEST`, `GIVE_SYSTEM_AUDIO_MODE_STATUS`, `REQUEST_SHORT_AUDIO_DESCRIPTOR`, **`REQUEST_ARC_INITIATION`**, `ROUTING_CHANGE` / `SET_STREAM_PATH` / `REQUEST_ACTIVE_SOURCE`.
  - The Fire TV (LA 8) also queries the audio system: `GIVE_SYSTEM_AUDIO_MODE_STATUS`, `GIVE_DEVICE_POWER_STATUS`, ...
  - Nobody answered (no daemon), so ARC stayed off until a manual `--initiate-arc`; after that, capture was clean.
  - **The daemon must answer all of these.** Re-initiating ARC on `REQUEST_ARC_INITIATION` is the "re-claim at TV power-on".
- Gotcha: `pkill -f <pattern>` inside an `ssh host '...'` command also kills the ssh's own remote shell when the command line contains the pattern (exit 255).

### reComputer RK3588 ARC DT (2026-12-16)

- 80fdc2a164cae (pushed): `rk3588-recomputer-rk3588-devkit.dts` gets `rockchip,hdmi-arc` on hdmi0/hdmi1 + hdptxphy0/1, `spdif_rx0/1` okay, cards `rockchip-hdmi0-arc` (TX0 → spdif_rx0) and `rockchip-hdmi1-arc` (TX1 → spdif_rx1). The dtb builds; untested.
- The user builds in CI and tests it themselves: **the board is in a k8s cluster, never touch it.**
- Risk: the schematic note says the ARC caps (TX0 C192/C193, TX1 C203/C205) "need to be stuffed" for ARC, so they may be DNP. If there's no lock, check those caps.
- **Board facts (2026-12-16, read-only checks; board `root@192.168.66.178`, k8s node: read-only unless the user says otherwise):** vendor 6.1 kernel (Armbian, with the ARC commits) + mainline U-Boot.
  - 29e11d407bdf4 fixes my bug: a shared dummy codec meant `rockchip-hdmi1-arc` failed (-19, "already bound"). Needs the next CI build.
  - **HDMI0 DDC is dead on this unit.** Every controller I2C transfer times out; `i2cget -y 9 0x50` returns zeros; `EDID block 0 is all zeroes`. HPD works. The same TV cable/port works on the T6 and Blade 3.
    - Ruled out: pinmux (HDMI0 CEC/HPD/SCL/SDA on GPIO4_C1/B5/B7/C0 = schematic), enable GPIO / switched 5 V (none in the schematic), IO voltage (RK3588 hardware-selected, VCCIO6 = 3.3 V), clocks (identical to Blade 3).
    - Schematic DDC: 2SK3018 Q20/Q21, 10K to VCC_3V3_S0, 1.5K to VCC_5V0 via B5819WS D61; pin 18 from VCC_5V0 via D60, no switch. `HDMI0_TX_ON_H` (GPIO4_B1) only switches the TMDS 590R level-shift FETs Q25-Q28.
    - Only DT difference vs Blade 3: `ddc-i2c-scl-high/low-time-ns = 9625/10000`, a slower bus (unlikely cause).
    - Suspect HDMI0 DDC hardware on this unit.
    - Without an EDID there's no CEC physical address, so no ARC on HDMI0.
  - **HDMI1 works:** 256-byte EDID, `i2cget -y 10 0x50` = 0x00 0xff. The HDMI1 PHY sideband comes up in ARC mode automatically (`fed70000.phy`, sb_rdy ok). The ARC test on HDMI1 waits for the CI build with 29e11d407bdf4 (card `rockchip-hdmi1-arc` → spdif_rx1) and needs C203/C205 fitted. CEC for HDMI1 = /dev/cec1 probably. cec-ctl isn't installed (read-only box).
- **ARC WORKS on reComputer RK3588 HDMI1 (2026-12-16)**, with a new CI kernel (incl. 29e11d407bdf4) + "edge" mainline U-Boot in MTD.
  - Both cards register: `rockchiphdmi0ar` (card 5) and `rockchiphdmi1ar` (card 6). `/dev/cec1` = HDMI1, PA 3.0.0.0; `/dev/cec0` (HDMI0) has PA f.f.f.f (no EDID).
  - `cec-ctl -d1 --audio --osd-name recomputer --feat-source-has-arc-rx`, then `cec-ctl -d1 -t0 --initiate-arc` → TV `REPORT_ARC_INITIATED`.
  - SPDIFRX sync 1, 48 kHz, LPCM; a 5 s S24_LE capture holds real audio (peak 0.25 FS). So C203/C205 are fitted on this unit, or ARC doesn't need them.
  - Capture: `dumps/recomputer-rk3588/arc/arc-capture-hdmi1-2026-12-16-s24le.wav` (S24_LE in 32-bit WAV; most players read it fine, sox shows it 48 dB low).
  - With nothing playing on the TV: sync 0, and arecord returned all zeros (no EIO this time).
  - Without a follower, the CEC core sent FEATURE_ABORT to the TV's GIVE_DEVICE_POWER_STATUS: the daemon must answer it.
- Test recipe for the user: CEC handshake (`cec-ctl -d<N> --audio --feat-source-has-arc-rx`, `cec-ctl -t0 --initiate-arc`; no cec-follower, no manual SAM broadcast), TV sound output = ARC, then `arecord -D hw:CARD=rockchiphdmi0ar,DEV=0 -f S24_LE -r 48000 -c 2 -d 5 x.wav` (or `rockchiphdmi1ar` for TX1). The cec device for HDMI1 is probably /dev/cec1.

## Product goal and design (user, 2026-12-16)

- **Full daemon spec: `notes/media/kodi-cec-arc-pulse.md`.**
- **Simplification finding (2026-12-16):** with ARC active, `echo off > earc; echo "sel 1" > earc` (CMDC_CONTROL 0x10, h14arc 0, discovery off) **still captures clean audio**. The PHY ARC override + GRF routing are enough; the controller discovery/H14BARC dance isn't needed. Done: 0d206bea04b72 (on top, pushed) reverts the controller commit c4aa66f7769d2; the glue now only sets the GRF route. Kodi DPMS must be off, because ARC dies with the HDMI PHY (see the daemon notes).

- **Goal:** the TV's audio (YouTube, Netflix, ... on the TV itself) plays out of big speakers on a USB sound card attached to an RK3588 board (Blade 3, or later a Meko R58X-Pro, wiring untested, no schematic). The board runs kodi-rockchip-gbm + PulseAudio (system mode) + sendspin in containers (compose or k8s), is always on, and never suspends. HDMI carries video only; Kodi and sendspin play to PulseAudio → USB speakers.
- **Kodi's own audio (option 1b):** Kodi plays straight to USB. The ARC loopback is muted while the Blade is the TV's active input, so Kodi's sound (which the TV echoes back over ARC) isn't doubled.
- **Kernel** (on `nyanmisaka-rk-6.1-rkr7.2-fixes`, pushed for Armbian builds; the user PRs it separately later):
  - With a DT opt-in, the ARC hardware path comes up by itself when HDMI is up: PHY sideband ARC, GRF sel 1, discovery timeout → h14arc. Redone after every mode change and hot-plug.
  - An off switch (ALSA control or similar).
  - Fix the spdifrx sample format.
  - Userspace does only CEC.
- **Daemon `kodi-cec-arc-pulse`:** in kodi-rockchip-deb, `Dockerfile.kodi-cec-arc-pulse`, GHA workflow, compose service. Python via uv (like sendspin), CEC through direct ioctls (no libcec), pulsectl, Kodi raw JSON-RPC :9090. **All configuration through env vars.**
  - Owns `/dev/cec0` (exclusive initiator + follower) with Playback (4) + Audio System (5) addresses. **Kodi's own CEC must be disabled** (libcec would get EBUSY); the user turns it off later.
  - Replaces Kodi's CEC:
    - Kodi wake / screensaver off → Image View On + Active Source, verified to land on HDMI 3 (with retries).
    - Screensaver on for X minutes → TV Standby. X configurable; "only when the Blade is the active source" configurable.
    - TV-remote keys forwarded to Kodi (now).
  - ARC:
    - answers Request ARC Initiation / System Audio Mode;
    - announces LPCM 2ch only (test the actual format);
    - re-claims ARC when the TV powers on.
  - TV-remote volume/mute changes **only the ARC loopback stream's** volume; reports Audio Status to the TV.
  - Loads `module-loopback` (ARC card → USB sink) itself; mutes it while the Blade is the active source.
  - The TV has an audio delay setting, for lip-sync.
- **Order:** kernel first, then the daemon (test with `--dry-run` + cec-ctl on blade3a before involving Kodi).
