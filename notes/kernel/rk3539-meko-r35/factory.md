<!-- notes: excerpt of old text -->
# RK17: factory firmware, board identity, vendor files

Cut unchanged from the old single-file note. Describes the unit as shipped: Android and the factory U-Boot are now gone from it.

- Removed: everything else (now in [README](README.md), [log](log.md), [schematics](schematics.md)).
- Full text: `git show a8a1708:notes/kernel/rk3539-meko-r35.md`

## Files

- `~/linuxdev/dumps/meko-r35/meko_rk3539_full_emmc_dump.img`: full eMMC dump (user, via `ums` from vendor U-Boot), 14.7 GiB.
- `~/linuxdev/dumps/meko-r35/uart-logs-android-factory.txt`: UART log of the factory Android boot (one boot; from line
  3249 it's `dmesg` typed at the shell, a replay of the same boot).
- `~/linuxdev/dumps/meko-r35/schematics/`: the RK3539 Rockchip reference schematic from Mike (see "Schematics").
- `~/linuxdev/dumps/meko-r35/extract/`: partitions cut from the dump and what's inside:
  - `boot.img` → `boot/{kernel,ramdisk,second,dtb}` (`unpack_bootimg`); `second` is an RK resource image (`RSCE`) →
    `resource/{rk-kernel.dtb,logo.bmp,logo_kernel.bmp}`. `rk-kernel.dtb` == `boot/dtb` (byte-identical).
  - `boot-dtb.dts` (dtc), `boot-dtb.sorted.dts` (dtc -s); `dtbo-0.dtb` (only reboot-mode magic values, irrelevant).
  - `vendor-rk3539-*.dts`: the rkr7.2 RK3539 board DTBs, built in `kernel-rk61-fixes` (`O=.build`) and decompiled.
  - `n-*.txt`: normalized for diffing by `../tools/dtnorm.py` (resolves phandles to labels using the providers'
    `#*-cells`, drops phandle values; a few plain numeric props still get misresolved as labels, ignore those).
  - `diff-android-vs-evb1.txt`: Android DTB vs `rk3539-evb1-ddr4-v10`, OPP tables dropped.
  - `uboot.img`, `idblock-0-8192.img` (sectors 0-8191: GPT + idbloader), `misc.img`, `recovery.img`, `baseparameter.img`.

## eMMC layout (GPT)

| # | name | start sector | size |
|---|---|---|---|
| 1 | security | 8192 | 4 MiB |
| 2 | uboot | 16384 | 6 MiB |
| 3 | misc | 28672 | 4 MiB |
| 4 | dtbo | 36864 | 4 MiB |
| 5 | vbmeta | 45056 | 1 MiB |
| 6 | boot | 47104 | 64 MiB |
| 7 | recovery | 178176 | 96 MiB |
| 8 | backup | 374784 | 384 MiB |
| 9 | cache | 1161216 | 384 MiB |
| 10 | metadata | 1947648 | 64 MiB |
| 11 | baseparameter | 2078720 | 1 MiB |
| 12 | super | 2080768 | 2.3 GiB |
| 13 | userdata | 6995968 | 11.3 GiB |

No `resource` partition: the DTB comes from boot.img (header v2, `second` = resource image). The idbloader is at
sector 0x40; the SPL loads its FIT (atf-1, uboot, fdt, atf-2, optee) from sector 0x4000 (the `uboot` partition).

## Board identity

- The Android DTB is the Rockchip EVB1 DTB with a Hugsun box's changes: compatible
  `"rockchip,rk3539-hugsun-HS89-PRO-ddr4-v10", "rockchip,rk3539"`, model still `Rockchip RK3539 EVB1 DDR4 V10 Board`.
  The Android kernel's mpp_service banner says `author: hugsun ... add rk3538 rk3539 chip support`. So the R35 is
  (or is derived from) the Hugsun HS89 PRO. No "meko"/"R35" string anywhere.
- Android 14, `ro.product.device=rk3539_box_32`, model `RK3539PRO15.E1010.FE`, `androidboot.hardware=rk30board`,
  verified boot `orange` (unlocked), A/B slot `_a`.
- SoC: `rockchip-cpuinfo: SoC : 35390000`, BL31 `SOC (0x524b3539)`. 4x Cortex-A53 (MPIDR 0x81000000..0x300, one
  cluster, two cpufreq policies cpu0/cpu2), GICv2 at 0xfdf10000, SCMI clocks.
- RAM: DDR blob says **LPDDR3**, 2 CS, 32-bit, 2048 MB, 928 MHz final (not DDR4 as the model name says).
- **The factory Android kernel is 32-bit**: `CPU: ARMv7 Processor [412fd050]`, zImage, highmem, 32-bit userland
  (`abilist64` empty). BL31/OP-TEE/U-Boot are aarch64. Vendor rkr7.2 has RK3538/RK3539 only in `arch/arm64`, so we go
  arm64 (Image + `booti`).

## Boot chain (factory)

- `rboot` 1.00 (Dec 12 2025), DDR blob `a6c7176952` v1.02, SPL "U-Boot SPL v5" (Sep 23 2026), BL31 v2.12 v1.02
  (Jan 15 2026), OP-TEE 4.8.0 v1.02 at 0x08400000 (TEEOS 2M + TA 4M + SHM 2M: RAM hole 0x08400000-0x08c00000).
- U-Boot: `U-Boot v5-g2a89708167ab-260122-dirty #blueberry (Nov 30 2026)` (Rockchip "v5" next-dev, has bootstd).
  - Env: `Loading Environment from nowhere`, i.e. **no persistent env**, built-in defaults only.
  - Autoboot key **Ctrl+C**, bootdelay **0** (keep Ctrl+C pressed while powering on).
  - `bootcmd=boot_android ${devtype} ${devnum};boot_fit;run distro_bootcmd;`,
    `boot_targets=mmc1 mmc0 nvme scsi usb pxe dhcp spi`. So if Android boot fails, distro boot scans eMMC, then USB.
  - Addresses: `kernel_addr_r=0x00400000`, `kernel_comp_addr_r=0x05480000`, `fdt_addr_r=0x08300000`,
    `ramdisk_addr_r=0x0a200000`, `scriptaddr=0x00500000`, `pxefile_addr_r=0x00600000`.
  - Has `booti`, `bootz`, `bootm`, `usb`, `load`/`ext4load`/`fatload`, `fdt`, `bootflow`/`bootdev`/`bootmeth`, `ums`.
  - eMMC `mmc@fde10000` (mmc 0) at HS400 200 MHz in U-Boot; SD not seen by U-Boot (user). Ethernet `eth1:
    ethernet@fdb50000`.
  - `vdd_logic init 901000 uV`, `vdd_cpu init 953000 uV` (PWM regulators), DRM logo at 0x7df00000.
  - Booted `Booting ZIMAGE kernel at 0x05480000 (Uncompress to 0x00400000) with fdt at 0x08300000`.
- Console: UART0 `0xfdc50000`, 1500000 baud, `earlycon=uart8250,mmio32,0xfdc50000`; Android uses `ttyFIQ0`
  (fiq-debugger on uart0m0). In the vendor DT `serial0 = &uart0`, so without fiq-debugger it's `ttyS0`.
- Factory kernel cmdline (full):
  `androidboot.dtb_idx=0 androidboot.dtbo_idx=0 storagemedia=emmc androidboot.storagemedia=emmc androidboot.mode=normal androidboot.verifiedbootstate=orange androidboot.serialno=e3b43fc2d29e1a44 console=ttyFIQ0 firmware_class.path=/vendor/etc/firmware init=/init rootwait ro loop.max_part=7 printk.devkmsg=on kvm-arm.mode=none androidboot.console=ttyFIQ0 androidboot.wificountrycode=CN androidboot.hardware=rk30board androidboot.boot_devices=soc/fde10000.mmc androidboot.selinux=permissive earlycon=uart8250,mmio32,0xfdc50000 driver_async_probe=dwmmc_rockchip,rockchip-drm drm_kms_helper.fbdev_emulation=0 androidboot.fwver=ddr-v1.02-a6c7176952,bl31-v1.02,bl32-v1.02,uboot-08167ab-26-11/30/2026`
- MACs from vendor storage: LAN `26:3c:66:fe:ab:4d`, WiFi `26:3c:66:7e:ab:4d`.

## Hardware (bootlog + Android DTB)

Closest vendor DT: **`rk3539-evb1-ddr4-v10`** (rk3539.dtsi + rk3538-evb.dtsi + evb keymap + rk3538-android.dtsi).
The SoC part of the Android DTB matches rkr7.2's `rk3538.dtsi`/`rk3539.dtsi` (differences: OPP tables, thermal
cooling maps, OTP mbist cells, phy tables; the Android kernel 6.1.157 is a slightly different RK drop).
Board differences, Android vs EVB1:

