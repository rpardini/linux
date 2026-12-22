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

## Self-contained .deb (2026-12-22, local branch `bundled-debs`, 2 commits)

- One package: MPP (+pd36 source) and librga (yi-ding PPA source) linked statically into the driver; only `__vaDriverInit_1_20` exported. No librockchip-mpp1 / librga2 dependency. Reason: libva loads drivers with global symbols, so private shared libs could still mix with another MPP in the process.
- `Dockerfile.deb` built locally for trixie, forky, resolute; installs on a clean image of each. The GHA workflow has not run.
- Board (trixie deb): 9/9 clips bit-exact while Kodi's ffmpeg decoded 4K60 via rkmpp; with Kodi's MPP LD_PRELOADed the driver still used its own. Kodi's UI itself was not run.
- `/usr/local/bin/ffmpeg` (Kodi's) shadows Debian's and has no VA-API: use `/usr/bin/ffmpeg` in tests.
- `LIBVA_*` variables are not needed with panthor (libva finds `panthor_drv_video.so`): debconf `rockchip-vaapi/configure-environment` = false, so Firefox keeps its sandbox. Firefox not tested.
- Chrome 159 under cage 0.2.0 as a non-root user (systemd unit, PAMName=login, tty1): HW decode, no drops at 4K60; PipeWire session starts. Sound not listened to.

## Decisions (user, 2026-12-22, second round)

- Fork: armsurvivors/rockchip-vaapi; trixie, forky, resolute; show GHA + Dockerfile before pushing anything.
- Chrome is the default browser for both extensions. GNOME for Mike's image.
- Kiosk uses: Grafana playlists, YouTube, fluid.pardini.net. Starts after the first login, like Kodi.
- Planned extensions: `rockchip-vaapi`, `desktop-chrome-chromium`, `kiosk-chrome`.

## librga: nyanmisaka, not the PPA (2026-12-22)

- User asked why another fork. nyanmisaka's `jellyfin-rga` (1d330cc) has what the driver needs ("normal: add 10bit compact and endian mode support"). The yi-ding PPA fork adds 10-bit stride changes tied to that author's patched kernel, which we don't run.
- `Dockerfile.deb` uses nyanmisaka's, pinned by commit, shallow fetch (the repo mirrors several big projects; a BuildKit git ADD timed out). No libdrm needed.
- Board retest: 11/11 clips bit-exact incl. 4K60 10-bit HEVC + AV1; "the RGA writes P010"; Chrome OK.

## Kiosk prototype (`scripts/media/rkva/kiosk/`, on the board 2026-12-22)

- cage + Chrome as user `kiosk`, `/etc/default/kiosk-chrome`: KIOSK_URL (single), KIOSK_FLAGS. No URL: local page with the address and instructions.
- Tested: HDMI forced off and back (keeps running), start without a display, Chrome killed (service restarts), site down for 14 s (Chrome's --enable-auto-reload: back 24 s after the site).
- Sound: PipeWire picked the unconnected DP sink (all sinks have the same priority). `50-prefer-hdmi.conf` for WirePlumber fixes it. Not listened to. GNOME/KDE likely have the same problem.
- Purging kodi-rockchip-gbm removes an emptied /usr/local/bin.

## Decisions (user, 2026-12-22, third round)

- No PRs to upstream for now. No fork for librga.
- Kodi or kiosk, not both; the extension only notes it, no check. Single URL. Landing page without URL: yes. Input: small wireless keyboard.
- GNOME image: the user builds it later.

## Resume here (2026-12-22, end of session)

- Fork: https://github.com/armsurvivors/rockchip-vaapi, default branch `bundled-debs` (2 commits on defcom5's main). Release `debs-20261222.2036` (trixie, forky, resolute). Workflow `debs` is on demand only. The releases/latest redirect of a new repo took about a minute and a half to work.
- armbian-build `extensions`: 3 commits, "rockchip-vaapi:", "desktop-chrome-chromium:", "kiosk-chrome:" new extension. Hooks run in clean trixie/forky/resolute containers; config step OK for vendor kiosk, edge kiosk, vendor GNOME. The trixie result runs on the board. No image built.
- Not tested: Plymouth handover, first-login start, a mainline kiosk. Sound over HDMI and the kiosk picture: OK (user, 2026-12-22); kiosk volume defaults to 100%.
- Mainline kernels: the kiosk should run, but Chrome decodes in software there (this driver needs /dev/mpp_service).
- RK3539 (Meko R35): `ROCKCHIP_VAAPI=yes` forces the package. pd36's MPP has rk3539 (H.264/HEVC/VP9/AV1 4K). Open: the driver has only run on RK3588; 10-bit repack without RGA3 is the CPU fallback; AV1 deferred refresh is RK3588-only (double decode); Mali-G310 needs Mesa >= 25.2 (now from trixie-backports, desktop-chrome-chromium, tested with 26.1.6 on the R58X-Pro); MPP there is what the Kodi tests used, in our own fork, not pd36.
- CJK text shows as boxes: `fonts-noto-cjk` left out for now (user).
- vgem (2026-12-22): vendor kernel with CONFIG_DRM_VGEM=m built (S7a14...Pcce3) and installed on the board; loads at boot and shifts panthor to renderD131. GNOME, KDE and cage still pick panthor. AV1 pictures are fenced in all three (kiosk: 1547 of 1548), 60 fps, same drops with fences on and off. vgem fences AV1 only: YouTube may start in VP9 (unfenced) and switch. By eye: no flicker in the author's test video, YouTube enYt0JR6kwo in the kiosk (user, 2026-12-22).
- GNOME 48 Wayland (gdm3), Chrome 159: all codecs in hardware, 0-2 drops in 9 s of 4K60 10-bit. Installed by hand on the board, not from an image.
- Check driver logs with `RK_VAAPI_LOG=<file>` in /etc/default/kiosk-chrome.
- Board: gdm3 (autologin, GNOME) is now the default at boot, sddm disabled; the kiosk was started by hand. Old kernel saved in /root/kernel-old.
- Mike's profile (2026-12-22): R58X-Pro GNOME minimal on vendor, with desktop-chrome-chromium + rkdvlploader. The user builds the same image on the x13s and writes it to the board's NVMe (U-Boot `ums 0 nvme 0`), replacing the test install.
- **2026-12-22 (user): Mike's R58X-Pro image (GNOME + Chrome, vendor) built and tested on the board: "works perfectly".** The test install on the NVMe described above is gone. Next: R35 (RK3539) once wired up; a kiosk image (first-login start still untested).
- R35 (2026-12-22): GNOME + Chrome target added to Mike's profile next to Kodi: as the R58X-Pro plus `ROCKCHIP_VAAPI=yes`; no overlay (panthor is in the board DT). Config step checked, no image built. 2 GB RAM, no RGA3 (RGA2 only): watch memory, and 10-bit (CPU repack).

### R35 (RK3539) GNOME image, tested 2026-12-22 (root@192.168.66.24)

- User's image boots to GNOME; panthor (Mali-G310, Mesa 26.1.6), vgem loaded, driver autodetected.
- As shipped: no hardware decoding (`mpp_init FAILED: -1`): /dev/mpp_service, rga and dma_heap root-only, the rk35xx family has no `60-media.rules`. Fixed in the `rockchip-vaapi` extension ("udev rule for the decoder"), and by hand on the board.
- With it: 7/7 clips bit-exact vs software (H.264, HEVC 8/10, VP9, AV1 10-bit 1080p; H.264 and VP9 2160p30). Chrome uses VaapiVideoDecoder for all.
- Drops, 1920x1080 screen: 1080p30 0-3 %, 1080p60 0-18 % (varies between runs), 2160p30 1-6 %, 2160p60 10-bit 22-38 %. The decoder keeps up; the CPU copy (3-4 ms per 1080p picture; no RGA3, 10-bit is a CPU repack) and compositing don't. Software: 1080p60 H.264 and AV1 can't keep real time (3.6 s and 1.7 s of video in 5 s).
- Clips left in /home/rpardini/clips; packages added by hand: python3-websocket, vainfo, ffmpeg. Test trap: stop a leftover Chrome on :9222 before a new run.
- Not tested: YouTube, sound by ear, a reboot with the rule.
