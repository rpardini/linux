---
id: K13
title: "RK3528 TSADC: binding, thermal driver, dtsi, E24C enable"
status: needs port
next: port onto v7.3, then b4 prep
branch: none
updated: 2026-11-07
---

# K13: RK3528 TSADC

- No branch on plain upstream: it exists only on [KA1](armbian-tree-rockchip64-7.2.md).
- Patch 2/4 conflicts in `rockchip_thermal.c`. The binding applies.
- The picks are in the commented-out `#K13` row of `topics.tsv`.
- Former branch: `mainline/rk3528-tsadc`
