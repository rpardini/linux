---
id: K14
title: "pmdomain/rockchip: dev_err_probe() on probe errors"
status: needs port
next: port onto v7.3
branch: none
updated: 2026-11-07
---

# K14: pmdomain/rockchip dev_err_probe()

- No branch on plain upstream: it exists only on [KA1](armbian-tree-rockchip64-7.2.md).
- Conflicts in `pm-domains.c`: the original sat on top of a revert of Bozeman's pmdomain patch.
- The pick is in the commented-out `#K14` row of `topics.tsv`.
- Former branch: `mainline/pmdomain-rockchip-dev-err-probe`
