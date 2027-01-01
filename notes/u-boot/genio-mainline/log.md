# UA6: log

## 2026-11-07

- Started: NIO-12L from vendor to mainline U-Boot, off v2027.01-rc1
- Phase 1 built: boot, RAM size, UFS and SD
  - `mtk_image` UFS support ported; `bl2.img` is byte-identical to the vendor's
- Phase 2 built: `write_uboot_platform` to UFS LUN0, Ethernet, `serial#` and `ethaddr` from the UFS serial

## 2026-11-08

- Phase 2 tested on the board: Ethernet and `serial#`/`ethaddr` OK
- Phase 3: USB-C gadget (UMS) tested OK
  - dual-role MTU3 was built, then dropped: `ssusb0` is gadget-only, `ssusb2` has no ports
- Phase 4: USB-A works through PCIe, cold and warm boot
  - needed: bulk clocks, a minimal PCIe PHY driver, a bigger MMIO map (the windows start at 0x20000000), clearing the IOMMU bits Linux leaves behind
- Armbian history reworked: one commit per patch, in `board_radxa-nio-12l/`
  - backups in armbian-build: `extensions-backup-pre-rework`, `extensions-backup-pre-bodies`
  - backup in u-boot: `armbian/genio-nio12l-backup-pre-trailers`
- OP-TEE runs (11th boot); on the board then: `Pd8b4-H8c4e`

## 2026-11-11

- Armbian PR #11297 (OP-TEE) merged

## 2026-11-16

- The board joined a production k8s cluster: read-only without the user's OK

## 2026-11-18

- `genio.conf` bumped to v2027.01-rc2

## 2026-12-17

- Armbian PR #11265 (switch to mainline U-Boot) merged

## 2027-01-01

- Notes converted and checked against armbian-build and GitHub
  - all 14 patches apply to v2027.01-rc2 and rc5
