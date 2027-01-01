---
id: U3
title: "U-Boot: PXE/extlinux over HTTP(S) + docs"
status: wip
next: port to U-Boot main, then make a b4 prep branch
updated: 2027-01-01
---

# U3: PXE/extlinux over HTTP(S)

- Three patches on v2026.10, not sent.
- Armbian: `u-boot/v2026.{07,10}/pxe-over-http-v0.patch`.
- UA2 is the Armbian context tree, `armbian-tree/pxe-http-boot` (has DEBUG). It has no note of its own.

## Log

### 2027-01-01

- Checked against U-Boot main af98660d596 (2026-12-24) and lore: 2 of 3 patches apply, no similar series found
  - the bootstd one conflicts in `boot/bootmeth_pxe.c`
