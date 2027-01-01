---
id: K17
title: "drm/rockchip vop2: arm POST_BUF_EMPTY irq after modeset"
status: wip
next: test, then send
updated: 2027-01-01
---

# K17: vop2 POST_BUF_EMPTY irq after modeset

- One patch on v7.3, taken from [KA1](armbian-tree-rockchip64-7.2.md). Not sent.
- **Not in Armbian.**

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: still applies, no equivalent found
  - Arun Iyengar had "Report POST_BUF_EMPTY at most once per frame" in a v2, not in v3: https://lore.kernel.org/r/20261112-vop2-fixes-v2-6-8218c1cf8ac8@gmail.com