- **No PMIC, no I2C devices.** `vdd_cpu` (pwm0_4ch_3) and `vdd_logic` (pwm0_4ch_2) PWM regulators, fixed rails.
  `vcc12v_dc` is 5 V (EVB: `vcc12v_dcin` 12 V).
- **Ethernet: internal 100M FEPHY only.** `gmac0`-like `ethernet@fdb50000` (rk3538 MAC, RMII, integrated FEPHY at
  MDIO addr 2, "Rockchip integrated FEPHY") okay. The RK3539 gigabit GMAC `ethernet@fdd80000` (RGMII, EVB: phy@1)
  is **disabled** in the Android DTB.
- eMMC `mmc@fde10000` (sdhci): Android: `mmc-hs200-1_8v`, `max-frequency 150 MHz`, `fixed-emmc-driver-type = <4>`
  (EVB: HS400 + enhanced strobe at 200 MHz). Card `Q2J96R` 14.7 GiB. U-Boot runs it at HS400.
- microSD `mmc@fde00000` (sdmmc0, dw-mshc): `supports-sd`, max 50 MHz, no UHS modes, no `vqmmc-supply`,
  `rockchip,default-sample-phase = <90>`; `vccio_sd0_s0` gpio-regulator on GPIO6_A7 flipped to ACTIVE_LOW
  (unused, since vqmmc was dropped). No `cd-gpios` (uses sdmmc0_detn). In Android the card enumerates (SDHC 14.9 GiB
  at 50 MHz) but **every read of sector 0..5 fails with I/O errors**. Vendor U-Boot doesn't see the SD at all.
  EVB's sdmmc1 (`mmc@fdd10000`) is disabled.
