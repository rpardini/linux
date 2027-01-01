---
id: K20
title: "Sunvell T95Z Plus: DT, IR pull-up, blue remote keytable"
status: needs port
next: port to current mainline
branch: none
updated: 2027-01-01
---

# K20: Sunvell T95Z Plus

- No branch on plain upstream: it exists only on [KA5](armbian-tree-meson64-7.2-t95z.md).
- `meson-gxm-t95z-plus.dts` is not in v7.3.
- The picks are in the commented-out `#K20` row of `topics.tsv`.
- Former branch: `mainline/t95z-plus`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: nothing posted, `meson-gxm-t95z-plus.dts` still not in mainline
  - the keytable patch also conflicts, in `keymaps/Makefile` and `rc-map.h`
