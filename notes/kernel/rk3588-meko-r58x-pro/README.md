---
id: K30
title: Mekotronics R58X-Pro (RK3588) board DT
status: sent v4
next: wait for review of v4; check lore with scripts/20-lore.sh all K30
updated: 2026-12-25
---

# K30: Mekotronics R58X-Pro (RK3588) board DT

Vendor prefix, `rockchip.yaml` entry and DTS, reworked from the Armbian DT.

## Resume here

- v4 is on the list since 2026-12-08: 3 patches + cover. b4 is at revision 5.
- No replies on v4 (lore checked 2026-12-25).
  - Waiting for Heiko and the bindings maintainers (Rob, Conor, Krzysztof).
- Krzysztof Kozlowski's Acked-by on 1/3 and 2/3 (given on v3, 2026-12-07) is in v4.
- Sashiko v4: result unknown (Pending on 2026-12-08, HTTP 429 on the 2026-12-16 re-fetch).
- Sashiko v3 (volume dial polarity) is answered by the v4 changelog credit only.
  - Don't reply to it, on-list or off; no humour (user, 2026-12-06).
- The user sends; Claude never runs `b4 send`.

## Branch

- `b4/rk3588-mekotronics-r58x-pro` (b4 prep, cover strategy commit), worktree `kernel-rk3588-meko-r58x-pro`.
- Base: torvalds master (v7.4-rc3 merge). Check that it applies on `kernel-mmind/v7.5-armsoc/dts64` before sending.
- Series: `vendor-prefixes: Add Mekotronics`, `arm: rockchip: Add Mekotronics R58X-Pro`, `dts: rockchip: Add ...`.
- Tags: `sent/20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4-v1` to `-v4`.
- The cover keeps "Tested on the board with v7.4-rc4" (user).
- To edit the cover: write the text **without** the b4 tracking block, then `GIT_EDITOR="cp <file>" b4 prep --edit-cover`.

## Sources

- Armbian DT: `armbian-build/patch/kernel/archive/rockchip64-7.4/dt/rk3588-mekotronics-r58x-pro.dts`.
- Vendor 6.1: `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3588-blueberry-edge-v12{.dtsi,-maizhuo-linux.dts}`
  - Also `rk3588-blueberry.dtsi`.
- No public schematic exists.
- Not in the series: the VK2C21 segment LCD (Armbian only), DP audio, microSD.

## Decisions (user)

- Vendor prefix description "Mekotronics Co., Ltd.", with `Link: https://www.mekotronics.com`. DTS copyright: Ricardo Pardini only.
- uart0 (RS485) stays a plain UART; userspace uses TIOCSRS485. Power LED `default-state = "on"`.
- Ordering follows Rockchip practice where dt-check-style strict differs; list in [submission.md](submission.md).
- Type-C is source only (`power-role = "source"`, 5V/1.5A): the board can't be powered from USB-C.
- The es8328 capture gap (reg 0x2B `slrck`) is a driver matter: the DT stays as it is (2026-11-19).
- es8388 MCLK stays fixed at 48k (2026-12-04). Making it dynamic needs es8328 rate constraints first.
- microSD is dropped from the series and Armbian (2026-12-04).
- eMMC stays at HS200 in K30. Armbian runs HS400 ES; see [K36](../rk3588-emmc-hs400/README.md).
- Cover points to pending fixes with lore links, not our own analysis.
- Poweroff WARNING (RK806 on SPI): wait for 7.5, see [note](../rk806-spi-poweroff-atomic-warn.md).

## Open

- HDMI-In audio: add `&hdmi_receiver_sound { status = "okay"; };` once Igor Paunovic's 3/4 is upstream.
  - Or in a v5, as a stated dependency. See [hdmirx-audio.md](hdmirx-audio.md).
