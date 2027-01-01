---
id: K26
title: "mtk-vcodec stateless: guard the empty capture queue"
status: wip
next: check if the Collabora patch is upstream-bound
updated: 2026-11-13
---

# K26: mtk-vcodec stateless, empty capture queue guard

## Resume here

- Guards `mtk_vdec_stateless_cap_to_disp`, which oopses on NULL upstream.
- **Hit for real:** the kernel panicked on FFmpeg AV1 SVC vectors (2026-11-12).
- Pick of Collabora `29c8b5f5bf593` onto v7.3, from `kernel-collabora-mediatek` `wip/mtk/mtk-staging`.
- Carried in Armbian genio edge (3201, media PR commit on `extensions`) and in LE Mediatek.

## Links

- Part of the MediaTek vdec / Kodi work: [notes](../media/le-media-kodi-vdec/README.md)
