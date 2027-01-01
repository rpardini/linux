# Test results (2026-11-12/13)
<!-- notes: excerpt of old text -->

Cut out of the old main note: usability assessment, conformance, Kodi runs, real clips, Rockchip baseline. History and later changes are in [log.md](log.md).
Full text: `git show 6eb0c68:notes/media/le-media-kodi-vdec.md` (plan: `...-plan.md`). Current state: [README.md](README.md).

## Usability assessment (2026-11-12): how usable is it for regular Kodi use?

First pass: generated testsrc2 clips (30 fps, no audio). **Updated with real clips (2026-11-12 ~22:15)**: the Jellyfin test videos (60 fps, 3–150 Mbps, SDR/HDR10/DV, 1080p–8K, no audio) and Big Buck Bunny 1080p24 (AAC 5.1). Table in "Real clips" below.

**Works (verified)**
- 8-bit H.264, HEVC, VP9 and AV1, 1080p and 4K: hardware decode, real time, correct picture on both render paths (EGL and DirectToPlane/MDP3). No IOMMU faults, no hangs (MDP3 stable with K29).
- Real libx264 streams (B-frames) are bit-exact since the FFmpeg H.264 fix.
- FFmpeg conformance: H.264 100/135, HEVC 132/147, VP9 204/305. Most failures are features real movies don't use (interlaced/PAFF/MBAFF, Baseline FMO/ASO, Extended SP, VP9 resize vectors).
- 10-bit plays, through the CPU (software fallback).

**Risks for real movies (in order of impact)**
1. **Audio: works since 2026-11-12 ~21:45** (was: no ALSA card at all). See "Audio" below. Not yet heard by a human, since the Blade3's mainline HDMI-RX has no audio capture; the PCM runs at the right rate. Only 2.0 tested so far (multichannel and passthrough not yet).
2. **10-bit: hardware decode + CPU detile to P010 since 2026-11-12 ~23:15** (was: CPU decode). 4K60 HEVC 10-bit, HDR10 and DV 8.1 at 60/60; AV1 10-bit 4K60 at 44/60. Old text: Most 4K/HDR content is 10-bit (HEVC Main10, VP9 Profile 2, much AV1). The hardware decodes it, but neither Mesa/Panfrost nor MDP3 can read the MTK 10-bit tiled output (MT2110; MDP3 = K27; or an MT2110 detile). 1080p 10-bit probably keeps up on the CPU; 4K 10-bit very likely doesn't.
3. **No HDR.** Kodi shows "HDR passthrough: off" and the display has no HDR types, so HDR content would look washed out.
4. **Interlaced content** (TV/DVB recordings, some DVD rips): no hardware deinterlacer, and interlaced H.264 fails conformance (FFmpeg and GStreamer alike).
5. **AV1 tiles/SVC**: the conformance tile vectors still IOMMU-fault the decoder. The 4K libsvtav1 test clip played fine, but some real high-resolution or high-bitrate encodes might hit this.
6. **Not tested**: 23.976 fps and refresh-rate switching (disabled in the tests), seeking, long playback, subtitles, high-bitrate real files, real HDMI-CEC remote use with Kodi.
7. **Minor**: EGL vs. plane colour rendition differs slightly (range/matrix); faint mottling in the grey box on VP9/AV1 4K; display-driver kernel warnings on Kodi start/stop (`vblank wait timed out`, `Runtime PM usage count underflow` on `mdp-rdma`/`ethdr`); about 240 harmless HEVC reference errors after the mid-GOP 10-bit fallback, which also seems to skip ahead.

