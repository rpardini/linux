---
id: K28
title: "vb2 dma-contig: cache maintenance in begin/end_cpu_access (chewitt)"
status: wip
next: "open: no next step recorded (chewitt's patch, not on lore as of 2026-11-13)"
todo: watch
updated: 2026-11-13
---

# K28: vb2 dma-contig cache maintenance for non-coherent buffers

## Resume here

- Real cache maintenance in dma-buf `begin/end_cpu_access` for non-coherent buffers. The patch is chewitt's.
- Needed by chewitt's FFmpeg cached CAPTURE buffers: without it, `hwdownload` reads stale cache lines.
  - VP8 conformance: 20/61 without it, 59/61 with the hints off.
- The branch is LibreELEC's `amlogic-0116`, applied on v7.3.
- Carried in Armbian genio edge (3202) and LE Mediatek. LE master also has it as `amlogic-0174`.
- Open: the worktree `kernel-vb2-dc-cache` doesn't exist any more (2027-01-01). The branch does.

## Links

- Part of the MediaTek vdec / Kodi work: [notes](../media/le-media-kodi-vdec/README.md)
