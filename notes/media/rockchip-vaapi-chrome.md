# Chrome / Chromium HW video decode on the RK3588 vendor kernel (rockchip-vaapi)

Started 2026-12-22. Board: Meko R58X-Pro, root@192.168.66.174 / .175, Armbian trixie vendor 6.1.172 on NVMe.

- Path: Chrome `VaapiVideoDecoder` → libva → `rockchip_drv_video.so` → librockchip-mpp → `/dev/mpp_service`.
- Source: https://github.com/defcom5-rockchip/rockchip-vaapi (fork of woodyst's), clone `le-media-kodi-vdec/rockchip-vaapi`. It already has `debian/`.

## Result (2026-12-22): works, stock browser flags

- `md5cmp.sh`, FFmpeg VA-API vs software, first 120 frames: 9/9 clips bit-exact (H.264, HEVC, VP9, AV1 at 1080p + 2160p; HEVC Main10 1080p).
- Chrome 159, Debian Chromium 156: `VaapiVideoDecoder` on all 9 clips, no drops, VPU irqs = frames.
- Chrome Beta 161 (needs the driver's VPP entrypoint, >= 5.5.0): OK on the 5 clips tried.
- 4K60 40 Mbps in Chrome 159 (H.264, HEVC10, HEVC HDR10, AV1 10-bit, AV1 HDR10): 60 fps, 0-1 drops in 5 s after startup.
- System-wide CPU, 2160p30: 35-47% of one core in HW once settled, 260-320% in software; readings right after launch are higher. Software Chrome has no HEVC.
- Screenshots (CDP) look right.
- Not tested: YouTube, long playback, seeking / resolution switches, Firefox, DRM (Widevine), 4K output (display was 1080p60).

## Setup (`scripts/media/rkva/board-setup.sh`)

- GPU: overlay `rockchip-rk3588-panthor-gpu` in armbianEnv.txt (backup `armbianEnv.txt.pre-panthor`), Mesa 25.0.7 from trixie. Mali blob not tested.
- KDE Plasma Wayland, SDDM autologin as rpardini (`/etc/sddm.conf.d/10-test-autologin.conf`).
- Third-party debs: rockchip-vaapi 7.0.0-1, librockchip-mpp1 +pd36 (defcom5), librga2 2.2.0+git20260725 (yi-ding PPA, checksum from INSTALL.md).
- The rockchip-vaapi deb sets `LIBVA_DRIVER_NAME` etc. system-wide, also `MOZ_DISABLE_RDD_SANDBOX=1` (turns off Firefox's media sandbox; debconf question).
- `browser-test.py <binary> <tag> [--secs N] [flags]`: runs as the desktop user, `CLIPS=` and `SHOT=1` in the environment.

## Open

- `vgem`: not in the kernel tested so far; now enabled as a module in the Armbian vendor config ("rk35xx-vendor: enable CONFIG_DRM_VGEM (module)", config checked, kernel not built yet). Without it AV1 in Chrome can flash bands of old frames in demanding scenes (KI-16).
- MPP: armsurvivors/mpp `jellyfin-mpp-develop-port` lacks pd36 patches 0001-0007 (deferred AV1 refresh), 0010 (tile skip), 0013 (operating point). All nine apply cleanly in order (not built). 0008, 0009, 0011, 0012 are already there (upstream).
- CMA is 256 MiB; the docs suggest 512 MiB if 4K falls back to software. Not seen here.
- Packaging: no librockchip-mpp1 / librga2 package in the apt sources of the trixie image.

## Direction (user, 2026-12-22)

- The user confirmed smooth 4K60 AV1 on the screen.
- Packaging: fork defcom5-rockchip/rockchip-vaapi, add GHA + Dockerfile builds for several distros, contribute them back.
- The pd36 patches do NOT go into armsurvivors/mpp. Kodi's MPP stays private (/usr/local, RUNPATH), so a system librockchip-mpp1 doesn't clash with it.
- Armbian: an extension with Google's apt repo + the VA-API stack (BUILD_DESKTOP=yes images, for Mike), and a second one, kiosk style (cage + Chrome), similar to kodi-gbm. Design questions open.
- Chrome arm64 facts: the deb writes google-chrome.sources + key itself and includes Widevine. cage 0.2.0 is in trixie.
