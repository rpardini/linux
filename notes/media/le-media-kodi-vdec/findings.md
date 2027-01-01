# Reference: pipeline, FFmpeg, Kodi, Mesa, GStreamer, audio, MDP3
<!-- notes: excerpt of old text -->

Cut out of the old main note; dated findings, not re-checked since.
Full text: `git show 6eb0c68:notes/media/le-media-kodi-vdec.md` (plan: `...-plan.md`). Current state: [README.md](README.md).

## How it connects

```
SCP firmware (mediatek/mt8195/scp.img) ─┐
mtk-vcodec-dec (stateless, LAT+core) ───┴→ CAPTURE MM21 (8-bit) / MT2110T|R (10-bit), 2 non-contiguous planes
  └→ FFmpeg v4l2request hwaccel (hwcontext_v4l2request: DRM PRIME, 2 objects, MTK modifier)
       ├→ Kodi EGL path: eglCreateImage(NV12 + DRM_FORMAT_MOD_MTK_16L_32S_TILE) → panfrost compute detile → GLES (external OES)
       └→ Kodi DirectToPlane: MDP3 m2m (vf_scale_v4l2m2m; GCE1 mailbox; needs K29) MM21 → UYVY/YUYV at dest size → KMS plane (LINEAR only, no scaling)
Packaging: kodi-rockchip-deb (Docker; v4l2requests flavor; container run via nerdctl on the board) → later LibreELEC project Mediatek/Genio
```


### FFmpeg fixes and findings (branch `armsoc-9.0.2-mediatek`)

Commits on top of chewitt `armsoc-9.0.2` (`ad8c2e36ee`):
1. hwcontext MM21/MT2110 formats, with libdrm fallback defines
2. `vf_scale_v4l2m2m`, with libdrm fallback
3. deinterlace rejects non-linear modifiers (reworked; 2-object NV12M still works)
4. `scale_v4l2m2m`: 12 capture buffers, atomic queued count, wait for returned buffers (ENOBUFS), POLLERR/timeout split, NOPTS guard, `capture_buffers` and `timeout` options
5. MM21 CPU detile on `hwdownload`