**Real-clip measurements**:
- **8-bit HW is solid**: AVC 1080p/4K up to **150 Mbps 4K60** and HEVC 8-bit 1080p 10/30 Mbps run at full 60 fps on both paths. BBB 1080p24 plays with 5.1 AAC to HDMI.
- **10-bit through the CPU**: HEVC 10-bit 1080p60 at full rate; 4K60 at about half rate (29–32/60 distinct; HDR10 clip 48–57). DV 8.1 plays as its HDR10 base layer, at half rate too.
- **HDR**: washed out (`HDR passthrough: off`, `tonemap method: off`, display reports no HDR static metadata). That's expected: the Blade3 HDMI-RX is the sink.
- **AV1 10-bit crashed Kodi** (segfault after the failed software reopen: the DRMPRIME software path needs a DR1 decoder, and libdav1d isn't one). Fixed with a VideoPlayer software codec switch (verified: libdav1d, 1080p60 48/60, 4K60 17/60, no crash).
- **8K** (AVC 4320p) isn't supported by the HW (`hwaccel initialisation returned error`); a software slideshow (13/60), no crash.

**Verdict**: for an 8-bit H.264/HEVC/VP9/AV1 library over HDMI it should already be pleasant to use, if audio works. For a 4K HDR library it isn't there yet (10-bit display path, HDR).

**Real-use check done (BBB)**: refresh switching, seeking, long play and audio work; multichannel is unverified (the sink has no audio EDID).

**Next to prove it**: a real-movie test: a 1080p H.264 file with 5.1 audio, a 4K HEVC 10-bit HDR file, and a VP9/AV1 web-style file. Enable refresh-rate switching, seek and play a few minutes. Before that, an ALSA check on the board (`aplay -l` on the host and in the container).


## Results (2026-11-12)

### Conformance (board, kernel build #2 for these runs; FFmpeg with the cache-hints test hack)

| Suite | GStreamer 1.26.2 V4L2SL | FFmpeg v4l2request | Notes |
|---|---|---|---|
| JVT-AVC_V1 (H.264) | 95/135 | 96/135 | shared: interlaced (field/PAFF/MBAFF), Baseline FMO/ASO, Extended SP. FFmpeg-only: `CAWP5_TOSHIBA_E`, `CVWP5_TOSHIBA_E` (weighted pred), `MR1_BT_A`. GStreamer-only: `FM1_BT_B`, `FM2_SVA_C`, `MR4/MR5_TANDBERG_C` |
| JCT-VC-HEVC_V1 | 142/147 | 132/147 | shared: PICSIZE_A-D (limits). GStreamer: TSUNEQBD. FFmpeg: 10× Main10 (no MT2110 in my `hwdownload` detile, a tool gap), `CONFWIN_A_Sony_1` (crop after detile?) |
| VP8-TEST-VECTORS | 61/61 | 59/61 | 15 counted via `SW`; real: `segmentation-1425` (IOMMU faults), `segmentation-1436` |
| VP9-TEST-VECTORS | 276/305 | 205/305 | GStreamer: resize (24), svc, 422/444. FFmpeg also: sizes < 64 px (`ENUM_FRAMESIZES` check), 10-bit profile 2 (tool gap); 28 via `SW` |
| AV1-TEST-VECTORS | 240/242 | (unsafe, see below) | GStreamer: film grain (2) |
| CHROMIUM-8bit-AV1 | 11/13 | 6/13 | GStreamer: film grain. FFmpeg: tile vectors fault the decoder |
| CHROMIUM-10bit-AV1 | 22/23 | — | **10-bit (MT2110) works in GStreamer** (CPU unpack) |

- **Retest on kernel build #3 (K26/K28/K29), 2026-11-12 ~16:45–17:10 UTC; FFmpeg with chewitt's cache hints back on (hack reverted)**: results in `results/k3-*`.
  - FFmpeg H.264 96/135, HEVC 132/147, VP8 59/61, VP9 204/305. Identical to the hack-build numbers except one flaky VP9 resize vector (`resize-fp-tiles-4-16` failed once with EINVAL on submit; 3/3 OK on recheck).
  - **So K28 fixes the readback with chewitt's FFmpeg unchanged.**
  - GStreamer: VP8 61, VP9 276, AV1 240, Chromium 8-bit 11, Chromium 10-bit 22, HEVC 142, H.264 95. Identical to before; no regressions from 3200–3202.
  - IOMMU faults: only VP8 `segmentation-1425` (as before). 11 faults this boot in total; no hang, no reboot.
- Retest summary: low-risk (FFmpeg hints on + GStreamer) no regressions; soak passes; AV1 no panic.
- **Risky retests on build #3 (2026-11-12 ~17:13–17:30 UTC+1), under `board-watch.sh`**:
  - **MDP3 soak passed**: 20/20 short decode→`scale_v4l2m2m` runs with 2 s idle gaps (GCE autosuspend between jobs), 217/217 frames each at 210–216 fps, then one 21700-frame loop at 213 fps. 0 IOMMU faults. **K29 holds.**
  - **FFmpeg AV1, no panic (K26 works)**: AV1-TEST-VECTORS 137/242 (same as before), Chromium-8bit 6/13.
    - Still faulting the decoder IOMMU: `sizeup` (10), `svc-L1T2` (1), `svc-L2T1` (25), `svc-L2T2` (30, the one that panicked before), `nonuniformtiling` (50), `tile-rows-3-tile-cols-3` (50), `only-tile-cols-is-power-of-2` (11), `only-tile-rows-is-power-of-2` (1).
    - The kernel log shows the K26 guard firing: `CAPTURE buffer unavailable on decode completion`. Each one follows `decode src_buf[1] sz=0x10/0x11 pts=… ret=-16` (EBUSY) on **16–17 byte OUTPUT buffers**.
    - **Lead**: FFmpeg submits tiny AV1 temporal units (likely `show_existing_frame` / frame-header-only OBUs) to the hardware, and the MTK AV1 driver/firmware mishandles them. GStreamer presumably doesn't submit those to the decoder. Check that first in Phase C step 3.
- GStreamer's failures are known hardware/driver limits.
- The decoder supports 64x64–4096x2304 (stepwise 16). H.264/HEVC are FRAME_BASED + ANNEX_B.


### Kodi on the board (2026-11-12; `le-media-kodi-vdec/kodi-test.sh`, results in `le-media-kodi-vdec/results/kodi-*`)

- Harness: a fresh container per run with a seeded `kodi-home` (`le-media-kodi-vdec/kodi-home/`: web server without auth, DRM PRIME, `useprimerenderer`, 1920x1080@60). Control is JSON-RPC (`Player.Open`/`GetProperties`); 60 frames are grabbed on the Blade3 HDMI-RX (per-frame md5 count + 3 PNGs). Kodi log and kernel log are collected per run.
  - The first start queues several "Disabled add-ons" Yes/No dialogs (RTMP, IPTV Simple). The script now answers them with `Input.Back`; they also dim the video behind them.
- **EGL (`useprimerenderer=1`)**:
  - `h264-1080.mp4` (libx264 High, default preset: B-frames): plays in real time with the right geometry, but the picture is **corrupted** (stale or ghosted macroblocks that persist).
  - `h264-1080-nowp-nob.mp4` (no B-frames): picture matches the software reference. The renderer is `RendererDRMPRIMEGLES`, the decoder `CDVDVideoCodecDRMPRIME` with v4l2request. No EGL import errors, no IOMMU faults.
  - The Kodi log shows `deinterlace_v4l2m2m … Could not find a valid device` / `FilterOpen … -22`: harmless (no deinterlacer on MTK).
  - The kernel log at Kodi start/stop shows `vblank wait timed out on crtc 0` (WARNING in `mtk_crtc_atomic_disable`), plus `Runtime PM usage count underflow!` on `mediatek-disp-ethdr` and on `mediatek-mdp-rdma 1c104000`–`1c10b000`. These are display-driver issues, not fatal; to look at later.
- **FFmpeg H.264 B-frame bug** (per-frame md5, `-hwaccel v4l2request … hwdownload` vs FFmpeg software, first 300 frames):
  - default x264 250/300 wrong (from frame 26); `weightp=0` 254/300 (from 24); `b-pyramid=none` 231/300 (from 40); `refs=1` 254/300 (from 24); **`-bf 0`: 0/300**
  - **GStreamer `v4l2slh264dec` on the default clip: 0/900 wrong**, so the cause is in FFmpeg's controls, not the driver or firmware.
  - Not the cause: weighted prediction, b-pyramid, multiple refs, DPB ordering (the driver remaps DPB slots by POC in `mtk_vdec_h264_update_dpb` and builds its own P/B0/B1 lists with `v4l2_h264_build_*_ref_list`).
  - Errors start at a B-frame mid-GOP, then propagate. Probably related to the conformance failures `MR1_BT_A` and `CAWP5`/`CVWP5`.
  - **Root cause** (found with the `LD_PRELOAD` control dumper `le-media-kodi-vdec/tools/h264ctl-dump.{c,so}`, `H264DUMP=<file>`; `tools/norm.py` normalises dumps for diffing): two FFmpeg bugs.
    - DPB `pic_num` came from `pic->pic_id`, which is stale. After `frame_num` wraps it isn't FrameNumWrap; GStreamer sends e.g. -5.
    - `dec_ref_pic_marking_bit_size` kept the previous reference slice's value on non-reference slices.
    - FFmpeg commits `03849804f8` (h264_slice: reset marking size) and `34de8f4aa7` (v4l2_request_h264: PicNum = FrameNumWrap). Not isolated which of the two the MTK firmware cares about; probably pic_num (corruption starts right after the wrap).
  - After the fix, all test clips are bit-exact. JVT-AVC_V1 went 96 → 100/135 (`results/k4-ffmpeg-JVT-AVC_V1.txt`): fixed `CAWP5`, `CVWP5`, `MR1_BT_A`, `MR3_TANDBERG_B`.
  - Other differences that remain, believed harmless: FFmpeg POCs carry a +65536 offset, and FFmpeg always sets `PPS_FLAG_SCALING_MATRIX_PRESENT` (with a flat matrix).
- **DirectToPlane (`useprimerenderer=0`)**, `h264-1080-nowp-nob.mp4`: correct picture, fullscreen. The plane is `UYVY`/`LINEAR` 1920x1080 (MDP3 via the convert filter). No hang, no IOMMU faults; the same display warnings as EGL. The dialogs from more add-ons (Shadertoy) still dim the picture; those add-ons need disabling in the seed.

- **Matrix (2026-11-12 ~20:30, `kodi-matrix.sh`)**: every run real time (speed 1), 31 distinct frames per 60 captured (30 fps content on 60 Hz), 0 IOMMU faults, no hangs.
  - Pictures checked visually against the pattern: all OK. VP9 and AV1 at 4K show faint mottling in the grey box (minor, maybe encoder or scaling).
  - EGL and plane render colours slightly differently (range/matrix); to check later.
  - `kodi-test.sh` now answers the add-on dialogs until `GUI.GetProperties currentwindow` is Home.
- **10-bit HEVC (`hevc10-1080.mkv`) freezes at 0% on both paths.** The decoder outputs NV15 with modifier `0x0b00000000010001` (MTK 10-bit).
  - EGL: `CEGLImage::SupportsFormatAndModifier … not supported for format (NV15)`, then `refusing unsupported pix_fmt drm_prime` / `failed to configure renderer`.
  - Plane: `scale_v4l2m2m Unsupported input layout, fourcc NV15`, then "falling back to software decoding". **Our software fallback is broken**: the reopened codec still has the drm_prime hw setup and loops on `Invalid setup for format drm_prime: missing configuration` / `GetFormat - no supported pixel formats: yuv420p10le` (25k log lines).
  - **Fixed** (Kodi `mediatek-piers` `7e9b59cb0f`, `ee3a4f3339`, `1b94bc79cd`; kodi-rockchip-deb `a08dda0`, `941ec9b`; LibreELEC `957538b1a0`, `424ce54491`):
    - DRMHelpers: fallback defines for `DRM_FORMAT_S0xx/S2xx/S4xx` (libdrm 2.4.125+). With 2.4.124, `yuv420p10` was compiled out of the software path. Also includes DRMHelpers in `VideoBufferPoolDMA.cpp`.
    - DRMPRIME codec: reopen in software as soon as a frame has an MTK 10-bit layout (`MTK_FMT_MOD_10BIT_LAYOUT_MASK`), on both paths; `GetFormat` skips `drm_prime` once forced to software.
    - RendererDRMPRIMEGLES: no longer gated on `useprimerenderer == 1`. `drm_prime` (plane) is tried first (map order), so GLES only takes the buffers no plane accepts. The MTK planes take neither S010 nor YUV420, so this also fixes 8-bit software fallback in plane mode.
  - Result: `hevc10-1080.mkv` plays (CPU decode, GLES render) on both settings, 0 IOMMU faults. Expected: ~240× `Could not find ref with POC` / `Error constructing the frame RPS` after the mid-GOP reopen. At the 15 s check it was already at 74% (others ~48%): the reopen seems to skip ahead; minor.
- **PR screenshots** (`notes/media/le-media-kodi-vdec/img/`): `kodi-sysinfo-{summary,video,hardware}.png` (kernel 7.3.4-edge-genio, Mali-G57 Panfrost / Mesa 26.1.6, Genio 1200 MT8395 / NIO 12L, Kodi 22.0-RC2), `kodi-hevc2160-plane-processinfo.png` (4K HEVC, `ff-hevc-drm_prime (HW)`, `scale_v4l2m2m=format=uyvy`), `kodi-hevc2160-plane-osd.png`; player process info: `kodi-av1-2160-plane-processinfo.png` (`ff-av1-drm_prime (HW)` + `scale_v4l2m2m`), `kodi-vp9-2160-egl-processinfo.png` (`ff-vp9-drm_prime (HW)`, 3840x2160 via EGL), `kodi-h264-1080-egl-processinfo.png` (`ff-h264-drm_prime (HW)`), `kodi-hevc10-1080-plane-swfallback-processinfo.png` (`ff-hevc-drm_prime (SW)`, `yuv420p10le`). Made with (`le-media-kodi-vdec/kodi-shots.sh <clip> <renderer> <prefix>`: System Information pages + player process info / codec info / OSD during playback).

### Real clips (2026-11-12 ~22:00; `clips/real/`, results `results/kodi-real/`)

| clip | EGL (r1) | plane (r0) | notes |
|---|---|---|---|
| bbb-1080p24-h264 (AAC 5.1) | OK-HW | OK-HW | 25/60 distinct (24 fps); audio to HDMI |
| jf-avc-1080-10M | OK-HW | OK-HW | 60/60 |
| jf-avc-2160-40M | OK-HW | OK-HW | 60/60 |
| jf-avc-2160-150M | OK-HW | OK-HW | 60/60 |
| jf-hevc8-1080-10M / 30M | OK-HW | OK-HW | 60/60 |
| jf-hevc10-1080-10M | OK-SW | OK-SW | 60/60 |
| jf-hevc10-2160-40M | SLOW-SW | SLOW-SW | 29/32 |
| jf-hevc-hdr10-2160-40M | SLOW-SW | SLOW-SW | 57/48; washed out (no HDR) |
| jf-dv81-2160 | SLOW-SW | SLOW-SW | 30/26; HDR10 base layer; `Multiple Dolby Vision RPUs found in one AU` |
| jf-av1-10-1080/2160, jf-av1-hdr10-2160 | CRASH → SW | CRASH → SW | was a Kodi segfault after `unable to find decoder for codec 222` / `failed to reopen`; after the fix, dav1d on the CPU: 1080p 48/60, 4K 17/60 |
| jf-avc-4320-150M (8K) | SLOW-SW | SLOW-SW | 13/14; HW refuses 8K |

- Kernel: 0 IOMMU faults, no vcodec/MDP3 errors. Display noise as before (rdma/ethdr runtime-PM underflow, vblank timeout on crtc disable); also `hdmi-audio-codec: Unknown ELD version 0` (the Blade3 RX's EDID has no audio block?).
- **AV1 crash fix**: Kodi `282a09a58b` "VideoPlayer: Switch to a software decoder when reopening fails" (`Reopen()` returns bool; on failure VideoPlayer recreates the codec with `CODEC_FORCE_SOFTWARE`, so `CDVDVideoCodecFFmpeg` + libdav1d + GLES). kodi-rockchip-deb `0220831`, LibreELEC `691a0686ea`.
- Screenshots: `notes/media/le-media-kodi-vdec/img/real-*` (best: `real-bbb-1080p24-egl-plain.png`, `real-bbb-1080p24-egl-processinfo.png` (HW H.264, 24 fps, AAC 5.1), `real-bbb-1080p24-plane-processinfo.png` (HW + MDP3), `real-jf-hevc8-1080-30M-egl-processinfo.png`; informative: `real-jf-avc-2160-150M-plane-*`, `real-jf-hevc10-2160-plane-swfallback-processinfo.png`, `real-jf-hevc-hdr10-2160-egl-processinfo.png` (washed out)). `kodi-shots.sh` has `SEEK=<pct>` and `PLAIN=1`.

### Real use: BBB 1080p24 (2026-11-12 ~22:35; `kodi-realuse.sh <clip> <r> [min]`, results `results/realuse-*`)

- **Refresh-rate switching works** (`adjustrefreshrate`=2): the GUI is at 1080p60 (148.5 MHz), playback switches to 1080p23.98/24 (74.25 MHz), and stop returns to 60. Same on both paths.
- **Seeking works**: 25/60/90/10% all land and resume at speed 1 within 6 s (time advances 5 s in 5 s).
- **3 min continuous play OK** on both paths; audio PCM `RUNNING` throughout; 0 IOMMU faults.
- Drops: 64× `OutputPicture - dropped in output` per run (around seeks and mode switches), plus the normal seek-target drops.
- **5.1 → stereo**: Kodi set to 5.1, but the ALSA device reports only FL/FR (`Input Channel Count: 6 Output Channel Count: 2`). Likely the Blade3 RX's EDID has no audio block (`hdmi-audio-codec: Unknown ELD version 0`), so the HDMI codec limits output to 2 channels. Needs a real AV receiver/TV to test multichannel and passthrough.
- **Mode switches are slow**: every CRTC disable waits out vblank timeouts (`mtk_crtc_atomic_disable` → `drm_atomic_helper_wait_for_vblanks`; `vblank wait timed out on crtc 0` warnings). The watcher caught `kodi-gbm` in D state there once, during the 24p↔60p switch at stop. It recovered, so it's not a hang, but it is a display-driver bug to look at (with the rdma/ethdr runtime-PM underflows).


### Rockchip baseline (Blade3, RK3588 mainline 7.3.1: hantro / rkvdec / AV1 VPU), 2026-11-13

| suite | NIO MT8395 FFmpeg | NIO MT8395 GStreamer | Blade3 RK3588 FFmpeg | Blade3 RK3588 GStreamer |
|---|---|---|---|---|
| VP8 | 59/61 | 61/61 | 59/61 | 61/61 |
| H.264 JVT-AVC_V1 | 100/135 | 95/135 | **131/135** | 129/135 |
| HEVC JCT-VC | 142/147 | 142/147 | 134/147 ¹ | **31/147** ² |
| VP9 | 265/305 | 276/305 | 213/305 ³ | 224/305 ³ |
| AV1 | 234/242 | 240/242 | 150/241 ¹ ⁴ | 206/242 ⁴ |
| Chromium AV1 8-bit | 11/13 | 11/13 | 10/13 | 10/13 |
| Chromium AV1 10-bit | 22/23 | 22/23 | 0/23 ¹ | 7/23 |

¹ RK 10-bit fails through the test path: rkvdec outputs NV15 and `board-ffmpeg-md5.py` downloads `p010le` (no NV15→P010 transfer). HEVC fails are mostly MAIN10, AV1 64× `b10-00-quantizer`. Not decoding failures.
² GStreamer HEVC on rkvdec (7.3.1) fails almost everything, while FFmpeg passes 134: a GStreamer v4l2codecs/rkvdec HEVC issue, to look at later.
³ RK fails 46 of the 71 tiny VP9 `vp90-2-02-size-*` vectors with **both** FFmpeg and GStreamer (hardware/driver limit; the MTK passes all 71 since the min-framesize fix). AV1 `b8-01-size` 21/100 likewise.
⁴ `av1-1-b8-16-intra_only-intrabc-extreme-dv` skipped: it hard-hangs the RK3588 AV1 VPU (see below).

- H.264: the RK decoders handle the interlaced/field vectors (PAFF/MBAFF) that MediaTek fails.
- HEVC: the RK shortfall is likely the 10-bit vectors: rkvdec outputs NV15, and `board-ffmpeg-md5.py` asks for `p010le` via `hwdownload` (no NV15→P010 path), so it's a test-path limit, not decoding. To confirm.
- **Blade3 hard hang (2026-11-13 02:47)**: FFmpeg AV1 vector `av1-1-b8-16-intra_only-intrabc-extreme-dv` (intra block copy with extreme displacement vectors) on the RK3588 AV1 VPU (`rockchip,rk3588-av1-vpu-dec`, hantro, kernel 7.3.1-edge-rockchip64) hard-hung the board: nothing on UART (the user had it open), no previous-boot journal; recovered by power cycle. Worth a report to the hantro/rockchip maintainers after a GStreamer cross-check (not done; skipped to protect the board).
  - Resumed with `blade3-baseline-2.sh`: `SKIP=` in `board-ffmpeg-md5.py`, `-sv` for GStreamer AV1-TEST-VECTORS. VP9 FFmpeg 213/305 (before the hang).
- **Headless Kodi on the Blade3 doesn't work**: Kodi starts and answers JSON-RPC with HDMI disconnected, but on the first playback (H.264, v4l2-request, `RendererDRMPRIMEGLES`) it logs `RendererDRMPRIMEGLES::Configure: SetVideoOutput failed` and **segfaults** (exit 139). So no RK Kodi baseline without a display (the user won't add a second HDMI cable). Kodi crashing when there's no display is a small Kodi bug (not ours). `blade3-kodi.sh` kept for when a display is attached.
- LibreELEC history rewritten (user): from `3a2cdd01d5` to 5 commits: `f72ec647a1` ffmpeg base (chewitt armsoc-9.0.2), `54dc2606a0` ffmpeg MediaTek patches (11, bullets), `6fe991975f` kodi drmprime-filter gate, `47996ebd19` kodi MediaTek patches (11, bullets), `7cf2fccd61` linux 7.3.4. Identical tree; backup `backup/mediatek-genio-pre-squash-20261113`.

