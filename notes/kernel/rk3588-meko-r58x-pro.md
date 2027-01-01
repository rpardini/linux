# K30: Mekotronics R58X-Pro (RK3588) upstream DT

- Branch `b4/rk3588-mekotronics-r58x-pro` (b4 prep, cover strategy commit), worktree `kernel-rk3588-meko-r58x-pro`, base `kernel-torvalds/master` (v7.4-rc2+). Check that it applies on `kernel-mmind/v7.5-armsoc/dts64` before sending.
- Sources:
  - Armbian DT: `armbian-build/patch/kernel/archive/rockchip64-7.4/dt/rk3588-mekotronics-r58x-pro.dts`. The u-boot v2026.10 `dt_upstream_rockchip` copy is the series v4 DTS as it is (2026-12-14), without the Armbian DP audio nodes.
  - Vendor 6.1 DT: `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3588-blueberry-edge-v12{.dtsi,-maizhuo-linux.dts}` (+ `rk3588-blueberry.dtsi`).
  - No public schematic exists.
- Not in the series: the VK2C21 segment LCD (stays in Armbian only).

## Resume here (sent v4 2026-12-08)

- **2026-12-22 vendor image:** GNOME + Chrome with hardware decoding, tested OK by the user; Plymouth now enabled in the board file. See [rockchip-vaapi + Chrome](../media/rockchip-vaapi-chrome.md).
- **2026-12-16 lore check:** no replies on v4; Sashiko v4 still unknown (Pending on 2026-12-08, HTTP 429 on re-fetch).
- **U-Boot Recovery key → MaskROM (2026-12-14): built, idle reading OK; key held → boot loop, fixed by U8 (SOC_CON1 + recovery-button), board-tested OK 2026-12-14 (RAMBOOT); board default = Mask ROM, ums action commented out in the -u-boot.dtsi (tested).** See "U-Boot Recovery key" under Armbian.
- **Sent v4 2026-12-08** by the user: `<20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be@pardini.net>`, tag `sent/20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4-v4` (= local tree); b4 now at revision 5. v4 = v3 + krzk Acks on 1/3, 2/3 + dial `pcfg_pull_none` (Sashiko v3). Sashiko v4 pending at first fetch; re-run `scripts/20-lore.sh all K30`.
- **Sent v3 2026-12-05** by the user: `<20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net>`, tag `sent/20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4-v3`. v3 = vdo 0x1c46 + `usbdp_phy0_dp_out`, `PDO_FIXED_DATA_SWAP`, headphones on LOUT2/ROUT2. No human replies on v1–v3 yet (checked 2026-12-05).
- **Sashiko v3 (2026-12-05), 1 finding on 3/3, Medium, RESOLVED in local v4:** `key-volume-down/up` are `GPIO_ACTIVE_HIGH` (GPIO3_C6 / GPIO3_D0) while `dial_pins` sets `pcfg_pull_up`; Sashiko assumes normally-open switches to ground, so keys "always pressed" and inverted, and suggests `GPIO_ACTIVE_LOW` or pull-down/none. Same lines in v1/v2 (not flagged then) and in the Armbian DT. Board check 2026-12-05 (Armbian edge 7.4-rc5, read-only): `/sys/kernel/debug/gpio` shows both lines `in lo` at rest despite the pull-up, `evtest --query` = not pressed; evtest 2026-11-19 gave clean UP/DOWN pairs. So the keys behave correctly: something holds the lines low at rest (dial contacts closed to ground at detent, where the pull-up is needed, or a strong external pull-down). Vendor 6.1 DT: same `GPIO_ACTIVE_HIGH`, no pinctrl for the pins (our `pcfg_pull_up` came from Armbian commit "add gpio-keys for the big dial in the front", 2026-02). **Dial test 2026-12-05** (gpio-keys unbound, libgpiod, rebound after): at rest both lines read low with bias pull-up, pull-down and disabled alike, so they're actively driven low. Turning the dial: one direction pulses only GPIO3_D0 (Vol+), the other only GPIO3_C6 (Vol-), one clean high pulse per detent (5-95 ms), no overlap between lines. So it's not a raw quadrature encoder: something (encoder IC/MCU) gives push-pull, active-high CW/CCW pulses. `GPIO_ACTIVE_HIGH` + gpio-keys is correct; the pull-up is pointless (fights the driver at rest). **Fix (user, 2026-12-05): `pcfg_pull_none` in `dial_pins`**, amended into the v4 DTS commit (backup `backup/b4-meko-r58x-pro-pre-dial-pull-20261205`), CHECK_DTBS W=1 clean, dt-check-style unchanged; v4 cover changelog "Drop the pull-up on the volume dial GPIOs ... (Sashiko)" (user-approved wording, 2026-12-05; backup `backup/b4-meko-r58x-pro-pre-v4-cover-sashiko-20261205`); cover keeps "Tested on the board with v7.4-rc4" (user). **v4 ready locally; the user sends it later (2026-12-06).** rotary-encoder rejected: it needs quadrature (one line toggling up/down nets zero) and reports EV_REL/ABS, not volume keys. Armbian `extensions` commit "rockchip64-7.4: mekotronics-r58x-pro: no pull-up on the volume dial GPIOs". **Board test 2026-12-05:** Armbian edge 7.4-rc5 kernel+dtb debs from that commit installed, `armbianEnv.txt` `fdtfile` back to the packaged `rk3588-mekotronics-r58x-pro.dtb` (was the lout2-test copy; backup `armbianEnv.txt.bak-20261205-pre-dial-pull`). pinconf-pins: gpio3-22/24 `input bias disabled`, lines `lo` at rest; evtest: 9 clean KEY_VOLUMEUP and 8 clean KEY_VOLUMEDOWN press/release pairs, no cross-talk, nothing stuck after. **No reply to Sashiko at all, on-list or off (user, 2026-12-06)**: lore precedent is one-liners only, and Krzysztof has publicly complained about Sashiko noise ("Stop false review statements", 2026-05-16, <ad139e54-a7f0-4d09-832c-6b2bf2e93e03@kernel.org>); the v4 changelog credit is the answer.
- **Sent v2 2026-11-23** by the user: `<20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net>`, tag `sent/20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4-v2`; b4 branch now at revision 3 (HEAD identical to the v2 tag). Sent earlier than the planned ~11-27 hold. Cover [3] links dw-dp v12 (the tested version).
- **v2 feedback (fetched 2026-11-23, re-checked 2026-11-26):** Sashiko v2: all 3 patches reviewed, no findings. No human replies on v1 or v2 yet (Rob's bot, Krzysztof, Conor, Heiko). Next: wait for review; re-run `scripts/20-lore.sh all K30` periodically.
- **Local for v3 (2026-11-26, not sent):** after Sebastian's "arm64: dts: rockchip: USB-C DP AltMode support" v1 (`<20261126-rockchip-usb-c-dp-altmode-v1-0-7991eb5bb426@collabora.com>`): DP altmode `vdo` 0xffffffff → 0x00001c46 (his patch 1: DFP_D, HBR3, receptacle, pin assignments C/D/E; 0xffffffff is the vendor value everyone copied), and the `usbdp_phy0_aux_out` label renamed to `usbdp_phy0_dp_out` to match his naming. The rest of the K30 graph already matches his layout. Amended into the DTS commit (backup `backup/k30-pre-vdo-20261126`); the same change was made to the Armbian K30 DT. For the v3 changelog. **Retested 2026-11-26** on Armbian edge 7.4-rc4 (rockchip64-7.4 with Sebastian's USB-C DP AltMode v1 + this DT): port vdo 0x00001c46, adapter enters DP alt mode, pin assignment D (C before with 0xffffffff), DRM DP-1 connected right after boot (OOB HPD cache works), console on the USB-C display confirmed by the user (Apple adapter, now an RTK "32V3H-H6A" 1280x720 monitor). USB 3 on the adapter alongside DP: SanDisk Extreme Pro at 5 Gbps on bus 9 (usbdp_phy0 USB side), 1 GiB direct read 206 MB/s, no resets, DP-1 stayed connected. Board extlinux `edge` → rc4 (backup `extlinux.conf.bak-20261126-pre-rc4`); rc3 edge is gone, the bleedingedge rc3 and vendor entries are still there. **v3 cover (2026-11-26, user-approved wording):** "Changes in v3" = vdo 0x1c46 as in [4], label rename per [4], re-tested alt mode + USB 3.0; [4] = Sebastian's USB-C DP AltMode v1; "Tested on the board with v7.4-rc4". Backup `backup/b4-meko-r58x-pro-pre-v3-cover-20261126`.
- **microSD dropped again (2026-12-04, user):** the 12-02 SD amend (GPIO0_D5 `vcc3v3_sd`, cd-gpios, no UHS) was tested and reverted. Card detect works, but GPIO0_D5 is not card power, and the card fails on vendor 6.1 too with three cards (including an EVO that once worked), so it's hardware (flat cable / SD daughterboard); see "SD tests (2026-12-04)". b4 branch reset to `backup/b4-meko-r58x-pro-pre-sdmmc-20261202` (tree + cover as before the SD change; pre-drop state in `backup/b4-meko-r58x-pro-pre-drop-sd-20261204`), so v3 = vdo 0x1c46 + label rename only. Armbian `extensions`: the "bring back sdmmc" commit dropped by rebase (backup `backup/extensions-pre-drop-meko-sd-20261204`; it was on armbian-armsurvivors/extensions, so the fork now diverges). If the cable/SD board gets fixed: retest on edge, cd-gpios GPIO0_A4 is known good, card power still unknown.
- **Learnings from K11 Sashiko v2 (2026-12-04, user):**
  - `PDO_FIXED_DATA_SWAP` added to the source PDO: source-only power role with `data-role = "dual"`, so device mode needs DR_Swap, and partners won't swap without the DRD bit. Amended into the DTS commit (backup `backup/b4-meko-r58x-pro-pre-dataswap-20261204`). CHECK_DTBS clean, dt-check-style unchanged. No board test (user). In the v3 cover changelog (user-approved wording; backup `backup/b4-meko-r58x-pro-pre-dataswap-cover-20261204`). Armbian `extensions` synced (commit "rockchip64-7.4: mekotronics-r58x-pro: USB-C source PDO advertises DR_Swap").
  - es8388 MCLK: **kept fixed at 48k (user, 2026-12-04) after a board test.** `system-clock-frequency = <12288000>` + `mclk-fs = <256>` constrains the card to 48 kHz. Tested on Armbian edge 7.4-rc5 (NVMe install, `armbianEnv.txt` `fdtfile`; fdtput-patched copy of the Armbian dtb, reverted, backup `armbianEnv.txt.bak-20261204-pre-mclk`):
    - Dropping `assigned-clocks`/`assigned-clock-rates` too (as on K11): card probe fails. simple-card passes the boot MCLK rate to `es8328 set_sysclk`, which only accepts 11.2896/12.288 MHz (and x2), so -EINVAL. Unlike es8311, the assigned rate must stay.
    - Dropping only `system-clock-frequency`: MCLK follows the rate, and 44.1k/48k/88.2k/96k play without errors. But the card then advertises 8k–192k, and 8–32k and 176.4/192k fail at hw_params with -EINVAL (fixed form: plug/PipeWire resample to 48k). Not checked by ear (silent at the jack, plug seating?).
    - Answer if a reviewer asks: same form as evb1/lubancat-5io; dynamic MCLK would need es8328 to constrain rates to its supported sysclk families first.
  - Not applicable: `&tsadc` okay is needed (rk3588-base.dtsi disables it); `analog-sound` stays (usual RK3588 name, user).