- SDIO WiFi/BT `mmc@fdd00000` (sdmmc/sdio, SDR104 148.5 MHz): DT says `wifi_chip_type = "ap6275s"` (leftover), but
  the module is a **Seekwave SV6160LITE (SWT6621S), SDIO 1ffe:6621**, out-of-tree `skw_sdio_lite` driver, firmware
  `SWT6621S_{DRAM,IRAM,NV}_SDIO.bin`. BT over SDIO too. WiFi power: `wifi_en` regulator GPIO0_D0 (gpio0 24) ACTIVE_LOW
  (EVB: sdio-pwrseq reset-gpios); BT reset GPIO0_D1, BT wake GPIO3_C3, host wake GPIO0_D2/D3. Chip-enable GPIO 106
  (= GPIO3_B2) collides with uart2 pinmux. No driver in rkr7.2 / Armbian.
- Audio: no RK730 codec (EVB's `rk730-sound`, `i2c2` disabled); internal `acodec` (`rk3538-acodec`, PA GPIO
  changed), HDMI audio on `sai3`, S/PDIF TX (`spdif-tx-dc` okay), BT sound cards disabled.
- HDMI `hdmi@fdb00000` (`rockchip,rk3538-dw-hdmi`, inno HDMI PHY at fdb80000), CEC enabled, HDCP; CVBS `tve` okay;
  VOP2 1 VP. Logo routes `fullscreen`.
- USB: EHCI/OHCI host at fc100000/fc180000 (1 port), DWC3 OTG at fc000000 (USB2 only, `persist.vendor.otg.mode=host`
  in Android). No USB3.
- IR: `pwm@fca00000` remotectl v4 on pwm0m1_ch0, usercodes **0xf709, 0xfe01, 0xdf00** (EVB has 9 others).
- LEDs: `gpio-leds` `pwr-green` GPIO0_B2 (default on), `net-red` GPIO0_B3, `pwr-red` GPIO0_A5. Only `pwr-red` is
  populated on the board (user, 2026-12-11): our DTS keeps the other two nodes `disabled` (wired, no LED) and gives
  `pwr-red` the `heartbeat` trigger.
