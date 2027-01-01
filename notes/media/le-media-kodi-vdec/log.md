# MediaTek vdec / Kodi: log

History by date, oldest first. Current state: [README.md](README.md).
The old plan note (full resume blocks and the original design) is `git show 72f9326:notes/media/le-media-kodi-vdec-plan.md`.

## 2026-01-11

- LibreELEC PR #10891 opened (Mediatek project, Genio NIO-12L): [note](libreelec-pr-10891.md)

## 2026-08-25

- First HW decode attempt (Opus): one frame, then a hang, in EGL and DirectToPlane; 10-bit abandoned

## 2026-11-12

- Project started. Original plan (Claude plan session), phases:
  - A, no board writes: notes, FFmpeg/Kodi/kodi-rockchip-deb/LibreELEC rework, native FFmpeg build loop
  - B, board: scp.img, GStreamer/fluster baseline, FFmpeg, Kodi container, K26
  - verification targets: `ffmpeg -hwaccels` lists `v4l2request`, Mesa 26.1.6 in the image, fluster pass rates recorded
- Phase 0: clones under `le-media-kodi-vdec/`; `remotes.tsv` and scripts updated (commits `579d367`, `35bfc53`)
- Kernel IDs K26 and K27 added, later K28 and K29
- Findings that shaped the work (since handled):
  - the node had no `scp.img`, so `mtk-vcodec-dec` couldn't load firmware
  - hang suspects, unconfirmed then: `vf_scale_v4l2m2m` buffer count and 1 s timeout, Kodi holding frames
  - Kodi MTK patch bugs: convert filter on any non-linear modifier, 10-bit fallback in `GetBuffer`, `Reopen()` leak
  - MTK tiled frames are detiled once per sampler view, so Kodi re-imports every frame (Kodi `f2398e626e`)
- FFmpeg rework on `ffmpeg-chewitt/armsoc-9.0.2`: cherry-picks `7af1eb2d5d`, `a0709aa65a`; `f4fff38020` reworked as a modifier check
- LibreELEC PR checked against `le-upstream/master`; details in [the PR note](libreelec-pr-10891.md)
- Audio: no sound card because the SOF firmware was missing; copied to the board, HDMI = `hw:0,5`
- MDP3 hang root-caused (GCE pm_runtime, 3/3 never merged) and fixed: K29, confirmed on the board 15:20 UTC
  - test kernel: Armbian genio edge build #3 with 3200 (K29), 3201 (K26), 3202 (K28), armbian-build `8c93af5e2`
- AV1 SVC vectors panicked the kernel before K26 (~14:55 UTC)
- FFmpeg H.264 B-frame corruption fixed: `03849804f8`, `34de8f4aa7`
- Kodi on the board: EGL and DirectToPlane work; matrix 16/16 on 8-bit clips (kodi-rockchip-deb `6a72109`)
- Kodi 10-bit software fallback fixed: Kodi `7e9b59cb0f`, `ee3a4f3339`, `1b94bc79cd`; kodi-rockchip-deb `a08dda0`, `941ec9b`
  - LibreELEC `957538b1a0`, `424ce54491`
- AV1 10-bit Kodi segfault fixed: Kodi `282a09a58b`, kodi-rockchip-deb `0220831`, LibreELEC `691a0686ea`
- 10-bit CPU detile to P010: FFmpeg `c45b2cfba5`, Kodi `552f13298c`, kodi-rockchip-deb `fac74f5`, LibreELEC `483bb4a5c3`
- Comment with results posted on the LE PR: text (`drafts/media/le-media-kodi-vdec/pr-10891-comment-2026-11-12.md`)
- Branches at the end of the day, nothing pushed at that point:
  - LibreELEC `mediatek-genio` `424ce54491` (kernel still 7.2), armbian-build `extensions` `8c93af5e2`
  - kodi-rockchip-deb MediaTek commits `25df920`..`9008c03`

## 2026-11-13

- AV1 tile bug (MI units) fixed: FFmpeg `3a0857fba5`; Dufresne credited for the detile: `1ed4b233dc`
- AV1 resolution-change reinit (`d10bfdc65f`, fixes `sizeup`) and min framesize (`abcf34a935`)
  - packaging: kodi-rockchip-deb `d2525a0` (`c8d8889` adds the tile fix), LibreELEC `3960b8c2f8`
