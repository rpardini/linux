---
id: K27
title: "MDP3: MT2110T/MT2110R (10-bit MediaTek tiled) input on MT8195"
status: parked
next: "nothing planned: 10-bit already works through the CPU detile"
updated: 2026-11-13
---

# K27: MDP3 MT2110T/MT2110R input

## Resume here

- **The SCP firmware (cherry_scp_v2.0.23042) watchdogs on it.** The Armbian patch `3203` was reverted.
  - The NIO-12L runs a kernel without it.
- The patch (`037c58f9c881`) maps MT2110T to `MDP_COLOR_420_BLK_10_V` and MT2110R to `_H`.
  - Mainline already has both formats and `rdma_support_10bit`.
- The Genio AIoT firmware is older. The Genio BSP does the MDP setup on the AP (`mdp_alg_*`, 10-bit capable).
- Open: the worktree `kernel-mdp3-mt2110` doesn't exist any more (2027-01-01). The branch does.

## Links

- Part of the MediaTek vdec / Kodi work: [notes](../media/le-media-kodi-vdec/README.md)
