# Mekotronics R35: RAMBOOT checklist, U-Boot v2027.01-rc5 (2026-12-25)
<!-- notes: old text, kept as is -->

Tests UA4 (`armbian-tree/v2027.01-rk3538-meko-r35`: Kwiboo's rebased work + U8 download key). Steps 1-7 run from RAM and don't
write the eMMC. Story: [`README.md`](README.md).

**BootROM (MaskROM) from a running U-Boot**, any mainline U-Boot on the R35, old or new:

```
mw.l 0xfd181000 0xef08a53c; reset
```

`0xfd181000` = boot mode register (PMU_GRF os_reg0), `0xef08a53c` = BOOT_BROM_DOWNLOAD. RK3538/RK3539 only: the R58X-Pro
(RK3588) needs `mw.l 0xfd58a004 0xffff0000; mw.l 0xfd588080 0xef08a53c; reset`.

## Files (VM: `/opt/linuxdev/dumps/meko-r35/ramboot/`, from Armbian deb `P7f52`)

- `r35-ramboot-loader-v2027.01-rc5-P7f52.bin`: RAMBOOT loader (dboot + DDR + U-Boot)
- `r35-u-boot-rockchip-v2027.01-rc5-P7f52.bin` + `r35-u-boot-rockchip-idblock-v2027.01-rc5-P7f52.bin`: only for step 8

## Setup

- [ ] UART0 at 1500000 8n1, logged to a file
- [ ] USB-A to USB-A cable from the x13s to the OTG port (the one used for `ums`)
- [ ] Ethernet connected; microSD out at first
- [ ] Loader copied to the x13s

## 1. Into MaskROM

- [ ] Power on, stop autoboot, run the `mw.l` line above
- [ ] x13s: `lsusb -d 2207:351b` shows the board
- Fallback: hold the button behind the audio jack at power-on

## 2. RAMBOOT

On the x13s (needs the 3 `extensions` commits pushed and pulled there):

```
PREFER_DOCKER=no ./compile.sh rpardini-generic uboot BOARD=mekotronics-r35 BRANCH=vendor EXT=rkusbboot ARTIFACT_IGNORE_CACHE=yes
```

Or with the saved loader:

```
sudo rkusbboot r35-ramboot-loader-v2027.01-rc5-P7f52.bin
sudo rkdeveloptool db r35-ramboot-loader-v2027.01-rc5-P7f52.bin
```

- [ ] UART: `dboot start`, DDR init (2048 MB, 1056 MHz), SPL, BL31 v1.04, U-Boot
- [x] Banner says `2027.01-rc5` and `P7f52` (otherwise it's the old U-Boot from the eMMC)
- [x] `Model: Mekotronics R35`
- [x] `download key: button-recovery released`
- [ ] Stop autoboot

## 3. Flag cleared, plain reset

The RV1106 DDR blob leaves the flag set (lore, see the U8 notes); U-Boot proper should clear it here.

- [ ] `md.l 0xfd181000 1` → `5242c300` (BOOT_NORMAL), not `ef08a53c`
- [ ] `reset` → boots from the eMMC (old U-Boot, v2026.10), **not** MaskROM

## 4. Download key (U8)

- [ ] Into MaskROM (step 1), then RAMBOOT with the button held until the UART says
      `download key: button-recovery pressed`, `download key pressed, entering download mode ...`
- [ ] x13s sees `2207:351b` again
- [ ] RAMBOOT again, button released: reaches the prompt

## 5. Devices, at the RAMBOOT prompt

- [ ] `mmc dev 0; mmc info` → eMMC, HS200
- [ ] microSD in: `mmc dev 1; mmc info`; `ls mmc 1:1 /boot`
- [ ] `usb start; usb tree` with a stick; then `usb stop`
- [ ] `led list`
- [ ] `adc single adc@fdda0000 1` → about 8190 released, about 91 pressed
- [ ] `ums 0 mmc 1` → x13s sees the SD as a disk; Ctrl-C (use the SD, not the eMMC)
- Env: on RAMBOOT it's the built-in default, expected. SPL records "mmc 1" (SD) as the boot device for a RAM boot
  (`spl_decode_boot_device()`, spl-boot-order.c: anything but MMC1 → 1) and `mmc_get_env_dev()` follows it: with no SD, `-110` +
  `No block device`. The env in the eMMC boot0/boot1 is only tested in step 8. No `saveenv` here

## 6. Ethernet

- [ ] `mii info` → PHY 0x02
- [x] `dhcp`, then `ping 192.168.66.1` (from the eMMC boot). Not right after `env default -a`: see Results
- [ ] `md.l 0xfd060a04 1` → bit 10 (`0x400`) clear: SRST_MACPHY released

## 7. Linux from RAMBOOT

- [x] `boot` → Linux to the login
- [ ] No `Bad page state`; `cat /proc/sys/kernel/tainted` compared with the old U-Boot. Repeat once with no SD, so the USB
      scan runs (the old OHCI bug)
- [x] Ethernet works in Linux

## 8. eMMC (the user writes it; only after 1-7 pass)

In Linux on the board. Check first that `mmcblk0` is the eMMC. Partition 1 must start after 10 MiB (sector 20480): the image
ends at about 9.3 MiB.

```
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS /dev/mmcblk0; fdisk -l /dev/mmcblk0
dd if=/dev/mmcblk0 of=/root/emmc-first16M-before-rc5.img bs=1M count=16 conv=fsync     # copy it off the board
dd if=r35-u-boot-rockchip-v2027.01-rc5-P7f52.bin of=/dev/mmcblk0 bs=32k seek=1 conv=notrunc,fsync
dd if=r35-u-boot-rockchip-idblock-v2027.01-rc5-P7f52.bin of=/dev/mmcblk0 bs=32k seek=1 conv=notrunc,fsync
```

The idblock goes second, on purpose: it replaces the first part of the first file.

- [x] `Loading Environment from MMC... OK`: the eMMC env is read again
- [x] Power off/on (not just reboot): banner `2027.01-rc5`, Linux boots, not tainted
- [x] Button held at power-on → MaskROM
- [ ] The `mw.l` line → MaskROM
- [ ] If it doesn't boot: button or MaskROM, RAMBOOT, `ums 0 mmc 0`, write the backup back

## Results

- 2026-12-25 (user, x13s, `EXT=rkusbboot`, deb hash `P7f52-He3af`): RAMBOOT reaches the autoboot prompt. 2 GiB, RK3539, both MMC
  controllers, `download key: button-recovery released`, eth0 found. Env warning explained in step 5. Steps 3-6 not reported yet.
- 2026-12-25: Linux (vendor 6.1.172) from that RAMBOOT: login, `end0` up, not tainted, no "Bad page state" (one boot).
- 2026-12-25: **step 8 written by Claude over SSH** (user asked): deb `P7f52-Hb49e` installed, U-Boot written to `mmcblk0`, read back OK,
  partition table unchanged. Replaced v2026.10 `P2ea0`. Backup (first 16 MiB, boot0, boot1; checksums verified):
  `dumps/meko-r35/uboot-backup-20261225-pre-rc5/`. Banner hash `Hb49e` = from the eMMC, `He3af` = RAMBOOT build. From now on a
  `reset` in step 3 boots rc5 too.
- 2026-12-25 (user): rc5 **boots from the eMMC** to the prompt (`Hb49e` banner, twice; the logs don't say whether by power cycle or
  `reset`). Env loads from the eMMC, `saveenv` OK, `0xfd181000` = `5242c300`, key `released`. `dhcp` binds in 7 ms, ping OK.
- `env default -a -f` drops `ethaddr` until the next boot, when `rockchip_setup_macaddr()` recreates it (same MAC,
  `d6:37:11:f5:6f:b1`). Until then lwIP reads no MAC from the env, and `dhcp` returned to the prompt with no lease and no message.
  A reset fixed it. Possible upstream patch: `dhcp` should print an error on timeout.
- 2026-12-25 (user): **download key OK from the eMMC boot** (U8 code, `button-recovery` through button-adc): `button-recovery pressed`,
  `entering download mode`, reset, x13s sees `2207:351b`. No SOC_CON1 clear needed on RK3539.
- 2026-12-25: **Linux from the eMMC boot OK** (checked over SSH right after boot): DT says U-Boot `P7f52-Hb49e`, not tainted, no "Bad page
  state" with no SD inserted (`boot_targets` has USB before the eMMC, so the USB scan should have run), eMMC HS200, `end0` 100 Mb/s with the U-Boot MAC, `fw_printenv` reads
  the env. `fake-hwclock-load.service` "failed" is harmless: the saved time was 1 s behind the clock.
- Still open: `mw.l` → MaskROM, step 4 with RAMBOOT, step 5 devices.
- The board still runs `P7f52`; the later build `P3e47` only changes the ums/rockusb key actions (unused on the R35).
