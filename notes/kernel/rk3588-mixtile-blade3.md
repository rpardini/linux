# K12: Mixtile Blade 3 (RK3588) upstream DT

- Branch `b4/rk3588-mixtile-blade3` (b4 prep, cover strategy commit), worktree `kernel-rk3588-mixtile-blade3`, base `kernel-mmind/v7.5-armsoc/dts64` (b4f857a1d2ca5 at creation, 2026-11-28).
- Not upstream at all before this series: no `mixtile` vendor prefix, no rockchip.yaml entry, no DTS; no earlier submission on lore (`lore/research/rk3588-mixtile`).
- Plan: `~/.claude/plans/tender-beaming-yeti-of-eff2b3e9-f340-40d1-8ec3-a12d987a9752.md`.

## Resume here

- **2026-12-02 (later): decision (user): keep cd-gpios in v1, "confirmed" by evtest-hash (assumed newer PCB revision).** Cover reworded by the user: the paragraph only gained "([1], page 24)" (no Kevin / v1.1.1 sentence; backup `backup/b4-blade3-pre-cover-sd-confirmed-20261202`, tree identical). Rechecked 2026-12-02: `b4 prep --check` only MAINTAINERS (3/4, 4/4), `b4 send -o` = 5 messages, all signed, SoB on 1–4, no AI trailers, To/Cc unchanged; `--dry-run` OK. **Done 2026-12-02 (user):** 3/4 spec list "30-pin GPIO header" (was 40-pin; Armbian commits never had it) and `Co-developed-by:` + `Signed-off-by: Kevin Zhuang <kevin.zhuang@focalcrest.com>` before the user's SoB on 3/4 (Co-developed-by added after discussion: a lone extra SoB means "transported" per submitting-patches.rst; precedent MNT Reform 2 5324af2d029d, Anbernic RG-DS 9e3f8ae04000, Axelera 111c 4cfbc536b872); backups `backup/b4-blade3-pre-30pin-kevin-sob-20261202`, `backup/b4-blade3-pre-codevelopedby-20261202`, tree identical. `b4 prep --check` only MAINTAINERS; `b4 send -o` 5 messages signed, Kevin auto-Cc'd on 0/4 and 3/4; dry-run OK. Cover intro reworded by the user: "The DT was Co-developed-by Kevin Zhuang (Focalcrest/Mixtile) and was checked against the public schematic [1]." (backup `backup/b4-blade3-pre-cover-zhuang-20261202`); checks rerun OK. **Ready; the user sends.**
  - armbian-build `extensions`: "rockchip64-7.4: mixtile-blade3: `sd-broken-cd` overlay" (7.4 only, user; `mixtile-blade3-sd-broken-cd.dtso`, only adds `broken-cd`: overlays can't delete `cd-gpios`, and dw_mmc get_cd() checks NEEDS_POLL first) + "rpardini: conf: mixtile-blade3: `sd-broken-cd` overlay by default (current, *edge)" in `common-rpardini.conf`. bleedingedge (7.5) has no rockchip64-7.5 patch dir yet, so the overlay name there is a no-op until it exists.
  - blade3a + blade3c: extlinux label `sdbcd` (= u2ep + `/boot/dtb-sdtest/mixtile-blade3-sd-broken-cd.dtbo`) is the default now (blade3c backup `extlinux.conf.bak-20261202-sdbcd`). blade3a: card found at boot, SDR104. blade3c: hot insert, removal and re-insert all caught by polling within ~1 s (SanDisk SN64G, SDR104), GPIO0_A4 still 1. blade3c card wiped after (it held an ext4 `kernel` + `rootfs` image); 512 MiB direct write 55.7 MB/s, read 63.0 MB/s, cmp OK, SDR104.
- **2026-12-02: microSD tested on blade3a + blade3c (CI debs 26.12.02-2175, edge 7.4.0-rc5, DT with cd-gpios): card detect never asserts on our two units.** **Decision on the DT is on hold until we know why (user).**
  - The DT side is correct: GPIO0_A4 muxed GPIO, bias disabled, `cd` IRQ registered ("Got CD GPIO"), and with the slot empty the external pull-up reads high.
  - With a card in, GPIO0_A4 stays **1** on both boards: 3 different cards, re-seated, logged every 100 ms. The controller CDETECT reg (0xfe2c0050, `sdmmc_det` function + internal pull-up, sdmmc powered) also says no card. The slot has no latch (friction).
  - The cards work: blade3a booted a test dtb (`/boot/dtb-sdtest/`, extlinux label `sdtest`, `broken-cd`, `sdmmc_det` function mux). Polling found them; SanDisk SP32G **UHS-I SDR104 148.5 MHz / 1.8 V**, 1 GiB direct write 46.6 MB/s, read 62.9 MB/s, cmp OK; removal/insertion caught by polling. blade3a back on `u2ep` (backup `extlinux.conf.bak-20261202-sdtest`).
  - The kernel cd-gpios path works (blade3c, real DT): forced GPIO0_A4 low via devmem (see `rockchip-sdmmc-cd-gpios.md`, "Forcing card detect"): IRQ → 200 ms debounced rescan → card found; released → "card removed".
  - evtest-hash (Kevin Zhuang, Focalcrest) on PR 11607 (2026-12-02): on their unit GPIO0_A4 goes **low** with a card, and cd-gpios + pull_none works for boot, removal and hot re-insert; without cd-gpios, no card at all.
  - Schematic v1.1.0 vs v1.2.0: sheet 24 is identical except for the title block. J8 `ViLC_H375` ("短体，高3.75，口向内": short body, 3.75 mm, opening inward), CD = pin 9 (SDMMC_DET_L), CD-G1 = pin 10 (switch ground), G2/G3 = shell. Odd: the "v1.2.0" PDF says V1.0.0 / Aug 2022 in its title blocks, the v1.1.0 one Sep 2022.
  - **Our boards are PCB v1.1.1** (silkscreen, user, 2026-12-02). Both public PDFs' revision history ends at V1.1.0 (2022-08-12; 10 items, none about the TF slot), so nothing public documents v1.1.1 or later. No hardware ID either: `SARADC_VIN5_HW_ID` has no divider (ch2–7 float around 2000–2400/4095).
  - U-Boot ruled out: Armbian U-Boot 2026.10 (`dt_upstream_rockchip/rk3588-mixtile-blade3.dts`, older 7.3-era copy, no cd-gpios, `sdmmc_det` function) leaves nothing behind that matters; the kernel's iomux/DDR/bias are verified at runtime, and the pad follows when driven low.
  - Open: compare the socket with evtest-hash's unit; the user posts a question to evtest-hash (revision, socket part, CD on all their units; draft in the 2026-12-02 session).
  - Also from PR 11607: 40→30-pin header and Kevin Zhuang's SoB, both done (see the entry above). PR 11607 is merged.
  - Cards in the boards are wiped (blank).
- **2026-12-01 (late): microSD card detect via GPIO (user: Heiko style).** `&sdmmc`: `cd-gpios = <&gpio0 RK_PA4 GPIO_ACTIVE_LOW>`, pinctrl-0 = `sdmmc_bus4 sdmmc_clk sdmmc_cmd sdmmc_det_pin`, new `sdmmc_det_pin` (GPIO0_A4, RK_FUNC_GPIO) in the existing `sdmmc {}` pinctrl group. Pull: see below. Schematic v1.2.0 p.24: SDMMC_DET_L has an external 100K pull-up (R298) to VCC1V8_PMU_DDR_S3, ESD ED42, socket CD (J8 pin 9) switches to GND: active low. In-tree split: Radxa pull_none (Heiko-applied), FriendlyELEC/LCKFB pull_up. **User chose `pcfg_pull_none` (2026-12-01)**, Radxa/Heiko style, given the external pull-up. Amended into 3/4 and the Armbian DT commit (byte-identical again; bullet says "no internal pull: external 100K pull-up"); cover got a paragraph after vcc3v3_minipcie: "The microSD card detect pin is a GPIO (cd-gpios) without an internal pull, as the board has an external 100K pull-up on it [1]." Backups `backup/b4-blade3-pre-pull-none-20261201`, `backup/extensions-pre-pull-none-20261201`. Checks rerun: CHECK_DTBS W=1 only the known SoC/EP warnings, dt-check-style only the pinctrl-names exception, `b4 prep --check` as before (MAINTAINERS on 3/4, 4/4). Story: [`rockchip-sdmmc-cd-gpios.md`](rockchip-sdmmc-cd-gpios.md). Why: runtime PM powers off RK3588_PD_SDMMC, so the controller's own detect misses insertions (see `rk3576-recomputer-devkit.md`, "cd-gpios"). Fixup into 3/4 (SoB kept), backup `backup/b4-blade3-pre-cd-gpios-20261201`. CHECK_DTBS W=1: only the known SoC-level/EP warnings; dt-check-style: only the documented pinctrl-names exception. Armbian DT commit amended the same way (byte-identical again; new bullet), backup `backup/extensions-pre-cd-gpios-20261201`. **microSD hot-plug untested; re-run `b4 send -o` before sending.**
- **2026-12-01 (final): v1 = 4 patches, ready; the user sends.** User's SoB on 4/4, cover reworded by the user ("…binding fix separately later if you all agree"). `b4 prep --check` only MAINTAINERS (3/4, 4/4); `b4 send -o` = 5 messages `[PATCH 0/4..4/4]`, all signed, SoB on 1–4, no AI trailers, To/Cc unchanged (get_maintainer adds only git-fallback names for 4/4); `b4 send --dry-run` OK. After sending: `scripts/20-lore.sh all K12`, lore link into the Armbian DT and overlay commits.
- **2026-12-01 (later): patch 4/4 added.** `arm64: dts: rockchip: Add Mixtile Blade 3 U.2 PCIe endpoint overlay`: `rk3588-mixtile-blade3-u2-pcie-ep.dtso` (byte-identical to Armbian's `mixtile-blade3-u2-pcie-ep.dtso`; Armbian keeps its name, user) + Makefile `.dtbo` and `-dtbs` combined dtb, Rock 5B precedent (`40658534756f`). One overlay as tested (not split like Rock 5B; user). CHECK_DTBS combined dtb: one extra warning, `vpcie3v3-supply` on `pcie-ep` — the EP binding `rockchip-dw-pcie-ep.yaml` lacks it although `rockchip_pcie_probe()` enables it in both modes; upstream `rk3588-rock-5b-pcie-ep.dtb` has the same warning. Kept (user); cover paragraph on patch 4 says "I might send a binding fix separately later". Backups `backup/rk3588-mixtile-blade3-20261201-pre-ep-overlay`, `…-pre-cover-patch4`. 
- **2026-12-01: v1 was ready (3 patches) before 4/4 was added.** Cover reworded by the user (intro "notable": two FUSB302, U.2 + breakout allows PCIe EP mode; NIC paragraph shortened; "Tested … v7.4-rc5" kept although most items were tested on rc4; EP mode mentioned without an overlay in the series: user's call); trailing space/articles/regulator sentence fixed (backup `backup/rk3588-mixtile-blade3-20261201-pre-cover-fixes`). `b4 prep --check` only MAINTAINERS; `b4 send -o` = 4 messages, signed, SoB on 1–3, To/Cc unchanged; `b4 send --dry-run` OK; CHECK_DTBS W=1 same output as 11-28 (SoC-level vop resets + dfi clocks only). armbian-build needs nothing more (DT commit byte-identical to K12). After sending: `scripts/20-lore.sh all K12`, lore link into the Armbian DT commit.
- **2026-12-01: Armbian PR 11607 feedback addressed (local, not pushed).**
  - evtest-hash: AX200 in mini-PCIe didn't link ("Device found, but not active") → `vcc3v3_minipcie` always-on + boot-on restored. K12 DT commit amended (backup `backup/rk3588-mixtile-blade3-20261201-pre-minipcie`).
  - Cover letter: one sentence on vcc3v3_minipcie always-on/boot-on (AX200, mSATA) after the NIC paragraph; no `&sata2` in the DT (already disabled in rk3588-base.dtsi; user) (backup `backup/rk3588-mixtile-blade3-20261201-pre-cover-regulator`).
  - iav: udev rule + helper moved to `post_family_tweaks_bsp__` (BSP-owned; plain files, Armbian's BSP conffiles are an allow-list), PREBOOT quoting comment fixed, helper exits quietly on EINVAL (non-PD charger). CodeRabbit: `LC_ALL=C` in the helper.
  - Amended in armbian-build `extensions` (backup `backup/extensions-20261201-pre-pr11607-feedback`).
  - No upstream credit tag for evtest-hash for now (user).
  - Tested on blade3a + blade3c (edge 7.4.0-rc5, extlinux `u2ep`, pinned versions updated, `.bak-20261201`): blade3a mSATA (sata2 overlay) now links at 6 Gbps (before: link down, regulator disabled after probe); both: 2x 2.5GbE, DRM binds, blade3c HDMI console OK (user). BSP debs from `output/debs` installed, dpkg owns the rule. blade3a USB-C1 swapped to host. blade3c on a plain PD supply that Rejects DR_SWAP → helper logs "Operation not supported": kept on purpose (user). AX200 itself not tested (no card).

- **2026-11-28: series ready except the user's SoB.** 3 patches + cover on `b4/rk3588-mixtile-blade3`: 1 `dt-bindings: vendor-prefixes: Add Mixtile`, 2 `dt-bindings: arm: rockchip: Add Mixtile Blade 3`, 3 `arm64: dts: rockchip: Add Mixtile Blade 3`. Commit messages and cover approved by the user (DTS spec list says "4-pin 5V PWM fan header", user's addition). Cover = b4 cover commit (source text also in the session scratchpad `k12-cover.txt`; to edit, write the text without the tracking block and `GIT_EDITOR="cp <file>" b4 prep --edit-cover`).
- `b4 prep --auto-to-cc` done: To Rob Herring, Krzysztof Kozlowski, Conor Dooley, Heiko Stuebner; Cc devicetree, LKML, linux-arm-kernel, linux-rockchip. **No extra Cc** (user: not Sebastian, not Mixtile). Single To/Cc block (no duplicate).
- Checks (2026-11-28): CHECK_DTBS W=1 clean for board nodes (SoC-level vop resets + dfi clocks warnings only, on every rk3588 board of this mmind tip), dt_binding_check rockchip.yaml + vendor-prefixes clean, dt-check-style strict only the documented exceptions, &label order natural (pwm8 before pwm14; pcie30phy before pcie3x4 as all upstream), checkpatch --strict / `b4 prep --check` only MAINTAINERS + missing SoB.
- **Fully ready (2026-11-28):** user's SoB on 1–3, `b4 prep --check` only MAINTAINERS; `b4 send -o` = 4 messages `[PATCH 0/3..3/3]`, patatt-signed (openpgp), From/To/Cc as above, no AI trailers (only the cover's Claude sentence); `b4 send --dry-run` OK. **The user sends** (`b4 send` in the worktree, gpg unlocked). After sending: `scripts/20-lore.sh all K12`, lore link into the armbian-build DT commit.
- Backups: `backup/k12-pre-wording-20261128`, `backup/k12-pre-auto-to-cc-20261128`.
- armbian-build `extensions` (backup `backup/extensions-pre-blade3-upstream-dt-20261128`): "rockchip64-7.4: mixtile-blade3: DT from the upstream submission" (series DT byte-identical), "…: vendor 5-step fan curve (Armbian-only)". U-Boot DT copy untouched (user).
- Board blade3c: extlinux `default k12` (series dtb in `/boot/dtb-k12/`), powered through the Fresco-Logic dock on USB-C1 at the end of the session; iperf3/kmscube/libdrm-tests/edid-decode/alsa-utils/v4l-utils installed (user OK). Teflon image `ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker:latest` pulled.
- **Cover edit (2026-11-28, later):** the USB-C1 data role swap sentence removed (user); SoBs/To/Cc kept; `b4 send -o` + dry-run regenerated (4 messages, signed). Backup `backup/k12-pre-cover-noswap-20261128`. Still ready; the user sends.
- **Armbian udev rule (2026-11-28):** armbian-build commit "mixtile-blade3: udev rule to make USB-C1 the USB host on attach" (board `.csc`, `post_family_tweaks__mixtile_blade3_usbc1_data_role_host`, non-vendor branches): rule `90-mixtile-blade3-usbc1-host.rules` (typec_partner add under `1-0022`) → `systemd-run` → `/usr/lib/armbian/mixtile-blade3-usbc1-host` writes `host` to data_role, retrying on EAGAIN. Installed by hand on blade3c. Reboot with the dock on USB-C1: host, DP alt mode D, console on the dock's monitor (user), dock USB 3 at 5 Gbps, 12 V held.
  - **Never swap USB-C1 back to device while DP alt mode is active:** it resets the port, the dock drops VBUS and the board loses power (happened 2026-11-28 21:36, my test; files not yet synced were lost).
  - Replaying the attach event late on a running system (after that power loss) gave DP but no USB 3 ("USB0 root hub has no ports"): a dwc3/usbdp runtime-muxing race, not seen at boot. Watch for it in Sebastian's series.
- **U.2 PCIe endpoint (board to board, 2026-11-29):** separate note [`rk3588-mixtile-blade3-pcie-ep.md`](rk3588-mixtile-blade3-pcie-ep.md).
- Not done/possible later: mSATA `.dtso` (user: not in v1; test on blade3a first), microSD / HDMI-in / mini-PCIe / U.2 SATA tests, auto data-role in the kernel (tcpm has no sink-prefers-host policy; Armbian uses the udev rule).

## Sources

- Armbian DT: `armbian-build/patch/kernel/archive/rockchip64-7.4/dt/rk3588-mixtile-blade3.dts`.
  - Rewritten Oct 2026 by GitHub user evtest-hash (likely Mixtile; header "Copyright (c) 2026 Mixtile Limited", armbian-build c74da9ad3).
  - Then rpardini fixes: RTL8125 behind ASM1182e + ethernet0/1 aliases, USB-C1 sink-only, fan curve + tach pull-up, eMMC `mmc-hs200-1_8v`.
- Vendor 6.1 DT: `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3588-mixtile-blade3.dts` (+ `overlay/mixtile-blade3-sata2.dts`); Mixtile 5.10: `kernel-mixtile/mixtile/blade3/debian11/kernel5.10:.../rk3588-blade3-v101-linux.dts`.
- Schematic (public): <https://damwold5pt25n.cloudfront.net/blade3/file/Schematic_Blade_3_v1.2.0.pdf> (26 pages; v1.1.0 also exists). Block diagram: U.2 = 12V-IN + SATA3.0 (sata0) + PCIe3.0 x4; mini-PCIe = PCIe2.0 + USB2.0 (mSATA = sata2 on combphy2_psu, shared with pcie2x1l1); Type-C0 "ADB" (data), Type-C1 "PD IN"; 2x RTL8125B behind ASM1182e; CAN; 30-pin (2x15) GPIO header.
- Old fork branch `kernel-rpardini-linux/linuxdev-work/mainline/mixtile-blade3-rework` (v7.2, 2026-08): superseded.
- Related notes: `notes/u-boot/BLADE3-SATA-REPORT.md`, `notes/u-boot/BLADE3-USBPD-REPORT.md`, `notes/u-boot/Blade3-usbpd-powering-submit.md`.

## Decisions (user, 2026-11-28)

- Base mmind `v7.5-armsoc/dts64`.
- Copyright lines: "Mixtile Limited" + "Ricardo Pardini"; user is the author.
- USB-C as Armbian: C0 (fusb302 i2c6) dual-role, try-sink, 5V/1A; C1 (fusb302 i2c1, the only power input) sink-only.
- Upstream: DP alt mode on both ports, HDMI-RX, sata0 (if the schematic confirms U.2), fan (pwm8 + tach + vcc5v0_fan + trips; on-board 4-pin header).
- Not upstream: CAN2.
- Mini-PCIe defaults to PCIe; an mSATA `.dtso` overlay may go in the series if appropriate (precedent `rk3568-ok3568-c-fit-pcie-sata.dtso`). blade3a has the mSATA (U1), not available this session. Later the same day: **not in v1** (untested here; Armbian keeps its sata2 overlay).
- Header i2c/pwm: keep enabled after the schematic check (user has an OLED on header i2c, seen at 0x3c on i2c5). After the check: keep i2c5/pwm14/pwm15 (header), drop i2c3 (camera FPC) and i2c4 (U.2 SMBus). Fan: 2 trips Rock 5B style upstream, vendor 5-step curve Armbian-only. No adc-keys (Recovery is only test pad TP18). No extra Cc (user).
- eMMC: exactly as Armbian has it (`mmc-hs200-1_8v`); no HS400, don't mention it.
- Board: extlinux.conf + free reboots OK; ask before risky USB-C1 power tests. Test gear: Apple A2119 adapter.
- Armbian: after the series, sync the rockchip64-7.4 DT in `extensions` (byte-identical + Armbian-only commits); the U-Boot DT copy stays.

## Board (blade3c, root@192.168.66.123)

- 2026-11-28: Armbian edge 7.4.0-rc4 (#15, built 2026-11-22), boots via boot.scr (no extlinux yet). NVMe (pcie3x4), eMMC, USB SanDisk on C0, both RTL8125 (end0 up), both fusb302 ports registered, pwm-fan 234 RPM at level 1.
- dmesg on the Armbian DT: `hdmi0-sound` deferred (asoc-simple-card parse error); `dw-dp ... failed to get follow-up bridge` on dp0/dp1; pm-domain "supply domain not found" (no pd_npu/pd_gpu domain-supply).

## Changes vs the Armbian DT

- DP alt mode graph on both ports (Sebastian's layout): dp0→usbdp_phy0 port@2/3→USB-C0 SBU, dp1→usbdp_phy1→USB-C1; xhci SS via usbdp `ports` 0/1; vdo 0xffffffff → 0x00001c46. Fixes the Armbian DT's dw-dp "failed to get follow-up bridge", which kept rockchip-drm from binding at all (no HDMI, and hdmi0-sound "parse error").
- `&pd_gpu`/`&pd_npu` domain-supply; always-on dropped on vdd_npu_s0. vcc3v3_minipcie keeps always-on + boot-on (restored 2026-12-01 after the PR 11607 feedback: without boot-on, the off/on dip at regulator probe keeps an AX200 from linking, "Device found, but not active"; mSATA via the generic sata2 overlay has no consumer for the rail).
- GPIO4_B1 hog → `frl-enable-gpios` ACTIVE_LOW + `hdmi0_tx_on_h` pinctrl (13 upstream boards use that pin so).
- pinctrl for every GPIO: pcie2_0/2_1/30x4 resets, usbc0/1 sbu-dc.
- Fan: 2 trips Rock 5B style (55/65°C); the vendor 5-step curve is Armbian-only.
- i2c3 (camera FPC only) and i2c4 (U.2 SMBus only) dropped; i2c5/pwm14/pwm15 (30-pin header) kept.
- PCIe bridge nodes in dt-check-style order; big comment + `//` replaced by one line.
- Copyright: Mixtile + Ricardo.

## Schematic cross-check (2026-11-28)

Report: session scratchpad `sch/crosscheck.md` (Sonnet; key points verified by hand). All DT GPIOs match. USB-C0 = fusb302 i2c6 → usbdp_phy0/usb_host0, USB-C1 = fusb302 i2c1 → usbdp_phy1/usb_host1, all 4 lanes + SBU on both (DP alt mode possible on both, no HPD GPIOs). USB-C1 is PD IN (OR'd with U.2 12V); 4V sys DCDC off below 6.8 V VIN, so the board can't run from 5V-only. No GPIO LEDs (power LED only), Recovery = test pad TP18 (no adc-keys, user), boot = DIP switch on SARADC_IN0, no RTC/EEPROM/codec, SPI NOR U11 not fitted. sata0 → U.2; pcie3x4 → U.2 only; `vcc3v3_pcie_refclk` is the Au5426 clock buffer LDO. Header J10 (3.3V): i2c5m3, pwm14m2, pwm15m3, spi4m2, i2s2m1, can2m0 (no transceiver). Not described: CSI/DSI FPC, U.2 sideband GPIOs, mini-PCIe W_DISABLE/WAKE/CLKREQ, ASM1182e/RTL SMBus (i2c7m3/i2c8m4), HDMI eARC.

## Board tests (series dtb, 2026-11-28)

| What | Result |
|---|---|
| boot / dmesg | clean; only pm-domain domain-supply device-link noise (as K11), sync_state pending on video codecs |
| DRM | card0 with DP-1, DP-2, HDMI-A-1 (Armbian DT: no display card at all) |
| USB-C0 + Apple A2119 | DP alt mode active (vdo 0x1c46), DP-1 1920x1080@60 on VP1, console seen by the user; both orientations (tcpm orientation 2 at boot, 1 after the user's flip); SanDisk on the adapter at 5 Gbps both ways |
| USB-C1 + dock (Fresco Logic VID 0x1d5c, PD pass-through; model not noted) | The A2119 with the charger through it did **not** power the board. The dock does: 12 V sink contract, board comes up as UFP (data role device), so tcpm does no discovery; after `echo host > /sys/class/typec/port0/data_role` (DR_SWAP): DP alt mode active, DP-2 on VP2 (iiyama PLX2481H), console seen by the user; dock hub/SD reader/SanDisk/AX88179 at 5 Gbps; power held at 12 V. Flip on C1 skipped (user). The data role swap sentence was later dropped from the cover (user); Armbian handles it with a udev rule (below) |
| GPU | kmscube (Mesa 25.0.7 Panfrost, Mali-G610) spinning cube seen on DP-2 and on HDMI0 |
| HDMI0 | hotplug + EDID (iiyama PLX2481H) OK (modes appear after a probe, `echo detect > status`, while kmscube is master); kmscube seen; speaker-test L/R correct on the monitor speakers; frl-enable GPIO4_B1 drives high (TMDS) |
| USB-C1 PD | 12 V / 1.67 A contract, stable over 3 reboots, no hard resets |
| eMMC | HS200 8-bit 187.5 MHz |
| RTL8125 x2 | end0 + end1 both 2.5G link (end1 brought up by hand, not in netplan); iperf3 end0 via the VM NAT 2.14 / 1.41 Gbit/s (VM-limited) |
| HDMI0 audio | sound card "RK3588 HDMI0" registered |
| NPU | Teflon MobileNet: military uniform 0.87, 12.6 ms |
| fan | off at 40°C (trip 55°C); forced states 1/3/5 → pwm 35/100/150, 263/674/938 rpm |
| OLED (i2c5) | 0x3c answers |
| Not tested | microSD (no card), HDMI-in, mini-PCIe (no card), SATA0/PCIe on U.2 (no baseboard), header PWM/I2C beyond OLED probe |
