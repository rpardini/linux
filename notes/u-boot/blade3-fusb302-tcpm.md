---
id: U2
title: "U-Boot tcpm/fusb302: drain RX FIFO, delay BC_LVL; Blade 3 sink-only USB-C1"
status: needs port
next: port onto v2026.10
branch: none
updated: 2026-11-07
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
