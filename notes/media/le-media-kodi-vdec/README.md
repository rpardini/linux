# MediaTek vdec / Kodi: HW video decode on Genio (MT8195/MT8395)
<!-- todo: deploy kodi-gbm-rockchip on the NIO-12L through k8s (ask first) -->

HW decode in Kodi (GBM/GLES, DRM PRIME) on the Radxa NIO-12L (Genio 1200, Mali-G57), started 2026-11-12.
Via the kodi-rockchip-deb container/deb on Armbian kernels, then LibreELEC ([PR #10891](https://github.com/LibreELEC/LibreELEC.tv/pull/10891)).

- Kernel parts have topic notes; their state is there, not here:
  - [K26](../../kernel/mtk-vcodec-cap-to-disp-guard.md): vcodec empty capture queue guard
  - [K27](../../kernel/mtk-mdp3-mt2110.md): MDP3 MT2110 (10-bit) input
  - [K28](../../kernel/vb2-dc-noncoherent-cpu-sync.md): vb2 dma-contig cache sync
  - [K29](../../kernel/mtk-mdp3-gce-pm-runtime.md): mtk-mdp3 GCE pm_runtime, **the MDP3 hang fix**
  - Related: [K23](../../kernel/mt8195-cec/README.md) (CEC), [K25](../../kernel/mt8195-hdmi-unplug-vblank-warn.md) (vblank WARN, parked)
- Userspace work has no topic ID (user's decision) and is tracked here.

## Resume here

State as last recorded, 2026-11-16:

- The NIO-12L is an **Armbian k8s node** (trixie edge, UFS), `root@192.168.66.83`, for real-world tests of `kodi-gbm-rockchip`.
  - LibreELEC stays on the pulled SD card: image #5 running, #6 staged in `/storage/.update/` (installs when that card next boots).
- Next (ask the user): deploy `kodi-gbm-rockchip` through k8s: privileged, host network, `/dev`, HDMI audio as `S32_LE`.
- IR receiver: armbian-build `adc261d27` built locally as a check only.
  - Deployment is the user's: CI build + next.armbian.com repo update, no manual `dpkg -i` on the node.
  - LE `976accc925` has the IR set too; checked with kconfig, not in an image.
- What worked in the tests (2026-11-12/13, [results.md](results.md)):
  - 8-bit H.264/HEVC/VP9/AV1 up to 4K60 in HW, EGL and DirectToPlane (MDP3); refresh switching, seeking, 2.0 audio
  - 10-bit: HW decode + CPU MT2110 detile to P010; 4K60 HEVC at full rate, AV1 10-bit 4K at 44/60
  - conformance (FFmpeg): H.264 100/135, HEVC 142/147, VP8 59/61, VP9 265/305, AV1 234/242
  - no HDR output; no HW above 4096x2304 (8K falls back to software); no HW deinterlacer

## Safety and rules

- **The node is in a production k8s cluster: read-only checks only.**
  - Any write, deploy, reboot, kernel install or risky test needs the user's OK.
- Ask before anything that might hang or crash a board. Recovery is a long power-off by the user (UART + power at their desk).
- One decode test per board at a time. Concurrent runs also muddle results.
- **Don't read debugfs `clk_summary`/`pm_genpd_summary` on a hung board**: it stalled the board until the watchdog reset it.
- FFmpeg AV1 conformance isn't safe to run casually: before K26 it panicked the kernel.
- **Never run `av1-1-b8-16-intra_only-intrabc-extreme-dv` on the Blade3**: it hard-hangs the RK3588 AV1 VPU.
- CEC registers via `/dev/mem`: see the safety section of [K23](../../kernel/mt8195-cec/README.md).
- Boards with a CAPT `extlinux.conf` pin the kernel version: fix it after a kernel `dpkg -i`, before rebooting.
- LE images: build natively, no Docker (`taskset -c 0-11`, `THREADCOUNT`/`CONCURRENCY_MAKE_LEVEL` 12); deploy and reboot only with an OK.
- Nothing is pushed to LE/FFmpeg/Kodi remotes or posted to lists without an OK. Armbian PR re-cuts are the user's (prtool).
- Small tools may be installed on the test boards, ask for anything bigger (said before the node joined the cluster: the first rule wins).
- At the TV there is no capture: the user reports what it shows.
- Working rules for this project: Sonnet/Haiku subagents for images, logs and downloads; guard `rm` with `"${VAR:?}"`.
  - Never `--no-gpg-sign`. Long runs in tmux with `board-watch.sh` (`BOARD=` for the Blade3), check every 15 min.

## Decisions

- FFmpeg: base `ffmpeg-chewitt/armsoc-9.0.2`, native build in a trixie container (`scripts/50-media-ffmpeg-build.sh --ship`).
- Mesa: trixie-backports (`src:mesa` pin, 26.1.6) in the Kodi container.
- kodi-rockchip-deb: MediaTek goes into the `v4l2requests` flavor; Kodi base is `Piers`. Always work on `main`.
- Stale cache readback is fixed in the kernel (K28), not in FFmpeg.
- IDs for kernel work only. LibreELEC: a new branch off `le-upstream/master`.
- Reworked commits drop `Co-Authored-By`/`Claude-Session`; `Assisted-by` only (the old note says `claude-opus-5-5`).
- Armbian patch names: numbered series (`3200-…` for media).
- Debugging outside Kodi first, then both render paths (EGL and MDP3 to plane).

## Where the work is

Clones in `/opt/linuxdev/le-media-kodi-vdec/` (`scripts/10-vm-clone-main.sh le-media-kodi-vdec/<x>`, remotes in `remotes.tsv`).

| Repo | Branch |
|---|---|
| `ffmpeg` | `armsoc-9.0.2-mediatek` (tracks `ffmpeg-rpardini`) |
| `kodi` | `mediatek-piers` (off `kodi-upstream/Piers`) |
| `kodi-rockchip-deb` | `main` |
| `libreelec` | `mediatek-genio`; `mediatek-genio-wip` (old PR head) |
| `armbian-build` | `extensions` (`patch/kernel/archive/genio-7.3/`) |

- Board test scripts: `scripts/media/vdec/` ([README](../../../scripts/media/vdec/README.md)), symlinked into `le-media-kodi-vdec/`.

## Open

- Public state:
  - LE PR #10891: review of the 2026-11-16 update (see below).
  - K29 upstream ping/resend (user decides); maybe a separate mtk-mdp3 error-path cleanup patch.
  - Upstream candidates: the FFmpeg H.264 fixes, AV1 MI units, MT2110 detile, Kodi fallbacks.
  - Upstream candidate: the SOF/AFE DL10 path advertises `S24_LE` but mishandles it (`sound/soc/sof/mediatek/`, sof-mt8195 tplg).
- LibreELEC at the TV, last seen 2026-11-13/14 ([libreelec-tv.md](libreelec-tv.md)):
  - user's TV results on image #6 (audio, idle noise, CEC, adapter disable/enable loop with a hung-task check, 4K/1080p)
  - lost-IPI lockup: clean with `NR_CPUS=8` for one boot, not proven; next step `modprobe.blacklist=tcpci_mt6360`
  - MT6360 TCPC IRQ 116 storm: root-cause it (user's request; seen on Armbian too)
  - suspend/resume can end in a HW watchdog reset (UART with `loglevel=7`)
  - HDR output; a Mediatek `bootloader/update.sh`; CaptainOS control soak from UFS
- Playback:
  - real-movie test: 5.1 audio, 4K HEVC 10-bit HDR, VP9/AV1, 23.976 switching, seeking, long playback
  - multichannel and passthrough over HDMI; UCM `sof-mt8395-evk` and SOF firmware for Armbian (upstream to alsa-ucm-conf?)
  - `scripts/media/vdec/kodi-home/asound.conf` needs `format S32_LE` if used again
  - AV1 10-bit 4K60 at 44/60 (GPU detile in Mesa or MDP3 as follow-ups); EGL vs. plane colour; 10-bit fallback skips ahead
  - display driver: vblank timeout on CRTC disable, rdma/ethdr runtime-PM underflow
- Decoder (parked items are in the [log](log.md)):
  - FFmpeg vs. driver: diff the V4L2 controls against GStreamer (VP8 1425/1436, AV1 tiles/SVC, HEVC `CONFWIN_A`)
  - GStreamer HEVC on rkvdec (31/147) and the RK3588 AV1 intrabc hang report
- Blade3 `snps_hdmirx`: why no audio capture?
- Later: an Armbian extension for Kodi on genio; ask Sjoerd Simons about the NIO lab rig.

### Notes vs. reality (found 2027-01-01, not fixed)

- Open: GitHub shows Armbian PR #11362 merged 2026-11-15 and #11363 merged 2026-11-18; the notes end at "no open review threads".
- Open: GitHub shows LE PR #10891 updated 2026-11-16 (not a draft, head `e8cc9479c1` = local `mediatek-genio-wip-v2`, 11 commits).
  - [libreelec-pr-10891.md](libreelec-pr-10891.md) still says draft, head `da9e55d7c2`; no other note recorded that update.
- Open: branches `mediatek-genio-wip-v2` (libreelec) and `armsoc-9.0.2-mediatek-pr` (ffmpeg) exist; no note describes them.
- Open: `kernel-genio-mtk` (vendor `mtk-v6.6`) and `kernel-vb2-dc-cache` worktrees, named in the tooling file, don't exist.
- Open: whether LE image #6 was ever installed, and the NIO's state after 2026-11-16, aren't recorded here.

## Files

- [log.md](log.md): history by date
- [resume-2026-11.md](resume-2026-11.md): old resume blocks: image build and deploy commands, LE board details, backups
- [results.md](results.md): conformance, Kodi runs, real clips, Rockchip baseline
- [findings.md](findings.md): pipeline, FFmpeg, Kodi, Mesa, GStreamer, 10-bit, audio, MDP3 hang
- [libreelec-tv.md](libreelec-tv.md): LE at the TV: fixes, lockup, IRQ storm, S24, playback matrix
- [board.md](board.md): NIO board state and how UFS was written
- [tooling.md](tooling.md): clones, build tools, test recipes, Kodi test setup
- [libreelec-pr-10891.md](libreelec-pr-10891.md): the PR and the reviewers' guidance (as of 2026-11-12)
- [pr-10891-comment-2026-11-12.md](pr-10891-comment-2026-11-12.md): the comment posted on the PR
- [armbian-pr-11362-11363-review.md](armbian-pr-11362-11363-review.md): CodeRabbit rounds and reply texts
- [img/](img/): PR screenshots