- **libdrm**: Debian trixie's 2.4.124 `drm_fourcc.h` has no MTK modifiers (not even in backports), which silently compiled out every `#if defined(DRM_FORMAT_MOD_MTK_16L_32S_TILE)` block. The result was "Failed to select a CAPTURE format" and a software fallback. Fixed with `#ifndef` fallbacks; Kodi does the same in `utils/DRMHelpers.h`.
- **Stale cache readback (K28)**: chewitt's "use cached CAPTURE buffers when supported" allocates `V4L2_MEMORY_FLAG_NON_COHERENT` and queues with `NO_CACHE_CLEAN|NO_CACHE_INVALIDATE`. Mainline `vb2_dc_dmabuf_ops_begin_cpu_access` is a stub, so `hwdownload` reads stale lines once buffers are reused: the first ~12 frames are fine, then they go wrong. LE fixes it only for Amlogic (`amlogic-0116`). VP8 went from 20/61 to 59/61 with the hints off. The display path isn't affected.
- **VP8 1425/1436**: the MTK VP8 driver only takes the 3 ref timestamps, `flags>>1` and the bitstream (the firmware parses the header). So the difference is in the refs or buffer contents FFmpeg submits. 1425 diverges at frame 4, 1436 at frame 1. Next: dump the per-frame controls from FFmpeg and GStreamer and diff them.
- **AV1 (don't run FFmpeg AV1 conformance casually)**:
  - SVC `L1T2`/`L2T1`/`L2T2` → IOMMU faults → **kernel panic** (2026-11-12 ~14:55 UTC, before K26): NULL deref at 0x60, `vb2_buffer_done` ← `mtk_vdec_stateless_cap_to_disp` ← `vdec_av1_slice_core_decode`
  - After that: `nonuniformtiling` (50 faults), `tile-rows-3-tile-cols-3` (50), `sizeup` (10), `only-tile-*-power-of-2` (1 each)
  - GStreamer passes all of them. The theme is tiles and SVC (tile group entries / tile_info / operating point). With K26 these should now fail without a panic (untested).
  - Next: diff the FFmpeg and GStreamer AV1 controls on `nonuniformtiling`.


### 10-bit: MT2110 CPU detile to P010 (2026-11-12 ~23:00)

- **FFmpeg** `c45b2cfba5` "avutil/hwcontext_v4l2request: Detile MediaTek MT2110T/R to P010 on hwdownload".
  - Layout (from GStreamer `video-format.c` `unpack_MT2110T/R`): the MM21 tile grid (16x32 luma = 640 B, 16x16 chroma = 320 B, tiles linear, `x_tiles = bytesperline/16`). Partitions of 4 rows × 16 px = 80 B: 16 B of low 2 bits, then 64 B of high 8 bits. T: low bits at byte `x`, shift `2*row`; R: byte `row*4 + x/4`, shift `2*(x%4)`.
  - Bit-exact against FFmpeg software (P010 framemd5): generated HEVC Main10 150/150, Jellyfin HEVC 10-bit 300/300, AV1 10-bit 300/300.
  - Speed on the NIO, 4K60 10-bit: HEVC 104 fps with detile (132 without), AV1 97 fps (96).
- **Kodi** `552f13298c` "DVDVideoCodecDRMPRIME: Detile MediaTek 10-bit frames into P010 DMA buffers": `DownloadToDMA()` takes a P010 `CVideoBufferDMA` from the software pool, `Export`s it into an AVFrame, runs `av_hwframe_transfer_data`, then moves it into `m_pFrame` so `SetPictureParams` takes the DMA path. GLES imports P010 directly; the plane path hands it to GLES (plane rejects P010). The software reopen remains as fallback.
  - First build bug: `av_frame_copy_props()` copied the hw frame's `opaque` over our DMA buffer → `videoBuffer:nullptr` on every frame. Fixed by resetting `opaque` after the copy.
- Packaging: kodi-rockchip-deb `fac74f5`, LibreELEC `483bb4a5c3` (FFmpeg and Kodi patches regenerated; Kodi patches apply on `22.0rc2-Piers`).
- **Kodi matrix with the detile** (both paths): `jf-hevc10-2160-40M` 60/60, `jf-hevc-hdr10-2160-40M` 60/60, `jf-dv81-2160` 60/60, `hevc10-1080` (30 fps) 31/60, `jf-av1-10-2160-40M` 44/60. 0 IOMMU faults, no fallbacks.
  - AV1 4K10 at 44/60 although hw+detile benchmarks at ~97 fps: to look at (Kodi-side copy/sync? AV1 hw decode alone is 96 fps, so little headroom).
- **Audio device**: Kodi enumerates only `@` and `sysdefault:CARD=sofmt8395evk` for this card, and `ValidateOutputDevices` sometimes rewrote `plughw:…,DEV=5` to `sysdefault` (PCM 0, not HDMI). Test setup now mounts `kodi-home/asound.conf` (board `/root/vdec/asound.conf`) as `/etc/asound.conf` (`pcm.!default` = plug → `hw:CARD=sofmt8395evk,DEV=5`), and the seed uses `ALSA:default`.
- Screenshots: `real-jf-hevc10-2160-plane-hwdetile-processinfo.png`, `real-jf-av1-10-2160-egl-hwdetile-processinfo.png`.

### Step 5 (2026-11-12/13): conformance with the detile, AV1 tiles, K27

- **Conformance with 10-bit checkable** (`board-ffmpeg-md5.py` downloads `p010le` for 10-bit; `results/k5-*`): AV1 137 → **201/242**, HEVC 132 → **142/147**, VP9 unchanged 204/305 (profile 0 only), Chromium 10-bit AV1 10/23 before the tile fix.
- **AV1 tile bug (FFmpeg)**: `v4l2_request_av1.c` filled `mi_col_starts`/`mi_row_starts` with CBS superblock starts (only the last entry was in MI units). V4L2 wants MI (4x4) units, and the MTK driver derives tile sizes from consecutive starts (`vdec_av1_slice_setup_tile`, `sb_boundary_x_m1`), so every multi-tile frame faulted. Fixed: shift by 4 (or 5 for 128x128 SB). FFmpeg `3a0857fba5`.
  - Chromium 8-bit AV1 6 → **10/13**, Chromium 10-bit 10 → **22/23** (= GStreamer) (`results/k6-*`). Left: `av1-1-b8-03-sizeup` (still IOMMU-faults) and the film-grain vectors.
- **Dufresne's comment on the PR** ("For 10bit, you can point your AI to gstreamer code… The mapping in MDP3 is indeed missing… It is supported though, maybe this can be extracted from vendor TV stacks"):
  - The CPU detile is a port of his GStreamer unpack code; the FFmpeg commit now credits him (`1ed4b233dc`).
  - **K27 tried**: mainline MDP3 already has `MDP_COLOR_420_BLK_10_V/_H` + RDMA 10-bit; added MT2110T/R entries (`037c58f9c881`, Armbian `3203`, armbian-build `310898a8c`), plus a `scale_v4l2m2m` NV15+MTK-10-bit mapping (FFmpeg, not committed; saved at scratchpad `ffmpeg-mt2110-mdp3-filter.diff`).
  - Result: MDP3 lists `MT2T`, but conversion triggers **`mtk-scp: SCP watchdog timeout`** (`mdp_vpu_sendmsg` → `scp_ipi_send failed -5`), ~1 fps, and the decoder briefly times out on the same SCP. The SCP recovered by itself (8-bit decode and MM21→UYVY fine afterwards); no reboot needed.
  - The ChromeOS SCP fw (`cherry_scp_v2.0.23042`; linux-firmware `f41d890a` "support 10bit mode" by Yunfei Dong, 2023) has 10-bit strings only on the decoder side (`MM21_10bit tile/raster mode` next to `Unsupported capture fourcc`); its MDP code shows only alignment checks.
  - Vendor TV kernel sources aren't public in a useful form. Looking at the Genio AIoT SCP fw (Ubuntu `linux-firmware-mediatek-aiot`, `scp.img v14454.8.0`) and the Genio BSP kernel's mdp3 (gitlab `mediatek/aiot/bsp/linux`), under `le-media-kodi-vdec/vendor/`.
  - Kodi is unaffected: it detiles 10-bit on the CPU before any MDP3 conversion. The FFmpeg mapping was reverted on the board.
  - **Vendor check (2026-11-13; files in `le-media-kodi-vdec/vendor/`)**:
    - Ubuntu `linux-firmware-mediatek-aiot` 2-0ubuntu1 (newest on Launchpad) mt8195 `scp.img` = `cherry_scp_v2.0.11877 / 14454.8.0 (2022-01-24)`: **older** than linux-firmware's `cherry_scp_v2.0.23042 (2023-11-21)`, same MDP strings, no 10-bit MDP. No alternative SCP fw there.
    - Genio BSP kernel `gitlab.com/mediatek/aiot/bsp/linux` `mtk-v6.6` (newest): **MDP3 frame setup runs on the AP** (`mdp_alg_*.c`/`mdp_tile_*.c`, ~13k lines, `.mdp_alg_plat = MDP_ALG_MT8195`), not in the SCP. Its RDMA algorithm handles 10-bit block input (`mdp_alg_rdma.c`: `blk_10bit = MDP_COLOR_IS_10BIT_PACKED`, `blk_tile = MDP_COLOR_IS_10BIT_TILE`). It still has **no MT2110 V4L2 mapping** (only MT21C/MM21). Stride/plane-size code matches mainline.
    - `mtk-v5.15-dev` and 4 mtk-v6.6 headers weren't fetched (GitLab HTTP 429; retry later).
    - **Conclusion**: the hardware supports 10-bit block input, as Dufresne says, but the mainline SCP-firmware MDP path doesn't. K27 would mean porting the BSP's AP-side MDP algorithm (big, unlikely upstreamable) or getting MediaTek to update the SCP fw. **Parked**; the CPU detile covers 10-bit (4K60 HEVC at full rate). Armbian `3203` reverted (armbian-build `9259e765f`); branch `mainline/mtk-mdp3-mt2110` kept for reference. **The NIO still runs kernel build #4 with 3203**: harmless for our stack (nothing feeds 10-bit to MDP3), replace it at the next kernel install.


### Audio (2026-11-12)

- **Root cause of "no sink"**: no sound card. The SOF DSP (`sof-audio-of-mt8195 10803000.dsp`) failed with `SOF firmware and/or topology file not found` (`mediatek/sof/sof-mt8195.ri`, `mediatek/sof-tplg/sof-mt8195.tplg`). The machine driver `mt8195_mt6359` then never registered the card.
- **Fix on the board**: copied `sof-mt8195.{ri,ldc}` and `sof-mt8195.tplg` from the linux-firmware clone into `/usr/lib/firmware/mediatek/` and rebooted. The card is now `sof-mt8395-evk` (`sofmt8395evk`).
- **HDMI = `hw:0,5`** (`DL10 Playback`), from LibreELEC's UCM `projects/Mediatek/filesystem/usr/share/alsa/ucm2/MediaTek/sof-mt8395-evk/`. It needs mixer routes that nothing sets on CaptainOS (no UCM there, and the Kodi image's alsa-ucm-conf has `mt8395-evk` but not `sof-mt8395-evk`):
  - `HDMI_OUT_MUX`=1, `ETDM_OUT3_Clock_Source`=a1sys_a2sys, `O176 I070 Switch`=on, `O177 I071 Switch`=on
  - set with `amixer`. alsa-utils is now installed on the NIO host (user OK) and the state is saved with `alsactl store` (`/var/lib/alsa/asound.state`, restored at boot by `alsa-restore`).
  - `speaker-test -D hw:0,5 -c2` runs at the right rate.
