---
id: K14
title: "pmdomain/rockchip: dev_err_probe() on probe errors"
status: needs port
next: "user decides: drop it, mainline has an equivalent"
todo: decide
branch: none
updated: 2027-01-01
---

# K14: pmdomain/rockchip dev_err_probe()

- Mainline has an equivalent since 2026-12 (see the log).
- No branch on plain upstream: it exists only on [KA1](armbian-tree-rockchip64-7.2.md).
- Conflicts in `pm-domains.c`: the original sat on top of a revert of Bozeman's pmdomain patch.
- The pick is in the commented-out `#K14` row of `topics.tsv`.
- Former branch: `mainline/pmdomain-rockchip-dev-err-probe`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: mainline has Arun Iyengar's equivalent
  - `c1ba82fb6a96d` use dev_err_probe() in the probe path; `8c485573640e4` report domain errors where they happen