- dw-dp v13: retest DP alt mode and resend the Tested-by if Sebastian drops it ([tested-by](../tested-by-pending.md)).
- U-Boot, not recorded as tested with the v4 DT: PREBOOT LED names, Ethernet, PD/TCPM on the OTG port.
- Adding the R58X-Pro U-Boot board upstream waits for the DT in dts/upstream: [U8](../../u-boot/rockchip-download-key/README.md).
- DP audio needs the clk fix K32 and dw-dp audio upstream; Armbian-only until then.
- Optional: es8328 `slrck` driver fix; SD slot debug if the cable or SD board gets fixed.
- Where headphone output LOUT1 goes is unknown.

## Not tested (cover says nothing; answer "per schematic/vendor DT")

- SATA (no disk), RS232/RS485, mic (needs the driver fix), microSD.
- Tested after v1: the host1 USB 2.0 port (SanDisk stick, 480M) and HDMI-In audio (Armbian-only card).

## If a reviewer asks

- es8388 clocking: same form as rk3588-evb1 and lubancat-5io.
- Reverse Type-C orientation needs Sebastian's dwc3 glue and usbdp part3 series (driver, not DT).
- Boot-time DP HPD needs Sebastian's "drm/connector: Cache out-of-band hotplug events".

## Board and safety

- Root SSH: 192.168.66.175 (end0) and .174 (end1).
- OS: Armbian on NVMe, boot.scr + `armbianEnv.txt` (no extlinux since 2026-12-04).
  - Last recorded: trixie vendor 6.1.172 GNOME image ([rockchip-vaapi](../../media/rockchip-vaapi-chrome.md), 2026-12-22).
- U-Boot on eMMC was flashed by U8 on 2026-12-29; bench rules: [U8](../../u-boot/rockchip-download-key/README.md), "Bench safety".
- Don't write SYS_GRF SOC_CON9 (0xfd58c324): it took both GMACs down until reboot.
- eMMC first 16 MiB before the HS400 tests: `~/linuxdev/runs/meko-emmc-first16M-20261208.img`.

## Lessons from this series

- Compare with the original Armbian DT structurally before reworking (the rework lost pd_npu/pd_gpu supplies and pulls).
- Check naming against bindings and lore precedent.

## Files

- [versions.md](versions.md): old detail of v1 to v4 (dial test, LOUT2, MCLK, HPD).
- [submission.md](submission.md): review checklist, changes vs Armbian, v1 findings, ordering exceptions.
- [board-tests.md](board-tests.md): results, Ethernet delays, Type-C, DP alt mode.
- [sd-tests.md](sd-tests.md), [dp-audio.md](dp-audio.md), [hdmirx-audio.md](hdmirx-audio.md).
- [armbian.md](armbian.md): Armbian side and U-Boot Recovery key.
- [meko-dp-audio-test.dtso](meko-dp-audio-test.dtso): DP audio test overlay.
- [log.md](log.md): history.

## Links

- Lore: [v1](https://lore.kernel.org/all/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net/),
  [v2](https://lore.kernel.org/all/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net/),
  [v3](https://lore.kernel.org/all/20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net/),
  [v4](https://lore.kernel.org/all/20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be@pardini.net/),
  [all](https://lore.kernel.org/all/?q=b%3A20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4).
- Patchwork: [v1](https://patchwork.kernel.org/project/linux-rockchip/cover/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net/),
  [v2](https://patchwork.kernel.org/project/linux-rockchip/cover/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net/).
- Sashiko: [v1](https://sashiko.dev/#/patchset/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4%40pardini.net) (3 findings, fixed in v2),
  [v2](https://sashiko.dev/#/patchset/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88%40pardini.net) (none),
  [v3](https://sashiko.dev/#/patchset/20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13%40pardini.net) (1),
  [v4](https://sashiko.dev/#/patchset/20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be%40pardini.net).
- Local mail: `lore/topics/K30/`; lore research: `lore/research/rk3588-*`.
- Related: [K32 clk fix](dp-audio.md), [K37](../hdmirx-audio-cold-start.md), K31 (Khadas Edge2 MCU, Efe's), [sdmmc rules](../rockchip-sdmmc-cd-gpios.md).