- **Kodi**: `default`/`sysdefault` is PCM 0 (DL2), not HDMI, and `@:CARD=…,DEV=5` expands to `front:…`, which doesn't exist. The seed now sets `audiooutput.audiodevice` = `ALSA:plughw:CARD=sofmt8395evk,DEV=5` and `audiooutput.channels` = 1 (2.0). During BBB (AAC 5.1 downmixed) the PCM is `RUNNING` at S24_LE, 2 channels, 48 kHz.
- **LibreELEC has all the firmware**: `projects/Mediatek/config/kernel-firmware.dat` contains `mediatek/*` (copied recursively), and LE's linux-firmware `20261019` has `mediatek/mt8195/scp.img`, `mediatek/sof/sof-mt8195.ri` and `mediatek/sof-tplg/sof-mt8195.tplg`. The branch also ships the UCM (`sof-mt8395-evk`, matching the card name).
- **Armbian/CaptainOS**: needs the SOF firmware (and `scp.img`) packaged, plus UCM `sof-mt8395-evk` (or alsa-ucm-conf upstream) and alsa-utils/UCM to apply the boot sequence.

### MDP3 hang: root cause K29 (fixed)

- **Symptom**: any MDP3 m2m job (FFmpeg `scale_v4l2m2m`, even plain `v4l2-ctl` NV12→YUYV on a fresh boot) never completes.
  - The task goes to D state in `v4l2_m2m_cancel_job` (STREAMOFF/release). Nothing is logged by MDP3, SCP or CMDQ.
  - Afterwards MDP3 stays wedged. `systemctl reboot` stalls on the D-state task.
  - A forced warm reset once hung in `kernel_init`/`async_synchronize_full` (MT6360 IRQ storm). Only a long power-off recovers.
  - Reading debugfs `clk_summary`/`pm_genpd_summary` while it's hung stalled the board until the watchdog reset it. **Don't.**