- K27 tried and parked: the SCP firmware watchdogs on 10-bit MDP3 input
  - Armbian `3203` added (armbian-build `310898a8c`) and reverted (`9259e765f`)
- Parked, user decision (non-essential):
  - HEVC `PICSIZE_A`-`D` and `CONFWIN_A`, VP8 `segmentation-1425`/`1436`, AV1 film grain
  - VP9 `resize*`, `vp91-2-04-yuv422/444`, `vp90-2-22-svc`
  - AV1 10-bit 4K headroom, EGL vs. plane colour, 10-bit fallback skip-ahead, display warnings, Blade3 hdmirx audio
- Final FFmpeg conformance on the NIO: H.264 100/135, HEVC 142/147, VP8 59/61, VP9 265/305, AV1 234/242
- kodi-rockchip-deb `9008c03`: ffmpeg-only .deb (tested on plain trixie; rkmpp flavor untested)
- Rockchip baseline on the Blade3; FFmpeg AV1 intrabc vector hard-hung it (02:47), recovered by power cycle
- Armbian PR prep: `extensions` rebased on `armbian-upstream/main`
  - backup: `backup/extensions-pre-genio-prs-20261113`
  - commits `019cc0818` (CEC) and `f5be8635c` (media)
- LibreELEC rebased on master, then history rewritten by the user from `3a2cdd01d5` into 5 commits
  - `f72ec647a1`, `54dc2606a0`, `6fe991975f`, `47996ebd19`, `7cf2fccd61` (`33da025fc3` before the squash)
  - backups: `backup/mediatek-genio-pre-rebase-20261113`, `backup/mediatek-genio-pre-squash-20261113`
- First LE image built (from `33da025`, native) and written to the NIO's SD card; it wiped a Switch exFAT card (user OK)
- LE at the TV, fixes: `55cfbd6b66` (GUI size, HDMI audio; later `6de0ba275e`)
  - `c9d1833dd9` (module autoload, `NR_CPUS=8`), `d8ee45e1c0` (cmdline), `d81abf04ae` (`TYPEC_MT6360=m`)
  - `4c26c67451` (HDMI S32_LE); `871008b8b8` (streamnoise off) dropped after it
  - backups: `backup/mediatek-genio-pre-iwd-drop-20261113`, `backup/mediatek-genio-pre-streamnoise-drop-20261113`
- LE images #2 and #3 built; #3 deployed and soaked 73 min without a lockup
  - build log: `runs/le-mediatek-genio-image-20261113-160413.log`
- Jellyfin repo and client installed on LE
- User: root-cause the MT6360 IRQ 116 storm; chase the lockup only if it repeats

## 2026-11-14

- Armbian PRs #11362 (CEC) / #11363 (MDP3): 3 CodeRabbit rounds: review (`drafts/media/le-media-kodi-vdec/armbian-pr-11362-11363-review.md`)
  - PR heads `06134b3df` / `353281d45` matched local `extensions` (`34310e649` CEC, `e06b7b69a` media)
  - backups: `backup/extensions-pre-cr-fixes`, `-pre-cr2`, `-pre-cr3`
  - K23 fixes (backups `b4/mt8195-cec-backup-pre-cr-fixes`, `-pre-cr2`, `-pre-cr3`), K29 "v3"
- LE fixes from the review: `0e1e544a56`, `b32b291ea6`, `c947509de9` (backup `backup/mediatek-genio-pre-cr-fixes`)
- LE image #5 running, image #6 staged in `/storage/.update/`
- K25 (vblank WARN) parked (user)

## 2026-11-15

- NIO UFS rewritten from LE with an Armbian trixie edge `arm2027_bare_k8s` image; old CaptainOS root wiped, no backup (user's call)
  - armbian-build `extensions` `f0d0d9b0a`, image sha256 `7416a25b…`, boot LUNs `sda`/`sdb` not touched

## 2026-11-16

- User pulled the SD, booted from UFS and joined the node to the k8s cluster
- Read-only check of the node OK (root fs 238 GB, remoteproc running, k8s v1.36.6)
- IR receiver support: armbian-build `extensions` `adc261d27`, LibreELEC `mediatek-genio` `976accc925`

## 2027-01-01

- Notes converted to this layout. Repos and GitHub spot-checked; differences are under "Open" in the README
