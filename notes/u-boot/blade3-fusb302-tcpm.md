---
id: U2
title: "U-Boot tcpm/fusb302: drain RX FIFO, delay BC_LVL; Blade 3 sink-only USB-C1"
status: needs port
next: port the 2 conflicting patches to U-Boot main; compare with Andres Cera's fusb302 series
branch: none
updated: 2027-01-01
---

# U2: tcpm/fusb302 fixes for the Blade 3

## Resume here

- Includes Sebastian Reichel's tcpm fixes.
- No branch on plain upstream: it exists only on [UA1](armbian-tree-blade3-edge-usbpd.md).
  - `rk3588-mixtile-blade3-u-boot.dtsi` is not in v2026.10.
  - The picks are in the commented-out `#U2` row of `topics.tsv`.
- Armbian: `u-boot/v2026.10/board_mixtile-blade3/020-*`.
- Kernel counterpart: [K16](../kernel/fusb302-drain-rx-fifo.md).

## Links

- Reports: [USB-PD power input](BLADE3-USBPD-REPORT.md), [text for the submission](Blade3-usbpd-powering-submit.md)
- Former branch: `mainline/blade3-fusb302-tcpm`

## Log

### 2027-01-01

- Checked against U-Boot main af98660d596 (2026-12-24) and lore: 5 of 7 patches apply
  - conflicts: the RX FIFO patch (`fusb302.c`) and the Blade 3 dtsi, which isn't upstream
  - overlap: Andres Cera's v2, 2026-12-17: https://lore.kernel.org/r/BL0PR07MB413206C1068639A39E04A856FB5D2@BL0PR07MB4132.namprd07.prod.outlook.com
