---
id: UA4
title: Mekotronics R35 (RK3539) mainline U-Boot for Armbian
status: wip
next: Re-think U7 (user); optional R35 tests in U-Boot: microSD, USB stick, ums, mw.l to MaskROM
updated: 2026-12-25
---

# UA4: mainline U-Boot for the Mekotronics R35 (RK3539)

Goal: replace the factory Android U-Boot (blueberry "v5") on the R35 eMMC with mainline + Kwiboo's RK3538/RK3539 support,
as Armbian board patches. RAMBOOT (`EXT=rkusbboot`), SD and eMMC boot. This note is shared with [U7](../rk3539-meko-r35-kwiboo.md).
Board and kernel side: [RK17 note](../../kernel/rk3539-meko-r35/README.md).

## Resume here

- The factory U-Boot is gone; v2027.01-rc5 boots from the eMMC (2026-12-25).
  - OK from the eMMC boot: env and `saveenv`, Ethernet, download key to MaskROM, Linux (not tainted, no "Bad page state").
  - Untested on rc5: `mw.l` to MaskROM, download key from RAMBOOT, checklist step 5 (microSD, USB stick, `ums`, LED, ADC).
- Next: the U7 rethink (user: re-think it completely).
- RAMBOOT loader: `dumps/meko-r35/ramboot/`, build `P7f52` (from before the ums/rockusb parser fix).
- The board runs `P7f52`; the later `P3e47` only changes the ums/rockusb key actions (unused on the R35).
- Open: the U8 notes say UA4 carries U8 patches 1-7 since 2026-12-29 (adds `rbrom`, rockusb MaskROM reset).
  - Only v1's patches were board-tested (2026-12-25), and they say the board is away.
- Open: `u-boot-kwiboo-rk3562` (reference worktree) does not exist any more (2027-01-01).
- Open: rkbin was "ready for the user's PR to armbian/rkbin"; `rkbin-armbian/master` already has the three commits.
  - `userpatches/common-rpardini.conf` has its `RKBIN_GIT_URL` lines commented out ("Disabled!").

## Safety and recovery

- The user writes the eMMC. Claude did once, over SSH, because the user asked (2026-12-25).
- MaskROM from a running mainline U-Boot: `mw.l 0xfd181000 0xef08a53c; reset`, then RAMBOOT. Or the download key at power-on.
  - RK3538/RK3539 only. The factory `rbrom` command went away with the factory U-Boot.
  - The host (x13s, USB-A to USB-A cable on the `ums`/OTG port) sees `2207:351b`.
- Untested hard recovery: short SARADC ch0 to GND (MaskROM pads: [RK17 note](../../kernel/rk3539-meko-r35/schematics.md), schematics).
- Writing U-Boot to the eMMC: follow [checklist step 8](ramboot-checklist.md) (backup first, idblock second).
  - Check that `mmcblk0` is the eMMC. Partition 1 must start after 10 MiB (sector 20480).
- **Never `fw_setenv` on an empty env**: it saves only that variable (no bootcmd). The first save comes from U-Boot.
- SD boot works only by warm-reset override: `mw.l 0xfd181000 0xef085a38; reset` (`...5a39`/`5a3a` don't).
  - User: no more experiments on override values or resistor mods.
- Backups in `dumps/meko-r35/`:
  - factory: `meko_rk3539_full_emmc_dump.img` (full 14.7 GiB), `extract/idblock-0-8192.img`, `uboot.img`
  - `uboot-backup-20261212-env/`, `uboot-backup-20261225-pre-rc5/` (first 16 MiB, boot0, boot1)

## Where things are

- U-Boot: `armbian-tree/v2027.01-rk3538-meko-r35`, worktree `u-boot-rk3538-meko-r35`, on tag `v2027.01-rc5`.
  - `base/armbian-v2027.01` (Armbian common patches), `base/armbian-v2027.01-prereq` (7 upstream commits from next)
  - `mark/kwiboo-106-v2027.01`: 106 Kwiboo commits, `cherry-pick -x`, no hand edits
  - then the FEPHY reset fix, U8 patches, board + `recovery-button`
- Kwiboo: remote `uboot-kwiboo-contrib`, branch `rk3562` (rebased 2026-12-23, `f66f1556d34`).
- Armbian (`extensions`): `patch/u-boot/v2027.01/board_mekotronics-r35/` (3 patch files), `mekotronics-r35.csc`.
- `extensions/rkusbboot.sh` builds the fork `rpardini/rkusbboot` (clone `rkusbboot/`).
- rkbin: clone `armbian-rkbin/`, branch `rk3538-blobs`: DDR v1.03, BL31 v1.04 (BL31-only), dboot/rboot v1.00, boot_merger v1.38.
- `scripts/62-pick-closure.sh`: how the v2026.10 Kwiboo stack was picked.

## How it boots

- The BootROM wants Rockchip's dboot before the DDR blob over USB, and rboot before it in the SD/eMMC idblock.
  - Reference: [`bootrom.md`](bootrom.md) (lore, RKNS header, SARADC strap, DDR parameters).
- The board file runs `boot_merger`: `u-boot-rockchip-loader.bin` (USB) and `u-boot-rockchip-idblock.bin` (written at 32 KiB).
- `boot_merger` must be v1.38 or later: 1.35 drops the dboot load address.
- A rkbin-only change reuses the cached u-boot deb: build with `ARTIFACT_IGNORE_CACHE=yes`.
- Run Armbian U-Boot builds one at a time: two can collide on the git-bare worktree `index.lock` (exit 128).
- Cold boot is eMMC then USB, never SD: SARADC ch0 is strapped to full scale.
- Boot order in U-Boot: `mmc1 usb mmc0 pxe dhcp`.
- Env is in eMMC boot0/boot1 (redundant, size 0x20000), via `uboot-mainline-mmc-env-storage`.
  - Linux side: `libubootenv-tool` + `/etc/fw_env.config`; the image gets it from the extension.
- On RAMBOOT the env is the default (or `-110` + `No block device` with no SD): expected.
- `env default -a -f` drops `ethaddr` until reboot, and `dhcp` then returns with no message.
  - Possible upstream patch: `dhcp` should print an error on timeout.
- Open (cosmetic): EFI boot manager `Boot0000`/`Boot0001` fail before bootstd.
- Open: rockusb untested; U-Boot eMMC stays at HS200.

## Decisions

- Take Kwiboo's full set, minimize our changes (no hand edits).
- USB before eMMC in the boot order. Keep the mainline MAC (`d6:37:11:f5:6f:b1`; factory had `22:3c:66:fe:ab:4d`).
- wget/lwIP/https as Armbian extras only, not in the defconfig.
- No OP-TEE for now (maybe later). No crc=0 USB speedup.
- The 4 upstream net backports were kept on v2026.10; they and the OHCI/EHCI fix are in rc5, so dropped.

## Links

- [`log.md`](log.md): history. [`ramboot-checklist.md`](ramboot-checklist.md): rc5 test steps and results.
- [U8 notes](../rockchip-download-key/README.md): the download key series.
- Kwiboo's ini: https://github.com/Kwiboo/scripts/blob/main/u-boot/RK3538MINIALL-ramboot.ini