- Button behind the audio jack = U-Boot's ADC "recovery" key (saradc ch1, KEY_VOLUMEUP). Not in any vendor kernel DTB
  (saradc disabled there); our DTS enables `&saradc` (vref `vcc_1v8`, 13-bit, idle 8191 = 1.8 V) + `adc-keys` with
  U-Boot's thresholds (press < 17 mV). evtest OK on the board (user, 2026-12-11).
- Front panel: `skykirin_led` = **HT1628** VFD/LED controller, bit-banged on GPIO6_A4 (data) / A5 (clk) / A6 (cs)
  (vendor `led_HT1628` driver; not in our trees).
- GPU: Mali, `GPU identified as 0x4 arch 10.12.11 r1p0` = **Mali-G310** (CSF, kbase g29p1 in Android). DT node in
  rk3538.dtsi is `arm,mali-valhall` for kbase. Our panthor backport only knows G610 (`GPU_MODEL(g610, 10, 7)`);
  `arm/mali/arch10.12/mali_csffw.bin` exists in linux-firmware.
- Video: `mpp_rkvdec2` `fda10100.rkvdec` (`rockchip,rkv-decoder-rk3538`, vdpu384, **AV1/H.264/HEVC/VP9 in rkvdec**),
  `mpp_vdpu2`, `mpp_jpgdec`, `mpp-iep2`, `mpp_vdpp`, `rga2` (hw 5.2.48482). No encoder, no NPU.
- Thermal tsadc, crypto RKCE, OP-TEE, ramoops at 0x110000.

## Vendor files (2026-12-11)

Two batches from the board vendor (Mike), `~/linuxdev/dumps/meko-r35/from_vendor_{original,new}/`. Nothing new for
the hardware; compiled DTBs + diffs were in the session scratchpad only (rebuild: cpp with the fork's include paths,
`dtc -@`, `dtc -s`, `tools/dtnorm.py`, sort, diff vs `extract/boot-dtb.sorted.dts`).

- `original/`: `rk3539-evb1-test-v10.dts(i)` = plain Rockchip EVB1 (RK730 codec, 12 V DC, pwrseq reset on GPIO0_D0),
  not the box. `rk3538-evb.dtsi`/keymap = rkr7.2 (8 lines / identical).
- `rk3538.dtsi`/`rk3539.dtsi` (same in both batches): an **older** Rockchip drop than rkr7.2 (no mbist-vmin, older
  OPP/pvtm tables, no thermal cooling maps, no HDMI phy-table, no CEC wakeup) = what the Android kernel was built from.
- `original/uboot/`: `rk3538.dtsi`/`rk3538-evb.dts` = v5 (dtsi older, no SCMI node); `rk3538_defconfig` ~ v5.
  `mekotronics-r35-rk3539_defconfig` is unusable: Radxa Zero 3 (RK3566) based, nonexistent
  `TARGET_RADXA_ZERO_3_RK3538`, debug UART 0xFE660000 (RK356x; R35 is 0xfdc50000). Mainline U-Boot v2026.07 has no
  RK3538.
- `new/`: **`rk3539-blueberry-HS86-PRO_V2.0-ddr4-v10.dts(i)` + `rk3538-blueberry.dtsi` + keymap = the factory
  board DTS source.** Compiled, it equals the Android DTB except: compatible `blueberry-HS86-PRO_V2.0` (DTB says
  `hugsun-HS89-PRO`), logo `center`, CMA 4 MiB, ir_key1 `0xb5` = 388 (KEY_TEXT) instead of KEY_F5, and a 4th remote
  usercode **0x212** (added as `ir_key4`, fork commit "mekotronics-r35: add the 0x212 IR remote").
- Confirms our wifi_en fix: `wireless-wlan` has `WIFI,poweren_gpio = <&gpio0 RK_PD0 GPIO_ACTIVE_HIGH>` (their
  `wifi_en` regulator still says active-low). Still nothing about Seekwave, microSD `cd-gpios`/vqmmc, HS400, or the
  `skykirin-ht1628` driver source.

