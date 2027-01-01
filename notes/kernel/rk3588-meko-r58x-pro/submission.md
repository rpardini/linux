<!-- notes: excerpt of old text -->
# K30: submission (review points, changes vs the Armbian DT)

Cut out of the old K30 note; decisions are also in the README. Full text: `git show 060292b:notes/kernel/rk3588-meko-r58x-pro.md`.
As written then: check [README.md](README.md) for what is true now.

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
- eMMC stays at HS200 in K30. HS400 was tested with K36 (2026-12-08): the RK3588 default TX tap 0x9 fails every write on this board (Samsung CJTD4R; window 0x1D-0x7), `clk-phase-mmc-hs400 = <45 22>` (TX 0x2) works. Armbian DT runs HS400 ES + `<45 22>` (commit "mekotronics-r58x-pro: eMMC: HS400 with enhanced strobe"); K30 unchanged (user). The old Armbian 7.3.5 install on the eMMC was overwritten by tests; U-Boot is intact, first 16 MiB backed up in `/opt/linuxdev/runs/meko-emmc-first16M-20261208.img`. See [`rk3588-emmc-hs400`](../rk3588-emmc-hs400/README.md).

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

