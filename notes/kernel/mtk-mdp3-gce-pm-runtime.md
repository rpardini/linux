---
id: K29
title: "mtk-mdp3: pm_runtime for GCE power control (the MDP3 hang fix)"
status: wip
next: "user decides: ping or resend upstream"
todo: decide
updated: 2026-11-14
---

# K29: mtk-mdp3 pm_runtime for GCE power control

## Resume here

- **Fixes the MDP3 hang**, confirmed on the NIO-12L (2026-11-12).
  - Of Jason-JH Lin's v2 series, 1/3 (mailbox drops pm_runtime from send, v6.18) and 2/3 (drm) merged. 3/3 never did.
  - So since v6.18 MDP3 sends to an autosuspended GCE1, and the job never completes.
- The branch has 3/3 on v7.3, from Collabora's carry `604b6c37dba8`, amended as "v3" after the Armbian PR review:
  - the GCE PM refs of all pipes are taken before the first send, and dropped for unsent packets
  - Angelo's R-b is dropped
- Carried in Armbian genio-7.3 as 3200, and in LE Mediatek.
- Open: the worktree `kernel-K29` doesn't exist any more (2027-01-01). The branch does.

## Links

- Original patch: https://lore.kernel.org/r/20250829091727.3745415-4-jason-jh.lin@mediatek.com
- Part of the MediaTek vdec / Kodi work: [notes](../media/le-media-kodi-vdec/README.md)

## Log

### 2026-11-13

- Status note sent to Nicolas Dufresne

### 2026-11-14

- Amended as "v3" from the Armbian PR review
  - backup: `mainline/mtk-mdp3-gce-pm-runtime-backup-pre-v3`