## Factory U-Boot vs rockchip-linux `v5` (2026-12-10)

- Worktree `u-boot-vendor-rk-v5` (branch `vendor-rk-v5` from `uboot-rockchip-linux/v5`, HEAD 18e35f2e75d, 2026-08-27;
  also in `uboot-radxa/rk-v5-2026.09`).
- Factory: `U-Boot v5-g2a89708167ab-260122-dirty #blueberry (Nov 30 2026)` = v5 commit 2a89708167a (2026-01-27,
  669 commits behind v5 HEAD) + local changes ("-dirty", built by the box vendor "blueberry", as on the Meko R58).
  SPL "U-Boot SPL v5 (Sep 23 2026)". BL31 v2.12.0-116-g200dbc0b1 (Rockchip v1.0, fwver v1.02, Jan 15 2026),
  OP-TEE 4.8.0-158-g58d92346f (Jan 22 2026), DDR a6c7176952 v1.02, rboot 1.00.
- Defconfig: **`rk3538_defconfig`** (`DEFAULT_DEVICE_TREE="rockchip/rk3538-evb"`, `dts/upstream/src/arm64/rockchip/
  rk3538-evb.dts`, board `evb_rk3538`); RK3539 is detected at runtime (`SoC: rk3539`). Factory env matches it
  (`board=evb_rk3538`, `fdtfile=rockchip/rk3538-evb.dtb`, `soc=rk3538`).
- `uboot` partition = 2 identical FIT copies (0x0 and 0x300000): uboot (0x168828 B), atf-1, atf-2, optee, fdt
  "U-Boot dtb" `rk3538-evb` (0x1c6d B) → `extract/uboot-fdt.{dtb,dts}`: minimal (pinctrl, cru, grfs, rng, crypto,
  otp, usb2phy, saradc, eMMC, fspi, nand, adc recovery key, dmc; `u-boot,spl-boot-order` eMMC first). No DTB is
  appended to the U-Boot payload.
- **U-Boot proper runs on the kernel DTB**: it loads `rk-kernel.dtb` from the resource image in `boot` (`RESC: 'boot'`,
  `DTB: rk-kernel.dtb`, `ANDROID: fdt overlay OK`), then probes everything from it ("596 devices", model switches to
  "RK3539 EVB1 DDR4 V10"). So the DTB in `boot` also drives U-Boot's USB/HDMI/MMC.
- Factory `bootcmd=boot_android ${devtype} ${devnum};boot_fit;run distro_bootcmd;`, but there is no `distro_bootcmd`
  string in the binary (maybe undefined: check `printenv distro_bootcmd`). v5 HEAD bootcmd is
  `boot_gbl; boot_android; boot_fit; bootflow scan -bl;`, and its `boot_android` exits early if an `android_esp`
  partition exists (`boot_gbl` support, not in the factory build).
- Probe (2026-12-10): `printenv distro_bootcmd` → not defined, so the factory `bootcmd` has no fallback after
  `boot_android`/`boot_fit` (it'd stop at the prompt). `bootflow scan -lb` alone (no `usb start`) scans
  mmc@fdd00000 (SDIO, no card), mmc@fde10000 (eMMC, nothing), then USB, and boots the USB extlinux.
- rkbin (Armbian `cache/sources/rkbin-tools`) has `RKBOOT/RK3538MINIALL.ini`, `rk3538_usbplug_v1.00.bin`,
  `rk3538_ddr_1184MHz_v1.03.bin`, bl31 v1.04, bl32 v1.05, spl v1.02: a MaskROM loader can be built. But the box has
  no MaskROM button (its button is the U-Boot ADC "recovery" key) and no obvious eMMC CLK pad (user).
- **Decision (user, 2026-12-10): manual boot for now** (Ctrl+C, then `bootflow scan -lb`), Android `boot` stays
  untouched. Later: mainline U-Boot (Kwiboo's tree), clean eMMC, boot from RAMBOOT/USB or SD. Rejected for now:
  Armbian kernel in an Android boot.img in `boot`, chainloading a v5 U-Boot from `boot`, flashing the `uboot` FIT.

