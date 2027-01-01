# Mekotronics R35 (RK3539): vendor 6.1 kernel + Armbian, Kodi rkmpp AV1

Goal: Armbian with the vendor kernel (6.1-rkr7.2, the user's fork `nyanmisaka-rk-6.1-rkr7.2-fixes`), booted by hand
from the factory vendor U-Boot on eMMC (no Armbian U-Boot), then kodi-rockchip-gbm `rkmpp` with AV1 hardware decode.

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

## Kodi rkmpp: MPP SoC detection

- MPP (nyanmisaka `jellyfin-mpp` = kodi-rockchip-deb's MPP, and rockchip-linux/mpp `develop`, both 2026-11-03)
  has `rk3538` → `vdpu384b_no_avs2` (H.264/HEVC/VP9/AV1) + rkjpegd + vdpu2, but **no `rk3539` entry**.
- `osal/mpp_soc.c` joins `/proc/device-tree/compatible` and does `strstr` per table entry. With
  `"...", "rockchip,rk3539"` it falls back to `mpp_soc_default`, so no AV1.
- Fix options: add `"rockchip,rk3538"` to the board compatible (kernel only checks
  `of_machine_is_compatible("rockchip,rk3538")` in `soc_is_rk3538()`, see `include/linux/rockchip/cpu.h`, which has no
  callers in rkr7.2, so it's harmless there), or patch MPP with an rk3539 entry.
  - **Wrong (2026-12-12):** VOP2 calls `cpu_is_rk3538()` and caps HDMI at 1080p. Compatible dropped, MPP needs the
    upstream rk3539 entry: see [`rk3539-media-rkmpp.md`](rk3539-media-rkmpp.md).

## Armbian

- Family `rk35xx`, `BRANCH=vendor` → `armbian/linux-rockchip` `rk-6.1-rkr7.2`, which `userpatches/common-rpardini.conf`
  swaps for `rpardini/armbian-linux-rockchip-rk3588` `nyanmisaka-rk-6.1-rkr7.2-fixes`.
- `config/kernel/linux-rk35xx-vendor.config` lacks `CONFIG_CPU_RK3538` (gates `CLK_RK3538`, `CRYPTO_DEV_ROCKCHIP_CE`,
  `ROCKCHIP_VOP2` bits). Needs at least `CPU_RK3538=y`, `CLK_RK3538=y`.
- No-U-Boot boards use `BOOTCONFIG="none"` (eg. `uefi-arm64-dt.conf`); the rk35xx `boot-rk35xx.cmd` still gets
  installed as `/boot/boot.scr` (load_addr 0x9000000, clear of OP-TEE).

## Decisions (user, 2026-12-10)

- GPU: **start without GPU** (headless first); kbase vs panthor (G310 needs a `GPU_MODEL` + DT node) decided later.
- MPP detection: **add `"rockchip,rk3538"` to the board compatible** (no MPP patch). Reversed 2026-12-12 (it caps
  HDMI at 1080p): [`rk3539-media-rkmpp.md`](rk3539-media-rkmpp.md).
- Boot media: **Armbian on USB** (stick/SSD); Ctrl+C at power-on, `usb start`, load `boot.scr` from `usb 0:1`.
  Moving to eMMC (overwrite Android, so `distro_bootcmd` finds it on mmc0) is for later.
- Console: **ttyS0 at 1500000, fiq-debugger disabled** in the board DTS.

## Resume here: status (2026-12-11)

**Next steps when resuming:**
- (2027-01-01) Mike's "Enter does nothing" in the first-run wizard: most likely the drive scan for the copy to another drive, which
  blocks the wizard (fix: armbian/external#378). Mike's three images now get `INSTALL_CLONE_SUPPORTED=no`
  (`targets-mike-mekotronics.yaml`): no scan, resize at boot. Rebuilt 2027-01-01 as meko-27.01.01-2269: the build
  logs of all three say "no copy to another drive: resize at boot"; not board-tested. Next: Mike retests (mail draft:
  `rk3539-meko-r35-email-mike-2027-01-01-wizard.txt`).
  Known, left alone (user): `armbian-firstlogin` switches the kernel before the deferred resize, the desktop switch after it.
- (2026-12-22) GNOME + Chrome image: boots, hardware decoding OK once /dev/mpp_service is accessible (the rk35xx family has no udev rule; fixed in the `rockchip-vaapi` extension). 1080p usable, 4K60 drops frames. See [rockchip-vaapi + Chrome](../media/rockchip-vaapi-chrome.md).
- (2026-12-27) Rebuilt GNOME image: YouTube decoded on the CPU, `libva-drm2` was missing. Fixed in the `rockchip-vaapi` extension and by hand on the board; YouTube now plays in hardware (user). See [rockchip-vaapi + Chrome](../media/rockchip-vaapi-chrome.md).
0. (2026-12-15) eMMC: HS200 fixes Mike's RX14MB (4 GB eMCP), see "eMMC: HS200 default (2026-12-14/15)". Variant
   DTBs dropped (user); fork commit "rk3539-mekotronics-r35: eMMC HS200" sent by the user 2026-12-15 as
   [armbian/linux-rockchip#649](https://github.com/armbian/linux-rockchip/pull/649); follow review, then rebase the fork.
   HS400 lives only in the userpatches MCE IR DT. Soak test + eMMC IDs asked from Mike
   (`rk3539-meko-r35-email-mike-2026-12-15-hs200.txt`, draft). Boot stays extlinux (user, 2026-12-14: no boot.scr;
   the same-image USB/eMMC root UUID race stays, README warns).
1. Check the forks with `scripts/03-verify.sh` / `git status -sb` in `kernel-rk61-fixes`, `armbian-drivers-swt6621s`,
   `armbian-firmware-seekwave-r35`, and the armbian-build `extensions` branch (today's R35/swt6621s commits there).
2. Seekwave PRs sent 2026-12-12: driver [armbian/drivers#1](https://github.com/armbian/drivers/pull/1) (branch
   `swt6621s`), firmware [armbian/firmware#166](https://github.com/armbian/firmware/pull/166) (retro98boy's generic set +
   R35, branch `seekwave-mekotronics-r35`). Follow review. Once #166 is merged, drop the armbian-firmware override in
   `common-rpardini.conf`. Once #1 is merged, switch `driver_swt6621s` to armbian/drivers and repin. See "Firmware out of
   the driver history" below for the 2026-12-12 rewrite.
3. Vendor reply to Mike (draft in the 2026-12-11 session; schematics arrived = Rockchip reference, see "Schematics"
   below; the user knows where the eMMC pads are, no need to ask): MaskROM pads/button (the button behind the audio jack is
   only the U-Boot ADC recovery key), U-Boot source, eMMC HS400, schematics, which remote ships.
4. armbian/linux-rockchip PRs (rk-6.1-rkr7.2, cut by the user with prtool on 2026-12-11):
   [#645](https://github.com/armbian/linux-rockchip/pull/645) panthor (3 `[BACKPORT]` G310 commits + rk3538
   soft-reset-on-suspend fix + `rk3538-panthor.dtsi`) and [#646](https://github.com/armbian/linux-rockchip/pull/646)
   `.gitignore`, and #647 board DT: all three merged; the fork was rebased onto them 2026-12-15 (see below).
5. Then the Pending list below.

Works (board-tested on Armbian trixie, vendor 6.1.172 S51e2, rootfs + /boot on the SanDisk USB stick):
- Boot: factory U-Boot → Ctrl+C → `bootflow scan -lb` → extlinux on USB (plain `initrd.img`). Manual every boot;
  never touch Android `boot` or the factory U-Boot (user). DWC3 port host-only, both USB ports work. Boot ~36 s.
- Console ttyS0 1500000, 100M FEPHY Ethernet (`end0`, `ethernet0` alias), HDMI 1080p, eMMC HS200.
- LEDs: only `pwr-red` (heartbeat); `net-red`/`pwr-green` nodes kept `disabled` (not populated). Recovery button
  behind the audio jack: `adc-keys` on saradc ch1, KEY_VOLUMEUP, evtest OK (2026-12-11, in the board commit).
- MPP (`/dev/mpp_service`): AV1/HEVC/VP9/H.264 in hardware, AV1 10-bit up to 2160p60 (nv15), via the
  `rockchip,rk3538` board compatible. That compatible caps HDMI at 1080p (VOP2); dropped in the fork 2026-12-12,
  needs an MPP with rk3539 first: [`rk3539-media-rkmpp.md`](rk3539-media-rkmpp.md).
- GPU: Mali-G310 MC1 on panthor (mainline G310 backports + "drm/panthor: rk3538: soft-reset the GPU on suspend
  (power domain is always-on)" incl. the L2 flush + `rk3538-panthor.dtsi`); runtime PM `auto` OK; mesa **>= 25.2
  required** (board host has trixie-backports 26.1.6, installed by hand). kmscube, glmark2 (~600) OK.
- Kodi (container `ghcr.io/armsurvivors/kodi-rockchip-deb:trixie-rkmpp-latest`): rkmpp + Direct To Plane smooth
  (1080p/2160p, 8/10-bit), GLES GUI, Shadertoy; audio HDMI + analog.
- Audio: HDMI (card 0) and analog (card 1, `DAC LEFT/RIGHT LINEOUT`) L/R OK; S/PDIF card 2 registers (not
  listened to). Analog jack seems to be 4-pole AV (3-pole plug works halfway in).
- WiFi/BT (Seekwave SV6160LITE): driver slipstreamed into the vendor kernel (`driver_swt6621s`), autoloads by alias,
  firmware from armbian-firmware `seekwave/*.mekotronics,r35.*` without module parameters; wlan0 5 GHz, hci0 powered.
  No DKMS, no modprobe.d/modules-load.d.
- microSD: read/write/ext4/hot-plug at 50 MHz HS (see "microSD").
- IR: 4 remotes in the DT (0xf709, 0xfe01, 0xdf00, 0x212 from the vendor keymap); none tested.

Where things live:
- Kernel: fork `nyanmisaka-rk-6.1-rkr7.2-fixes`, worktree `kernel-rk61-fixes`. 2026-12-15: rebased onto armbian
  `rk-6.1-rkr7.2` 42f1738d098d (#645, #646, #647 merged; their 7 commits dropped as already applied); 5 commits left:
  fusb302 DEBUG, recomputer adc keys, dwcmshc clk-phase-mmc-hs400, meko-r58x-pro HS400, "rk3539-mekotronics-r35:
  eMMC HS200"; backup `backup/rkr7.2-fixes-pre-rebase-armbian-20261215`; force-pushed with lease (user OK).
  History before 2026-12-15: Reordered into PR blocks on 2026-12-11 (backup branches
  `nyanmisaka-rk-6.1-rkr7.2-fixes-bak-20261211` = old order, `-bak2-20261211` = before the `[BACKPORT]` prefixes):
  1. on the base, not R35: fusb302 DEBUG, recomputer adc keys, dwcmshc clk-phase-mmc-hs400, meko-r58x-pro HS400;
  2. panthor block (PR #645): `[BACKPORT]` x3 G310 backports, "drm/panthor: rk3538: soft-reset the GPU on suspend
     (power domain is always-on)", "rk3538: add rk3538-panthor.dtsi";
  3. ".gitignore: use mainline's top-level .gitignore" (PR #646);
  4. "arm64: dts: rockchip: add Mekotronics R35 (RK3539)": one commit, detailed bullet body (lines <= 80 chars).
     2026-12-11: 8 board commits squashed (dwc3 host, panthor, Seekwave, wifi_en, rfkill drop, ethernet0, 0x212).
     2026-12-12: the 4 follow-ups (schematic fixes, wifi_en not boot-on, native microSD detect, no rk3538
     compatible) squashed in too, .gitignore moved before it, DT comments cut to a 3-line header + 3 one-liners
     (Seekwave chip enable, wifi_en, sdmmc0 no cd-gpios); the details are in the commit message.
     Backup branch `backup/rk61-fixes-pre-r35-squash-20261212`. Not pushed: the fork needs a force push (user).
- Driver: `armbian-drivers` (fork rpardini/armbian-drivers), worktree `armbian-drivers-swt6621s`, branch `swt6621s`
  (import + tvbian ports + in-tree Kconfig + -Waddress fix + alias autoload / seekwave/ lookup + firmware dropped).
  **No firmware anywhere in its history** (user, 2026-12-12): all Seekwave blobs go to armbian-firmware `seekwave/`.
- Firmware: `armbian-firmware` (remotes `firmware-armbian`, `firmware-rpardini`), worktree
  `armbian-firmware-seekwave-r35`, branch `seekwave-mekotronics-r35`.
- Armbian `extensions`: rk35xx-vendor `CPU_RK3538`, `ROCKCHIP_DMA`, `SWT6621S`; `mekotronics-r35` board (extlinux,
  manual boot, predictable ifnames, Seekwave from the kernel); `drivers_network: add Seekwave SWT6621S` (+ bumps);
  rpardini conf: `KERNEL_GIT_CACHE_TTL` override, armbian-firmware fork override.
- Board extras: docker.io + docker-cli, kmscube/glmark2/mesa-utils/alsa-utils, mesa from trixie-backports, kernel
  headers (+ bison flex libssl-dev libelf-dev pahole), `/root/clips` (+ `dec.sh`), `/root/kj.py` (Kodi JSON-RPC
  :8080), `/root/gpu-pm-test.sh`, `/root/panthor-src`, `/root/panthor-fix` (both obsolete), `/srv/kodi`,
  `/root/swt6621s-conf-old/` (old modprobe/modules-load files, can go).

Pending:
1. Kodi: a complete guisettings.xml (the partial one is rejected); passthrough, multichannel, S/PDIF.
2. Armbian image: mesa >= 25.2 for the host (trixie-backports pin in the board/BSP or an extension), otherwise the
   host GPU falls back to llvmpipe.
3. Hardware: eMMC HS400 (U-Boot runs it), `mtd_vendor_storage` stuck in deferred probe (WiFi MAC from vendor
   storage), IR remote test, S/PDIF listening test, suspend. No front panel on this unit (HT1628 node dropped).
4. Later (user): mainline U-Boot (needs MaskROM access, asked the vendor), clean eMMC, boot from RAMBOOT/USB or SD.
5. swt6621s: K3B/K2B moved off DKMS (2026-12-12): slipstream widened to rockchip64 edge + sunxi64 current/edge,
   `CONFIG_SWT6621S=m` there, extension `swt6621s-dkms` + K3B/K2B module-loading BSP files dropped (armbian-build
   `extensions`, local). Driver fix for 7.4 key ops (pin 1bf33515e70c, incl. README note on the firmware filtering). Driver-only out-of-tree builds OK on 6.18.65,
   7.3.6, 7.4; no board tests (not our boards). K2B V2 needs the generic firmware from armbian/firmware#166. Upstreaming the driver changes to retro98boy/swt6621s is open.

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

## Schematics (2026-12-11)

`~/linuxdev/dumps/meko-r35/schematics/rk3539_emcp_347_00_v20_20260320.pdf` (from Mike, 33 pages). Read by a Sonnet
subagent, key facts spot-checked against `pdftotext -layout`.

**This is the Rockchip reference design, not an R35 board schematic.**
- Cover: "DEMO Schematics For RK3539", `RK_DEMO_RK3539_LP3M221P132SD414`, project `RK3539_EMCP_LPDDR3_SCH`, V1.0.
- No Meko, R35 or Hugsun string anywhere, and it doesn't say which parts are fitted.
- It matches the box closely anyway (LEDs, HT1628, IR, AV jack, FEPHY, PWM regulators, SWT6621S).
- Title-block sheet numbers don't equal PDF pages. The index's "Page 15 SARADC" is PDF p16. PDF p1 is a stray HDMI sheet.
- The p6 power tree ("RK801-2" PMIC) and the cover's "PMIC RK801-2" are stale. The real power sheet (PDF p22, dated
  2026-03-20) is discrete regulators, no PMIC.

### SARADC (PDF p16): boot-mode strap, not a key ladder

- `SARADC_IN0_BOOT` = boot-order strap. It has a 10K pull-up to VCC_1V8_S3, and the Rdown below selects the level.
- `SARADC_IN1_RECOVER` = RECOVER key (SW1300 to GND through 100R). Pressed it reads about 18 mV, which matches U-Boot's
  < 17 mV recovery check. IN2 and IN3 are not connected.

| Level | Rdown | ADC (13-bit) | Boot order |
|---|---|---|---|
| 1 | 0 | 0 | USB (MaskROM) |
| 2 | 1.2K | 877 | FSPI, USB |
| 3 | 2.7K | 1741 | FSPI, NAND, eMMC, SD0, USB |
| 4 | 5.1K | 2766 | FSPI, NAND, eMMC, SD1, USB |
| 5 | 8.2K | 3690 | NAND, USB |
| 6 | 12K | 4467 | SD0, USB |
| 7 | 20K | 5460 | SD1, USB |
| 8 | 33K | 6286 | eMMC, SD0, USB |
| 9 | 82K | 7300 | eMMC, SD1, USB |
| 10 (default) | NC | 8191 | eMMC, USB |

- **Confirms the factory strap "eMMC, USB"**: level 10, pull-up only. That's why SD boot needs the ROM override (UA4).
- **MaskROM pads** (PDF p30): `TP9202` (on `SARADC_IN0_BOOT`) next to `TP9203` (GND). Shorting them gives level 1.
  `TP9200`/`TP9201` = `RESETn_L`/GND.
- Fitting 33K (level 8, eMMC then SD0) or 12K (level 6, SD0 only) from IN0 to GND would make SD boot a strap
  setting. The reference has no footprint for it, only the test pad.
- PDF p30 also has a HW_ID table (same ladder, levels 0-9) for `SARADC_IN2`. It isn't connected on this design.
- MaskROM on the R35: the user already knows where the eMMC pads are (Mike's photo), so there's no need to find
  TP9202 on the R35 PCB. The SARADC ch0 short is only a fallback.

### Power (PDF p21-22)

- 5 V adapter in (the net is still called `VCC12V_DC_IN`), then `VCC5V0_SYS_S5`.
- `VDD_LOGIC_S3`: TMI3113B buck on PWM0_CH2_M0, default 0.901 V (range 0.703-1.006 V).
- `VDD_CPU_S0`: MT3153 buck on PWM0_CH3_M1, default 0.953 V (range 0.746-1.201 V). Its EN is `PWR_CTRL2_5V_PWREN`.
  Both regulators match the DTS.
- `VCC_DDR_S3` is **1.25 V** (LPDDR3). The DTS says 1.2 V: cosmetic, the regulator is always on.
- 3.3 V and 1.8 V: TMI3112H buck gives VCC3V3_PMU, which also feeds VCC_3V3 (net-tied). A 1117 LDO from it gives
  VCC1V8_PMU, which also feeds VCC_1V8.
- USB VBUS: two TCS9163 switches, both active high. `USB20_DRD_DRV_H` = GPIO6_A2 and `USB20_HOST_DRV_H` = GPIO6_A3.
  The DTS doesn't describe them, but both ports work.
- SD card power: `SDMMC0_PWREN_L` = **GPIO6_A7** drives the PMOS load switch for `VCC3V3_SD0_S0`. Low = 3.3 V on
  (default), high = off.
- IO domains:
  - PMUIO0 3.3 V, PMUIO1 1.8 V.
  - VCCIO1 (eMMC) 1.8 V, VCCIO2 (SD) 3.3 V fixed, VCCIO3 (SDIO, UART2) 1.8 V.
  - VCCIO5 is unpowered and all of GPIO5 is NC. VCCIO6 3.3 V.

### Peripherals

- **eMCP** Samsung `KMQ7X000SA-B315`: LPDDR3 (2 CS) + eMMC 5.1 8-bit.
  - eMMC VCCQ is 1.8 V (the 3.3 V option R3013 is NC) and the data strobe is wired, so HS200/HS400 at 1.8 V is supported.
  - Pins: eMMC on GPIO1_A0..B3.
- **microSD** (sdmmc0, GPIO2_A0..A5): card detect is `SDMMC0_DET_L` = GPIO2_A6 (the dedicated detn pin).
  - SD2.0 only: 3.3 V fixed, no 1.8 V path, no UHS. No write-protect pin.
  - The SoC's `SDMMC0_PWREN` function pin (GPIO6_A1) is NC; the board uses GPIO6_A7 as a plain GPIO instead.
- **Ethernet**: internal 10/100 FEPHY to RJ45 only. No external PHY, PHY LED pins NC.
- **WiFi/BT** (PDF p27): chip-down `SWT6621S` (40 MHz crystal) and an alternative RTL8822CS/AP6xxx module footprint
  on the same nets. The page doesn't say which one is fitted.

  | Signal | Pin |
  |---|---|
  | SDIO | GPIO3_A0..A5 (1.8 V) |
  | `WIFI_REG_ON_H` (= CHIP_EN) | GPIO0_D0 |
  | `BT_REG_ON_H` | GPIO0_D1 |
  | `WIFI_WAKE_HOST_H` | GPIO0_D2 |
  | `BT_WAKE_HOST_H` | GPIO0_D3 |
  | `HOST_WAKE_BT_H` | GPIO3_C3 |
  | `SDIO_RESET_H` | GPIO3_A6 (RTL option only) |
  | UART2_M0 (BT UART, RTL option) | GPIO3_A7..B2 |
  | SAI0_M0 PCM | GPIO3_B4..B7 |

  - No 32 kHz clock is wired to either WiFi part.
  - On this reference GPIO3_B2 is `UART2_CTSN_M0`, not a Seekwave pin.
- **USB**: two USB2.0 Type-A ports (DRD + host). No hub, no USB3, no Type-C.
  - DRD `VBUSDET` is tied high and `ID` is NC, so host mode for dwc3 is right.
- **HDMI**: HPD GPIO0_A6, CEC GPIO0_A7, DDC GPIO0_B0/B1.
- **Audio**: internal acodec line out into an SGM89000 2 Vrms line driver.
  - `MUTE_CTL_H` = GPIO0_A1. This is the Android DTB's `pa-ctl-gpios`.
  - Output is the 4-pole AV jack (L, R, CVBS). No speaker amp, no headphone detect.
  - S/PDIF optical TX on GPIO6_A0.
- **IR** receiver: GPIO0_A3 (PWM0_CH0_M1).
- **LEDs** (all high = on). Schematic net names and colours differ from the Android DTB labels.
  - `POWER_LED_Y` GPIO0_A5 drives the red LED (DTB `pwr-red`, the only one we see lit).
  - `POWER_LED_R` GPIO0_B2 drives a blue LED (DTB `pwr-green`).
  - `NET_LED_R` GPIO0_B3 drives a blue LED (DTB `net-red`).
  - HT1628 display option on GPIO6_A4/A5/A6 (DIO/CLK/STB), same as the DTB.
- **Debug UART**: UART0_M0 on a 3-pin header (GND, TX GPIO0_C0, RX GPIO0_B7).
- **Other pins**: reset key on `RESETn_L`. `PWR_CTRL0` (GPIO0_A2), `PMIC_INT` (GPIO0_D4) and I2C0_M0 are only used by
  the RK801 PMIC option.
- Not on the board: fan, GPIO header, MIPI/LCD, PCIe.

### DTS follow-ups (2026-12-11, board-tested)

Three fork commits on top of the board commit (separate at first; squashed into the board commit 2026-12-12, see
"Where things live"):
1. "fixes from the schematic":
   - `vcc3v3_sd0` fixed regulator on GPIO6_A7 (active low) as sdmmc0 `vmmc-supply`, replacing the `vccio_sd0_s0`
     regulator-gpio. The `sdmmc0_pwren` pinmux (GPIO6_A1, NC) is gone.
   - `vcc_ddr` 1.25 V, plus comments.
   - It also added `cd-gpios`; that broke SD reads (see 3).
2. "fix microSD reads and WiFi boot":
   - `wifi_en` lost `regulator-boot-on`, so GPIO0_D0 goes low at regulator probe (~5.4 s) until the SDIO host
     powers it (~7.5 s).
   - Before this, under mainline U-Boot the module failed on every boot: cold `-110` (no SDIO answer), or after a
     warm reboot SDIO OK but `skw_check_cp_ready: CP-ready timeout`, `ret=-62`.
   - Manual recovery, before the fix: `rmmod skwbt skw_sdio_lite`, unbind/bind `fdd00000.mmc` on `dwmmc_rockchip`
     (wifi_en off 3 s), then modprobe `skw_sdio_lite swt6621s_wifi skwbt`.
   - Its SD part (keep `sdmmc0_detn` in pinctrl-0 with `cd-gpios`) did not work; superseded by 3.
3. "native microSD card detect": drop `cd-gpios`, back to `sdmmc0_detn`, as in Android.
   - **RK3538: no `cd-gpios` for sdmmc0.** With GPIO2_A6 as GPIO, the controller's own detect says "no card",
     and the SoC switches sdmmc0 D2/D3 (GPIO2_A2/A3) to `jtag_cpu` m0. The card identifies (CMD/CLK fine), but
     every data read gets an I/O error.
   - The Rockchip GPIO driver remuxes the pin as GPIO on `direction_input`, whatever `pinctrl-0` says, so
     "keep the function mux" isn't possible.
   - `grf.c` has no RK3538 "jtag switching" entry. PMUIO IOC has `grf_jtag_con0/1` (0xa04/0xa08), bits unknown.
   - Live proof: writing `0x0f000100` to GPIO2A_IOMUX_SEL_1 (0xFD1E0044) made reads work at once.
   - Native detect is enough: the vendor 6.1 sdmmc never runtime-suspends.
- Kept: `clk_32km0_pins` in sdio-pwrseq (user), GPIO3_B2 as chip enable (proven on the board). The USB VBUS switches
  are already in `rk3538-evb.dtsi` (GPIO6_A2/A3).
- Board test (eMMC boot, mainline U-Boot, locally built dtbs copied to `/boot/dtb/rockchip/`):
  - WiFi + BT come up on cold and warm reboot.
  - microSD hot-plug insert/remove: SP32G read 256 MiB at 23.9 MB/s, 0 errors; `vcc3v3_sd0` off after removal.
  - The installed kernel package (fork 8a10042) still has the old dtbs: rebuild after the push.
- **The SP32G microSD has an Armbian root, and mainline U-Boot boots it before the eMMC: pull it before rebooting.**
- MCE remote: armbian-build `userpatches/kernel/rk35xx-vendor-6.1/dt/rk3539-mekotronics-r35-mce-ir.dts`.
  - `gpio-ir-receiver` + `rc-rc6-mce` on GPIO0_A3. The vendor NEC `remotectl` on pwm0_4ch_0 is disabled, so no IR wake.
  - Not the default dtb (user): the board's extlinux `fdt` points to it (`extlinux.conf.bak-pre-mce`).
  - Rosewill remote tested: scancodes `0x800f041e`-`0x800f0421` give the arrow keys, `0x800f0410` gives VOLUMEUP.
  - It needed `userpatches/kernel/rk35xx-vendor-6.1/0000.patching_config.yaml`: core `rk35xx-vendor-6.1` has no
    patching config, so `dt/` was silently ignored (the cm3588 pwm-fan vendor dtb had never been built either).
- Board SSH: `root@192.168.66.24` (end0, DHCP reservation; eMMC host key `SHA256:Pet3wq…`).

## microSD (2026-12-11, board-tested: works)

- Same DT as Android (no `cd-gpios`, no vqmmc, 50 MHz, `sdmmc0_detn`). Silicon Power SP32G SDHC 29.7 GiB, high speed
  50 MHz, 3.3 V, 4-bit, hot-inserted after boot.
- Raw read 256 MiB 23.8 MB/s (two passes, same md5); raw write+verify 512 MiB random 22 MB/s; GPT + ext4, 4x512 MiB
  files, fsck clean, md5s match after drop_caches. 0 errors in dmesg. (Card wiped, user OK.)
- Remove / reinsert at runtime detected by the native card detect. `fde00000.mmc` runtime PM is `unsupported` in vendor
  6.1 (runtime_suspended_time 0), so the controller is never powered off and native CD keeps working. A mainline DT
  will still want `cd-gpios` (see `rockchip-sdmmc-cd-gpios.md`); the detect pin is sdmmc0_detn.
- The Android I/O errors stay unexplained (different card? Android kernel?).

## WiFi/BT: Seekwave SWT6621S (2026-12-10)

- Android stack (from `super` in the eMMC dump, extracted to `dumps/meko-r35/extract/seekwave/`):
  - `vendor_dlkm`: `skw_sdio_lite.ko`, `swt6621s_wifi.ko`, `skw.ko`, `skw_sdio.ko`, `skw_bootcoms.ko`, all GPL, built for
    a **32-bit ARMv7** 6.1.157 kernel (Android here is arm32), so reference only.
  - `vendor/etc/firmware`: `SWT6621S_{DRAM,IRAM}_SDIO.bin`, `SWT6621S_NV_SDIO.bin` (= `_SHARE`, BT/WiFi shared
    antenna; `_ALONE` differs), `SWT6621S_NV_SDIO.ini`, `SWT6621S_SEEKWAVE_R0*.{bin,ini}`, plus EA6x21Q variants.
  - BT HAL `libbt-vendor-seekwave.so`, WiFi HAL `libwifi-hal-skw.so`.
- SDIO host `mmc@fdd00000` (mmc1) DT is fine (from `rk3538-evb.dtsi`), but the card only answers once the Seekwave
  **chip-enable GPIO3_B2 (gpio 106) is high**: the vendor driver drives it, then rescans. In our DT that pin is
  uart2m0 CTS (uart2 enabled for the never-used BT UART).
- Board test: `gpioset -c gpiochip3 10=1` + unbind/bind `fdd00000.mmc` → `mmc1: new ultra high speed SDR104 SDIO card`,
  `1ffe:6621`, tuned phase 135.
- Driver base: **retro98boy/swt6621s** (GPL-2.0, DKMS, "6.1 through 7.3", HEAD e49829a 1.1.0, vendor 2.0.250824),
  successor of the archived `swt6621s-archived` (sormy/tvbian pins b1b1501 there + 16 patches, mostly already in the
  new repo; still useful: 0002 TX BA re-arm, 0005 `skwbt.skip_codec_reads`, 0013 recovery NULL guard). No platform
  hooks needed: binds `compatible = "seekwave,sv6160lite"` (or pdev name `sv6160lite`), optional `chip-en-gpios`,
  `host-wake-gpios`, `chip-wake-gpios` (none → polling, sleep off), `bt_antenna`, module param `firmware_dir`.
  tvbian's H96 Max 3518 (RK3528) uses the same GPIO3_B2 as chip-en.
- Firmware lookup: `<dir>/<name>.<root-compatible>.<ext>` first, then `<dir>/<name>`. `armbian-firmware` ships only
  `seekwave/*.kickpi,k3b.*`. Factory vs repo: NV_SDIO (= SHARE), R00000/R04xxx identical; **DRAM/IRAM/R00001
  differ** (factory = 20250611 build). Factory `vendor/etc/bluetooth/sv6160lite.nvbin` is 37 B (prefix of the repo's,
  likely Android-HAL format), so the repo's nvbin is used.
- **Board test 2026-12-10 (no reboot):** modules built on the board (`/root/swt6621s`, headers 6.1.172, clean);
  factory fw + repo nvbin in `/lib/firmware/seekwave/` (generic names); chip-en held by `gpioset -c gpiochip3 10=1`
  (pid in `/root/chipen.pid`); helper `/root/skw-pdev/skw_pdev.ko` registers a bare `sv6160lite` pdev (no DT node);
  `insmod skw_sdio_lite/swt6621s_wifi/skwbt firmware_dir=seekwave` → CP boots (`trunk_W23.20.2 20250611`),
  `wlan0` (MAC `fe:fd:fc:...` from SoC serial, not the vendor-storage one), scan OK 2.4 + 5 GHz (43 channels,
  managed/AP/P2P), `hci0` registered (chip 0x5302, NV loaded). Not yet: association/throughput, BT (no bluez on board).
- **Association + throughput 2026-12-10** (netplan `/etc/netplan/wifi.yaml`, networkd + wpa_supplicant): 5 GHz
  VHT40 NSS1, -62 dBm; iperf3 board RX ~43 Mbit/s, board TX ~97 Mbit/s. Careful: eth0 and wlan0 share the subnet,
  so a plain iperf3 goes over eth0; needs `ip rule from <wlan ip> table X` + `arp_ignore=1` (check wlan0 counters).
  `skw_ndo_set_mac_address` returns -EBUSY (netplan `macaddress:` is ignored).
- **BT 2026-12-10:** bluez installed; `hci0` comes up soft-blocked (`bt_default` rfkill from the ap6275s
  bluetooth-platdata + hci0), `rfkill unblock bluetooth` + `bluetoothctl power on` → scan finds devices.
- **Warm reload does not work:** after rmmod/insmod the CP never reports ready (`skw_check_cp_ready: CP-ready
  timeout`, probe -62), even after holding GPIO3_B2 low 5 s + host rebind, and with the unmodified upstream modules
  too. A full power cycle (maybe wifi_en GPIO0_D0 as well) is needed; plain chip-en isn't a full reset.
- Driver repo: `armbian-drivers` (fork of armbian/drivers, remotes `drivers-rpardini`/`drivers-armbian`), worktree
  `armbian-drivers-swt6621s` branch `swt6621s`: filter-repo import of retro98boy/swt6621s main e49829a into
  `swt6621s/` (Original-commit trailers, README row), plus tvbian ports 0013 (recovery guard), 0005
  (`skwbt.skip_codec_reads`), 0014 (MAC from DT `serial-number`), 0002 (TX BA re-arm, `txba_stale_sec`; hand-ported).
  Builds on the board (6.1.172). Not ported: 0003 (log levels), 0015 (already covered), 0016 (short GET_STA reply,
  3/4 hunks conflict), 0006-0012 (already in the new tree).
- DTS (fork, local commit "mekotronics-r35: Seekwave SV6160LITE WiFi/BT"): GPIO3_B2 as sdio-pwrseq `reset-gpios`
  (active low), bare `seekwave,sv6160lite` node, uart2 disabled.
- **wifi_en polarity (2026-12-11):** with the aed71bf kernel the SDIO scan at boot (13 s) found no card. The Android
  DT's `wifi_en` regulator is active-low, but the module is powered with GPIO0_D0 **high** (Android rfkill drives it
  high; debugfs/gpio shows raw levels: "hi" right after "wifi_en: disabling" at 44 s). The earlier tests only worked
  because they ran after the unused regulator had been turned off (= GPIO high). Fix (fork commit "wifi_en is
  active-high, as the SDIO vmmc"): active-high + `vmmc-supply = <&wifi_en>` on `&sdio`. DTB installed by hand on
  the board (old one in `/root/rk3539-mekotronics-r35.dtb.aed7`), plus the BSP's modules-load.d/modprobe.d.
- **Packaging (2026-12-11):** Armbian upstream already had `extensions/swt6621s-dkms.sh` (KickPi K2B v2/K3B) pulling
  Novice-PG/swt6621s release debs; retro98boy/swt6621s is a fork of Novice-PG's, `main` identical. On armbian-build
  `extensions` (local, user's call to push): the extension now builds the debs from rpardini/armbian-drivers
  `swt6621s` at a pinned SHA1 (cache/swt6621s-debs/<sha1>), and the R35 board enables it + modules-load.d/softdeps
  (as kickpi-k3b). armbian-drivers `swt6621s` (pushed) also carries the R35 factory DRAM/IRAM/NV/R00001 as
  `*.mekotronics,r35.*` (driver looks them up before the generic names). Board test: DKMS build OK, firmware via
  board names, ported modules (txba_stale_sec), wlan0 associates via netplan, hci0 powers on.
- **Boot test 2026-12-11 (kernel 6a528c7 + alias DTB by hand):** SDIO card at 15 s (wifi_en now on), stack loads from
  modules-load.d at ~21 s (early load is fine here, unlike the K2B), wlan0 associates via netplan, hci0 unblocked and
  powered (bt_default rfkill gone with the ap6275s nodes). WiFi MAC from the SoC serial: `fe:fd:fc:3f:c2:44`, stable.
- **Slipstream (2026-12-11, board-tested): DKMS replaced.** The vendor kernel now builds the driver in-tree:
  armbian-build `drivers_network.sh` `driver_swt6621s` (rk35xx + `BRANCH=vendor` only) copies `swt6621s/src` from
  rpardini/armbian-drivers at a pinned SHA to `drivers/net/wireless/swt6621s`, `CONFIG_SWT6621S=m` in
  `linux-rk35xx-vendor.config`. Driver side: one `SWT6621S` Kconfig symbol (vendor sub-Kconfigs not sourced, their
  symbols are fixed in `swt6621s-config.h`), plus a `-Waddress` fix in `skw_recovery_del_peer()` (vendor config
  has `CONFIG_WERROR=y`). Firmware moved to armbian-firmware `seekwave/*.mekotronics,r35.*` (fork
  rpardini/armbian-firmware branch `seekwave-mekotronics-r35`, worktree `armbian-firmware-seekwave-r35`, used via the
  `common-rpardini.conf` override until upstream). R35 board: swt6621s-dkms extension dropped; modprobe.d needs
  `firmware_dir=seekwave` on **all three** modules (`swt6621s_wifi` loads R00001 itself; without it WiFi fails -2 and
  boot waits ~70 s for wlan0). Board: swt6621s-dkms/-firmware purged; boot 36 s, wlan0 5 GHz, hci0 powered.
- **Autoload + firmware lookup (driver 9426562, board-tested 2026-12-11):** `skw_sdio_lite` exports its SDIO IDs and
  `seekwave,sv6160lite` OF match; `swt6621s_wifi`/`skwbt` alias `platform:sv6621s_wireless1`/`platform:btseekwave`
  (devices skw_sdio_lite creates after CP boot). Empty `firmware_dir` searches root, then `seekwave/`, board names
  first. R35 BSP has **no** modprobe.d/modules-load.d anymore (old files on the board in `/root/swt6621s-conf-old/`).
  Boot 36.5 s, all firmware from `seekwave/*.mekotronics,r35.*`, wlan0 5 GHz, hci0 powered. K3B/K2B (DKMS) untouched;
  K2B's contrib blacklist already targets alias autoload.
- **Firmware out of the driver history (2026-12-12, user: "not ever, not even in history"):**
  - Backups: branches `swt6621s-backup-20261212` (armbian-drivers) and `seekwave-mekotronics-r35-backup-20261212`
    (armbian-firmware), bundles in `dumps/backups-20261212-seekwave/`.
  - Driver: `git filter-repo --path swt6621s/firmware/ --invert-paths` in a scratch clone (main unchanged), the
    README-only leftover of "add the Mekotronics R35 factory firmware" dropped, plus a tip commit "firmware lives in
    armbian-firmware, not here" (build-debs.sh builds only swt6621s-dkms; release.yml, RELEASE-NOTES, README). `src/`
    is byte-identical to the old tip.
  - Firmware branch: `seekwave: add generic SWT6621S firmware` (author retro98boy; runtime set only: IRAM/DRAM,
    R00000/R00001/R04000/R04001 .bin, sv6160lite.nvbin; no .ini, no NV test/ALONE/SHARE, which the driver doesn't load
    by those names), then the R35 commit (message reworded: no driver-repo link, no firmware_dir).
  - Force-pushed both fork branches (user OK, 2026-12-12); armbian-build `extensions` "drivers_network: bump Seekwave
    SWT6621S driver pin" pins 6c98e084fef2. Old SHAs stay fetchable on GitHub until GitHub GCs them (or support purges).
- **Predictable names:** `ethernet0 = &mac` (+ delete ethernet1) in the board DT, `net.ifnames=0` dropped (board hook
  strips it from MAIN_CMDLINE): FEPHY is `end0`, WiFi stays `wlan0` (only a MAC-based name, not in the default policy).
  Side effect: the vendor U-Boot fixes the MAC up per alias; as `ethernet1` the FEPHY got eth1addr `26:3c:66:fe:ab:4d`
  (the Android one), as `ethernet0` it gets ethaddr `22:3c:66:fe:ab:4d` (same base, bit 2 of byte 0). New DHCP lease.
- Remaining: WiFi MAC from vendor storage (26:3c:66:7e:ab:4d; today from the SoC serial, stable); DT
  `chip-en-gpios` instead of the sdio-pwrseq reset (works as is).

## First boot (2026-12-10, `dumps/meko-r35/uart-log-armbian-vendor-001.txt`)

- Vendor U-Boot `source`: the Armbian legacy `boot.scr` runs garbage (`Unknown command '����'`), and plain-text
  `boot.cmd` gives `Wrong image format for "source" command`. So no boot scripts. It has `bootmeth_extlinux`
  (bootstd), so the plan is Armbian `SRC_EXTLINUX=yes` + `bootflow scan -l usb` / `bootflow boot`.
- Direct `booti` (variant B) works: 6.1.172-vendor-rk35xx boots, `Machine model: Mekotronics R35`, HDMI/VOP, FEPHY MAC,
  mpp probe. U-Boot appends `rw androidboot.fwver=...` to bootargs.
- Then `ALERT! LABEL=armbi_root does not exist`: the stick was on the DWC3 port (`usb@fc000000`), which U-Boot runs
  as xHCI host, but Linux left the dwc3 in OTG mode (no ID detection) and never started xHCI. Android forces host with
  `persist.vendor.otg.mode=host`. Fix: `&usb_drd_dwc3 { dr_mode = "host"; /delete-property/ extcon; }`, commit
  51b7ee5226ec on the fork. Workarounds without a rebuild: stick in the EHCI port (`fc100000`), or in
  U-Boot `fdt addr 0x08300000; fdt resize 4096; fdt set /soc/usb@fc000000 dr_mode host; fdt rm /soc/usb@fc000000 extcon`.

## Boot via extlinux (2026-12-10, board-tested)

- Vendor U-Boot bootstd finds `/boot/extlinux/extlinux.conf` on USB: `usb start; bootflow scan -l usb;
  bootflow select 0; bootflow boot` (`bootflow scan` doesn't select one by itself; `bootflow scan -lb usb` should
  scan + boot). A raw `initrd.img-<ver>` works (initramfs unpacks, root by UUID); `uInitrd` untested (extlinux passes
  the initrd as raw addr:size, so the mkimage header would break it).
- The vendor U-Boot rewrites `console=` in the cmdline: `console=tty1` got dropped, the DT chosen
  `console=ttyS0,1500000n8` merged in, plus `rw androidboot.fwver=...` appended.
- Board-tested on the first image (booti, stick in the EHCI port): DT compatible has rk3538, FEPHY **100 Mb/s** full
  duplex (so the box only has 100M), HDMI connected 1080p, eMMC HS200 (actual 100 MHz), `/dev/mpp_service`,
  `/dev/rga`, `/dev/dri/card0` + `renderD128`, 1.9 GiB RAM, 41 °C. Noise: `rockchip-spdif ... Could not register
  PCM` (repeats), rkvdec2 clk/reset "not found" (also in Android).
- Armbian commit "mekotronics-r35: boot via extlinux (vendor U-Boot bootstd), plain initrd": `SRC_EXTLINUX=yes`,
  `NAME_INITRD=initrd.img` + BSP hook `/etc/initramfs/post-update.d/98-initrd-img-symlink`; second image built with
  fork 51b7ee5226ec (dwc3 host), verified extlinux.conf + symlink + DTB `dr_mode = "host"`.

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

## MPP decode test (2026-12-10, board, headless)

- Board: Docker from trixie = `docker.io` (daemon) **+ `docker-cli`** (trixie split the client out). Image
  `ghcr.io/armsurvivors/kodi-rockchip-deb:trixie-rkmpp-latest` (7bfd8711b423, 1.22 GB). Clips in `/root/clips`
  (from `le-media-kodi-vdec/clips` + `real/jf-av1-10-*`), helper `/root/clips/dec.sh <decoder> <file>`
  (ffmpeg → null; its fps awk line is broken, use frames / `bench: rtime`).
- `av1_rkmpp` works, so MPP picked the rk3538 caps via the `rockchip,rk3538` compatible:
  AV1 8-bit 1080p30 ~256 fps, 2160p30 ~76 fps; AV1 10-bit 1080p60 ~241 fps, 2160p60 40 Mb/s ~70 fps (nv15).
  HEVC 1080p ~304, HEVC 10-bit ~238 (nv15), VP9 1080p ~292, H.264 1080p ~277. libdav1d 1080p30 ~68 fps (26 s CPU).
  No decode errors. CPU time in the rkmpp runs is mostly the frame copy into system memory for `-f null`.

## Panthor for the G310 (research, 2026-12-10)

- 6.1-rkr7.2 panthor provenance (git): 82 commits, all committed by **nyanmisaka** (2026-08-06, rebased as a block)
  on `nyanmisaka-rk-6.1-rkr7.2-fixes` and on armbian `rk-6.1-rkr7.2`. Content = Boris Brezillon's squashed
  "Sync Panthor with drm-misc-next" / "Sync Panthor with 6.10-rc1" + Ivan Podogov's drm-tip sync + individual
  mainline fixes (newest 2026-08: coherency, IRQ mask, shmem flush). In armbian `rk-6.1-rkr5.1` the same base was
  committed by Mecid Urganci (2025-04-15), then Jianfeng Liu (amazingfate) and Igor. "boogie" doesn't appear in git
  metadata (can't confirm from git alone).
- 6.1 backport model table (`panthor_gpu.c`): only `GPU_MODEL(g610, 10, 7)`; an unknown model just logs
  `mali-unknown`, probe continues. Firmware path is generic `arm/mali/arch%d.%d/mali_csffw.bin`.
- Mainline G310 = **2c0d0a81c0ad5** "drm/panthor: Add support for Mali-G710, Mali-G510 and Mali-G310" (Karunika Choo,
  2025-08-07, 3rd of a series after 94332524b5ccf "Add panthor_hw..." and c012663b178c4 "Simplify getting the GPU
  model name"): only model names `GPU_PROD_ID_MAKE(10, 4)` + `MODULE_FIRMWARE` arch10.10/arch10.12. In the 6.1 table
  form that's `GPU_MODEL(g310, 10, 4)` + the MODULE_FIRMWARE line.
- Mainline G310 platform: **NXP i.MX95** (`nxp,imx95-mali`, binding 6918b7e8230f1, power domains 858a7e416b515).
  imx95.dtsi node: `clocks core, coregroup`; `interrupts job, mmu, gpu`; OPP table; one power domain; no driver quirks.
- Mesa: G310 since d778df1a607 "panfrost: Advertize G310 support" (Boris, 2024-01-18); `PAN_PROD_ID(10, 12, 4)`,
  variants v1–v4 by core count (036ec36cba1, 2025-12). Trixie mesa is new enough.
- Board has `/lib/firmware/arm/mali/arch10.12/` (armbian-firmware).
- RK3538 GPU node (vendor kbase): IRQs 147 "GPU", 149 "MMU", 148 "JOB"; clocks `<&scmi_clk CLK_GPU_CORE>,
  <&cru CLK_GPU_CORE>` (`clk_gpu`); `RK3538_PD_GPU`; supply = **vdd_logic, shared with DMC `center-supply`**.
  Vendor OPPs 400/500 MHz with pvtm bins L0–L7; this chip is **L3** (`pvtm=638 pvtm-volt-sel=3`): 500 MHz
  900 mV, 400 MHz 850 mV (L0 worst case: 937.5 / 887.5 mV). Max 950 mV.

## Panthor on the board (2026-12-10)

- Fork 72bf6d7ee1da (pushed): mainline 94332524b5ccf, c012663b178c4, 2c0d0a81c0ad5 cherry-picked clean with `-x`
  (50eefdbdfaae, 2e873c89622a, 67fc1fe400a0) + R35 DTS `gpu_panthor` (72bf6d7ee1da). Backup branch
  `backup/rkr7.2-fixes-pre-panthor-g310-20261210`. Kernel debs S72bf installed in place.
- Probe OK: `Mali-G310 id 0xacb4 major 0x1 minor 0x0`, shader_present 0x1 (MC1), arch10.12 FW, CSF interface
  v1.5.0, devfreq 400/500 MHz simple_ondemand, EM perf domain; vdd_logic 887.8 mV at 400 MHz (DMC 928 MHz).
  "Firmware protected mode entry not be supported" is expected.
- **BUG: GPU dies after runtime suspend.** First use after autosuspend: `Failed to boot MCU (status=fatal)`,
  `FW fast reset failed`, slow reset failed; userspace sees `DRM_IOCTL_PANTHOR_DEV_QUERY failed (err=110)`.
  Workaround until fixed: unbind, `echo on > /sys/bus/platform/devices/fb000000.gpu-panthor/power/control`, bind
  (gone on reboot). Suspect: `pd_gpu` power-off loses state the vendor kbase platform code restores (GPU PVTPLL
  via TF-A/SCMI, or QoS/shaping), so the MCU can't boot after power-up.
- **Mesa: trixie's 25.0.7 doesn't work**: its model table matches the exact GPU ID and only knows G310 as 0xac74
  (this chip is 0xacb4) → `DRI2: failed to create screen` → llvmpipe. Mesa >= 25.2 masks the revision
  (`gpu_prod_id_mask`, 0xac04). trixie-backports 26.1.6 (which the kodi-rockchip-deb image already pins) →
  renderer **"Mali-G310v1 MC1 (Panfrost)"**, OpenGL ES 3.1. Board host mesa upgraded with `-t trixie-backports`.
- kmscube: polls stdin, and EOF counts as a keypress ("user interrupted!"); run it as
  `setsid bash -c "sleep infinity | kmscube -D /dev/dri/card0 > /root/kmscube.log 2>&1" &`.

## Runtime-resume fix + rebase (2026-12-10)

- Cause (vendor kbase rk platform, `mali_kbase_config_rk.c`): on runtime off it `clk_set_rate(scmi, 200 MHz)`, on
  runtime on it enables the clocks and sets `current_nominal_freq` again, so TF-A reprograms the GPU PVTPLL. Panthor
  only gates/ungates the clocks (same rate = no-op in CCF), so TF-A never re-sets the PVTPLL and the MCU can't boot.
  `pd_gpu` is `rockchip,always-on` (never powered off). RK3538 uses the generic Rockchip GPU OPP data (no read margin).
- Fork commit "drm/panthor: rk3538: restore the SCMI core clock rate on runtime resume": `pm.scmi_rate_restore` via
  compatible `rockchip,rk3538-mali` (added to dt_match); park at 200 MHz after suspend, `clk_set_rate(core,
  current_frequency)` on resume before `panthor_devfreq_resume()`. R35 DTS gets `"rockchip,rk3538-mali",
  "arm,mali-valhall-csf"`.
- Fork rebased onto `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2` db570128c21f (brings armbian PR 638
  8723721b1157 "drm/shmem-helper: take the reservation lock in drm_gem_shmem_mmap()", a fix for the squashed panthor
  backport); backup `backup/rkr7.2-fixes-pre-rebase-armbian-20261210`; force-pushed with lease (user OK).
- Armbian: `CONFIG_ROCKCHIP_DMA=y` (commit "rk35xx-vendor: enable CONFIG_ROCKCHIP_DMA"): RK3538 SAI/S-PDIF use
  `rockchip,rk3538-dma`; without it all SAIs/S-PDIF defer and there are no sound cards.
- Kodi (container) superficial test: AV1 1080p via `CDVDVideoCodecDRMPRIME` + av1_rkmpp, `RendererDRMPRIMEGLES`,
  plays smooth (user); GPU load 66% at 500 MHz for 1080p30 GLES render. Try direct-to-plane later. Board helper
  `/root/kj.py <method> [json]` for JSON-RPC on :8080. The partial guisettings.xml gets rejected ("doesn't contain
  <resolutions>"), Kodi runs on defaults but the webserver answers.

## Runtime-resume debugging (2026-12-10, cont.)

- Kernel S4ff5 (fork 4ff556fbacb0, `ROCKCHIP_DMA`): **audio OK**: cards rockchip,hdmi / rockchip,rk3538-acodec /
  ROCKCHIP,SPDIF. Analog jack: `DAC LEFT/RIGHT LINEOUT` (0-30, default 26 = 0 dB), `speaker-test -D plughw:1,0 -c 2
  -t sine -f 440` plays with no errors (SAI2 fdb40000).
- **The SCMI rate park/restore does NOT fix resume**: still `Failed to boot MCU (status=fatal)` on every runtime
  resume (12 in 6 cycles). The park works (scmi_clk_gpu = 198 MHz while suspended). CRU: clk_gpu_pll_src →
  clk_gpu_core (CRU gate, our "coregroup") 198 MHz; pclk_gpu_root 100 MHz. `pd_gpu` stays on (always-on), so unlike
  rk3588/imx95 the GPU never gets power-cycled; panthor's fast suspend only powers L2 off (no soft reset).
- Module-only iteration on the board: headers deb (S4ff5) + deps (bison flex libssl-dev libelf-dev pahole) installed;
  `/root/panthor-src` = fork panthor + debug knob `rkdbg` (1 = keep clocks on in suspend, 2 = soft reset on suspend,
  4 = no rate park) + `pm_runtime_set_suspended()` before `devm_pm_runtime_enable()` (a failed resume leaves
  runtime_error set across rmmod, next probe fails -EINVAL). `/root/gpu-pm-test.sh <rkdbg>` reloads and cycles 4x.
  Build: `make -C /lib/modules/$(uname -r)/build M=$PWD CONFIG_DRM_PANTHOR=m modules` (~20 s).
- **rkdbg=1 (clocks kept on through runtime suspend) hung the board** (no ping/ssh). Not loaded at boot (the debug
  .ko is only in /root/panthor-src).
- The rkdbg=1 hang was my knob's bug: it skipped the clock enables on probe's first resume too (registers touched
  with clocks off → bus hang). Fixed in the debug copy, not needed anymore.
- **Root cause found: no GPU reset on suspend.** rkdbg=2 (force `reset.fast = false` after `panthor_fw_suspend()`,
  which itself sets fast=true after a graceful halt) → 0 MCU failures; rkdbg=6 (same, without the rate park) → 0
  too, so the park is not needed. glmark2-es2-drm off-screen after each resume: build ~740 fps, texture ~460,
  score ~600, no faults.
- Fork rewritten (backup `backup/rkr7.2-fixes-pre-panthor-softreset-20261210`): the rate-park commit replaced by
  "drm/panthor: rk3538: soft-reset the GPU on suspend (power domain is always-on)" (`pm.soft_reset_on_suspend` via
  `rockchip,rk3538-mali`), DTS compat commit re-applied with a fixed comment. Validated as an out-of-tree module
  on the board (`/root/panthor-fix`): 0 failures. Not in a built kernel yet.
- Split (user, 2026-12-10): new `arch/arm64/boot/dts/rockchip/rk3538-panthor.dtsi` (kbase gpu disabled,
  gpu_panthor node + OPPs, thermal map2); boards `#include "rk3538-panthor.dtsi"` and set
  `&gpu_panthor { mali-supply = <&vdd_logic>; };`. Fork stack now: G310 backports, "drm/panthor: rk3538: soft-reset
  the GPU on suspend ...", "rk3538: add rk3538-panthor.dtsi ...", "mekotronics-r35: Mali-G310 on panthor". Compiled
  R35 DTB identical to the pre-split one apart from phandle numbers. Backup
  `backup/rkr7.2-fixes-pre-panthor-dtsi-20261210`.

## Kernel Sdc52 on the board (2026-12-10)

- Fork dc52664dfb63 (force-pushed with lease; built with `KERNEL_GIT_CACHE_TTL=1`): panthor runtime PM `auto`, no
  workaround: 4 eglinfo wake-ups + 2 glmark2 runs from suspend, 0 MCU failures (build ~670, texture ~470 fps).
  Only "error" line is the harmless `sram-supply` lookup.
- Analog audio: `speaker-test -D plughw:1,0 -c 2 -t wav`: left/right correct (user). The jack seems to be a 4-pole
  AV (TRRS) jack (stereo + composite from `tve`, probably): a 3-pole plug only works pushed in halfway. No DT change.
- HDMI audio (card 0, SAI3 → dw-hdmi-qp): `speaker-test -D plughw:0,0 -c 2 -t wav` OK, L/R correct (user).

## Kodi direct to plane (2026-12-10, board, user: all smooth)

- `videoplayer.useprimerenderer` 0 = "Direct To Plane", 1 = "EGL" (default 1); set via
  `/root/kj.py Settings.SetSettingValue '{"setting":"videoplayer.useprimerenderer","value":0}'`.
- Kodi: GUI plane id 142 (1920x1080 AR24, AFBC `ARM_BLOCK_SIZE=32x8,MODE=SPLIT|SPARSE`), video plane id 59 on
  crtc 94, LINEAR. All via av1_rkmpp + DRMPRIME, smooth on the 1080p60 TV (user):
  - AV1 8-bit 1080p30: NV12 plane, GPU 20–26% at 400 MHz (GUI only; was 66% at 500 MHz with EGL).
  - AV1 8-bit 2160p30: NV12 3840x2160 plane scaled to 1080p by VOP2, GPU ~0%. One burst of 10
    `vop3_vp_isr POST_BUF_EMPTY_INTR` at plane setup, none afterwards (DMC at 928 MHz).
  - AV1 10-bit 1080p60: **NV15 on the plane** works, GPU ~0%, no underruns.
  - AV1 10-bit 2160p60 40 Mb/s: plays in real time, no underruns, SoC 47 °C.

## Kodi audio (2026-12-10, board, user: OK)

- Kodi sees `ALSA:@|Default (rockchip,hdmi ...)` (default), `sysdefault:CARD=rockchiphdmi`,
  `sysdefault:CARD=rockchiprk3538a` (analog), `sysdefault:CARD=ROCKCHIPSPDIF`; speakers 2.0 (`audiooutput.channels` 1).
- Big Buck Bunny (`/root/clips/bbb-1080p24-h264.mov`, from `clips/real`; H.264 via h264_rkmpp, direct to plane; AAC-LC
  5.1 48 kHz, downmixed to 2.0): HDMI audio OK and in sync (user); switched live to analog
  (`Settings.SetSettingValue audiooutput.audiodevice = ALSA:sysdefault:CARD=rockchiprk3538a`) OK (user). Both open as
  S24_LE 2ch 48 kHz (no FLOAT support). None of the other test clips has an audio track.
- Gotcha: a file copied into `/clips` after Kodi listed the directory gets "Invalid params" from `Player.Open` /
  `Files.GetFileDetails` (Kodi's directory cache). `Files.GetDirectory {"directory":"/clips/"}` first fixes it.
- Not tested yet: S/PDIF, passthrough (AC3/DTS/E-AC3 over HDMI), multichannel PCM over HDMI.
- Shadertoy screensaver (`screensaver.shadertoy`, ships in the image; `Settings.SetSettingValue screensaver.mode` +
  `GUI.ActivateScreensaver`): renders fine on the TV (user), GPU 99% at 500 MHz, vdd_logic 936 mV (500 MHz L0 floor),
  SoC ~46 °C after a minute, no panthor faults/timeouts/resets.
- **Font corruption after repeated Shadertoy start/stop** (user): the soft reset on suspend dropped dirty GPU L2
  lines (Kodi's GUI lets the GPU runtime-suspend between bursts). Fix: `panthor_gpu_flush_caches(CACHE_CLEAN |
  CACHE_INV, CACHE_CLEAN | CACHE_INV, 0)` before forcing the slow reset (must be before `panthor_gpu_suspend()`, which
  masks the IRQs the flush waits on). Tested as a module (`/root/panthor-fix`): no corruption (user), 0 MCU failures.
  Folded into "drm/panthor: rk3538: soft-reset the GPU on suspend ..." (backup
  `backup/rkr7.2-fixes-pre-panthor-flush-20261210`).

## USB ports and "boot from USB" (2026-12-15)

**U-Boot can only ever boot from USB on the non-OTG (EHCI/OHCI host) port.** Tell users; the README's "boot from
USB" wording should say so.

- Two USB 2.0 Type-A ports:
  - OTG/MaskROM port = DWC3 `usb@fc000000`. Linux: xHCI host (`dr_mode = "host"` in the kernel DT, fork 51b7ee5226ec).
  - Host port = EHCI/OHCI `usb@fc100000` / `usb@fc180000`.
- Mainline U-Boot v2026.10 (Armbian `dt_uboot/rk3539-mekotronics-r35.dts` + Kwiboo's rk3538.dtsi): `&usb_drd_dwc3` keeps
  `dr_mode = "otg"`. `dwc3_glue_bind_common()` (`drivers/usb/dwc3/dwc3-generic.c`) binds OTG as
  `dwc3-generic-peripheral` (gadget: rockusb/ums), and binds `dwc3-generic-host` only for `dr_mode = "host"`. So U-Boot's
  `usb start` never scans the OTG port, even with `CONFIG_USB_XHCI_HCD=y`. Intentional: rockusb/ums need gadget mode.
  (The 2026-12-11 note above about "U-Boot runs it as xHCI host" was a different U-Boot; not true for this build.)
- Seen in Mike's `usb-log.log`: stick on the OTG port (`usb 1-1 … using xhci-hcd`, `io mem 0xfc000000`); U-Boot's USB
  scan only lists `usb@fc100000` / `usb@fc180000` (root hubs only), then boots extlinux from the eMMC. Linux then mounts
  root from the stick's `sda1` only because of the same-image root UUID race. Not a USB boot.
- Boot order is **SD, USB, eMMC**: the board file (`config/boards/mekotronics-r35.csc`,
  `pre_config_uboot_target__mekotronics_r35_boot_order`) sets `BOOT_TARGETS` to `mmc1 usb mmc0 pxe dhcp`. Mike's log
  matches: SD scan, `usb start`, then eMMC. So a bootable stick on the host port wins over the eMMC, no prompt needed.
  Booting from a stick on the host port: untested.

## eMMC: HS200 default (2026-12-14/15)

- Mike's unit on the meko-26.12.13-2213 image (HS400): at ~128 s the screen floods with `sdhci-dwcmshc fde10000.mmc:
  Can't reduce the clock below 52MHz in HS200/HS400 mode` (core error recovery while still in HS200/HS400 timing) and
  first-login fails with `Read-only file system` on root. Photos: `~/linuxdev/dumps/meko-r35/mike-issues-v1/`. The first
  errors scrolled off; serial log asked from Mike. Is his eMMC also `Q2J96R`? Unknown.
- Mike's serial logs (2026-12-15), `~/linuxdev/dumps/meko-r35/mike-uart-captures-1/` (UTF-16LE, CRLF; ~6.1k of the
  ~8.4k lines are the clock message): image meko-26.12.13-2213 (U-Boot `…-S5508-P1166-…` Dec 13, kernel `#5` Dec 12,
  default DTB = HS400).
  - Confirmed against [armsurvivors/armbian-release](https://github.com/armsurvivors/armbian-release/releases) CI:
    the kernel version's `-Sxxxx-` is the kernel fork commit, and the banner date is that commit's committer date.
    Mike's `#5 … Dec 12 17:43:22` = `b65fd6eab0e4` "add Mekotronics R35" = `6.1.172-Sb65f-…` in meko-26.12.13-2213
    (run 49164867142, kernel from run 49111681117). meko-26.12.14-2214 has `-S1d7e-` (`1d7e591675bf`, HS200
    default, Dec 14 13:33; run 49304067635). U-Boot `…-P1166-…` is the same in both releases.
    Root UUIDs (CI `Mounting rootfs` / fstab): 13 = `30143249-6f1e-41f5-b9a7-492edeed0d5e` (= Mike's `root=`),
    14 = `ef49876a-ee01-4457-a1ad-d3f938200622`: a 14 stick next to a 13 eMMC has no root UUID race.
  - **His eMMC is `RX14MB` 29.1 GiB, not our `Q2J96R` 14.7 GiB.** manfid/CID/EXT_CSD not in the logs.
  - RAM differs too (DDR loader): his LPDDR3 4096 MB, Col=11, `MID:0x1`; ours 2048 MB, Col=10, `MID:0xff` (MR5 vendor
    ID; from memory 0x01 = Samsung, 0xff = Micron, unverified). Both RAM and eMMC changed: maybe an eMCP (eMMC+LPDDR in one
    package). Asked Mike (mail 2026-12-15).
  - Mainline U-Boot (HS400) reads extlinux, Image, initrd and DTB from it with no errors.
  - Kernel: same init as ours (ADMA 64-bit, Host Software Queue, `new HS400 MMC card`). 85 ms later: read errors at
    sectors 0/1, the partition scan only succeeds after retries; read errors at ~13 s, write errors at ~24 s, root
    remounted read-only. 6124 `Can't reduce the clock` lines, 42 I/O errors printed (+175 suppressed).
  - Our `Q2J96R` on the same kernel + DTB (`uart-logs-emmc-mainline.txt`): HS400, 0 errors.
  - `usb-log.log`: Image/initrd/DTB still come from the eMMC (U-Boot scans only MMC), root came from `sda1` (USB stick
    with the same image, same root UUID). Same eMMC error burst at probe, then quiet (nothing on the eMMC is mounted);
    reaches first-login.
  - The clock message: `dwcmshc_rk3568_set_clock()` (vendor `sdhci-of-dwcmshc.c`) refuses a clock <= 52 MHz while
    timing is still HS200/HS400 (DLL off, `goto exit`), so error-recovery fallback never takes. Symptom, not cause.
    Web search (2026-12-15): no public hits for `RX14MB` / `Q2J96R`; vendor unknown until we have manfid.
  - Next: the HS200 default (Dec 14 image) on his unit; `-emmc-slow` if that fails. Ask him for
    `/sys/block/mmcblk0/device/{manfid,oemid,name,fwrev,hwrev,date,cid}` and `mmc extcsd read /dev/mmcblk0`.
- Mike's unit on meko-26.12.14-2214 from the eMMC (`emmc-log-2.log`, 2026-12-15, 43 s to login): mainline U-Boot
  from eMMC, kernel `#6 … Dec 14 13:33:29` (`1d7e591675bf`), default DTB (model without suffix), root UUID
  `ef49876a-…` on `mmcblk0p1` (no USB stick). `new HS200 MMC card`, partition scan first try, no I/O errors, no
  read-only remount. Only 3 `Can't reduce the clock` lines at card init, before `new HS200`: baseline, our Q2J96R
  prints 3–4 too. One burst of 10 `POST_BUF_EMPTY_INTR` at 27.8 s (display takeover, seen on ours too). DMC same as
  ours (idc 23 vs 31 = leakage bin). Mike (via user): Kodi plays; **his part is an eMCP** (eMMC + 4 GB LPDDR3).
  Still no manfid/CID/EXT_CSD. Only a short boot: soak test asked.
- User decision 2026-12-15: HS200 default, **variant DTBs dropped**; HS400 moved to the user's userpatches
  `rk3539-mekotronics-r35-mce-ir.dts` (model "Mekotronics R35 (MCE IR, eMMC HS400)"; armbian-build `extensions`
  commit "R35 MCE IR: eMMC HS400"). Fork commit amended to "rk3539-mekotronics-r35: eMMC HS200" (`36f466f71efa`, DTS
  only); backup `backup/rk61-fixes-pre-emmc-hs200-only-20261215`. Both DTs checked with cpp+dtc + fdtget.
- Superseded (2026-12-14): three full DTBs; the default = Android-equivalent.
  - `rk3539-mekotronics-r35.dtb`: HS200 at 150 MHz, driver type 4 (the same as the Android DTB).
  - `-emmc-slow.dtb`: `max-frequency` 52 MHz, so dwcmshc_rk35xx_postinit drops HS200/HS400/DDR (no `no-1-8-v` needed).
  - `-emmc-hs400.dtb`: HS400 at 150 MHz (the old default). The variants `#include` the board DTS and add a suffix to
    `model`, so `/proc/device-tree/model` shows which one booted. Switch with the `fdt` line in `extlinux.conf`.
- Kernel fork commit "rk3539-mekotronics-r35: eMMC HS200 default, slow/HS400 variants" on top of the board commit
  (amended 2026-12-15, see above). Backup: `backup/rk61-fixes-pre-emmc-variants-20261214`.
- Local image build 2026-12-14 (the meko-kodi target of the mike-mekotronics profile, plus `KERNEL_GIT_CACHE_TTL=0`;
  log `runs/mekotronics-r35-vendor-20261214-145914.log`): kernel from the pushed fork at the eMMC commit. All three DTBs
  checked with dtc in the dtb deb and byte-compared inside the image. extlinux `fdt` = the default (HS200) DTB.
  The userpatches `rk3539-mekotronics-r35-mce-ir.dtb` inherits HS200 too. Not booted on a board yet.
- Mainline U-Boot (UA4) is already Android-equivalent: DT HS200 at 150 MHz, `MMC_HS200_SUPPORT=y`, no HS400 in
  .config. The "U-Boot runs HS400" line above is about the factory U-Boot.

## eMMC HS400 + mmc aliases (2026-12-11)

- eMMC Q2J96R: EXT_CSD card type 0x57 (HS400 1.8 V ok), STROBE_SUPPORT[184] = 0 (no enhanced strobe).
- Tested on the wiped eMMC (Linux on SD, test DTB via dtc/fdtput on the SD, original kept as `.dtb.orig`):
  HS200 seq R/W 125.6/37.6 MB/s, rand 4k R/W 3918/4201 IOPS → HS400 156.2/40.2 MB/s, 3907/4452 IOPS
  (writes card-bound); fio crc32c write+verify 3G seq + 512M rand 4k clean, no mmc errors, 44.6 °C.
  Debugfs "actual clock 100000000" in both modes looks wrong (126 MB/s seq in HS200 > 100 MHz × 8 bit).
- Board DT commit "rk3539-mekotronics-r35: mmc aliases, eMMC HS400": mmc0 = sdhci, mmc1 = sdmmc0, mmc2 = sdio
  (mmcblkN was swapping between boots); `mmc-hs400-1_8v`, still deletes enhanced strobe (from rk3538-evb.dtsi).
- Bench script: scratchpad `emmc-bench.sh` (resolves the eMMC via by-path platform-fde10000.mmc).
- Squashed into the board commit ("arm64: dts: rockchip: add Mekotronics R35 (RK3539)", Storage bullet updated);
  backup branch `backup/r35-pre-hs400-squash`. Boots from eMMC at HS400 under mainline U-Boot (UA4 notes).

## Plymouth on the Kodi image (2026-12-12, board-tested, user: handover "perfect")

- Symptom (image `cf880283f1`): coloured junk scrolling on HDMI and ttyS0 during boot. CLI image had Plymouth +
  `ShowStatus=error` (upstream #11596) but extlinux dropped `splash` (old "desktop only" rule, `d03371a0f7`); Debian's
  initramfs starts plymouthd anyway → text/details fallback on tty1 and serial.
- armbian-build `extensions` commits:
  - `a3244e3b79` image: extlinux gets `splash plymouth.ignore-serial-consoles` with `PLYMOUTH=yes` and `BOOT_LOGO`!=no
    (same rule as GRUB/bcm2711), no `quiet` (serial keeps kernel messages); `BOOT_LOGO=no` → `plymouth.enable=0`.
  - `42e69f789c` plymouth-theme: new `armbian-line-logo` (current wordmark from the BSP SVG over the orange line; one
    shared script with `armbian-line`).
  - `74ae351de0` kodi-gbm: selects `armbian-line-logo`; drop-in `plymouth-handover.conf` for kodi/kodi-pulse:
    `plymouth deactivate` before Kodi, `plymouth quit --retain-splash` once Kodi is DRM master (debugfs, ≤20 s),
    `Conflicts=plymouth-quit.service getty@tty1.service`.
- Board has the same by hand: extlinux.conf edited (backup `extlinux.conf.orig-noplymouth`), theme
  `armbian-line-logo` in initramfs, drop-ins under `/etc/systemd/system/kodi*.service.d/`. gdb installed (debugging).
- `armbian` logo theme (two-step) segfaults in trixie plymouth 24.004.60: `get_keymap()` → `ply_input_device_get_keymap(NULL)`
  when no keyboard has LEDs (JTTEL air-mouse dongle) and an XKB layout is set (`/etc/vconsole.conf` → `default/keyboard`).
  Upstream fix 709f21e (2024-01), only in plymouth 26.x. `plymouth.use-legacy-input` avoids it. Script themes unaffected.
- Pending: user wants `armbian-line-logo` on desktop images too (instead of `armbian`), separate commit, "if it works".
- Locale nl_NL came from firstlogin geolocation (user: fine).
- Follow-ups (2026-12-12, armbian-build `extensions`):
  - "plymouth-theme: armbian-line-logo, wordmark reds in the line's orange": `armbian-line-logo/logo.svg` (BSP SVG,
    reds → `#f26522`), `logo.png` = `rsvg-convert -w 1200 logo.svg` (host now has librsvg2-bin).
  - "plymouth-theme: drop the ShowStatus=error systemd drop-in": R35 `/dev/console` = ttyS0 (last `console=`), so
    `[ OK ]` lines come back on serial only. Reverses part of Igor's #11596: upstream PR material, cc Igor.
  - Kodi language stays English (Kodi ignores system locale; language = add-on from the Kodi repo). User's choice.
  - Version string = `${VENDOR} ${REVISION}` (`/etc/issue`, `PRETTY_NAME`): for Kodi images pass
    `REVISION=26.12.12 VENDOR=Armbian-Kodi` on the command line (user's choice; changes filenames too).
- 2026-12-12: image 26.12.12 (other build host) showed only the line, no wordmark: its initramfs had `armbian-line`.
  Cause: the initrd cache hash (`lib/functions/image/initrd.sh`) ignored Plymouth, so a cached initrd from before
  kodi-gbm's `plymouth-set-default-theme armbian-line-logo` was reused. Fix on `extensions`: "initrd: cache hash
  covers the Plymouth theme" (hashes `/etc/plymouth`, `/usr/share/plymouth`, the Ubuntu `default.plymouth` alternative).
  Upstream PR material. Board fixed by hand with `update-initramfs -u` (reboot to confirm).
- **Open, separate:** `BUG: Bad page state ... pfn:13932` at ~2.9 s on every eMMC boot via mainline U-Boot (not via
  factory U-Boot from USB, not via mainline U-Boot from microSD). One boot then Oopsed in `__kernfs_remove`
  (armbian-hardware-optimize, I/O scheduler) and hung. Log: `dumps/meko-r35/uart-logs-panic-1.txt`. See UA4 notes.
