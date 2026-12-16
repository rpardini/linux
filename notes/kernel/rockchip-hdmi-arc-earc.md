# Rockchip HDMI ARC / eARC (RK3588, RK3576, RK3538/RK3539, RK3528): research

Research 2026-12-15. No STATUS topic yet (user's choice: notes only). Nothing has been built or tested.

## Resume here

- **History consolidated 2026-12-16** into 6 commits (spdifrx, PHY, glue, Blade 3 DT, reComputer HDMI1-only DT, one PHY DEBUG commit); hashes below are pre-consolidation, kept on `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216`. Current list: `notes/media/kodi-cec-arc-pulse.md`.
- **State (2026-12-16): legacy ARC capture WORKS on blade3a with a vendor 6.1 debug kernel** (see "Debug kernel on blade3a"). eARC tried: discovery never completes (bad CMDC packets), parked. Next: clean up the debug patches into a proper ARC enablement (PHY sideband ARC mode, controller h14arc + GRF select, CEC-driven), and fix the spdifrx sample format.
- **Answer so far:**
  - The HW is there on RK3588/RK3576 (and RK3538).
  - **But the board reference circuit is "ARC yes, eARC no"** (the Seeed reComputer RK3588 schematic note, see Boards), so **legacy ARC is the realistic first target.**
  - The vendor kernel is unfinished: eARC entry point with no caller, and the PHY eARC mode is ignored.
  - Mainline has only register defines and DT clocks/IRQs.
  - Enablement can be generic. It's SoC code plus one opt-in per board in DT (see "Board-specific or generic?").
- **Main development target: Mixtile Blade 3, unit `blade3a` (root@192.168.66.145)** (user, 2026-12-15).
  - It is wired for eARC on HDMI0 (C440/C441, nets `HDMI0_eARC+/-`), the only HDMI TX port.
  - It will be connected to a TV that does **both ARC and eARC**.
  - Vendor and mainline kernels can be switched freely on it (user).
  - Port mapping: HDMI TX0 → `SPDIF_RX0` (0xfde08000), GRF `VO1_CON4`, PHY `hdptxphy0` / `hdptxphy_hdmi0`.
  - Board history, boot and extlinux habits: `rk3588-mixtile-blade3.md`. K12 is the upstream DT series. Its worktree is `kernel-rk3588-mixtile-blade3` (hdmi0 + `hdmi0_sound` already enabled).
- **Next step options (ask the user which):**
  1. **Proof of HW on blade3a** (vendor rk-6.1/rk-6.12 Armbian or mainline + debug hacks). Try legacy ARC first, then eARC: the Blade 3 has no "ARC only" note. See "First test plan".
  2. **Mainline SPDIF RX driver first.** It's independently useful, and nothing else works without it. Base it on the vendor `rockchip_spdifrx.c`.
  3. **RFC to dri-devel / linux-sound** on how to model eARC RX in DRM bridge + ASoC, before writing the state machine.
- **Test boards and who may touch them:**
  - **blade3a (main)**; blade3c (root@192.168.66.123) is a second Blade 3.
  - reComputer RK3576 devkit (K11, the user's own; ARC block present on the schematic).
  - NanoPC-T6 LTS: wired, but **the user's T6 LTS is production, hands off**.
  - reComputer RK3588: ARC-capable only once C192/C193 (TX0) or C203/C205 (TX1) are fitted. Probably DNP by default; check the board.
  - Needs a sink with ARC/eARC (TV or AVR/soundbar). Ask the user what they have.
- **Open questions for the user:**
  - ~~Which TV/AVR~~: answered, a TV with ARC and eARC on blade3a. Ask for its model, and whether CEC is enabled on it (needed for ARC).
  - Does a Rockchip HW design guide (RK3588/RK3576 "Hardware Design Guide", from the vendor SDK docs) explain "not support eARC"? Is it a silicon/PHY limitation or just this circuit? Not on disk; ask the user whether they have it.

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

## Sources and revisions

- **Kernel trees** (all in `kernel/`; read with `git grep <rev>` / `git show <rev>:<path>`, no checkout needed):

  | Tree | Revision |
  |---|---|
  | linux-next | `kernel-linux-next/master` = next-20261214 (`18bc3012f24c`) |
  | Collabora | `kernel-collabora-rk3588/rockchip-devel` (`262aae1ad925`, 2026-12-14); worktree `kernel-collabora-rockchip-devel/` |
  | rockchip-linux `develop-6.12` | `470f9dccbdc4` |
  | rockchip-linux `develop-6.1` | `77168c8d5ab8` |
  | Armbian forks | `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2`, `rk-6.12-rkr1.1` (same ARC/eARC state as the vendor trees) |

  - The rockchip-linux branches were fetched to FETCH_HEAD only (there's no remote for them in `remotes.tsv`). If the objects are gone, refetch: `git fetch https://github.com/rockchip-linux/kernel develop-6.12 develop-6.1`.
- **TRM:** `reference-material/Rockchip RK3588 TRM V1.0 Part{1,2}.pdf`.
  - The TRM line numbers below are from `pdftotext -layout` output. Regenerate with `pdftotext -layout "<pdf>" out.txt`.
  - Page numbers come from the TRM footers.
  - No RK3576 or RK3538 TRM is on disk.
- **Schematics:**

  | Board | Path |
  |---|---|
  | NanoPC-T6 LTS | `dumps/nanopc-t6-lts/schematics/NanoPC-T6_LTS_2310_SCH.pdf` (FriendlyElec wiki) |
  | reComputer RK3576 | `dumps/recomputer-rk3576/schematics/RECOMPUTER_RK3576_V1.0_SCH_2026.pdf` (Seeed) |
  | Meko R35 | `dumps/meko-r35/schematics/rk3539_emcp_347_00_v20_20260320.pdf` |
  | Mixtile Blade 3 v1.2.0 | `dumps/mixtile-blade3/Schematic_Blade_3_v1.2.0.pdf` (HDMI on p19 "HDMI TX eARC", SoC sideband p11) |
  | reComputer RK3588 V1.0 | `dumps/recomputer-rk3588/schematics/RECOMPUTER_RK3588_V10_0119.pdf` (downloaded by the user; the Seeed URL returns 403 to curl) |

## TL;DR

- **HW yes on RK3588, RK3576 and RK3538.**
  - The Synopsys DW HDMI QP **TX** controller has an eARC **RX** controller (CMDC + DMAC) and legacy HDMI 1.4 ARC.
  - Direction: the board is the HDMI source and eARC/ARC receiver, and the TV or AVR sends audio back to it. In eARC terms, the TV is the "eARC TX" and the board is the "eARC RX".
  - The sideband uses dedicated balls `HDMI_TXn_SBDP/SBDN`, shared with eDP AUX.
  - Audio lands in an on-die SPDIF RX.
- **HDMI RX (hdmirx): no ARC/eARC transmitter.** The board can't feed a soundbar from its HDMI-in side.
- **Boards:**
  - NanoPC-T6 LTS: wired on TX0 and TX1.
  - reComputer RK3576: wired (a schematic block is literally titled "HDMI TX ARC").
  - reComputer RK3588: wired on TX0/TX1, with a design note: "Not support eARC, but supports ARC, these two capacitors need to be stuffed if it is necessary to support ARC."
  - That note is identical on both ports and reads like Rockchip reference-design text. So eARC on these boards is at least doubtful, and ARC is the safe target.
  - Meko R35: not wired.
  - **Mixtile Blade 3: wired for eARC on HDMI0** (nets named `HDMI0_eARC+/-`, no "ARC only" note). This is the main target.
  - R58X-Pro: unknown.
- **Vendor kernel: unfinished.**
  - `dw_hdmi_qp_set_earc()` exists with no caller.
  - Its PHY "eARC mode" request is silently ignored by the Rockchip glue.
  - The `rockchip_spdifrx` driver and nodes exist but aren't connected to HDMI.
  - Nothing does legacy ARC.
- **Mainline:**
  - Register defines and the binding/dtsi `earc` clock and IRQ only.
  - No Rockchip SPDIF RX driver.
  - No ARC/eARC code.
  - Nothing on lore.

## Hardware (RK3588 TRM)

- **HDMI TX, Part2 24.1/24.2 (around p.2605, txt around line 161090):**
  - "Support eARC function. The eARC TX uses the HPD and utility lines of the HDMI connector to receive audio samples from HDMI sink to HDMI source, along with bidirectional control data packets."
  - The block list has "EARC: eARC Rx Controller", "SRI: S/PDIF Rx Interface" and "IRI: I2S Rx Interface".
  - 24.3.4 (txt around line 161337): eARC RX audio output is selectable as S/PDIF or I2S, up to 8 channels.
  - 24.6.4 "eARC Programming Model" (txt around line 183193): CMDC discovery, heartbeat, transactions, DMAC receive, and the PHY interface timing in Table 24-9.
- **Registers:**
  - `EARCRX_CMDC_*` start at 0x1800 of the HDMI TX block, followed by `EARCRX_DMAC_*` and `EARCRX_0/1_INT_*` (txt around lines 163104-163470).
  - The IRQs `irq_hdmitx{0,1}_oearcrx` (Part1 txt lines 1530/1534) are the `earc` interrupt in DT.
- **Pins** (Part2 txt around lines 159721/182763):
  - `hdmitx0_sbdp` = ball `HDMI_TX0_SBDP/eDP_TX0_AUXP` and `hdmitx0_sbdn` = `HDMI_TX0_SBDN/eDP_TX0_AUXN`; TX1 is the same.
  - These are PHY balls with no IOMUX.
  - Board wiring: connector pin 14 (Utility/HEAC+) → series cap → SBDP; pin 19 (HPD/HEAC-) → series cap → SBDN. HPD keeps its own DC path to the HPD input.
- **PHY (Samsung HDPTX combo):**
  - The sideband offers legacy ARC RX (`o_aux_arc_rxdata`), eARC differential RX (`o_earc_dmac_rxclk/rxdata`) and CMDC common-mode TX/RX (Part2 txt around line 159792).
  - The eARC-mode sequence is in Part2 27.6.2, Table 27-6 (txt around line 203311).
- **`HDPTXPHY_GRF_CON0`** (Part1 p.952-953, txt line 62768):

  | Bit | Name | Meaning |
  |---|---|---|
  | 0 | `hdptx_mode_sel` | 0 = `earc_tx_mode`/`earc_rx_mode`/`aux_tx_mode` driven by the HDMI TX **controller**; 1 = driven by the eDP controller or GRF |
  | 2 | `earc_tx_mode` | "CMDC transmission" |
  | 3 | `earc_rx_mode` | "CMDC receiver" |
  | 4 | `aux_tx_mode` | |

  - Mainline sets `HDPTX_MODE_SEL` to 0 in HDMI mode (`phy-rockchip-samsung-hdptx.c:1756`) and 1 for DP (`:1728`).
  - So in HDMI mode the HDMI TX controller drives the PHY's CMDC modes itself (inference from the TRM text).
- **`VO1_GRF_VO1_CON4`** (0x10, HDMI TX0; Part1 txt line 52255) and `VO1_GRF_VO1_CON7` (0x1c, TX1):

  | Field | Bits | Meaning |
  |---|---|---|
  | `hdmitxN_select_sao_spdifrx` | 7:6 | "ARC serial audio output to SPDIF": `01` = PHY `aux_arc_rxdata` (legacy ARC); `10` = PHY `earc_or_arc_dmac_rxdata`; `00`/`11` (reset 0) = controller `oearcrx_dmac_sao_spdif` (eARC RX output) |
  | `hdmitxN_earc_selcru` | 8 | eARC bit clock from the PHY (0) or the CRU (1) |
  | `hdmitxN_dbgearc_mod` | 9 | debug |
  | `hdmitxN_dbgcmdc_ack` | 10 | debug |

  - `VO1_GRF_VO1_STS4/6` (txt around lines 52702-52811): `oearctx_h14arc_sel` (1.4 ARC active), DMAC/CMDC enables.
  - The vendor and mainline glue only touch other bits of CON4/7 (HDMI21 mode, HDCP1.4 mem): `RK3588_HDMI21_MASK` BIT(0), `RK3588_HDMI_HDCP14_MEM_EN` BIT(15).
- **SPDIF RX** (Part1 24.5, txt line 102645): "SPDIF_RX0/SPDIF_RX1 are connected to HDMI TX Controller0/HDMI TX Controller1 respectively, while SPDIF_RX2 is connected to HDMIRX."
  - They are on-die with no pins: 0xfde08000 / 0xfde10000 / 0xfde18000, VO1 power domain.
  - Clocks `MCLK/HCLK_SPDIFRX0..2` are already in mainline `clk-rk3588.c`.
  - **The capture path is:** connector → HDPTX sideband → (controller eARC RX | legacy ARC) → GRF select → SPDIF_RXn → DMA → ALSA capture.
- **HDMI RX (ch.25):** no ARC/eARC TX found (negative grep). Its audio exits as I2S/SPDIF into the SoC (SPDIF_RX2).
- **RK3576** (no TRM; DT only):
  - Same IP: the hdmi node has `CLK_HDMITX0_EARC` and an `earc` IRQ (mainline too).
  - Vendor `spdif_rx0`/`spdif_rx1` have external pinctrl.
  - `spdif_rx2` (0x27d30000, VO0 domain, `hclk_vo0_root`) is probably the HDMI-attached one (inference; confirm in the RK3576 TRM if one turns up).
- **RK3538/RK3539** (vendor DT):
  - The hdmi node has an `earc` IRQ and `CLK_HDMITX_EARC`.
  - A dedicated `spdif-rx@fdb20000` (`rockchip,rk3538-spdifrx`) has clocks `MCLK_SPDIF_ARC_RX_SRC`/`HCLK_SPDIF_ARC_RX`.
  - The CRU has `CLK_EARCRXPHY_*` and `mclk_from_earcrx_to_sai1`.
  - A separate "eARC PHY" sits next to the HDMI 2.0 PHY (R35 schematic: balls K19/K20/1E8 = RFU1..3).
- **RK3528:** nothing about eARC/SPDIF RX in the vendor DT. Mainline has no RK3528 HDMI TX yet (see `rk3528-rk3538-mainline-display-decode-estimate.md`).

## Boards

| Board | ARC/eARC wiring | Details |
|---|---|---|
| NanoPC-T6 LTS (rev 2310) | **Yes, TX0 and TX1** | p26/27: pin 14 → C9861/C9877 (1µF 0201) → `HDMIn_TX_SBDP`; pin 19 → C9862/C9878 (1µF) → `HDMIn_TX_SBDN`. HPD: pin 19 → R9922 1.2K → 2SK3018W (Q20, 47K R9921 to GND) → Q19 → `HDMITXn_HPDIN_M0` (10K pull-ups to 3V3). ESD LESD8D5.0CB1T5G on pins 14/19 (an agent said 20 pF, not checked against the datasheet). No eDP connector, so SBD* is HDMI-only. HDMI-In pin 14 NC. No SPDIF RX pin wired |
| reComputer RK3576 V1.0 | **Yes, TX0** | p28 "28.VO-HDMI TX", block "HDMI TX ARC": C132 1µF 0402 SBDP → J12 pin 14; C131 1µF SBDN → pin 19. HPD: pin 19 → R186 1K → 2SK3018 Q13 (R187 47K to GND) → Q14 → `HDMI_TX_HPDIN_M0` (47K pull-ups to 3V3_S0). Note "Cj<=0.2pF" by J12, so low-capacitance ESD (TPD1E10B06, ESDFSA0402V05). No eDP connector. No HDMI RX |
| Meko R35 (RK3539) | **No** | Pin 14 NC. eARC PHY balls RFU1..3 NC. Pin 19 → R5000 20K → `HDMI_TX_HPDIN_H`, no caps, no FETs. The net name `HDMITX_HPDIN/HDMITX_SBDN` is only a label |
| reComputer RK3588 V1.0 | **ARC only (by design note), caps probably DNP** | Sheet 31 "VO-HDMI2.1_TX*2", block "HDMI TX eARC". TX0: SBDP → C192 (1µF 6.3V X5R 0201) → `HDMI0_TX_SBDP0` → pin 14; SBDN → C193 (1µF) → `HDMI0_TX_SBDN0` → pin 19. HPD: pin 19 → R285 1K → 2SK3018 Q23 (R290 47K to GND) → Q22 → `HDMITX0_HPDIN_M0` (47K pull-ups to 1V8_S0). TX1: C203/C205, R306/R307, Q32/Q31. ESD TPD1E10B06, "Cj<=0.2pF". Red note on both: *"Not support eARC,but supports ARC, these two capacitors need to be stuffed if it is necessary to support ARC."* The caps aren't marked DNP on the sheet, but the note implies they aren't fitted (check the BOM or the board). HDMI RX (sheet 30): pin 14 = CEC-port net, no ARC. No eDP, no SPDIF RX pins |
| **Mixtile Blade 3 v1.2.0** | **Yes, HDMI TX0, labelled eARC** | p19 block "HDMI TX eARC". One HDMI TX connector J3B on HDMI0. SBDP → C440 (1µF 0201) → `HDMI0_eARC+` → pin 14; SBDN → C441 (1µF 0201) → `HDMI0_eARC-` → pin 19. No DNP/NC mark on C440/C441, but the Seeed sheet had none either, so check the board visually (two 0201 caps near J3B). HPD: the same 2SK3018 Q13/Q14 chain (R188 1.2K into the gate, R189 47K to GND, R178/R179 47K pull-ups to 3V3_S0) → `HDMITX0_HPDIN_M0`. This is the reference topology, not a special eARC network. ESD on the sideband/HPD/DDC/CEC nets: ED10..ED14 GESDU5V0Y1 (no Cj note); data-lane ESD SE03NRC14HA, "Cj<=0.2pF". TMDS 499R level-shift switched by `HDMI0_TX_ON_H` (GPIO4_B1; HDMI2.0 on, FRL off). HDMI TX1/eDP1 sideband: "If not used: Floating" (TX1 not used as HDMI). HDMI RX J3A: pin 14 unconnected. No SPDIF RX pins |
| Meko R58X-Pro | unknown | No schematic on disk |

- The NanoPC-T6 (non-LTS) probably shares the T6 LTS HDMI design (unchecked).

## Blade 3 DTs (as of 2026-12-15)

- **Armbian vendor `rk-6.1-rkr7.2` / `rk-6.12-rkr1.1`, `rk3588-mixtile-blade3.dts`** (identical in both; `rk3588-blade3-v101-linux.dts` just includes it):
  - Enabled: hdmi0 (`enable-gpios = <&gpio4 RK_PB1>`, `cec-enable`), hdptxphy_hdmi0, dp0, dp1, hdmirx_ctrler (`hdmirx-det-gpios` GPIO1_D5).
  - Sound cards: `hdmi0-sound` (i2s5_8ch), `hdmiin-sound` (i2s7_8ch), `dp0/dp1-sound` (spdif_tx2/tx5).
  - `spdif_rx0/1/2` are disabled in the dtsi. No spdif_rx card, nothing about arc/earc.
  - In rk-6.1 the cards are at lines 47-84 and the ports at 655-690.
- **Mixtile 5.10** (`kernel-mixtile/mixtile/blade3/debian11/kernel5.10`, `rk3588-blade3-v101-linux.dts`): the same ports, HDMI-in via simple-audio-card + dummy codec. No spdif_rx or earc.
- **Mainline K12 worktree** (`kernel-rk3588-mixtile-blade3/.../rk3588-mixtile-blade3.dts`):
  - hdmi0 (around line 251): `frl-enable-gpios = <&gpio4 RK_PB1 GPIO_ACTIVE_LOW>`, pinctrl `hdmim0_tx0_{cec,hpd,scl,sda}` + `hdmi0_tx_on_h`.
  - `hdmi0_sound` is enabled (around line 271), along with `hdmi_receiver` and `hdptxphy0`.
  - No spdif_rx, no DP.
- **ARC enablement on the Blade 3 needs, per tree:**
  - An `spdif_rx0` node (mainline: new; vendor: already in the dtsi) set to `okay`.
  - An ARC capture card, simple-audio-card with a dummy codec or `rockchip,hdmi`-style, linking `spdif_rx0` and hdmi0.
  - The driver bits listed under "What's missing".

## Board-specific or generic?

**Mostly generic.** All three wired boards (T6 LTS, reComputer RK3576, reComputer RK3588) use the same Rockchip reference topology:
- 1µF series caps on SBDP/SBDN.
- Pin 19 shared with a 2SK3018 two-stage HPD level shifter: about 1K series into the gate, 47K pull-down.

The wiring that works is the Rockchip reference topology: both RK3588 and RK3576 boards above use the same circuit, with only part values differing. That leaves very little for each board to describe.

- **Generic (SoC/driver):**
  - The sideband balls are fixed per HDMI TX port. There is no pinmux, so no pinctrl in DT.
  - The capture SPDIF RX is fixed per port (RK3588: TX0→RX0, TX1→RX1), with no pins either. It belongs in the SoC dtsi, possibly as a phandle from the hdmi node or found by the HDMI driver.
  - GRF selection (`VO1_CON4/7`), the controller eARC RX, the PHY sideband/CMDC mode, the eARC clock and the IRQ are all SoC-level, and the clock/IRQ are already in the dtsi.
  - HPD sensing already goes through the existing per-board `hdmim*_tx*_hpd` pinctrl or HPD GPIO. eARC discovery needs HPD from the TV, which the driver already tracks.
- **Board-specific (only these):**
  1. **Is it wired at all?**
     - Pin 14 → cap → SBDP and pin 19 → cap → SBDN: R35 isn't, the T6 LTS and reComputer RK3576 are.
     - A DT has no way to tell this today, so ARC capture must be **opt-in per board**. Without wiring, eARC discovery just times out and legacy ARC would capture silence, but userspace would still see a dead capture device.
     - The natural opt-in is the usual pattern: `&spdif_rx0 { status = "okay"; }` plus a sound card node, like today's `hdmi0_sound` + `&i2s5_8ch`. Alternatively a boolean on the hdmi node, but a new property needs binding review. The sound-card/status pattern needs none.
  2. **eDP vs HDMI on that PHY.** If a board uses `HDMI_TXn` as eDP (`edp0`), its SBD* pins are eDP AUX and ARC is impossible. The DT already says so (edp enabled vs hdmi enabled), so the driver can tell.
  3. **Signal quality.** The T6 LTS ESD is reportedly 20 pF, against the reComputer's ≤0.2 pF note.
     - ARC is single-ended S/PDIF at up to about 6 MHz on pin 14, while eARC is differential up to about 50 MHz (inference).
     - So the T6 LTS may work for ARC and fail for high-rate eARC, which is not knowable without testing.
     - There's no DT knob for this. At most a board could opt into "ARC only".
- **eARC vs ARC is effectively a board property.**
  - The reComputer RK3588 note says this reference circuit supports ARC, not eARC.
  - Likely reasons (inference):
    - The HPD level shifter (about 1K + FET gate + 47K) loads the HEAC- common-mode signal.
    - The 1µF series caps and the lack of a proper HEAC termination/impedance network don't meet the eARC differential spec.
    - Or Rockchip doesn't support eARC on RK3588 at all, despite the TRM listing it.
  - So: implement legacy ARC first, generically. Treat eARC as an optional, separately opt-in capability that only a board with a known-good eARC circuit enables. None is known today.
- **Conclusion:** one SoC-level implementation (PHY + bridge + SPDIF RX + glue) plus a 2-3 line per-board DT opt-in. No per-board driver code.

## Vendor kernels (develop-6.1 / develop-6.12; Armbian rk-6.1-rkr7.2 / rk-6.12-rkr1.1 identical)

- **`dw_hdmi_qp_set_earc()`**, `drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c:1407` (6.12; `:1419` in 6.1):
  1. `hdmi->phy.ops->set_mode(..., HDMI_PHY_EARC_MASK = BIT(29), true)`, then PHY enable.
  2. Unmask `EARCRX_CMDC_DISCOVERY_{TIMEOUT,DONE}_IRQ` in `EARCRX_0_INT_MASK_N`.
  3. Set `EARCRX_CMDC_DISCOVERY_EN` and `EARCRX_CONNECTOR_HPD` in `EARCRX_CMDC_CONTROL`, then wait 100 ms on `earc_cmp`.
  4. `EARCRX_DMAC_PHY_CONTROL=1`; `EARCRX_CMDC_SWINIT_P`; `EARCRX_DMAC_CONFIG=0xf3`, `CONTROL0=0x63`, `CONTROL1=0xff`.
  5. `CMDC_CONFIG0 |= XACTREAD_STOP_CFG|XACTREAD_RETRY_CFG|DSCVR_EARCVALID0_TO_DISC1|XACT_RESTART_EN`.
  6. `DMAC_CHSTATUS_STREAMER1=0x1b0e`, `STREAMER4=0xf2000000`, the others 0.

  Other facts about it:
  - It came in b73433e36e58 "drm/rockchip: Add dw-hdmi-qp driver" (Algea Cao, 2021).
  - It's `EXPORT_SYMBOL_GPL`, with the prototype at `include/drm/bridge/dw_hdmi.h:406`.
  - **No caller in any tree.**
- **The PHY eARC mode is never applied.**
  - The vendor glue's `dw_hdmi_rk3588_phy_set_mode()` (`dw_hdmi_qp-rockchip.c` around line 4651) handles only `HDMI_MODE_FRL_MASK`. `HDMI_EARC_MODE` BIT(29), at line 176, is defined and never used.
  - The vendor HDPTX PHY never writes `SB_EARC_EN`, `SB_EARC_CMDC_EN` or `SB_EARC_AFC_EN`. It only sets `SB_TG_EARC_DMRX_RECVRD_CLK_CNT=0xa` and `SB_EARC_SIG_DET_BYPASS=1` in its sideband init (around lines 1791-1798; mainline has the same around lines 1645-1652).
  - **So even the vendor eARC path is incomplete** (inference: possibly fine if the controller drives the CMDC modes through `hdptx_mode_sel=0`, but `SB_EARC_EN` is never set by anyone).
- **IRQ and clock:** the eARC IRQ (platform IRQ index 2) is requested (`dw-hdmi-qp.c` around lines 5228/5234) with hardirq/thread handlers that fill `earc_intr` and complete `earc_cmp`. The glue gets the optional `earc` clock with `devm_clk_get_optional_enabled` (line 1582).
- **Legacy ARC:** no code. Nothing programs `VO1_CON4[7:6]`.
- **`sound/soc/rockchip/rockchip_spdifrx.c`:**
  - A generic receiver: `rockchip,rk3308-spdifrx`, with SoC compatibles (`rockchip,rk3588-spdifrx`, ...) falling back to it.
  - It has FS-change detection and rate estimation. Recent commits: 4ca85fc61745, bb3fd4709b1f, d75d18f67bb5, 70d3a4345581, cdb007ff0cee.
- **Vendor DT nodes:**
  - RK3588 `spdif_rx0` @fde08000 (`rk3588s.dtsi:5764`, `dmas = <&dmac0 21>`, VO1 domain), plus `spdif_rx1`/`spdif_rx2` in `rk3588.dtsi:213/230`.
  - RK3576 `rk3576.dtsi:3765/5430/5447`.
  - RK3538 `spdif_rx@fdb20000`.
  - RK3572 nodes (6.12 only).
  - No board links an SPDIF RX to HDMI. Only `rk3572-evb.dtsi` and RK3308 boards have spdif-rx cards, on external connectors.
- **RK628 bridge:** the only "ARC" code is an `arc_enable` sysfs flag plus a skip-HPD-plugout workaround (e5c8e1cc2f04, 8008e8505874; Jason Zhang 2024). It isn't relevant here.
- **CEC:** no ARC logic. ARC negotiation is left to userspace.

## Mainline / Collabora

- **dw-hdmi-qp:**
  - `dw-hdmi-qp.h` has the full `EARCRX_*` map (CMDC at 0x1800, DMAC, INT). `dw-hdmi-qp.c` only uses `.max_register = EARCRX_1_INT_FORCE`, from the original library 5bd0d8e687bf.
  - No ARC/eARC code.
  - `dw_hdmi_qp-rockchip.c` supports only rk3576 and rk3588.
- **Binding** `rockchip,rk3588-dw-hdmi-qp.yaml`: an optional `earc` clock ("EARC RX biphase clock") and an `earc` IRQ, wired in `rk3588-base.dtsi`, `rk3588-extra.dtsi` and `rk3576.dtsi`. No audio-consumer link.
- **CEC:** merged (`CONFIG_DRM_DW_HDMI_QP_CEC`, `drm_hdmi_cec_helper`). The CEC core only validates the ARC opcodes, and userspace (`cec-ctl`, libcec) does the negotiation.
- **HDPTX PHY:**
  - Same `SB_EARC_*` defines and the same two writes. No ARC/eARC mode and no API to request one.
  - The 2024-01 v1 PHY series had an `earc_en` flag carried in `bus_width`. Cristian dropped it along with FRL/10-bit because the generic PHY API had no clean way to carry it: https://lore.kernel.org/r/ba848de7-1a20-47ee-9013-10500eb3da00@collabora.com
  - Mainline later grew `phy_configure_opts_hdmi` (TMDS rate, bpc) and FRL handling is in Collabora's tree. An ARC/eARC sideband flag would extend that.
- **SPDIF RX:**
  - No Rockchip SPDIF RX driver or binding in mainline.
  - The RK3308 `rockchip_spdifrx` submission (2021-10, Mark Brown replied) was never merged: https://lore.kernel.org/r/20211024094317.1641949-2-t123yh@outlook.com
  - Only `spdif-tx` nodes exist in the dtsi.
- **Collabora `rockchip-devel`:** about 250 commits over next (FRL 953f457ff732/58cb8e7305e8, TxFFE, HDMI audio serialisation 9f13c4fe1b40). None touch ARC, eARC or SPDIF RX.
- **Lore:**
  - The RK3588 HDMI TX v1 cover listed eARC as an IP feature and left audio, CEC and HDMI 2.1 out of scope: https://lore.kernel.org/r/20240601-b4-rk3588-bridge-upstream-v1-0-f6203753232b@collabora.com
  - Binding patch, with Andy Yan saying `earc` is a generic Synopsys clock: https://lore.kernel.org/r/20240601-b4-rk3588-bridge-upstream-v1-12-f6203753232b@collabora.com
  - No ARC/eARC threads at all for Rockchip, dw-hdmi-qp or snps_hdmirx.
- **Generic infrastructure to reuse:**
  - CEC uAPI ARC opcodes and feature bits.
  - eARC ALSA rates, including `SNDRV_PCM_RATE_128000` (merged): https://lore.kernel.org/r/20240628122429.2018059-1-jbrunet@baylibre.com
  - dw-hdmi-qp TX audio (Detlev Casanova): https://lore.kernel.org/r/20250117164815.67253-2-detlev.casanova@collabora.com
  - The only mainline eARC/ARC receiver is NXP `sound/soc/fsl/fsl_xcvr.c` (i.MX8MP): an ASoC CPU DAI on its own XCVR block that does ARC and eARC. It is the reference for the ALSA model and controls. Latest patch: https://lore.kernel.org/r/20261214081435.2822997-1-shengjiu.wang@oss.nxp.com
  - There is no DRM / hdmi-codec ARC/eARC API.

## What's missing (mainline, RK3588/RK3576 first)

Priority: **legacy ARC first** (items 1, 2 ARC mode, 3 ARC part, 4, 5, 6), then eARC.

1. **SPDIF RX driver + binding** (`rockchip,rk3588-spdifrx`, `rockchip,rk3576-spdifrx`, maybe the RK3308 base).
   - Port the vendor `rockchip_spdifrx.c`, using the 2021 RK3308 review as a guide.
   - Add dtsi nodes `spdif_rx0/1/2`, disabled, VO1 domain, no pinctrl on RK3588.
   - Standalone value: RK3576 `spdif_rx0/1` have external pins.
2. **HDPTX PHY:** enable the sideband in ARC or eARC mode alongside HDMI TMDS/FRL, covering the `SB_EARC_EN`/`AFC`/`CMDC` bits and whatever Table 27-6 lists.
   - API options: a flag in `phy_configure_opts_hdmi`, or a PHY submode.
   - Needs agreement with Vinod (PHY) and Cristian.
3. **dw-hdmi-qp bridge:**
   - The eARC RX state machine (24.6.4): CMDC discovery on HPD, heartbeat, capability-data (RXCAP) read/write, latency, DMAC enable, `earc` IRQ handling and the loss/re-discovery path. The vendor function is only a happy-path seed.
   - Legacy ARC mode, the `h14arc` path.
   - It must keep running while video modes change, because the PHY is reconfigured per mode.
4. **Rockchip glue:**
   - GRF `VO1_CON4/7[7:6]` source select (eARC vs ARC) and `earc_selcru`.
   - The `earc` clock (already requested).
   - The RK3576 equivalents, which are unknown without the RK3576 TRM. Diff the vendor RK3576 glue.
5. **Audio side:**
   - A capture card: SPDIF RX as the CPU DAI, linked to the hdmi port.
   - ALSA controls or a jack for link state (off / ARC / eARC), channel status and format.
   - eARC carries LPCM 2-8 ch up to 192k and compressed HBR. Legacy ARC carries S/PDIF 2 ch PCM or compressed.
6. **Control plane (design question for an RFC):**
   - Legacy ARC needs CEC `Initiate ARC` (userspace), and then something has to switch the path. That needs a kernel hook, for example an ALSA control or sysfs, or acting on CEC messages in the adapter.
   - eARC is driven by HPD and CMDC, with no CEC, so it can start automatically when enabled in DT.
   - Nobody has proposed a model yet.
7. **RK3538/RK3539/RK3528:** HDMI TX itself isn't in mainline yet. RK3538 has a separate eARC PHY and `spdif_rx`, so its ARC/eARC work comes later.
8. **HDMI RX as an ARC transmitter:** impossible (no hardware).

## First test plan (not started; ask the user before touching any board)

0. **Precondition:** the board is **blade3a** (decided).
   - Check that C440/C441 are fitted (visual, near J3B).
   - Get the TV model; turn on CEC/ARC/eARC in the TV menu.
   - The other boards, for reference:
   - reComputer RK3576: ARC caps fitted per the schematic.
   - reComputer RK3588: check whether C192/C193 are fitted first.
   - NanoPC-T6: caps on the schematic.
   - Start with **legacy ARC (step 4)**, since the reference circuit claims ARC only.
1. **Board and kernel:** blade3a on the Armbian vendor kernel (rk-6.1 or rk-6.12; `spdif_rx0` and the eARC IRQ/handlers are already there) or on mainline with the K12 DT plus a ported spdifrx. TV on HDMI0.
2. **eARC:**
   - Add a debugfs or sysfs hook calling `dw_hdmi_qp_set_earc()` and log "discovery done/timeout".
   - If discovery times out, also set `SB_EARC_EN`/`SB_EARC_CMDC_EN` in the PHY. Dump the PHY SB regs and `VO1_GRF_STS4/6` with devmem (as in the K37 hdmirx debugging).
3. **Capture:**
   - Enable the SPDIF RX node for that port (Blade 3 / RK3588 HDMI0: `spdif_rx0`; RK3576: find out which, probably `spdif_rx2`).
   - Add a simple-audio-card with a dummy codec, then `arecord -D hw:X -f S16_LE -r 48000 -c 2`, with the TV playing PCM stereo.
4. **Legacy ARC:**
   - Set `VO1_CON4[7:6]=01` with devmem, put the PHY sideband in ARC mode, and run `cec-ctl --playback` / `cec-ctl --audio-system`.
   - Answer the TV's `Request ARC Initiation` with `Initiate ARC` (or `cec-follower`), then capture from the same SPDIF RX.
5. **Outcome:** this proves the HW path and gives the PHY register list before any mainline design work.
