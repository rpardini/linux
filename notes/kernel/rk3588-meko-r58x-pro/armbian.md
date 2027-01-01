<!-- notes: excerpt of old text -->
# K30: Armbian, and the U-Boot Recovery key

Cut out of the old K30 note; only the "Armbian" section is here. Full text: `git show 060292b:notes/kernel/rk3588-meko-r58x-pro.md`.
As written then: check [README.md](README.md) for what is true now.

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

