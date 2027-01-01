---
id: K13
title: "RK3528 TSADC: binding, thermal driver, dtsi, E24C enable"
status: needs port
next: port the thermal driver patch to current mainline, then b4 prep
branch: none
updated: 2027-01-01
---

# K13: RK3528 TSADC

- No branch on plain upstream: it exists only on [KA1](armbian-tree-rockchip64-7.2.md).
- Patch 2/4 conflicts in `rockchip_thermal.c`. The binding applies.
- The picks are in the commented-out `#K13` row of `topics.tsv`.
- Former branch: `mainline/rk3528-tsadc`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: no RK3528 TSADC series posted
  - binding and dtsi patches apply; the driver patch conflicts in `rockchip_thermal.c`
  - the E24C patch needs `rk3528-radxa-e24c.dts`, still not in mainline (K15)
