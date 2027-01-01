# K12: hardware and DT details

## Sources

- Armbian DT: `armbian-build/patch/kernel/archive/rockchip64-7.4/dt/rk3588-mixtile-blade3.dts`
  - Rewritten October 2026 by evtest-hash (Kevin Zhuang, Focalcrest), armbian-build c74da9ad3. Header: "Copyright (c) 2026 Mixtile Limited".
  - Then our fixes: RTL8125 behind the ASM1182e + ethernet0/1 aliases, USB-C1 sink-only, fan curve + tach pull-up, eMMC `mmc-hs200-1_8v`.
- Vendor 6.1 DT: `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3588-mixtile-blade3.dts`
  - mSATA overlay there: `overlay/mixtile-blade3-sata2.dts`
- Mixtile 5.10 DT: `kernel-mixtile/mixtile/blade3/debian11/kernel5.10:.../rk3588-blade3-v101-linux.dts`
- Schematic: [v1.2.0](https://damwold5pt25n.cloudfront.net/blade3/file/Schematic_Blade_3_v1.2.0.pdf), 26 pages. v1.1.0 is public too.
  - Title blocks are odd: the v1.2.0 PDF says V1.0.0 / Aug 2022, the v1.1.0 one Sep 2022.
  - Both revision histories end at V1.1.0 (2022-08-12; 10 items, none about the TF slot).
- No earlier submission on lore: `lore/research/rk3588-mixtile`.
- Old fork branch `kernel-rpardini-linux/linuxdev-work/mainline/mixtile-blade3-rework` (v7.2, 2026-08): superseded.

## Schematic cross-check (2026-11-28)

All GPIOs in the DT match. The key points were verified by hand.

- USB-C0 ("ADB", data): fusb302 on i2c6 → usbdp_phy0 / usb_host0.
- USB-C1 ("PD IN"): fusb302 on i2c1 → usbdp_phy1 / usb_host1. OR'd with the 12 V of U.2.
- Both ports have all 4 lanes + SBU, so DP alt mode is possible on both. No HPD GPIOs.
- The 4 V system DCDC is off below 6.8 V VIN: the board can't run from a 5 V-only supply.
- U.2: 12 V in + SATA 3.0 (sata0) + PCIe 3.0 x4 (pcie3x4, U.2 only).
- `vcc3v3_pcie_refclk` is the LDO of the Au5426 clock buffer.
- Mini-PCIe: PCIe 2.0 + USB 2.0. mSATA = sata2 on combphy2_psu, shared with pcie2x1l1.
- Ethernet: 2x RTL8125B behind an ASM1182e switch.
- Header J10, 30-pin (2x15), 3.3 V: i2c5m3, pwm14m2, pwm15m3, spi4m2, i2s2m1, can2m0 (no transceiver).
- No GPIO LEDs (power LED only), RTC, EEPROM or codec. SPI NOR U11 is not fitted.
- Recovery is only test pad TP18. Boot source: DIP switch on SARADC_IN0.
- No hardware ID: `SARADC_VIN5_HW_ID` has no divider (ch2–7 float around 2000–2400/4095).
- Not described in the DT:
  - CSI/DSI FPC, U.2 sideband GPIOs, mini-PCIe W_DISABLE/WAKE/CLKREQ
  - ASM1182e/RTL SMBus (i2c7m3/i2c8m4), HDMI eARC

## Changes against the Armbian DT (2026-11-28)

- DP alt mode graph on both ports, in Sebastian's layout:
  - dp0 → usbdp_phy0 port@2/3 → USB-C0 SBU; dp1 → usbdp_phy1 → USB-C1
  - xhci SuperSpeed through usbdp `ports` 0/1; vdo 0xffffffff → 0x00001c46
  - Fixes dw-dp "failed to get follow-up bridge", which kept rockchip-drm from binding: no HDMI, `hdmi0-sound` parse error.
- `&pd_gpu` and `&pd_npu` have a domain-supply. `vdd_npu_s0` is no longer always-on.
- `vcc3v3_minipcie` keeps always-on + boot-on.
  - Without boot-on, the off/on dip at regulator probe keeps an AX200 from linking ("Device found, but not active").
  - mSATA through the generic sata2 overlay has no consumer for the rail.
- GPIO4_B1 hog → `frl-enable-gpios` ACTIVE_LOW + `hdmi0_tx_on_h` pinctrl. 13 upstream boards use that pin so.
- pinctrl for every GPIO: pcie2_0/2_1/30x4 resets, usbc0/1 sbu-dc.
- Fan: pwm8 + tach + vcc5v0_fan, 2 trips in Rock 5B style (55/65°C).
- i2c3 and i2c4 dropped. i2c5/pwm14/pwm15 (header) kept: the user has an OLED there.
- PCIe bridge nodes in `dt-check-style` order. The big comment and `//` became one line.

## USB-C power delivery bits

- tcpm sends the PDOs verbatim. Without `PDO_FIXED_DATA_SWAP` in PDO0, partners see Dual-Role Data = 0.
  - Then they won't do DR_Swap, and `data-role = "dual"` can't reach device mode through PD.
- USB-C0, source and sink PDO0: `PDO_FIXED_DUAL_ROLE | PDO_FIXED_DATA_SWAP | PDO_FIXED_USB_COMM` (0x26019064).
- USB-C1, sink PDO0: `+ PDO_FIXED_DATA_SWAP` (0x0601912c).
- Precedent: rk3588-jaguar, rk3576-armsom-sige5. Lesson from K11 and K30.

## microSD card detect

- The wiring is fine: SDMMC_DET_L on GPIO0_A4, active low (schematic p.24).
  - External 100K pull-up (R298) to VCC1V8_PMU_DDR_S3, ESD ED42.
  - Socket J8 `ViLC_H375`: CD = pin 9, CD-G1 = pin 10 (switch ground), G2/G3 = shell.
    - Its text "短体，高3.75，口向内": short body, 3.75 mm, opening inward. No latch (friction).
- The socket's contact is unreliable: a separate spring that never closes on our two units (PCB v1.1.1).
  - evtest-hash's unit works, but its contact is flaky too.
- So the DT has `broken-cd` only. With it, the mmc core polls (~1 s) and ignores `cd-gpios` anyway.
  - `slot-gpio.c`: NEEDS_POLL, no CD IRQ. `dw_mci_get_cd()` returns 1.
- The controller's own detect is no way out: runtime PM powers off RK3588_PD_SDMMC.
  - Full story: [rockchip-sdmmc-cd-gpios.md](../rockchip-sdmmc-cd-gpios.md)

## HDMI

- HDMI-In audio (2026-12-15): the Armbian 7.4 DT enables `&hdmi_receiver_sound` + `&i2s7_8ch`. Untested on the Blade 3.
  - Needs `rk3588-1234-arm64-dts-rockchip-add-HDMI-RX-audio-on-RK3588.patch` (Igor's hdmirx DT 3/4 + 4/4).
  - Upstream: a follow-up after 3/4 lands. Details: "HDMI-In audio" in [K30 hdmirx-audio.md](../rk3588-meko-r58x-pro/hdmirx-audio.md).
- HDMI0 is wired for eARC (C440/C441, `HDMI0_eARC+/-`, schematic p.19).
  - blade3a is the main ARC/eARC development target, with a TV that does both: [rockchip-hdmi-arc-earc.md](../rockchip-hdmi-arc-earc.md)