- **Headphone jack is on LOUT2/ROUT2 (2026-12-04, board + ear test, user):** on the fresh edge 7.4-rc5 install the jack was silent with default mixer levels (Output 1 at -30 dB, Output 2 at -30 dB, PCM -16 dB). Isolating: Output 2 at 0 dB + Output 1 min → audible, L/R correct; Output 1 at 0 dB + Output 2 min → nothing. The board has a single 3.5 mm jack. The 11-19 "OK" most likely came from the old install's saved ALSA state having Output 2 up; DAPM powers LOUT2 even unrouted (simple-card isn't fully routed), so the wrong routing didn't break playback, only the description (UCM etc. would raise Output 1). Fix: routing `"Headphones", "LOUT2"` / `"ROUT2"`, amended into the v3 DTS commit (backup `backup/b4-meko-r58x-pro-pre-lout2-20261204`), CHECK_DTBS clean; Armbian `extensions` commit "rockchip64-7.4: mekotronics-r58x-pro: headphone jack is on LOUT2/ROUT2". Retested by ear with an fdtput-patched dtb (`rk3588-mekotronics-r58x-pro-lout2-test.dtb`, currently the board's `fdtfile`; `armbianEnv.txt.bak-20261204-pre-mclk` has the plain one). Mixer saved with `alsactl store` (Output 2 = 30, PCM 192). Where LOUT1 goes is unknown.
- **History below is from the v1 → v2 cycle.**

- **Sent v1 2026-11-20** by the user: `<20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net>`, tag `sent/20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4-v1`; b4 branch now at revision 2. Next: collect feedback with `scripts/20-lore.sh all K30`, then prepare v2 if needed.
- **v2 readiness (checked 2026-11-23): ready, held until ~2026-11-27 (user).** `b4 prep --check` only MAINTAINERS; DTS identical to the tested `test/meko-dp-altmode-v2-20261120`; dt-check-style same documented exceptions; applies cleanly on mmind `v7.5-armsoc/dts64` (9dc1e2851750e). Alt mode nodes match the structure of LubanCat 4's, which Heiko applied (dbc094626a087). Cover [3] stays on dw-dp v12, the version tested; if v13 is out at send time, add a "tested with v12" note or update the link (user). `b4 prep --auto-to-cc` done 2026-11-23. It appended a second To/Cc block (without Sebastian) after "Changes in v2", which I removed with `--edit-cover`; backups `backup/b4-meko-r58x-pro-{pre,post}-auto-to-cc-20261123`. `b4 send -o` gives 4 messages, `[PATCH v2 n/3]`, same recipients as v1 (+ Sebastian), patatt-signed, user's SoB on 1–3; b4 flags all clear. **Fully ready; the user sends it themselves** (Claude never runs `b4 send`). Before that: refresh lore (`20-lore.sh all K30`), user unlocks gpg.
- **v1 feedback (fetched 2026-11-20):** no human replies yet. Sashiko (patch 3/3 only) found 3 issues; the bot also mailed them to devicetree@, Rob, Conor (`<sashiko-outbox-224280@kernel.org>`). See "v1 review feedback" below.
- **State before sending (for reference):**
  - Series: 3 patches + cover on `b4/rk3588-mekotronics-r58x-pro` (worktree `kernel-rk3588-meko-r58x-pro`), base torvalds master (v7.4-rc3 merge), user's SoB on all 3. Commit messages and cover approved by the user.
  - Checks (2026-11-20): `b4 prep --check` (only the MAINTAINERS warning), `CHECK_DTBS` clean, dt-check-style only documented exceptions, applies strictly on mmind `v7.5-armsoc/dts64` (see "Apply check on mmind"), `b4 send --dry-run` OK (4 messages, patatt-signed).
  - Recipients: To Rob Herring, Krzysztof Kozlowski, Conor Dooley, Heiko Stuebner; Cc devicetree, LKML, linux-arm-kernel, linux-rockchip, Sebastian Reichel.
  - To send: unlock gpg in the user's terminal, then `b4 send` in the worktree.