- **Cause**: Jason-JH Lin's "Add pm_runtime support for GCE power control" v2 (`20250829091727.3745415-{2,3,4}-jason-jh.lin@mediatek.com`, reviewed by AngeloGioacchino) was merged only in part:
  - 1/3 `3f39f5652037`: the mailbox no longer powers the GCE in `cmdq_mbox_send_data`; went into v6.18-rc1
  - 2/3 `afcfb6c8474d`: drm; went in via drm-fixes
  - **3/3 mtk-mdp3: never merged, still missing in master**
  - So MDP3 sends to GCE1, which only MDP3 uses and which has autosuspended. The packet never runs and the callback never comes.
  - The DT, SCP and firmware are identical to Cherry and the vendor tree, so they're not the cause.
- **Fix**: 3/3 = K29 (`mainline/mtk-mdp3-gce-pm-runtime`; Armbian `3200`, b4 dump `-P 3`).
- **Confirmed on the board** (2026-11-12 15:20 UTC, build #3):
  1. `v4l2-ctl` 30/30 frames
  2. GStreamer `v4l2slvp9dec ! v4l2convert ! YUY2`: 1080p stream to EOS in 2.1 s
  3. FFmpeg → `scale_v4l2m2m` `uyvy` / `uyvy:w=1280:h=720` / `nv12`: 217/217 frames at 205–215 fps
  - No IOMMU faults.
- **Upstream**: ping or resend 3/3 with `Fixes: 3f39f5652037`. The user decides; nothing goes to lists without an OK.
- The vendor (Genio) instead moved MT8195 MDP3 config into the kernel (no SCP), and carries many `GENIO:` MDP3 fixes (e.g. "adjust MUTEX clock enable timing"). Not needed for this hang.
- The FFmpeg capture-buffer accounting fix is still right for Kodi (it holds frames), but it wasn't this bug.


## Findings (reference)

### Kernel (kernel-torvalds/master ~ v7.4-rc2+)
- **vcodec on 7.3:**
  - v7.3 already has every relevant fix: `1b78aae6313f4` manual request completion and `3e92d7e493508` VP9 422/444 both landed in v7.0.
  - v7.3..master adds only `ceb6e96122e10` (workqueue on remove) and `ff3308afa9c9d` (mdp3 ref leak).
- **Codecs on MT8195 (LAT+core):**
  - H.264/HEVC/VP9/AV1 use LAT, VP8 uses core. The actual list comes from the SCP capability bits (`mtk_vcodec_dec_drv.c` ~L263).
  - Max levels: H.264 6.0, HEVC 5.2 Main10, VP9 5.2 Profile 2.
  - CAPTURE formats: MM21, plus MT2110T/R when the SPS is 10-bit (L543-556, L837-848). Two planes; `queue_setup` rejects a mismatch (`mtk_vcodec_dec.c` L768-787).
  - No `MIN_BUFFERS_FOR_CAPTURE` on stateless, and `allow_cache_hints=1`.
  - No validation of userspace refs/tiles, hence the IOMMU faults on bad input.
  - IOMMU larb21 ports 0/2 = `VDEC_MC_EXT`/`VDEC_PP_EXT` (decoder core); MDP RDMA is larb4 on iommu_vpp.
- **DRM planes** (`mtk_plane.c`):
  - only LINEAR (L23-26, L63-67)
  - `DRM_PLANE_NO_SCALING` (L250-254, L102-105)
  - OVL (`mtk_disp_ovl.c` L118-139) and ovl_adaptor/MDP-RDMA (`mtk_mdp_rdma.c` L63-75): RGB plus UYVY/YUYV, **no NV12, no MTK modifier**
  - no YUV rotation
- **MDP3** (`mdp_cfg_data.c` L1041-1250):
  - MM21 is input-only. **MT2110T/R appears nowhere**, vendor trees included (K27).
  - Both queues take MMAP and DMABUF.
  - Jobs go via GCE1 (`mboxes = <&gce1 …>`) with no completion timeout.
- **Collabora** (`kernel-collabora-mediatek`):
  - `wip/mtk/mtk-staging`: `29c8b5f5bf593` "guard empty stateless capture queue" (a vendor `GENIO:` commit by Kyrie Wu) → **K26**
  - `34bf231e51d9a`: longer IRQ timeout
  - MDP3 algorithm-in-kernel (`b4a4a915a26d8`…)
  - K29 (`604b6c37dba8`) carried in many branches
- **vb2 dma-contig**: `begin/end_cpu_access` are stubs in v7.3 (→ K28, chewitt's patch; not on lore).

### FFmpeg (bases)
- `ffmpeg-rpardini/rockchip-9.0.2` matches kodi-rockchip-deb's old 22 patches. `ffmpeg-chewitt/armsoc-9.0.2` (`ad8c2e36ee`, the base now) is a superset: cached CAPTURE, crop export, deinterlace stride, NV12M, VC-1, DoVi, Amlogic/RK AFBC.
- **Decode path** (`v4l2_request.c`):
  - `initial_pool_size=1`; the CAPTURE pool grows with `CREATE_BUFS count=1` on demand, up to 32
  - timestamps = capture index + 1 (µs)
  - polls time out after 2 s
- `scale_v4l2m2m` name clash: rpi-ffmpeg also defines it. The design reference is rpi's `vf_deinterlace_v4l2m2m.c` (8 OUTPUT/12 CAPTURE, `activate()`, EAGAIN, drain).

### Kodi (branch `mediatek-piers`, off `kodi-upstream/Piers`; patches also apply on LE's 22.0rc2-Piers)
- drmprime-filter 0001/0002 (same patch-ids as LE and kodi-rockchip-deb), then:
  1. `DRMHelpers: Define the MediaTek modifiers for older libdrm`
  2. `EGLImage: Accept MediaTek 16L32 tiled buffers for dma-buf import` (claims support without the EGL query; probably unnecessary with Mesa ≥ 25, verify on the board)
  3. `DRMPRIMEEGL: Re-import MediaTek tiled buffers instead of caching them` (needed: panfrost detiles once per sampler view; also re-imports on redraws)
  4. `DVDVideoCodecDRMPRIME: Convert tiled frames for direct scanout`: `scale_v4l2m2m=format=uyvy` for **MTK modifiers only**, in DirectToPlane mode, scaled to fit the screen at the display aspect ratio
  5. `DVDVideoCodecDRMPRIME: Fall back to software when a layout cannot be converted` (+ `GetBuffer` via `av_image_get_buffer_size` for 10-bit, `Reopen()` unrefs frames)
  6. `RendererDRMPRIMEGLES: Use the OES path for MediaTek tiled buffers` (no per-plane YUV import for MTK)
- Multi-object dmabuf is already handled upstream (`DRMPRIMEEGL.cpp:84-90`, `EGLImage.cpp:135-149`, `VideoLayerBridgeDRMPRIME::CreateFramebuffer`, `DmaBufIdentity`).
- **To check on the board**:
  - whether the aspect-fit scale matches Kodi's plane dest rect in every view mode (zoom/stretch would break `NO_SCALING`)
  - how many frames Kodi holds vs `capture_buffers=12`

### Mesa
- panfrost advertises `DRM_FORMAT_MOD_MTK_16L_32S_TILE` (`0x0b00000000000001`) for NV12/R8/RG88 as **external-only** (`pan_screen.c` ~L472-488, `PANFROST_EMULATED_MODIFIERS`). Sample via `GL_TEXTURE_EXTERNAL_OES`.
- Detile path:
  - import as fake-linear R8/RG88 (`pan_resource.c` L101-140)
  - on sampler-view creation, `panfrost_mtk_detile_compute` into a linear shadow
  - **once per sampler view**
  - CPU map of MTK resources looks broken; use the GPU only
- No 10-bit MTK in Mesa (no NV15/MT2110).
- Releases: 25.0.0 first; **25.2.0 practical minimum** (stride fix `eb476fd2c60`); 26.3.0 has more fixes. trixie 25.0.7 is too old, trixie-backports 26.1.6 is in our image, LibreELEC has 26.3.0.

### GStreamer (the reference; Nicolas Dufresne)
- **Formats:**
  - `NV12_16L32S` (MM21) since 1.22
  - `MT2110T`/`MT2110R` since 1.24 (unpack in `video-format.c` L7657-7955)
  - `DMA_DRM` mapping since 1.26: MT2110T → NV15 : `0x0b00000000010001`, MT2110R → NV15 : `0x0b00000000020001`
- **MT2110 layout:**
  - 16×32 Y (640 B) / 8×16 UV (320 B) tiles, raster order
  - 80-byte partitions of 4 rows: 16 B of low 2-bit LSBs, then 64 B of high 8 bits
  - T: `lo[x] >> 2r`; R: `lo[r*4 + x/4] >> 2*(x%4)`
  - The high bytes alone give an 8-bit fallback.
- **Elements:**
  - `v4l2codecs` outputs DMA_DRM NV12:MTK
  - `glupload` direct external-OES lets Mesa detile
  - `v4l2convert` (plugins-good) does MM21 → MDP3 (works with K29)

