---
id: K15
title: "Radxa E24C mainline DT: USB, EEPROM MACs"
status: needs port
next: port to current mainline; the base E24C DT has to go in first
branch: none
updated: 2027-01-01
---

# K15: Radxa E24C mainline DT

- No branch on plain upstream: it exists only on [KA1](armbian-tree-rockchip64-7.2.md) and [KA2](armbian-tree-rockchip64-7.2-e24c.md).
- `rk3528-radxa-e24c.dts` is not in v7.3.
- The picks are in the commented-out `#K15` row of `topics.tsv`.
- Vendor-kernel twin: [RK11](rk61-radxa-e24c-fixes.md) (landed).
- Former branch: `mainline/radxa-e24c-mainline-dt`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: `rk3528-radxa-e24c.dts` is still not in mainline, and nothing new was posted
  - base series: Jonas Karlman, 2025-07-27, https://lore.kernel.org/r/20250727144409.327740-4-jonas@kwiboo.se
