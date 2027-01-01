---
id: UA6
title: "Mainline U-Boot on the Radxa NIO-12L (Genio 1200) in Armbian"
status: armbian-only
next: "bump Genio from v2027.01-rc2 to rc5 or the final release, build, then ask before flashing"
updated: 2027-01-01
---

# UA6: mainline U-Boot on the Radxa NIO-12L (MT8395)

Mainline U-Boot replaces the vendor one (MediaTek aiot 2022.10) as BL33. TF-A, OP-TEE, libdram/libbase and the FIP packaging stay vendor.

## Resume here

- In Armbian: [armbian/build#11265](https://github.com/armbian/build/pull/11265) (merged 2026-12-17), OP-TEE in [#11297](https://github.com/armbian/build/pull/11297) (merged 2026-11-11).
  - Default for `BRANCH=edge`; `GENIO_MAINLINE_UBOOT=no` gives the vendor one.
- `genio.conf` is on v2027.01-rc2; the Rockchip boards moved to rc5 in 2026-12.
  - The 14 patches apply to rc5 (checked 2027-01-01 in memory; not built, overlays not checked).
- On the board: everything in the table below worked on 2026-11-08, with rc1. No board test of rc2 is recorded.

| Feature | State (2026-11-08) |
|---|---|
| Boot to Linux from UFS, SD | OK; SD at HS 50 MHz (no MT6360 driver, so no UHS) |
| RAM size | OK, 16 GiB from the TF-A boot argument; kernel DT fixed up |
| Env | OK, UFS LUN1 (`scsi 1:0`) offset 0x0 |
| Ethernet | OK: DHCP, ping, wget (HTTP), MAC passed to Linux |
| `serial#`, `ethaddr` | OK, from the UFS serial; MAC `12:f3:ae:d1:ac:1e` |
| USB-C gadget (UMS) | OK: `ums 0 scsi 2` (4 KiB sectors), `ums 0 usb 0` |
| USB-A | OK, cold and warm boot |
| OP-TEE 3.19 | OK, see [optee.md](optee.md) |
| LEDs, preboot blink | built, not checked |
| `write_uboot_platform` on the board | built, **untested**: all updates used `cat fip.img > /dev/sda` |

## Safety

- **The NIO-12L (`root@192.168.66.83`) is a node of a production k8s cluster since 2026-11-16: read-only checks only.**
  - Flashing, `dpkg -i`, reboots and any other write need the user's OK. The deploy commands in [reference.md](reference.md) are older than this rule.
- `/dev/sda` is the boot LUN (UFS LUN0): a bad `fip.img` there means no boot. Always `cmp` after writing.
- Don't enable `mmc0` in the DT: it shares supplies with UFS, and probing it kills UFS.

## Decisions (user)

- `GENIO_MAINLINE_UBOOT=yes` switches to mainline; the family default stays vendor, and the board makes `edge` mainline.
- Env shares the place of the Collabora/vendor builds, because mainline has no offset for SCSI env.
- The VPPSYS0 "failed to get subsys clk" message is cosmetic: leave it.
- OP-TEE: fixed with `-DNEED_BL32` in `genio.conf`, not with a TF-A patch. Leave it running; no xtest until there's a use case.
- One Armbian commit per patch. Ask before design choices.

## Open

- After the bump: test `write_uboot_platform` (`armbian-install` option 5, or `FORCE_UBOOT_UPDATE=yes dpkg -i`), then `cmp` and reboot.
- Check LEDs, a USB keyboard on USB-A, SD before UFS in the boot order, and PXE/HTTP boot.
- Measure what `PCI_INIT_R` costs in boot time.
- `snps,reset-gpio` isn't handled in Ethernet (nor by the vendor): look there first if the PHY goes missing.
- Not done:
  - PCIe PHY efuse calibration
  - MT6360 driver (SD UHS, USB-C role switch and host)
  - RNG for wget over HTTPS: MT8195 has no TRNG driver in TF-A, see [optee.md](optee.md)
- Cosmetic: the EFI boot manager tries its auto entries first; patch `1001` prints 34 alias lines per kernel boot.
- `pxe-over-http-v0.patch` still has `Co-Authored-By` lines (checked 2027-01-01).
- Upstream candidates: patches 0010-0140. None sent, as far as these notes record.

## Where the work is

- `u-boot`: branch `armbian/genio-nio12l`, 22 commits on v2027.01-rc1, the source of the patches.
  - Its worktree `u-boot-genio-mainline` and the vendor one, `u-boot-genio-vendor`, don't exist anymore.
  - `ARMBIAN:` and `configs: radxa nio-12l` commits ship as overlay files, not patches.
- `armbian-build`: `patch/u-boot/v2027.01/board_radxa-nio-12l/`, `config/sources/families/genio.conf`, `config/boards/radxa-nio-12l.conf`.
- Vendor U-Boot patches, the earlier work: [U6](../genio-mt8195-nio-12l.md).

## Files

- [reference.md](reference.md): Armbian layout, patch list, board facts, build and deploy, index of the boot logs
- [optee.md](optee.md): why OP-TEE didn't run, the fix, security properties, the RNG problem
- [log.md](log.md): history
- `*.txt`: boot logs of 2026-11-07/08