- **Cover:** short version approved 2026-11-20: no-schematic source line, dt-check-style exceptions, GMAC0 rgmii-rxid, Type-C (source only; mode-switch per [2]; reverse orientation needs Sebastian's pending dwc3 glue [1] + usbdp part3 [2]; no DP alt mode), "Tested on the board" sentence (eMMC/NVMe boot, both GbE, USB 3.0 over Type-C, HDMI/DP out, headphone audio, RTC, WiFi/BT, LEDs, keys, GPU (Panfrost), NPU (Mesa Teflon)), and "I used Claude for cleanups, ordering and naming, according to recent series lore." To edit: write the cover text **without** the b4 tracking block to a file, then `GIT_EDITOR="cp <file>" b4 prep --edit-cover` (passing the tracking block duplicates it and breaks b4).
- **DT changes since 2026-11-18:** `mode-switch` on usbdp_phy0; restored from the Armbian DT: `&pd_npu`/`&pd_gpu` domain-supply, pull-ups (pcie30x4-pwren, wifi-pwren, hdmirx-5v-det), WiFi host-wake pinctrl; names `led-0/1/2`, `dp-con`. See "Regression review" and the backup branches `backup/b4-meko-r58x-pro-pre-*-2026112*`.
- **armbian-build `extensions` (history reworked 2026-11-20, on top of the two PR'ed commits "carry over what landed on 7.3" and "bump edge to 7.4"):** rewrite of the pre-existing patches; Sebastian's series 1240–1246 (1243 inno-usb2 straight as v5, applied upstream) + 1247 clk POST_RATE_CHANGE fix (K32); Meko DT = K30 v2 (byte-identical); Meko DP audio (Armbian-only, see "DP audio"); `.csc` + LCD overlay; khadas-edge2 (K31) last. All patches went through `rewrite-kernel-patches` (388 applied, 0 problems). Backup of the old history: `backup/extensions-pre-history-rework-20261120`. Not pushed; the user cuts PRs with prtool.
- **Board (192.168.66.175 end0 / .174 end1, root ssh):** boots Armbian **edge** 7.4-rc3 (rockchip64 edge = 7.4 since 2026-11-20; same K30 board DT, Armbian dtb package) via `/boot/extlinux/extlinux.conf` (`default edge` = Armbian edge from the reworked `extensions` (DT with DP alt mode + DP audio, clk fix), `drm.debug=0x100`; entries `mainline` = previous bleedingedge 7.4-rc3 + series dtb, `vendor`, `mainline-altmode`, `vendor-dp0`; boot.scr as fallback; pre-edge config in `extlinux.conf.bak-20261120-pre-edge`). Sebastian's series are in the Armbian kernel. The edge dtb differs from the series dtb in SoC nodes from rockchip64 patches (CPU low OPPs, panthor 1 GHz GPU clocks, rkvdec) and the Armbian-only DP audio cards. extlinux.conf has `prompt 0` / `timeout 10` and no top-level `menu title` (2026-11-20, user: boot without waiting), so U-Boot boots `default` straight away and serial noise can't stop it; switch kernels by editing `default` from Linux (menu version: `extlinux.conf.bak-20261120-menu`). Tools: iperf3, evtest, alsa-utils, i2c-tools, gpiod, libdrm-tests, edid-decode, kmscube, docker (NPU image). modetest/kmscube need stdin held open (`sleep N | ...`). kmscube has no connector option: force the other connector off via `/sys/class/drm/cardN-*/status`.
- **Known, not ours:**
  - `sdhci-dwcmshc fe2e0000.mmc: Can't reduce the clock below 52MHz in HS200/HS400 mode` (x3 at boot, `dmesg --level err`): harmless intermediate state during eMMC init (Shawn Lin). Downgraded to dev_dbg by "mmc: sdhci-of-dwcmshc: downgrade HS200/HS400 clock-reduce message to dev_dbg" (Jun Yan), applied by Ulf 2026-10-30, linux-next 199a09a191be; not in 7.4. User: no Armbian patch needed.
  - fusb302 "IRQ: PD retry failed" spam at boot (also without Sebastian's series).
  - On mmind dts64, CHECK_DTBS warns about vop resets for every rk3588 board (mmind f245313cd545).
- **Not tested / not described (cover says nothing, answer "per schematic/vendor DT" if asked):** USB-A devices, SATA (no disk), RS232/RS485, HDMI-in (audio needs a DT card, see "HDMI-In audio"), mic (needs es8328 `slrck` driver fix), microSD (dropped). DP alt mode is not in v1, but works on the test branch (see "DP alt mode test 2").
- **Tested-by tags for Sebastian's series: all sent 2026-11-21**, see [`tested-by-pending.md`](tested-by-pending.md). dw-dp v12 got runtime/system PM review from Laurent Pinchart (2026-11-22, 14/23 and 16/23; details there): retest DP alt mode when v13 comes out.
- **Optional later:** es8328 slrck (0x2B) driver fix for capture; SD slot debug; decide whether DP alt mode goes back into v2 (works with the Apple adapter, `test/meko-dp-altmode-v2-20261120`); boot-time HPD race (below).

## v1 review feedback

Fetched 2026-11-20 (`scripts/20-lore.sh all K30`): `lore/topics/K30/mbox/v1.mbx` (cover, 3 patches, the Sashiko mail), `lore/topics/K30/sashiko/v1.md`. No human reviews yet (Rob's bot, Krzysztof, Conor, Heiko).

| # | Source | Sev | Finding | Precedent / check | Proposed for v2 |
|---|---|---|---|---|---|
| S1 | Sashiko 3/3 | High | `&usb_host1_xhci` overrides `phys`/`phy-names` to u2phy only. dwc3 then never calls `phy_init()` on the usbdp_phy1 USB3 PHY, so `rk_udphy_usb3_phy_init()` never runs `rk_udphy_u3_port_disable()` (usb_grf usb3otg1_cfg: disable U3, PIPE clock from UTMI). Possible hang/SError on xHCI access. | Turing RK1 (`rk3588-turing-rk1.dtsi`, the only other `dp-lane-mux = <0 1 2 3>` board) keeps the default phys and only sets `maximum-speed = "high-speed"` on `usb_host0_xhci`. On our board (7.4-rc3 bleedingedge, series dtb), `fc400000.usb` probes with no SError, but that may depend on bootloader state. The Armbian DT had neither the override nor `maximum-speed`. | drop the `phys`/`phy-names` override, keep `dr_mode` + `maximum-speed`; retest that host1 USB 2.0 ports enumerate and DP still works (done locally) |
| S2 | Sashiko 3/3 | Medium | `bt_wake_host_irq` (GPIO1_B0) has `pcfg_pull_up`, but the BT `host-wakeup` interrupt is `IRQ_TYPE_LEVEL_HIGH` (active high, idle low). A pull-up holds it in the active state. | Every other rk3588 board with a LEVEL_HIGH BT host-wakeup uses `pcfg_pull_down` (armsom-sige7, coolpi-4b, khadas-edge2, orangepi-5-pro). The pull-up came from the Armbian DT. | `pcfg_pull_down`; retest BT (done locally) |
| S3 | Sashiko 3/3 | Low | `&hdmi0` `frl-enable-gpios` (GPIO4_B1) has no pinctrl; pull left to bootloader. | rock-5b-5bp-5t and orangepi-5-plus add `hdmi0_tx_on_h: hdmi0-tx-on-h` (`<4 RK_PB1 RK_FUNC_GPIO &pcfg_pull_none>`) and a full `pinctrl-0` (`hdmim0_tx0_cec/hpd/scl/sda` + tx_on_h). | add the pinctrl as rock-5b does (done locally) |

**Local v2 (2026-11-20, user chose all three fixes; hold v2 until human review or ~1 week):**
- Amended the DTS commit on `b4/rk3588-mekotronics-r58x-pro`. Backup: `backup/b4-meko-r58x-pro-pre-v2-sashiko-20261120`. Patches 1/3 and 2/3 are unchanged.
- S1: dropped the `phys`/`phy-names` override. S2: `pcfg_pull_down`. S3: `hdmi { hdmi0_tx_on_h }` plus a full `pinctrl-0` on `&hdmi0`, names before pinctrl-0 (subarch practice).
- Checks: CHECK_DTBS clean. dt-check-style shows +1 `property-order` (pinctrl-names before pinctrl-0, documented exception). `b4 prep --check` gives only the MAINTAINERS warning.
- Board (dtb built with `-@`, installed as the `mainline` fdt; the v1 dtb was kept as `...r58x-pro.dtb.v1` on the board):
  - Host1 xHCI (fc400000) now registers only a 480M roothub; v1 also had a stray 5000M SS roothub. So the U3 port is now disabled through the PHY, which confirms S1.
  - DP-1 and HDMI-A-1 are connected. `frl-enable` is held by the driver. BT hci0 comes up with the BCM43752 patch loaded; GPIO1_B0 is pulled down.
  - Follow-up with devices in all ports: the host1 USB 2.0 port enumerates a SanDisk Extreme Pro at 480M (bus 3, 38 MB/s direct read). BlueZ was installed on the board: the BT scan finds 5 devices and the `host_wake` IRQ fires.
- Cover: "Changes in v2" filled in (3 Sashiko bullets). Backup before the cover edit: `backup/b4-meko-r58x-pro-pre-v2-cover-20261120`.
- **DP alt mode folded into local v2 (2026-11-20, user OK after the Apple adapter tests):** the test commit was squashed into the DTS patch (tree identical to `test/meko-dp-altmode-v2-20261120`). Backups: `backup/b4-meko-r58x-pro-pre-altmode-v2-20261120` (before squash), `backup/b4-meko-r58x-pro-pre-altmode-cover-20261120` (before wording). Checks: CHECK_DTBS clean; dt-check-style +1 `pinctrl-names` order (`&usbdp_phy0`, documented exception); `b4 prep --check` only MAINTAINERS.
  - Wording (approved): DTS spec line "USB Type-C with USB 3.0 and DP alt mode (FUSB302, source only)". Cover: alt mode sentence (dp0/VP1 via usbdp_phy0; with [1], [2] and dw-dp v12 [3], Apple USB-C to HDMI adapter, 1080p60 both orientations, USB 3.0 on the adapter too), "DP alt mode" in the tested list, `[3]` dw-dp v12 link, first v2 changelog bullet "Describe DP alt mode on the Type-C port (dp0 via usbdp_phy0)". Boot-time HPD race left out of the cover until investigated (user).
- **Boot-time HPD race: fixed by Sebastian's "drm/connector: Cache out-of-band hotplug events"** (2026-11-20). Lore v1 `<20260821-drm-connector-oob-hotplug-cache-v1-1-e92e146fdc7b@collabora.com>` (no v2 yet; Tested-by Igor Paunovic on OPi5+ with fusb302; Chaoyi Chen asked whether to cache only when no connector is found; Sashiko: possible out-of-order replay, cache never freed). v1 doesn't apply to 7.4 (context: `drm_utils.h` renamed to `drm_panel_quirks.h` by 1628e34ee666f, already in v7.4-rc3); Collabora `rockchip-devel` carries a rebased copy with the same change.
  - Cause: typec_displayport calls `drm_connector_oob_hotplug_event()` at ~3.2 s; no connector with that fwnode exists until dw-dp binds/DRM registers (~5.0–5.5 s), so the event is dropped and dw-dp's first detect says disconnected. "no extcon found" is from Armbian's rk3399 extcon patch, unrelated.
  - armbian-build `extensions`: `rk35xx-1246-drm-connector-cache-oob-hotplug-events-v1.patch` (Collabora copy + lore `Link:`), and the 7.4 Meko DT synced to local v2 with alt mode (two commits). Edge kernel built and installed on the board; extlinux `default edge` (Armbian's own dtb) with `drm.debug=0x100` on the edge entry (backup `extlinux.conf.bak-20261120-pre-oob-edge`).
  - Result (reboot with the Apple adapter plugged, reverse): Attention+HPD at 3.36 s, dw-dp bound 5.40 s, DRM registered 5.51 s, AUX/EDID from 5.63 s with no new Type-C event (= replayed cached HPD), adapter's second Attention 5.73 s (reaction to AUX), link trained HBR3 x2 at 5.74 s, console on DP-1. Stick at 5 Gbps.
  - Retests on the new edge build (2026-11-20, for the Tested-by replies): Apple adapter is an **A2119** (HDMI 2.0, "EMC 3279"). Dell U3415W on its HDMI input via the adapter: EDID max 3440x1440@50 (265.25 MHz; also @30), modetest 3440x1440@50 stable (user), and back on its own after a hot flip (link retrained HBR3 x2). RTL8156 2.5G NIC direct on Type-C, hot flips reverse → normal → reverse: 5 Gbps and 2.5G link each time, iperf3 from this VM ~1.8 Gbit/s to the board and ~1.0–1.2 Gbit/s back (needs arp_ignore/announce + a source policy route on the board, removed afterwards), no xHCI errors.
  - Tested-by for the OOB cache patch sent 2026-11-21. Next: remove `drm.debug=0x100` from the edge entry when done.
- armbian-build `extensions` 7.4 DT synced to local v2 (byte-identical again), as a separate commit "rockchip64-7.4: mekotronics-r58x-pro: DT fixes from review" (user's choice: not folded into the DT rework commit).

## DP audio (2026-11-20)

Works on edge 7.4-rc3 (Armbian, dw-dp v12) on **both** DP outputs, with a test overlay and a manual CRU mux workaround. User heard L/R correct on: full-size DP (dp1) → Dell U3415W DP input; Type-C DP alt mode (dp0) → Apple A2119 → Dell HDMI input. Baselines also heard: HDMI0 audio (I2S, dmac2) on edge and vendor; DP1 audio on the vendor kernel.

- **DT (test overlay, [`rk3588-meko-r58x-pro/meko-dp-audio-test.dtso`](rk3588-meko-r58x-pro/meko-dp-audio-test.dtso), installed as `overlay/meko-dp-audio-test.dtbo` on the edge entry):** dp0/dp1 `#sound-dai-cells = <1>` (dw-dp v12 binding: 0 = I2S, 1 = S/PDIF; SoC dtsi still `<0>`, Sebastian fixes it separately), `spdif_tx2` (dp0) / `spdif_tx5` (dp1) okay, two `simple-audio-card`s with codec `<&dpN 1>` and **`simple-audio-card,mclk-fs = <512>`** (as the vendor DT's `rockchip,mclk-fs`). Without mclk-fs the S/PDIF mclk stays at 393 MHz (driver only sets the rate in `set_sysclk`).
- Vendor DT routes DP audio the same way: `dp0-sound` = spdif_tx2 (disabled there), `dp1-sound` = spdif_tx5 (okay), mclk-fs 512.
- **Kernel bug found (CRU frac mux left on the gated fractional divider):** after boot `CLKSEL_CON(126)` (spdif5 mux) = 1 and `CLKSEL_CON(124)[1:0]` (spdif2 mux) = 1, i.e. the fractional divider, while CCF reports parent `_src`. The S/PDIF block gets no usable mclk, never raises its DMA request (PL330 ch waits for peripheral 22 forever, dmac1 IRQs don't move), playback fails with EIO after ~2 s.
  - Trigger (dyndbg `drivers/clk/rockchip/clk.c`): the CRU node's `assigned-clock-rates` sets PLL_AUPLL to 786432000; the PLL already runs at 786431991 and that's what it ends up at again. The clk core computes the subtree's new rates from the requested rate, so the spdif2/spdif5 fracs get **PRE_RATE_CHANGE** (14945847 → 14945848) and `rockchip_clk_frac_notifier_cb()` remuxes to frac; the actual rate doesn't change, so `clk_change_rate()` skips **POST_RATE_CHANGE** (`if (core->notifier_count && old_rate != core->rate)`) and the notifier never remuxes back. Log: two `event 1` at 0.0675 s with no `event 2`.
  - The notifier also doesn't handle ABORT_RATE_CHANGE.
  - Not reported upstream as far as lore shows (2026-11-20).
  - Workaround used: `busybox devmem 0xfd7c04f0 32 0x00030000` (spdif2 mux → src) and `busybox devmem 0xfd7c04f8 32 0x00030000` (spdif5 mux → src).
  - Fix candidates (not done): make PRE/POST symmetric in the core (POST when `old_rate != core->new_rate`), or have the Rockchip notifier not depend on POST (e.g. restore the mux when the rate turns out unchanged), or have the Rockchip PLL round to the rate it can actually produce. Affects any Rockchip frac+mux clock below a PLL whose assigned rate isn't exactly achievable.
- Ruled out by comparing vendor vs edge register dumps during playback: S/PDIF registers (CFGR/DMACR/XFER identical with mclk-fs), PL330 config, SYS_GRF SOC_CON6/7/12 (set to vendor values, no effect).
- **Don't poke SYS_GRF SOC_CON9 (0xfd58c324)** on this board: writing the vendor value 0x42 took both GMACs down (board alive, network dead until reboot).
- Board state (updated after the fix): edge entry has the Armbian dtb (DP audio cards built in), no test overlay, `drm.debug=0x100`; clk dyndbg removed (backups `extlinux.conf.bak-20261120-pre-dp-audio`, `…-pre-clkdbg`).
- **Fixed (2026-11-20):** clk core patch "clk: send POST_RATE_CHANGE whenever PRE_RATE_CHANGE was sent" (worktree `kernel-clk-post-rate-change`, branch `mainline/clk-post-rate-change` on v7.4-rc3; `clk_change_rate()` sends POST if the rate changed or if PRE was sent, i.e. `old_rate != core->new_rate`). Armbian `rk35xx-1247-clk-send-post-rate-change-when-pre-was-sent.patch`. With it the boot log shows event 1 then event 2 for both fracs and both muxes stay on `_src`. Not sent upstream yet; the clk KUnit tests only cover the mux set_parent notifier case (not run).
- **Armbian Meko DT** now has the DP audio cards (`dp0-sound` / `dp1-sound`, `RK3588 DP0/DP1`, spdif_tx2/tx5, mclk-fs 512, dp0/dp1 `#sound-dai-cells = <1>`), commit "rockchip64-7.4: mekotronics-r58x-pro: DP audio over S/PDIF"; it now differs from the K30 series (Armbian-only until dw-dp audio + the dtsi sound-dai-cells fix land upstream). Test overlay removed from extlinux.
- Retest with the fixed edge build + Armbian dtb, no workaround: DP0 (adapter → Dell HDMI) and DP1 (full-size → Dell DP) both play, L/R correct (user).
- Later: check DP audio on other boards with DP (same S/PDIF wiring on RK3588; the mux bug hits any RK3588 board).

## Series

1. `dt-bindings: vendor-prefixes: Add Mekotronics`
2. `dt-bindings: arm: rockchip: Add Mekotronics R58X-Pro`
3. `arm64: dts: rockchip: Add Mekotronics R58X-Pro`

## Reviewer checklist (from lore research, `lore/research/rk3588-*`)

- Three patches: prefix, binding, dts. The binding goes before the dts. The file is named `rk3588-<vendor>-<board>.dts`. `CHECK_DTBS=y` must be clean; Rob dropped Vicharak over an rk806 warning.
- checkpatch `--strict`. No more than one resend per 24h. Reply to Sashiko instead of pinging.
- Regulators:
  - Fixed regulators are named `regulator-*`.
  - Drop supplies that nothing consumes.
  - No always-on/boot-on as a workaround (`vdd_npu_s0`).
- LEDs use `function` + `color`, not `label`.
- Every GPIO used gets a pinctrl entry. PCIe resets use the GPIO-function pinctrl (`e95e4fcdc454`).
- Ethernet: `rgmii-id` with no MAC delays (Lunn). Otherwise add a comment explaining why.
- No `mem-supply` on CPU nodes.
- Codec mclk pinctrl goes on the codec. Use `I2S0_8CH_MCLKOUT_TO_IO`.
- No undocumented compatibles and no unexplained enabled nodes.
- Key threads:
  - YY3588 `20260610-yy3588-board-v1-0-4bb7176b6826@superkali.me`
  - OPi 5 Pro v10 `20260511025352.106126-1-dennis@ausil.us`
  - Axon (Heiko/Krzysztof) `10605990.5OynTdThKG@phil`
  - LubanCat 4 (Lunn) `1ac2d0f4-e027-4633-9d34-2709cb3e43ec@lunn.ch`

## Changes vs the Armbian DT

- Dropped:
  - The LCD node.
  - `&i2c5`, which has no known use.
  - The `rs485`/`rs232` aliases.
  - `mem-supply` on the CPU nodes.
  - The `pcie30_avdd*` regulators, which have no consumer.
  - `linux,rs485-enabled-at-boot-time`.
  - All `//` comments.
  - always-on/boot-on on `vcc5v0_host`/`otg`, and always-on on `vdd_npu_s0`.
  - The `wifi_host_wake_irq` pinctrl.
- Ethernet: gmac1 changed to `rgmii-id` with no delays. gmac0 keeps `rgmii-rxid` + `tx_delay = <0x44>`, with a comment (see the tests below). `snps,reset-*` moved to PHY `reset-gpios` with pinctrl.
- WiFi PCIe reset: changed from GPIO4_A5 (Armbian; that pin is uart3m2 TX, RS232) to GPIO1_B4, as in the vendor DT.
- Pinctrl and names:
  - LEDs use `function`/`color` and one shared pinctrl group. The power LED is `default-state = "on"`.
  - gpio-keys nodes are renamed `key-volume-*`.
  - PCIe reset pinctrl added.
  - hdmirx 5V detect changed to `pcfg_pull_none`, as in the YY3588 fix.
- es8388: the mclk pinctrl moved to the codec node.
- hdmi0: `frl-enable-gpios` GPIO4_B1 added (the vendor `enable-gpios`).
- Added `adc-keys` Recovery on saradc ch1 at 17 mV, as on other RK3588 boards. The vendor dtsi has an adc key at that threshold. **Verify with evtest.**
- Added, from the vendor DT:
  - **Type-C**: fusb302 on i2c6@0x22 (IRQ GPIO3_C7). VBUS `vcc5v0_otg` (GPIO4_A7). SBU dc GPIOs are GPIO0_C6/D3. DP altmode goes to dp0 (VP1) through usbdp_phy0, which uses the new `ports` scheme (`861e77f3314e`).
  - **DP**: dp1 (VP2) → full-size `dp-connector`, with `usbdp_phy1` lane mux `<0 1 2 3>`. `usb_host1_xhci` is therefore USB 2.0 only (`maximum-speed`, u2phy only).
  - ~~SD~~: dropped from v1, see "SD tests".
  - **USB3 host2**: `usb_host2_xhci` on `combphy2_psu`.
- eMMC stays at HS200 in K30. HS400 was tested with K36 (2026-12-08): the RK3588 default TX tap 0x9 fails every write on this board (Samsung CJTD4R; window 0x1D-0x7), `clk-phase-mmc-hs400 = <45 22>` (TX 0x2) works. Armbian DT runs HS400 ES + `<45 22>` (commit "mekotronics-r58x-pro: eMMC: HS400 with enhanced strobe"); K30 unchanged (user). The old Armbian 7.3.5 install on the eMMC was overwritten by tests; U-Boot is intact, first 16 MiB backed up in `/opt/linuxdev/runs/meko-emmc-first16M-20261208.img`. See [`rk3588-emmc-hs400`](rk3588-emmc-hs400/README.md).

## Decisions (user, 2026-11-18)

- Vendor prefix description: "Mekotronics Co., Ltd.", with `Link: https://www.mekotronics.com`.
- dts copyright: Ricardo Pardini only.
- uart0 (RS485) stays a plain UART with no rs485 properties. Userspace uses TIOCSRS485 if needed.
- Power LED: `default-state = "on"` (Armbian had `heartbeat`).
- Ordering:
  - Check with `scripts/dtc/dt-check-style --mode=strict <dts>`. It's in-tree since 2026-05, and its help calls it "required for new submissions".
  - Node names use the tool's natural sort. In that sort `regulator-vcc-1v1-*` comes after `regulator-vcc12v-*`.
  - Leave as Rockchip practice (Jonas on NanoPi R28S v6, Sept 2026, merged that way):
    - pinctrl-names before pinctrl-0, and no blank line before status.
    - aliases first in root.
    - adc-keys `linux,code` before press-threshold.
    - rk860x `fcs,suspend-voltage-selector` before regulator-*.
    - rk806 dcdc→pldo→nldo.
  - Names fixed by bindings are left as they are: AVDD-supply, clock_in_out, simple-audio-card,*.
  - The remaining strict findings are only those.

## Board tests (user)

First boot on 2026-11-18, Armbian bleedingedge 7.4.0-rc3, board at 192.168.66.175.


| What | Result |
|---|---|
| boot / dmesg clean | 7.4.0-rc3 bleedingedge boots, LCD overlay applied. dmesg is clean except for the pcie2x1l0 pin conflict (fixed, see below) |
| gmac0 / gmac1 (iperf3 both directions) | gmac0 `rgmii-id` **fails** (RX CRC errors, then end0 dead, 2 of 2 boots). gmac0 `rgmii-rxid`+0x44: clean. gmac1 `rgmii-id`: clean. gmac1 rxid+0x42: clean. ~945 Mbit/s each way in the clean cases |
| eMMC (HS200) | OK, HS200 8-bit at 187.5 MHz |
| SD card | **dropped from v1** (see below) |
| NVMe (pcie3x4) | OK (WD SN570) |
| SATA | ahci probes, link down (no disk?) |
| USB2 ports / USB3 host2 port | host2 xhci has SS (5000M); host1 is HS only, as intended. Devices not yet tested |
| Type-C host + device, both orientations, PD | host 5 Gbps OK in normal orientation; reverse works only after a usbdp PHY re-init (driver issue, see below). Port is source-only |
| Type-C DP altmode | dropped from the series (untested) |
| HDMI0 out (+ audio) | HDMI-A-1 connected; HDMI0 sound card present |
| DP out (dp1) | OK: HPD on GPIO3_D5 (dp1m0) follows the plug, EDID read (Dell U3415W), link trains at HBR2 x4 (monitor asks for swing level 3). The 1080p modetest pattern is stable with the monitor on the DP input. It flashed in the monitor's PIP mode, and the Dell drops HPD when DP isn't its active input. AUX timeouts only while HPD is low |
| HDMI-in (v4l2) | video nodes present |
| es8388 headphones | **Jack is on LOUT2/ROUT2, see "Resume here" 2026-12-04.** OK (2026-11-19, final dtb): speaker-test L/R correct and clean. Level is low with old Apple 4-pole in-ears, and only plays when the plug is fully seated (the earlier "silent" runs were most likely plug seating, not a codec latch). In-phase vs out-of-phase L/R only slightly different, so not a clear CTIA/OMTP mismatch |
| es8388 mic | Routing correct: the jack mic is on **LINPUT2** (as in the DT). RINPUT2 is silent. **Capture needs ES8388 reg 0x2B = 0x80 (`slrck`, ADC uses DACLRC)**: without it, SDI0 stays high and every sample is -1 (checked with GPIO1 EXT_PORT sampling: only MCLK/SCLK/LRCK toggle). The upstream es8328 driver never writes 0x2B; the vendor es8323 driver writes 0x80. Driver gap, not DT: keep the DT as it is (user, 2026-11-19); a driver fix can be a separate series. Speech level weak at +12 dB PGA (~-55 dBFS) |
| GPU (Mali-G610) | 2026-11-20: panthor probes; kmscube (Debian, installed with user OK; `sleep N \| kmscube -D /dev/dri/card1`, it quits on stdin EOF) renders via Mesa 25.0.7 Panfrost, GLES 3.1, spinning cube seen by the user on DP-1 and on HDMI-A-1. kmscube has no connector option: force the other one off with `echo off > /sys/class/drm/card1-DP-1/status`, then `detect` |
| RTC hym8563 | OK, rtc0 reads time |
| WiFi BCM43752 / BT | OK after the reset fix (GPIO1_B4): enumerates, scans. BT hci0 OK |
| LEDs, vol keys, recovery key | 3 LEDs, power on. evtest (2026-11-19): volume dial gives clean KEY_VOLUMEUP/DOWN pairs; recovery (button nearest the USB 3.0 Type-A) gives KEY_VENDOR, SARADC ch1 ~4085 idle / 39-44 pressed (~17-19 mV). The other button is the hardware reset (not in DT) |
| RS232 (uart3) / RS485 (uart0) | |
| NPU | 2026-11-20: Mesa Teflon/Rocket MobileNet v1 (`ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker`): first run failed (`vdd_npu_s0: disabling` at ~32 s, then "failed to set domain 'nputop' on" + NPU job timeouts). **Fix: `&pd_npu { domain-supply = <&vdd_npu_s0>; }`**, which the original Armbian DT already had and the 2026-11-18 rework had dropped (14 of 17 upstream RK3588 NPU boards have it; amended into the dts patch, backup `backup/b4-meko-r58x-pro-pre-pd-npu-20261120`, and in Armbian). After: regulator stays on, classification OK (military uniform 0.87, ~12.7 ms/inference) |

## Apply check on mmind (2026-11-20)

- `kernel-mmind/v7.5-armsoc/dts64` at 30eb5fd93649 (2026-11-13): all 3 patches apply strictly (`git apply --check` on a clean checkout, no 3-way). rockchip.yaml entry (MangoPi M28K < Mekotronics < mqmaker), vendor-prefixes (megachips < mekotronics < mele) and Makefile (lubancat-5io < mekotronics < mnt-reform2) stay sorted.
- CHECK_DTBS W=1 there: only `vop@fdd90000: 'reset-names', 'resets' do not match`, which rock-5b also gets on that tree (from mmind f245313cd545 "Add RK3588 VOP2 resets", binding update not in that branch). Not ours.
- Scratch worktree: session scratchpad `wt-mmind`.

## Regression review vs the original Armbian DT (2026-11-20)

Structural diff (cpp + dtc -s of both, per node/property) of the original Armbian 7.4 DT (before the rework) against the series. Lost in the 2026-11-18 rework and restored:
- `&pd_npu { domain-supply }` (NPU jobs timed out) and `&pd_gpu { domain-supply = <&vdd_gpu_s0>; }` (36/38 upstream GPU boards have it).
- `pcfg_pull_up` on pcie30x4-pwren (GPIO1_C4), wifi-pwren (GPIO1_B1) and hdmirx-5v-det (GPIO1_D5), as in vendor + Armbian (the rework had changed them to pull_none without reason).
- WiFi host-wake pinctrl (GPIO1_A7 pull-down) on pcie2x1l0, after pcie2_0_rst (as rk3588-evb1-v10).
Backup: `backup/b4-meko-r58x-pro-pre-armbian-regress-20261120`. Board OK after: both domains hold their supply, PCIe/NVMe/WiFi up.

Intended differences (OK): rgmii-id on gmac1, Type-C/DP1/host2 additions, aliases/rs485 flag/i2c5/cpu mem-supply dropped, unused pcie30 avdd regulators dropped, vcc5v0_host has consumers (u2phy), rtc clock-frequency dropped, power LED default-on, frl-enable-gpios (maps vendor enable-gpios, common pattern).

Naming review (2026-11-20, user: avoid reviewer nags): LEDs `led-0/1/2` (leds-gpio binding preferred form), `dp-con` (Rockchip precedent; alt mode would hang off the usb-c-connector, so no second dp-connector). Backup `backup/b4-meko-r58x-pro-pre-naming-20261120`. Kept: `key-volume-*` (most common arm64), regulator-* names/labels consistent and all used, pinctrl group names (free-form). dt-check-style reports outside the cover's list also follow Rockchip majority: `linux,code` before `press-threshold-microvolt` (21/22), `fcs,suspend-voltage-selector` before `regulator-name` (32/36), rk806 dcdc→pldo→nldo, aliases first, `ROCKCHIP_VOP2_EP_*` unit addresses. Lore research: Krzysztof/Heiko nag on regulator-* consistency, unused regulators, odd sorting, double blank lines; all clean.

## Armbian (armbian-build `extensions`)

- `rockchip64-7.4` (edge since 2026-11-20; bleedingedge is 7.5): the DT is the kernel series (v2) plus the DP audio commit on top. Keep the series part in sync on every revision (`cp` from the worktree, then re-apply the audio nodes).
- The segment LCD is the overlay `rockchip-rk3588-mekotronics-r58x-pro-lcd.dtso`, enabled with `overlays=mekotronics-r58x-pro-lcd`. It's on by default for non-vendor branches through `DEFAULT_OVERLAYS` in the board `.csc`.
- `rockchip64-7.3` (edge) keeps the old DT, with the LCD inline (the u-boot v2026.10 copy moved to v4 on 2026-12-14, see below). On edge, the default overlay is just "not found".
- The old variant with the LCD inline is kept as backup branch `backup/extensions-meko-lcd-inline-20261118`.
- `lcd-clock.service` (board .csc) used `/sys/devices/platform/lcd_vk2c21/display`, which only exists with the vendor DT; with the overlay the node is `segment-lcd`, so the service was skipped every minute. Fixed 2026-11-20 (in Armbian and on the board): it now uses `/sys/bus/platform/drivers/lcd-vk2c21/*/display`.

### U-Boot Recovery key (2026-12-14, board tests pending)

Goal: holding Recovery (the button nearest the USB 3.0 Type-A) at power-on makes mainline U-Boot (v2026.10) reset into MaskROM, as on the R35 (RK17).
Commits on `extensions`: "mekotronics-r58x-pro: mainline u-boot: DT from v4" + "mekotronics-r58x-pro: mainline u-boot: Recovery key (download key)" plus the R35 U-Boot commit (same patch, folded in).

- Path: `board_late_init()` → `setup_boot_mode()` → `rockchip_dnl_key_pressed()` reads SARADC ch1; `ROCKCHIP_BOOT_MODE_REG=0xfd588080` (RK3588 default).
- Patch `patch/u-boot/v2026.10/board_mekotronics-r58x-pro/rockchip-boot_mode-dnl-key-newer-saradc.patch` (byte-identical to the R35 copy): matches the `rockchip_saradc` driver (the node is `adc@fec10000`, not `saradc*`), scales the 0-30 range to the ADC resolution (12-bit: 0-120; the board reads 39-44 pressed, ~4085 idle), and prints `download key: adc@fec10000 channel 1 = N (pressed if 0-120)` on every boot.
  - Board-scoped on purpose: upstream thread <https://lore.kernel.org/u-boot/20260610030154.173455-1-cnsztl@gmail.com/> (Tianling Shen, 2026-06, stalled). Jonas: fixing the name match enables ch1 sampling on every board (side effects); suggests a recovery button in the U-Boot config node via `UCLASS_BUTTON`. Quentin: phandle not path, no binding, or a Kconfig channel / per-board opt-in. Tianling's button prototype fits here (`adc-keys`/`button-recovery` in the v4 DT, `BUTTON_ADC` enabled). SPL variant rejected earlier: <https://lore.kernel.org/u-boot/fd15b6e4-5525-4ce5-a145-ceb47d44c40e@rock-chips.com/>. No own upstream series yet.
- `dt_uboot/rk3588-mekotronics-r58x-pro-u-boot.dtsi` (was a heredoc in the board `.csc`): `&saradc { vdd-microvolts = <1800000>; }` (vref-supply is RK806 `vcc_1v8_s0`, no PMIC/SPI driver in U-Boot, so probe would fail) + USB-C OTG gadget (u2phy0, `usb_host0_xhci` peripheral/high-speed, usbdp_phy0).
- defconfig: `CMD_ADC`, `BUTTON`, `BUTTON_ADC`. `dt_upstream_rockchip` DTS = K30 v4.
- Compile-tested only (`./compile.sh rpardini-generic uboot BOARD=mekotronics-r58x-pro BRANCH=edge`, also R35 vendor).

Pending board tests (the v4 DT changes more than the key):
- [x] Recovery held at power-on with USB-C to a host: `download key pressed, entering download mode...`, host sees `2207:350b`.
  - 2026-12-14 PASS with U8 (recovery-button in -u-boot.dtsi), RAMBOOTed from the x13s (`EXT=rkusbboot`), old U-Boot left on eMMC: key held → `download key: button-recovery pressed` → reset → MaskROM, RAMBOOTed again (`Trying to boot from RAM`, same build); released → `download key: button-recovery released`, autoboot. Log: `notes/u-boot/rk3588/meko-r58x-uart-logs-ramboot-with-and-without-button.txt`.
  - 2026-12-14 FAIL: key read 41-43, flag written, reset → boot loop (DDR blob, SPL, U-Boot, key again), never MaskROM; UART log `notes/u-boot/rk3588/meko-r58x-uart-logs-with-recovery-held-bootloop.txt`.
  - Cause: mainline TF-A `system_reset_init()` sets `PMU1GRF_SOC_CON(1)` (0xfd58a004) = 0xffff, so the CRU first global reset (U-Boot has no `SYSRESET_PSCI`) clears BOOT_MODE_REG 0xfd588080 before the DDR blob (which does check the flag) runs. Proof at the U-Boot prompt: `mw.l 0xfd58a004 0xffff0000; mw.l 0xfd588080 0xef08a53c; reset` → host sees `2207:350b`.
  - Not fixed by newer blobs: build uses mainline TF-A v2.13 (`tpl-blob-atf-mainline`), upstream TF-A unchanged; rkbin has DDR v1.24/BL31 v1.56 but the DDR blob already handles the flag and the reset bypasses BL31.
  - Wrong first try (dropped): select `ROCKCHIP_BROM_HELPER` in SPL. Jonas (<https://lore.kernel.org/r/20261204003411.770363-1-weihong.guan@gmail.com>): with an external TPL the DDR blob does the check, SPL must not.
  - Fix: Jonas's RFC <https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se> (SOC_CON1 clear + HANG_TO_BROM, never merged) rebased onto v2026.10 + our SARADC patch = new series U8 `b4/rockchip-download-key` (user, 2026-12-14). Armbian: R58X-Pro only (R35 keeps its SARADC patch).
- [x] Without the key: the `download key:` line reads ~4085; `adc single adc@fec10000 1` idle/pressed.
  - 2026-12-14 (user): boot without the key prints `download key: adc@fec10000 channel 1 = 4088 (pressed if 0-120)`, boot continues. So the SARADC probes in U-Boot (fixed vdd-microvolts) and the patch is active. `adc single adc@fec10000 1`: idle 4089 (1797362 uV), pressed 42 (18461 uV), same as Linux (39-44 / ~17-19 mV).
- [ ] PREBOOT LED sequence with the new names `green:wlan` / `green:lan` / `blue:power` (v4 DT has no `label`).
- [ ] U-Boot Ethernet: PHY reset now `reset-gpios` on the PHY node, `rgmii-id`.
- [~] fusb302/TCPM now probes in U-Boot (v4 DT has the usb-c-connector): PD on the OTG port, `ums` still works.
  - 2026-12-14: `ums` was BROKEN with the v4 DT (`rockchip_udphy phy@fed80000: cmn ana lcpll lock timeout`, `Couldn't init USB controller`): no `rockchip,dp-lane-mux` any more → usbdp driver tries full USB3 without a TCPM. Fix: `&usbdp_phy0 { maximum-speed = "high-speed"; }` in the -u-boot.dtsi (folded into Armbian commit "mekotronics-r58x-pro: mainline u-boot: DT from v4"); board-tested OK (Recovery → `ums 0 mmc 0`, LUN 0 = eMMC 0x747c000 sectors). PD/TCPM in U-Boot not checked.

### HDMI-In audio (2026-12-15)

- Report (NicoD, upstream armbian-build edge 7.4): no HDMI-In audio at all.
- Cause: mainline has the snps_hdmirx audio driver (`d667a3c4d003`) and the `#sound-dai-cells` binding (`ee6a964dca65`) since v7.4-rc1, but no DT wires it: `hdmi_receiver` has no `#sound-dai-cells` and there is no card. K30 (v4) and the Armbian DT only enabled `&i2s7_8ch`, which does nothing by itself. The vendor 6.1 DT (`hdmiin-sound`, `rockchip,hdmi`, i2s7 + `<&hdmirx_ctrler 0>`) is fine.
- Pending upstream DT: Igor Paunovic, "media: synopsys: hdmirx: add HDMI audio capture support" v4 (https://lore.kernel.org/r/20260721064115.64809-1-royalnet026@gmail.com):
  - 3/4 is the SoC card `hdmi_receiver_sound` "RK3588 HDMI-IN" in `rk3588-extra.dtsi`, disabled by default (https://lore.kernel.org/r/20260721064115.64809-4-royalnet026@gmail.com). R-b Sebastian + Dmitry, T-b Francesco (ROCK 5B+).
  - 4/4 enables it on the OPi5+.
  - As of 2026-12-15, 3/4 and 4/4 are not in mmind for-next or linux-next (Igor pinged Heiko 2026-09-23).
- Caveats (lore):
  - After (re)plugging a source, `arecord` gets EIO until video has streamed once (one STREAMON/STREAMOFF): https://lore.kernel.org/r/CAEWPSH7b=KaVhz_Vhyrbj4mM2KANYSEzXPPqNSj1bW0xPLLRGw@mail.gmail.com
  - A second suspend/resume in the same boot leaves audio silent until reboot (open).
- Armbian (`extensions`, 2026-12-15):
  - `rk3588-1234-arm64-dts-rockchip-add-HDMI-RX-audio-on-RK3588.patch` = b4 dump of 3/4 + 4/4. Regenerate with `DRY_RUN=0 scripts/30-armbian-b4.sh ext 20260721064115.64809-1-royalnet026@gmail.com kernel/archive/rockchip64-7.4 rk3588-1234-arm64-dts-rockchip-add-HDMI-RX-audio-on-RK3588.patch -P 3-4`. Drop it once 3/4 is in the Armbian base.
  - Meko DT `&hdmi_receiver_sound` enabled. Also enabled on Blade 3 (K12) and reComputer RK3588 (K10) with `&i2s7_8ch`, both untested.
- **Cold-start EIO fixed → K37 (2026-12-15):**
  - Root cause: `hdmirx_audio_setup()` sets `AUDIO_ENABLE` but never resets the audio domain. The vendor driver writes `GLOBAL_SWRESET_REQUEST` = `AUDIO_SWRESETREQ` (BIT(9)) right after it.
  - Without the reset: after boot or a replug the i2s7 RX gets no bit clock. The first `arecord` gets EIO, and later ones fail in prepare ("rockchip-i2s-tdm fddf8000.i2s: clear still pending (0x2), no bit clock?", ASoC -110) until one video STREAMON.
  - Found with `busybox devmem 0xfdee0020 32 0x200`, poked the moment `AUDIO_ENABLE` went up (3/3 OK). Cold state without a reboot: `v4l2-ctl --clear-edid` + `--set-edid` (EDID saved in /root/edid.hex on the board). Note that the hdmirx video node number changes across boots (video6 → video4).
  - `CED_DYN_CONTROL` (0x76c) bus-errors on read and isn't needed.
  - K37 `b4/hdmirx-audio-cold-start` (worktree `kernel-hdmirx-audio-cold-start`, base next-20261207): 1/2 the reset (Fixes d667a3c4d003), 2/2 audio work → `system_dfl_wq` (removes the dmesg deprecated-wq warning).
  - Armbian `rk3588-1235-media-synopsys-hdmirx-reset-audio-on-enable.patch` (format-patch, no lore link yet).
  - Board test with that build: arecord right after boot, with no video ever streamed, works. 3× replug at 48k, 2× replug at 44.1k and 60 s at 48k all OK; tones exact; no "no bit clock", no wq warning.
- **NicoD report 2 (2026-12-16, bleedingedge 7.4-rc7, source Radxa Dragon Q6A, OBS capturing video): card present, arecord EIO, then "clear still pending (0x2), no bit clock?" / ASoC -110; no source in GNOME/Audacity; OBS plugin "no HDMI-in audio device (rockchip,hdmiin) found".**
  - Reproduced on the Meko with apt-test.next `linux-image-edge-rockchip64` 26.12.15-2218 (7.4-rc7). Its module has the 1235 reset (objdump: `hdmirx_audio_setup()` writes 0x200 to 0x20).
  - Identical errors whenever the **source sends no audio samples**: HDMI0 → HDMI-In loopback with nothing playing on HDMI0. With speaker-test playing on HDMI0 (48k or 44.1k), capture works right after boot with no video stream. Stop playback → EIO again. So the receiver gives no I2S bit clock without incoming audio, and the cold-start fix (K37) is not what's failing here.
  - The ACR registers (0x1104/0x1108) read the same idle and playing (dw-hdmi-qp keeps sending N/CTS), so `hdmirx_audio_fs()` can't tell "no audio". AUDIO_FIFO_STATUS2 reads 0 while capture is off.
  - OBS plugin looks for the vendor card name `rockchip,hdmiin`; mainline card is `RK3588 HDMI-IN` (id `HDMIIN`, from Igor's 3/4). Plugin-side fix.
  - GNOME/Audacity: probably PipeWire dropping the source after its probe failed (no source audio at probe time). Not verified.
- **PipeWire tests (2026-12-16, same rc7 package, HDMI0 → HDMI-In loopback 2160p30):** installed pipewire + wireplumber + pipewire-pulse + pipewire-alsa + pulseaudio-utils + alsa-ucm-conf (user OK, left installed, services enabled for user `audiotest` with linger; real PulseAudio not tried yet).
  - The HDMI-In source is always listed (`alsa_input.platform-hdmi-receiver-sound.stereo-fallback`), also when PipeWire starts with an idle source. No UCM profile: every card shows as "Built-in Audio Stereo", so HDMI-In can't be told apart in a desktop mixer. Likely NicoD's "not in GNOME".
  - Idle source: parecord gets no samples and no error (silent stall). Recovery attempts give `spa.alsa: set_hw_params: Connection timed out` and the node goes into error ("no bit clock" in dmesg). When audio starts the next recording works; the node goes back to SUSPENDED.
  - Source playing: clean capture (L 439 / R 999 Hz), also with PipeWire started while the source already plays.
  - **Rate bug:** a 44.1k source captured at 48k (PipeWire default, or `arecord -r 48000`) comes out about 9% fast (440 Hz reads as ~480 Hz). The receiver is clock master at the source rate, and hw_params accepts any rate. Same after a 48k→44.1k switch mid-recording. Fix idea: constrain/reject rates that don't match the detected fs.
  - Resolution change (libdrm-tests installed, user OK): HDMI0 2160p30 → 1080p60 (`modetest -s 91@83:1920x1080-60`) → back, during a PipeWire recording with a tone playing: continuous audio, one 1 s window slightly off. A first attempt right after a PipeWire restart recorded only zeros (raw ALSA fine); a clean PipeWire restart fixed it. Not reproduced.
- **Labels under PipeWire/Pulse (2026-12-16):**
  - ACP takes `device.nick` from the DT card name already, but `device.description` = "Built-in Audio" because udev `78-sound-card.rules` sets `SOUND_FORM_FACTOR=internal` on every platform card (pa_device_init_description picks the generic name for "internal").
  - Test rule on the board, `/etc/udev/rules.d/79-zz-test-sound-names.rules` (clears SOUND_FORM_FACTOR for platform cards): descriptions become the DT names ("RK3588 HDMI-IN Stereo", "RK3588 HDMI0 Stereo", "RK3588 DP0/DP1 Stereo", "rockchip-es8388 Stereo"). Rule left in place.
  - udev test rule removed (user). UCM prototype on the board: `/usr/share/alsa/ucm2/Rockchip/zz-test-rk3588-hdmi/` + symlinks `conf.d/simple-card/RK3588 {HDMI0,HDMI1,HDMI-IN,DP0,DP1}.conf` (lookup = `conf.d/${CardDriver}/${CardLongName}.conf`). One HiFi verb, one HDMI1 device each (no jack controls exist). Result: "Built-in Audio HDMI Input", "Built-in Audio HDMI Output", "Built-in Audio DisplayPort 1/2 Output" (port type HDMI); card description stays "Built-in Audio". Capture via the UCM node OK (439/999 Hz); default sink/source stay on the analog card. es8388 card not covered (name "rockchip-es8388" is shared by boards with different routing).
  - **Decision (user): udev, armbian-build only, R58X-Pro only, BRANCH *edge.** UCM prototype removed from the board. Names: HDMI Out / DisplayPort Out (dp1) / USB-C DisplayPort Out (dp0) / HDMI In / Headphones / Mic, via `ENV{ID_MODEL_FROM_DATABASE}` matched on `ENV{ID_PATH}` (DT node names); form factor tv for the outputs (video-display icon), headset for es8388, empty for HDMI In. Rule `/etc/udev/rules.d/90-mekotronics-r58x-pro-sound-names.rules`, hand-tested on the board (wpctl shows the names; defaults stay analog). armbian-build: `post_family_tweaks_bsp__meko_r58x_pro_sound_card_names` in `config/boards/mekotronics-r58x-pro.csc` (bsp-cli, returns early unless `*edge`); generated file identical to the tested one. armbian-build commit "mekotronics-r58x-pro: name the sound cards after their ports (edge)" (extensions). Reboot test OK (coldplug applies it). Local bsp-cli build (`./compile.sh rpardini-generic armbian-bsp-cli BOARD=mekotronics-r58x-pro BRANCH=edge`, package `...-edge-mluc-cloud` = same name as installed) installed on the board with dpkg -i (23.11.0-trunk < repo 26.12.15-2218: an apt upgrade brings the repo version back without the rule). boot.scr/armbianEnv unchanged; uInitrd regenerated for the same kernel.
  - HDMI card names are SoC-level in mainline dtsi (RK3588 HDMI0/HDMI1, RK3576/RK3568/RK3566 HDMI); analog card names are per board and often ugly ("rockchip,es8388", "rockchip-es8388", ...).
- **Idea, not pursued (2026-12-16): HDMI-In always available under PipeWire, working once audio starts.** Analysis only, user decided not to act.
  - Today: the source is always listed and PipeWire recovers when audio starts. Gaps: no samples while the source sends no audio (stall), node "error" + "no bit clock" spam, plain ALSA apps EIO, 44.1k source at 48k runs 9% fast.
  - Root cause: the receiver is I2S bitclock/frame master (Igor's 3/4: `bitclock-master = <&hdmiin_codec>`) and emits no clock without incoming audio.
  - Vendor 6.1 `rk_hdmirx.c` doesn't fix the clock either. It enables the audio domain at video lock; a worker treats AUDIO_FIFO_STATUS2 (0x478) fill != 0 as `audio_present` and turns I2S_EN off on `AUD_SAMPLE_FLAT` (AUDIO_PROC_STATUS1 0x490, GENMASK(16,13)). It reports presence via the hdmi-codec plugged_cb (ALSA jack), extcon `EXTCON_JACK_VIDEO_IN`, V4L2 ctrls "Audio present"/"Audio sampling rate" and sysfs `audio_present`/`audio_rate`. Vendor userspace opens ALSA only when audio is present, at that rate.
  - Options:
    - A, kernel: keep the I2S clock running without audio (a receiver setting that clocks an empty FIFO, or i2s7 as clock master with the ppm loop moved to its clock). Real always-on input (silence when idle). Needs register research (no public docs; devmem on the board, hang risk) and a DT card change if i2s7 drives the clock.
    - B, kernel: vendor-like presence/rate reporting (plugged_cb → jack, V4L2 ctrls) plus `snd_pcm_stop` on a presence/rate change, so PipeWire reopens at the right rate. Also fixes the rate bug. Still no data while idle. Unknown whether simple-audio-card exposes an HDMI jack to ACP without UCM.
    - C, userspace (Armbian): a virtual always-silent "HDMI In" source + a WirePlumber script that links the hw source when audio is present. Hacky, PipeWire only, needs B's signal or retries.
  - Open: would NicoD's OBS plugin work on mainline if B used the vendor control names? Not checked.
- **K30 follow-up (not now):** once 3/4 is upstream (or in a v5, as a stated dependency), add `&hdmi_receiver_sound { status = "okay"; };` to the K30 DTS next to the existing `&i2s7_8ch`.
- Tested-by for 3/4: sent 2026-12-15 (https://lore.kernel.org/r/2fad34e7-5731-434f-aca0-2c7811d9418d@pardini.net), with a nudge to Heiko; facts in [`hdmirx-audio-tested-by.md`](hdmirx-audio-tested-by.md).
- Board test 2026-12-15 (edge 7.4-rc6, HDMI0 out → HDMI-In loopback cable, 2160p30): **works**. Card `RK3588 HDMI-IN` present. Cold `arecord` → EIO until one v4l2 stream cycle. Tones L 440 / R 1000 come back exact at 48k and 44.1k (same RMS); 60 s with no xrun or dropout. Details: [`hdmirx-audio-tested-by.md`](hdmirx-audio-tested-by.md). Board left on this kernel (`armbianEnv.txt.bak-20261215-pre-hdmirx-audio`).

### Ethernet delay tests (2026-11-18)

- Method: on the board, set `arp_ignore=1`/`arp_announce=2` plus per-source policy routes (both ports are on one subnet, so otherwise all TX goes out through end0). Then a 120 s iperf3 run from this VM per port and direction, followed by pings to the gateway (`-I`, 56/1400 bytes) and `mmc_rx_crc_error`. Script: session scratchpad `ethtest.sh`.
- A, both `rgmii-id`: end0 had 1011 CRC errors during the first run, then 100% loss. The first boot also had 315 CRC errors and lost pings.
- B, both rxid (0x44/0x42): everything clean.
- C, gmac0 rxid 0x44 + gmac1 `rgmii-id`: everything clean. This is what the series uses.
- Precedent for rxid+tx_delay with a comment: YY3588 (66f407e2c3b9), QuartzPro64, OPi 5.
- The board currently boots this dtb. The CI dtb is saved as `/boot/dtb/rockchip/rk3588-mekotronics-r58x-pro.dtb.orig-ci`.

### Type-C tests (2026-11-18)

- A USB-C stick (works on other hosts) and a USB-C 2.5G NIC were used.
- fusb302 (ID 0x91) only saw `cc1=Rd` once, briefly, on the first plug. The flow was SRC_ATTACH_WAIT → Try.SNK → SRC_TRYWAIT_UNATTACHED, then CC went Open. After that it sees nothing on either CC, in either orientation:
  - TOGSS stays 0 (toggle running) and there are no IRQs (pin high).
  - Setting `preferred_role=source` and restarting the port didn't help.
  - Most mainline RK3588 fusb302 boards use `try-power-role = "source"`; this DT and the vendor's use `"sink"`.
- Forcing VBUS on (GPIO4_A7 through devmem) sets fusb302 STATUS0.VBUSOK, so VBUS sensing on this connector is wired. But with usb_role=host, neither the HS nor the SS xHCI port sees a connect (portsc RxDetect). Reverted afterwards.
- The old Armbian DT had no fusb302: vcc5v0_otg always-on, usb_host0_xhci `dr_mode = "host"`, `u2phy0_otg` commented "for fc000000.usb UDC", usbdp_phy0 `dp-lane-mux = <2 3>`.
- Vendor DT: dp0 is `disable`d, so DP alt mode was likely never functional there either.
- **Root cause of no detection:** the source PDO was 5V/3A, so tcpm used Rp-3.0. With Rp-3.0 the fusb302 hardware toggle never reports a sink: TOGSS stays 0, tested by hand over i2c with every POWER setting. With Rp-default or Rp-1.5 it reports SRC on CC2 right away. Manual MDAC sweep: CC lines float at about 0 V and the partner's Rd reads about 1.64 V. Fixed in the series: `power-role = "source"` (the user confirmed the board can't be powered from USB-C), `source-pdos` 5V/1.5A (as on Jaguar), no try-power-role or sink PDOs.
- With that fix: attach, orientation, VBUS and host role all work. A USB-C 2.5G NIC enumerates at 5 Gbps in normal orientation.
- **Reverse orientation:** tcpm reports `reverse` and the usbdp PHY flags "re-init required", but the PHY is only re-initialized from `rk_udphy_power_on()` (dwc3 phy_init). With a dwc3 rebind plus `usb_role=host`, the log shows "reinit PHY ... flipped=yes" and the NIC enumerates at 5 Gbps in reverse. So the wiring is fine in both orientations, and the problem is in the driver: the usbdp/dwc3 path doesn't re-init on orientation change. Under the old Armbian DT (no fusb302) reverse didn't work at all.
- **Decision (user):** drop DP alt mode from the series (untested; the vendor DT has dp0 disabled). dp0, altmodes, SBU dc GPIOs and usbdp_phy0 port@2/@3 are removed, and the full-size DP is now DRM `DP-1`. The reverse-orientation limitation is noted in the cover letter.

### Type-C reverse orientation, root cause (2026-11-19)

- Known upstream issue. Sebastian Reichel's usbdp series lists it from the start ("Switching the USB-C connector orientation during hotplug breaks USB3 speed, as the PHY is not being re-initialized"); Sashiko flagged our exact case on several versions.
- Merged in 7.4: only the flag (`phy_needs_reinit`, part 2). USB3 re-init happens only via dwc3 `phy_init` (probe/rebind), which matches what we saw.
- Pending fix: usbdp part3 v18 `<20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com>` ("Re-init PHY on mux change") + dwc3 Rockchip glue v19 `<20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com>` (USBDP PHY reset quirk). The re-init goes through the mode-switch path (`typec_set_mode`).
- Sebastian, part3 v18 cover: orientation-switch without mode-switch is a DT bug ("mode-switch should be added"; jaguar is one of the two upstream DTs doing it). **Series now has `mode-switch` on usbdp_phy0** (user, 2026-11-19; backup `backup/b4-meko-r58x-pro-pre-mode-switch-20261119`). CHECK_DTBS clean.
- Vendor kernel 6.1.172 (installed alongside, extlinux menu): reverse orientation enumerates at 5000M on hotplug with no rebind. It re-creates the xHCI on attach (new xhci-hcd instance), i.e. dwc3 re-init → PHY re-init. Wiring is fine both ways.
- Cover: point to the pending fix with lore links, not our own analysis (user).
- Tested with Sebastian's series on the board (2026-11-19/20): hotplug normal/reverse/normal, PHY re-init `flipped=yes/no` each time, SuperSpeed every time; cold boot reverse OK. Tested-by tags to send: [`tested-by-pending.md`](tested-by-pending.md).

### Vendor kernel audio (2026-11-19)

- Vendor driver sets 0x2B = 0x80 (slrck) itself. Capture works; jack mic on LINPUT2 (left) at the same weak level as mainline+slrck (~-50 dBFS speech, -62 floor). Confirms DT routing.
- Vendor headphone playback does not work at all: the vendor DT's card routing ("Headphone" ← LOUT1) doesn't connect to the es8323 driver's widgets (Headphone "in 0", Left Out 1 "out 0"), so DAPM never powers the DAC.
- Mainline es8328 labels Output 1 as -30 dB/1 dB steps; the register (and vendor es8323) is -45 dB/1.5 dB steps.

### Board boot setup (2026-11-19)

- DP alt mode retest prepared (2026-11-20, user looking for a USB-C→DP cable): worktree branch `test/meko-dp-altmode-20261120` = series + the dropped altmode blocks (dp0/VP1, connector altmodes + SBU port@2, usbdp_phy0 SBU dc GPIOs + port@2/@3; sdmmc stays out). CHECK_DTBS clean. On the board as extlinux entry `mainline-altmode` (`rk3588-mekotronics-r58x-pro-altmode-test.dtb`, built with `DTC_FLAGS=-@` so the LCD overlay applies). Needs dw-dp v12 OOB HPD (in the Armbian kernel).
- Worktree dtbs built without `DTC_FLAGS=-@` have no `__symbols__`; the LCD overlay then can't apply.
- DP alt mode test (2026-11-20), USB-C→DP cable to the Dell's full-size DP input:
  - Mainline (`mainline-altmode`): Discover Identity/SVIDs (0xff01)/Modes (VDO 0x405) → Enter Mode → DP Status → DP Configure OK; PHY "reinit ... USB3=off and DP=on (4 lanes)", `flipped=no` and (after flipping the USB-C end) `flipped=yes`; partner `configuration: sink`, pin assignment C. OOB HPD reaches dw-dp ("Force HPD connected=no" on unplug). But the adapter never sends an Attention with HPD: `hpd=0`, DP connectors disconnected, monitor "no DP cable".
  - Vendor kernel with dp0 enabled (`vendor-dp0` extlinux entry, fdtput copy of the vendor dtb: dp0 + VP1 endpoint + route-dp0 okay): same VDM sequence, same missing HPD.
  - **The cable is dead**: it doesn't work on another host either (user). Board side looks fine both ways; inconclusive for a picture. DP alt mode stays out of v1 unless a working cable turns up; test setup (branch `test/meko-dp-altmode-20261120`, extlinux `mainline-altmode`/`vendor-dp0`) is kept for that.
- **DP alt mode test 2 (2026-11-20): works.** Apple USB-C Digital AV Multiport Adapter (05ac:1463 billboard, 05ac:1017/1018 hubs; HDMI only plugged in, no power in, nothing on USB-A) → small HDMI monitor (EDID "RTK 32V3H-H6A", native 1080p60, preferred DTD 720p).
  - Branch `test/meko-dp-altmode-v2-20261120` = local v2 (Sashiko fixes) + the altmode commit picked from `test/meko-dp-altmode-20261120` (clean pick). CHECK_DTBS: only the `pcie@fe150000` / `pcie-ep@fe150000` unique_unit_address warning from `rk3588-extra.dtsi`. Installed on the board as `rk3588-mekotronics-r58x-pro-altmode-test.dtb` in the bleedingedge dtb dir (v1-based one kept as `.v1-20261120`); kernel 7.4.0-rc3-bleedingedge.
  - Partner modes: DP (SVID ff01, VDO 0xc05: pin assignments C, D) + two Apple SVID 05ac modes. Adapter picks **pin assignment D** (2 DP lanes + USB3); orientation reverse. `hpd=1`.
  - DPCD: rev 1.4, max HBR3, 2 lanes; DP branch OUI 00-10-fa "cHDMIb" (Apple DP→HDMI). With dp0 enabled, the Type-C output is DRM `DP-1` (fde50000, VP1) and the full-size DP becomes `DP-2`.
  - fbcon came up at 720p; `modetest -M rockchip -s 87@84:1920x1080-60`: stable 1080p60, perfect picture (user). The adapter's USB3.1 hub enumerates at 5 Gbps in reverse orientation after the mode change (usbdp part3 re-init path).
  - **Boot-time HPD race:** the adapter's DP Status/Attention with HPD arrives at ~3.2 s, before dw-dp (module) binds at ~5.0 s; typec_displayport logs "no extcon found for current port, not notifying hpd change" and nothing re-checks HPD later, so DP-1 stays disconnected after a cold boot. Workaround: `echo 0 > /sys/class/typec/port0-partner/port0-partner.0/active; echo 1 > .../active` (or replug). Driver issue (dw-dp OOB HPD / typec_displayport), not DT.
    - Correction (later the same day): "no extcon found" is harmless noise. Once dw-dp is bound, OOB HPD works: after a hot replug/flip, dw-dp retrains on its own (`0x100 <- 1e 82`, HBR3 x2) and the picture comes back. Only the very first HPD at boot (before dw-dp binds) is lost.
  - **USB-A on the adapter** (SanDisk Extreme Pro, 0781:5588):
    - First plug (reverse orientation): enumerated at 5 Gbps, one SS reset + READ I/O error, dropped after ~17 s; adapter SS hub "set hub depth failed", xHCI port power cycle, stick fell back to 480M. The picture glitched and then went "no signal" with DRM still reporting DP-1 connected/enabled; no Type-C/PD or PHY events logged (drm debug was off). Picture came back after re-entering the alt mode (`active` 0/1). Not reproduced afterwards.
    - USB2 fallback: 800 MiB at 37.6 MB/s, clean.
    - After an adapter replug, reverse: 1.6 GiB at 203 MB/s at 5 Gbps, no errors, picture clean (user).
  - **Orientation change** (hot flip reverse → normal, adapter with HDMI + stick): `orientation normal`, DP alt mode re-entered (pin D, hpd=1), dw-dp retrained automatically, picture back without intervention (user); stick at 5 Gbps, 1.6 GiB at 220 MB/s, picture clean. A few "PD retry failed" during SRC_STARTUP (known, harmless).
  - Hot flip back normal → reverse: same result (auto retrain, picture back, stick 221 MB/s at 5 Gbps), and 1080p60 modetest stable in reverse (user). User then OK'd folding DP alt mode into v2.

- `/boot/extlinux/extlinux.conf`: `edge` (default since 2026-11-20; Armbian edge 7.4 + its dtb + LCD overlay), `mainline` (bleedingedge 7.4 + series dtb + LCD overlay) and `vendor` (6.1.172 vendor-rk35xx, `rk3588-blueberry-edge-v12-maizhuo-linux.dtb`). boot.scr stays as fallback; `/boot/Image`, `dtb`, `uInitrd` symlinks point at 7.4 edge.
- Armbian rockchip64-7.4 USB-C/DP stack (committed, rewritten): rk35xx-1240 dwc3 glue v19, 1241 usbdp part3 v18, 1242 fusb302 probe cleanup v1, 1243 inno-usb2 clock fix v5 (applied upstream), 1244 drm/bridge include removal (941e3acfb358, prereq for 1245), 1245 dw-dp improvements v12, 1246 drm/connector OOB hotplug cache, 1247 clk POST_RATE_CHANGE fix.
- Reference tree: worktree `kernel-collabora-rockchip-devel` (detached `kernel-collabora-rk3588/rockchip-devel`, same base as the series).

### SD tests (2026-11-18)

- Native card detect (sdmmc_det, GPIO0_A4) doesn't fire on hot-plug while dw_mmc is runtime-suspended: the IRQ count stays 0. With `cd-gpios = <&gpio0 RK_PA4 GPIO_ACTIVE_LOW>` plus a GPIO-function pinctrl group (as on rock-5a and OPi 5), detection works.
- The card never answers: CMD0 goes out, then CMD8 and all CMD55 return -110 at 400/300/200 kHz. `vcc_3v3_s0` is on and `vccio_sd_s0` is at 3.3 V. The data/cmd lines (GPIO4_D0/D1/D4) twitch on insert.
- The SoC's `sdmmc_pwren` (GPIO0_A5) is used by spi2m2 (the PMIC), so it's not that.
- User: SD worked on the vendor OS, but only in slow mode. No Armbian DT for this family ever had sdmmc.
- **Decision (user):** drop sdmmc from v1. Keep the cd-gpios variant for when it's revisited. Next ideas: dump the vendor kernel's GPIO and regulator state with a card inserted, and look for a switched VDD or a level shifter enable.

### SD revisited (2026-12-02)

- The Armbian Meko DTs never had `&sdmmc`; the block tried on 2026-11-18 came from vendor `rk3588-blueberry-edge-v12.dtsi` (vqmmc only, no vmmc, no cd-gpios, SDR104 at 150 MHz).
- **Likely cause of the CMD8/CMD55 timeouts: no card power.** The sibling R58-4x4 vendor DT (`rk3588-blueberry-r58-4X4.dtsi`) has an always-on `vcc_sd` on GPIO0_D5 (its pinctrl points at GPIO2_C6, a vendor slip; Armbian's R58-4x4 DT uses it as `vmmc-supply = <&vdd_3v3_sd>`). In edge-v12, GPIO0_D5 is the `power-on_gpio` of a `rockchip,modem` node (the Pro has no modem), so the vendor kernel drives it high, and SD works there. Nothing drives it on mainline. Unverified (no schematic; board was offline).
- DT (user decisions): `vcc3v3_sd` fixed regulator on GPIO0_D5 (active high, vin `vcc_3v3_s0`, pinctrl `sd_pwren`, pull_none); `cd-gpios` GPIO0_A4 active low with the GPIO mux `sdmmc_det_pin` (pull_up, no schematic); `cap-sd-highspeed` only, no UHS (user: long internal flat cable, vendor only worked "slow"); `mmc1` alias. CHECK_DTBS W=1 clean; dt-check-style only the documented exceptions.
- Test plan: boot with a card in (`dmesg | grep mmc`, `cat /sys/kernel/debug/gpio` for GPIO0_D5 high, `vcc3v3_sd` enabled in `/sys/kernel/debug/regulator/regulator_summary`), read speed (`dd` 1 GiB direct), then hot-plug after the controller has idled (remove, reinsert, `dmesg`). If the card still doesn't answer: check GPIO0_D5 under the vendor kernel (`vendor` extlinux entry) with a card in.

### SD tests (2026-12-04, local v3 SD DT, edge 7.4-rc5)

Board on edge 7.4-rc5 (Armbian dtb, SD nodes identical to local v3). Live tests only, no reboot; tools: tracefs `mmc:mmc_request_*`, `regulator:*`, `gpio:*` (board copies `/root/sd-trace-{1,2}.txt`), rebind `fe2c0000.mmc` on `dwmmc_rockchip` to re-run init, `busybox devmem`. Cards: a black SanDisk and an AmazonBasics (the user says both are known good).

- **cd-gpios (GPIO0_A4, active low): works.** The IRQ fires on insert, removal and swap while dw_mmc is runtime-suspended.
- **GPIO0_D5 is not the card power.** The regulator toggles as expected (GPIO 541), but with D5 forced to input/low (GPIO0 `DDR_H` bit 13, `0xfd8a000c`) the SanDisk behaves exactly the same. So the 12-02 `vcc3v3_sd` guess is wrong for the Pro.
- SanDisk, GPIO0_A0 low (mainline default: unclaimed, input, low): CMD0 OK, CMD8 `0x1aa`, CMD55 OK, ACMD41 (`0x48300000`) always returns OCR `0x00ff8000` with busy bit 31 never set, so `Card stuck being busy` / -110 at 400/300/200 kHz; each CMD55 after an ACMD41 times out once first. Note the core's power cycle is only ~1.3 ms off (useless anyway with D5).
- AmazonBasics, GPIO0_A0 low: no answer at all (CMD8/CMD55 -110), the 11-18 symptom.
- **GPIO0_A0 high** (vendor edge-v12 drives it as the fake `rockchip,modem` `reset_gpio`; held with `gpioset -z -c gpiochip0 0=1`): the AmazonBasics card answers CMD8/CMD55/ACMD41 inquiry, then the next round gets CRC (-84) and response errors (-5) even at 200 kHz. A 3 s A0-low cycle changes nothing.
- Drive strength on GPIO4_D0–D5 (VCCIO2 IOC `0xfd5fb098` D0–D3, `0xfd5fb09c` D4/D5, 4 bits per pin, default level 2 = 8 mA; written right after `bind`, since only the driver core applies pinctrl): **level 0** = every response CRC-fails (the card does answer, `0x1aa` visible); **level 3 (A0 high)** = clean commands, ACMD41 completes, the card **enumerates** (`mmc1:b368 SMI-S 1.00 GiB`, manfid 0x04, date 2001, "lacks mandatory switch function"; odd ID, maybe the card or a bad read) at 25 MHz 4-bit legacy, then CMD17 data reads fail and the card stops answering altogether (CMD17/13/12 -110), also when re-initialised and dropped to 400 kHz via `/sys/kernel/debug/mmc1/clock`.
- Reading: the card answers while idle and drops off once it has to do real work, which looks like **brown-out (card VDD weak or backfed through the 3.3 V pull-ups)**, not cable timing. GPIO0_A0 affects the SD path (a load switch or level shifter on the SD daughterboard?), but doesn't fully explain it. The vendor `&sdmmc` has no vmmc, and all of the vendor RK806 always-on rails are also on in mainline.
- Board restored: GPIO0_A0 back to input, pinctrl back to 8 mA, trace events cleared.
- **The vendor premise was wrong:** vendor 6.1 (rk-6.1-rkr7.2) has no driver for `rockchip,modem`, so nothing drives GPIO0_D5/A0 there. The vendor and mainline `sdmmc` setup is identical (controller node, pinctrl pull-up/drive level 2, vqmmc); there's no io-domain config in either DT. The user's own Armbian vendor patch `userpatches/kernel/rk35xx-vendor-6.1/mekotronics-rk3588-fixes-for-SD-card-slow-but-works.patch` (2025-01) only drops `sd-uhs-sdr104` ("10cm-long flat cable").
- **Vendor boot (2026-12-04, `vendor` entry, extlinux backup `extlinux.conf.bak-20261204-pre-vendor-sd`):** GPIO0_D5 unclaimed, input, pull-up → reads high; GPIO0_A0 unclaimed, input, pull-down → low; SD pins 8 mA; native `sdmmc_det`. With the black SanDisk inserted: **same failure as mainline**: `error -123`, then `card never left busy state` / -110 at 400/300/200 kHz, 5 rounds. Dumps on the board in `/root/sd-vendor/`. Board back on `default edge` (7.4-rc5) afterwards.
- Vendor, white SanDisk EVO (the user remembers it working once): same, `error -123` then `card never left busy state` / -110. The user says the 2025-01 "slow but works" patch was tested on **this** R58X-Pro, so SD worked on this unit once: suspect the flat cable / SD daughterboard (seating, damage) or the card power on it.
- **Conclusion: SD on this R58X-Pro unit doesn't work on vendor either; not a mainline DT/driver problem.** Likely hardware (SD daughterboard/flat cable, card power), or the 2025 patch was tested on another Meko board.
- (Superseded by the vendor result below) Next (needs the user): multimeter on microSD pin 4 (VDD) vs pin 6 (GND) with A0 low/high; vendor boot with a card in (does SD work, GPIO0 DR/DDR/EXT, IOC drive on GPIO4_D, mmc clock/timing in `/sys/kernel/debug/mmc1/ios`). v3: decide after those (user); until then the local v3 / Armbian `vcc3v3_sd` on D5 is known wrong (both dropped later that day).
