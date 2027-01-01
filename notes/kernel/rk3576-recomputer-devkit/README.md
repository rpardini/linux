---
id: K11
title: Seeed reComputer RK3576 Dev Kit board DT
status: merged
next: nothing left upstream
updated: 2026-12-08
---

# K11: Seeed reComputer RK3576 Dev Kit upstream DT

`rockchip.yaml` binding plus one DTS, reworked from the Armbian DT. Goes in before K10 (reComputer RK3588).

## Resume here

- Merged: Heiko applied v3 on 2026-12-08 ([b4-ty](https://lore.kernel.org/r/179676587329.2470885.15699957467255258804.b4-ty@b4)).
  - 1/2 `c23ef4026e1d` (binding), 2/2 `3130811628a9` (DTS).
  - Krzysztof Kozlowski Acked 1/2 (2026-12-07). No resend needed.
- Armbian's DT is synced to v3, built and on the board.
- Open, none blocking:
  - F3: headphone amplifier has no `VCC-supply`.
  - F4: 2560x1440@60 over DP is unstable (VP1 dclk only divides GPLL).
  - Headset mic level is low (T-AUD4, T-AUD5).
  - T-DP4: cold boot with the DP adapter plugged in.
  - USB-C device mode with an Intel Mac: worked once, not reliable (tcpm, not DT).
    - See [`fusb302-mac-device-mode.md`](../fusb302-mac-device-mode.md). The report draft to Charkov is unsent.
- Vendor 6.1 adc-keys fix: [RK15](../rk61-recomputer-rk3576-adc-keys.md); the user opens that PR.

## Board

- Seeed reComputer RK3576 Dev Kit, no SoM: SPI NOR + microSD + NVMe, no eMMC. RAM 4/8/16 GB (user).
  - The vendor tree's `rk3576-recomputer-som*.dtsi` belong to the "industrial" product. Don't mix them up.
- [Schematic](https://files.seeedstudio.com/wiki/reComputer_RK/Documents/recomputer_rk3576/RECOMPUTER%20RK3576_V1.0_SCH_2026.pdf):
  public, V1.0, "RK3576_AIOT_REF_SCH", a reference design with options.
- Root SSH at .176 (end0) and .177 (end1). Debug UART0 on header pins 8/10.
- Armbian on NVMe, mainline U-Boot in SPI NOR. extlinux with `default edge|vendor`.
- State as of 2026-12-04, not checked since:
  - `default edge`, Armbian edge 7.4-rc5 with the v3 DT sync; the mclktest test dtb is gone.
  - The kernel has the Charkov v2 fusb302 port; there is also a `pd2test` extlinux label.
  - dkms, aic8800, bluez and aic-bluetooth were installed by hand.
  - `pd2test` boots `/boot/rk3576-recomputer-devkit-pd2test.dtb` (`pd-revision` 2.0).
    - extlinux backup: `/boot/extlinux/extlinux.conf.bak-pre-pd2test-20261204`.
- On every kernel version change with DKMS aic8800, install the matching headers deb too
  (`linux-headers-edge-rockchip64` on edge).
  - Without it, boot waits 90 s for `wlan0` (1 min 35 s instead of 21 s).
  - Open: armbian-build later moved AIC8800 from DKMS to the kernel
    ("recomputer-rk3576/rk3588-devkit: AIC8800 from the kernel, not DKMS"). Not checked on the board.

## Decisions (user, 2026-11-23 unless dated)

- File name `rk3576-recomputer-devkit.dts` (precedent drops the repeated SoC); compatible `seeed,recomputer-rk3576-devkit`.
- RGB LED: 3 gpio-leds `led-0/1/2` (color + function; U-Boot preboot names unchanged).
- Keep i2c3 (40-pin header; the user has an SSD1306 OLED on it) and spi3/uart5 (disabled, header/miniPCIe mux).
- ES8311 analog audio stays upstream even if it needs the Armbian SAI fix (`rk3576-0015`); say so in the cover if so.
- DP alt mode goes upstream if it tests OK (it did).
- `pd_gpu` domain-supply goes upstream.
- RAM in the DTS commit: just "4/8/16 GB RAM" (schematic is ambiguous: LPDDR4X on the cover, LPDDR5 on p23).
- USB-C CC chip is an AW35615: keep `fcs,fusb302` as the vendor DT does, brief note in the cover only.
- DT comments: single line, very brief, only when needed.
- Armbian-only: PWM fan (no PWMv4 upstream), NPU (rocket/pmdomain v17), DP audio (dw-dp audio + dtsi dp0-sound).
- 2026-11-23: keep `&uart5`/`&uart0` order fixes; `dt-check-style` doesn't check top-level `&label` order.
- 2026-12-01: `cd-gpios` in Shawn's EVB1 style, `sdmmc0_det` stays in pinctrl-0.
  - See [`rockchip-sdmmc-cd-gpios.md`](../rockchip-sdmmc-cd-gpios.md).
- Don't claim USB-C device mode in Linux. U-Boot UMS over USB-C does work.

## Branches

- `b4/rk3576-recomputer-devkit` (b4 prep, cover strategy commit). It has no worktree any more.
  - Base linux-next next-20261130; needed the rk3576 `pd_gpu` label (ac5f8e47fcb2e), not in v7.4-rc5.
    - The pmdomain driver side is 8b2e3ed31c3de.
  - `b4 prep --edit-cover` takes `GIT_EDITOR`, not `EDITOR`.
  - The cover subject equals 2/2's, so `--autosquash` hits the cover: squash with a hand-written todo.
- Manual Cc on the series: Zhangqun Ming.
- Old fork branch `mainline/recomputer-rk3576-devkit` (v7.2-rc2, 6 DTS commits + PWMv4) is superseded.
- Sent tags: `sent/20261123-rk3576-recomputer-devkit-656fcfcb1051-v1` to `-v3`.

## Links

- Lore threads:
  [v3](https://lore.kernel.org/all/20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net/),
  [v2](https://lore.kernel.org/all/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net/),
  [v1](https://lore.kernel.org/all/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net/) (Shawn Lin: cd-gpios)
- [Lore, all versions](https://lore.kernel.org/all/?q=b%3A20261123-rk3576-recomputer-devkit-656fcfcb1051)
- Sashiko:
  [v1](https://sashiko.dev/#/patchset/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d%40pardini.net) (no findings),
  [v2](https://sashiko.dev/#/patchset/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e%40pardini.net) (4 findings, fixed in v3),
  [v3](https://sashiko.dev/#/patchset/20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c%40pardini.net) (no findings)
- Sources: Armbian `rockchip64-7.4/dt/rk3576-recomputer-devkit.dts`, and the vendor DT
  `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3576-recomputer-rk3576-devkit.dts`.

## Files

- [`board-tests.md`](board-tests.md): test plan and results, DT fixes F1-F5, vendor DT fixes V1/V2.
- [`dt.md`](dt.md): changes against the Armbian DT, schematic cross-check, checks.
- [`armbian.md`](armbian.md): the Armbian commits and drops of 2026-11-23, Wi-Fi/BT test.
- `drafts/kernel/rk3576-recomputer-devkit/reply-shawn-v1.md`: draft of the reply to Shawn Lin, sent edited.
- [`log.md`](log.md): history.
- `dumps/recomputer-rk3576/` (in `~/linuxdev`): logs and schematics.
