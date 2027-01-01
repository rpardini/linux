---
id: K32
title: "clk core: send POST_RATE_CHANGE whenever PRE_RATE_CHANGE was sent"
status: wip
next: run clk KUnit and add a test for the unchanged-rate case, then b4 prep
updated: 2026-11-20
---

# K32: clk core, POST_RATE_CHANGE after every PRE_RATE_CHANGE

## Resume here

- Bug: PRE goes out on the predicted rate, but POST only if the read-back rate changed.
  - On RK3588 the CRU's assigned AUPLL rate (786432000) rounds to the current 786431991.
  - So the spdif2/spdif5 frac notifiers remux to the gated frac divider and never back.
  - Result: DP audio over S/PDIF gets no DMA (EIO). Found on the Meko ([K30](rk3588-meko-r58x-pro/README.md)).
- The branch is v7.4-rc3 plus one commit, not sent.
- Tested on the Meko: DP0/DP1 audio works, and PRE/POST are paired at boot.
- Armbian: `rk35xx-1247-clk-send-post-rate-change-when-pre-was-sent`.
- To: linux-clk (Stephen Boyd, Michael Turquette). Cc: linux-rockchip.
- Open: the worktree `kernel-clk-post-rate-change` doesn't exist any more (2027-01-01). The branch does.

## Links

- [K30 DP audio](rk3588-meko-r58x-pro/dp-audio.md): how it was found
