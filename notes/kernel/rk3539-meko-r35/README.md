---
id: RK17
title: Mekotronics R35 (RK3539) on vendor 6.1 + Armbian (Kodi rkmpp, GNOME)
status: wip
next: wait for Mike to retest the meko-27.01.01-2269 images (first-setup screen)
todo: watch
branch: nyanmisaka-rk-6.1-rkr7.2-fixes
updated: 2027-01-01
---

# RK17: Mekotronics R35 (RK3539) on the vendor 6.1 kernel + Armbian

Goal (2026-12-10): Armbian with the vendor kernel (6.1-rkr7.2), then kodi-rockchip-gbm `rkmpp` with AV1 hardware decode.
Bootloader: mainline U-Boot, see [UA4](../../u-boot/rk3539-meko-r35-mainline/README.md).

## Resume here

- Mike's "Enter does nothing" in the first-run wizard: most likely the drive scan for the copy to another drive.
  - It blocks the wizard. Fix: https://github.com/armbian/external/pull/378
  - Mike's three images have `INSTALL_CLONE_SUPPORTED=no` (`targets-mike-mekotronics.yaml`): no scan, resize at boot.
  - Rebuilt as meko-27.01.01-2269; all three build logs say "no copy to another drive: resize at boot". Not board-tested.
  - Next: Mike retests (mail (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2027-01-01-wizard.txt`); the file doesn't say if it was sent).
- Left alone (user): `armbian-firstlogin` switches the kernel before the deferred resize, the desktop switch after it.
- GNOME + Chrome: hardware decoding works, YouTube too (user, 2026-12-27). 1080p usable, 4K60 drops frames.
  - See [rockchip-vaapi + Chrome](../../media/rockchip-vaapi-chrome.md).

## Rules and warnings

- Board SSH: `root@192.168.66.24` (end0, DHCP reservation; eMMC host key `SHA256:Pet3wq…`).
- **Pull the SP32G microSD before rebooting:** it has an Armbian root, and mainline U-Boot boots it before the eMMC.
- **No `cd-gpios` on RK3538/RK3539 sdmmc0**: reads fail ([story](../rockchip-sdmmc-cd-gpios.md)).
- eMMC: HS200 only by default. HS400 failed on Mike's unit and lives only in the userpatches MCE IR DT.
- Deploy order for a DT without the rk3538 compatible: MPP with rk3539 first, then the dtb ([media](media.md)).
- Seekwave firmware must never be in armbian-drivers, "not ever, not even in history" (user, 2026-12-12).
- Ask before force-pushing the kernel fork.
- Boot stays extlinux, no `boot.scr` (user, 2026-12-14). The same-image USB/eMMC root UUID race stays; README warns.
- Mike was told not to `apt upgrade`: it can replace the kernel with one without our changes.
- U-Boot can only boot USB from the non-OTG (EHCI/OHCI) port. Tell users; flashing/MaskROM uses the OTG port.

## What works (board-tested, 2026-12-10 to 12-12)

- Console ttyS0 1500000, 100M FEPHY (`end0`), eMMC HS200, microSD r/w + hot-plug, both USB ports under Linux.
- HDMI up to 4K60; MPP HEVC, AV1, VP9, H.264 in hardware (HEVC and AV1 4K HDR10 re-tested with an MPP that knows rk3539).
- Mali-G310 on panthor (mesa >= 25.2 needed); runtime PM OK.
- Kodi (container and `kodi-gbm` image): rkmpp + Direct To Plane; audio HDMI + analog.
- WiFi 5 GHz + BT (Seekwave SV6160LITE), driver built into the kernel package, no DKMS, no modprobe.d.
- LED `pwr-red` (heartbeat), recovery button (`adc-keys`, KEY_VOLUMEUP).
- HDMI-CEC to the TV. IR: 4 remotes in the DT, none tested; MCE remote works with a separate userpatches DT.

## Where things are

- Kernel: fork `nyanmisaka-rk-6.1-rkr7.2-fixes`, worktree `kernel-rk61-fixes`.
  - The R35 commits, HS200 included, are in armbian `rk-6.1-rkr7.2` (checked in the local ref, 2027-01-01).
- Driver: worktree `armbian-drivers-swt6621s`, branch `swt6621s` (fork rpardini/armbian-drivers).
- Firmware: worktree `armbian-firmware-seekwave-r35`, branch `seekwave-mekotronics-r35` (remotes `firmware-*`).
- Armbian `extensions`: `mekotronics-r35.csc` (mainline U-Boot v2027.01-rc5, extlinux), `kodi-gbm`, `rkdvlploader`.
  - rk35xx-vendor config: `CPU_RK3538`, `ROCKCHIP_DMA`, `SWT6621S`.
  - MCE remote DT: `userpatches/kernel/rk35xx-vendor-6.1/dt/rk3539-mekotronics-r35-mce-ir.dts`.
- Images: GHA profile `mike-mekotronics` ([CI note](../../armbian/gha-ci-armbian-release/README.md)), releases `meko-*` on
  https://github.com/armsurvivors/armbian-release/releases ; built with `EXT=rkdvlploader` (loaders + README.flashing.txt).
- Dumps: `~/linuxdev/dumps/meko-r35/` (see [factory](factory.md)).

## Pull requests

- armbian/linux-rockchip, all merged: [#645](https://github.com/armbian/linux-rockchip/pull/645) panthor G310,
  [#646](https://github.com/armbian/linux-rockchip/pull/646) .gitignore,
  [#647](https://github.com/armbian/linux-rockchip/pull/647) board DT,
  [#649](https://github.com/armbian/linux-rockchip/pull/649) eMMC HS200.
- armbian/build: board + mainline U-Boot v2026.10 (2 commits), merged 2026-12-22.
- armbian/build U-Boot OHCI/EHCI handoff: https://github.com/armbian/build/pull/11833
- Seekwave: [armbian/drivers#1](https://github.com/armbian/drivers/pull/1) (driver),
  [armbian/firmware#166](https://github.com/armbian/firmware/pull/166) (firmware).

## Pending

- Kodi: a complete guisettings.xml (the partial one is rejected); passthrough, multichannel, S/PDIF.
- VP9 at 4K on the MPP with rk3539.
- `armbian-line-logo` on desktop images too (instead of `armbian`), separate commit, "if it works" (user).
- `mtd_vendor_storage` stuck in deferred probe; WiFi MAC from vendor storage (today: from the SoC serial).
- IR remote test, CEC remote passthrough, suspend. Which remote ships with the box is not known.
- DT `chip-en-gpios` instead of the sdio-pwrseq reset (works as is).
- Soak test + eMMC IDs from Mike (mail (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-hs200.txt`), recorded as a draft).
- Upstreaming the Seekwave driver changes to retro98boy/swt6621s.
- Upstream PR material: initrd cache hash covers the Plymouth theme; drop of the `ShowStatus=error` drop-in (cc Igor).

