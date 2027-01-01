# Chrome / Chromium HW video decode on the RK3588 vendor kernel (rockchip-vaapi)
<!-- todo: rebuild the R35 GNOME image and check decoding; upstream's next release should have our .debs -->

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

## State on 2026-12-22 (older; see "Resume here" below)

**State:** Chrome decodes video in hardware on the R58X-Pro (image tested by the user: "works perfectly") and on the R35 (after a udev fix).

- Fork: https://github.com/armsurvivors/rockchip-vaapi, default branch `bundled-debs`. Release `debs-20261222.2036` (trixie, forky, resolute); workflow `debs` on demand only. A new repo's releases/latest redirect took about a minute and a half to work.
- armbian-build `extensions`, by subject:
  - "rk35xx-vendor: enable CONFIG_DRM_VGEM (module)"
  - "rockchip-vaapi:", "desktop-chrome-chromium:", "kiosk-chrome:" new extension (squashed to one commit each)
  - "rockchip-vaapi: udev rule for the decoder, where the BSP has none" (the R35 fix)
  - "mekotronics-r58x-pro: enable Plymouth" (user: just drop `PLYMOUTH="no"`)
  - targets: Mike's profile has R35 Kodi, R58X-Pro GNOME + Chrome, R35 GNOME + Chrome (`ROCKCHIP_VAAPI=yes`: automatic only on rk3588)

**Next:**

1. Rebuild the R35 GNOME image with the udev fix; user to check YouTube at 1080p, sound, and whether the boot logo shows.
2. R58X-Pro image with Plymouth on. Desktops use the `armbian` theme, which can crash trixie's Plymouth (no keyboard with LEDs + XKB layout, see the R35 notes); `armbian-line-logo` doesn't.
3. Kiosk image: never built. First-login start and the Plymouth handover are untested.
4. CI hasn't built the two GNOME targets yet.

**Facts:**

- Mainline kernels: the kiosk should run, but this driver needs /dev/mpp_service, so software decoding there. Not tested.
- vgem: loads at boot and shifts the GPU's render node number; GNOME, KDE and cage still pick panthor. AV1 pictures are fenced in all three (kiosk: 1547 of 1548), same drops with fences on and off. AV1 only: YouTube may start in VP9 (unfenced) and switch. No flicker by eye in the author's test video, YouTube enYt0JR6kwo (user).
- R58X-Pro, GNOME 48 Wayland, Chrome 159: all codecs in hardware, 0-2 drops in 9 s of 4K60 10-bit. Kiosk: picture and HDMI sound OK (user), volume defaults to 100%.
- CJK text shows as boxes: `fonts-noto-cjk` left out for now (user).
- Driver log: `RK_VAAPI_LOG=<file>` in the browser's environment (kiosk: /etc/default/kiosk-chrome).
- `apt upgrade` may bring Armbian's kernel, without vgem: decoding still works, AV1 may flicker.

### R35 (RK3539) GNOME image, tested 2026-12-22 (root@192.168.66.24)

- User's image boots to GNOME; panthor (Mali-G310, Mesa 26.1.6), vgem loaded, driver autodetected.
- As shipped: no hardware decoding (`mpp_init FAILED: -1`): /dev/mpp_service, rga and dma_heap root-only, the rk35xx family has no `60-media.rules`. Fixed in the `rockchip-vaapi` extension ("udev rule for the decoder"), and by hand on the board.
- With it: 7/7 clips bit-exact vs software (H.264, HEVC 8/10, VP9, AV1 10-bit 1080p; H.264 and VP9 2160p30). Chrome uses VaapiVideoDecoder for all.
- Drops, 1920x1080 screen: 1080p30 0-3 %, 1080p60 0-18 % (varies between runs), 2160p30 1-6 %, 2160p60 10-bit 22-38 %. The decoder keeps up; the CPU copy (3-4 ms per 1080p picture; no RGA3, 10-bit is a CPU repack) and compositing don't. Software: 1080p60 H.264 and AV1 can't keep real time (3.6 s and 1.7 s of video in 5 s).
- Clips left in /home/rpardini/clips; packages added by hand: python3-websocket, vainfo, ffmpeg. Test trap: stop a leftover Chrome on :9222 before a new run.
- Not tested: YouTube, sound by ear, a reboot with the rule.

## Resume here (2026-12-27)

**R35 image: YouTube decoded on the CPU, `libva-drm2` was missing**

- Chrome opens `libva-drm.so.2` with dlopen, and no package on the image depends on it. Without it Chrome never loads the VA-API driver, with no visible error. Check: `rkvdec` count in /proc/interrupts stays 0; `--enable-logging=stderr --vmodule='*va_*=2'` shows `dlopen(libva-drm.so.2) failed`.
- Not the cause: Armbian's Mesa 27.0.0~git, now in the desktop base instead of backports' 26.1.6. Decoding works on it: no pin changes (user).
- On the board now: `libva-drm2` (by hand) and `rockchip-vaapi-bundled` 7.5.0 from the fork's v0.0.0.1. Chrome 159, 1080p: H.264, HEVC, HEVC 10-bit, VP9, AV1 all in hardware, 0 drops in 5 s (H.264, first after launch: 17 of 151). YouTube plays in hardware (user, 2026-12-27).

**PR to upstream: https://github.com/defcom5-rockchip/rockchip-vaapi/pull/5**

- Upstream is at 7.5.0 (its one driver fix is for mpv dmabuf-wayland). `bundled-debs` rebased on it, 4 commits; backup branch `backup/bundled-debs-pre-7.5.0`.
- As asked by the maintainer: separate package `rockchip-vaapi-bundled` (build profile `pkg.rockchip-vaapi.bundled`), .debs added to the version's own release, built from its tag. Also actions pinned to SHAs, INSTALL.md section, `libva-drm2` dependency in both packages.
- Checked: normal .deb byte-identical to upstream's without the libva-drm2 and INSTALL commits; switching between the packages both ways keeps the debconf answer.
- Fork release `v0.0.0.1` = 7.5.0 for trixie, forky, resolute; it is the fork's `latest`. Upstream's v7.5.0 gets no .debs; its next release after the merge does.

**armbian-build `extensions`**: squashed 2026-12-27 to one commit per extension (rockchip-vaapi, desktop-chrome-chromium, kiosk-chrome). Build hosts without it fail now: the fork's `latest` no longer has the old file names.

**Next:**

1. PR: reply and new description posted 2026-12-27 (https://github.com/defcom5-rockchip/rockchip-vaapi/pull/5#issuecomment-8129766264); merged 2026-12-27 (checked 2027-01-01).
2. Rebuild the R35 GNOME image with the new extension (not built yet; the board was fixed by hand); check decoding as shipped.
3. When upstream's release has the .debs: change the default of `ROCKCHIP_VAAPI_REPO`, then the armbian/build PR; the maintainer wants its link for INSTALL.md. armbian/external: undecided.
4. Kiosk image: never built.

vgem is in armbian/build (https://github.com/armbian/build/pull/12093).