## Open: old text that looks outdated or unconfirmed

- Seekwave PRs: the old note says "follow review".
  - Local refs show both merged, `extensions` pins armbian/drivers, and no firmware override is left.
- "Armbian: mesa >= 25.2 for the host" was pending; `kodi-gbm` now pins Mesa from trixie-backports. Other images: unknown.
- "Rebuild the kernel package / CI build of kodi-rockchip-deb 90rkmpp" (media note) was pending; images came later.
- The "Next" list in [media](media.md) is as of 2026-12-12.
- Worktree `u-boot-vendor-rk-v5` is gone; branch `vendor-rk-v5` is still there.
- Board extras `/root/panthor-src`, `/root/panthor-fix`, `/root/swt6621s-conf-old/` were obsolete; not checked.
- Android's microSD read errors stay unexplained.

## Decisions still in force

- Panthor (not kbase) for the G310.
- eMMC variant DTBs dropped (2026-12-15).
- Kodi images: `REVISION=<yy.mm.dd> VENDOR=Armbian-Kodi` on the command line; Kodi language stays English.
- Only `pwr-red` is populated: the other two LED nodes stay `disabled`.

## Links

- [`log.md`](log.md): history, with test results, root causes, hashes and backup branches.
- [`factory.md`](factory.md): dumps, eMMC layout, identity, factory boot chain, Android DT, vendor files.
- [`schematics.md`](schematics.md): reference schematic (SARADC strap, MaskROM pads, power, peripherals).
- [`media.md`](media.md): HDMI 4K cap, MPP SoC detection, playback checks, CEC.
- [U7](../../u-boot/rk3539-meko-r35-kwiboo.md): U-Boot board for Kwiboo.
- [Booting from USB via the factory U-Boot](rk3539-meko-r35-uboot-usb-boot.txt) (units still on factory firmware).
- Mails to Mike: 12-13 (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-13.txt`), 12-15 (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15.txt`),
  HS200 (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-hs200.txt`),
  desktop (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-desktop.txt`),
  configng (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-desktop-2-configng.txt`),
  Chrome (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-22-chrome.txt`),
  wizard (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2027-01-01-wizard.txt`).
