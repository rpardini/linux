# Clones, build and board test tooling
<!-- notes: excerpt of old text -->

Cut out of the old main note and plan (dated 2026-11-12/13): branch table, tools, test recipes, Kodi test setup. Current branches: [README.md](README.md).
Full text: `git show 6eb0c68:notes/media/le-media-kodi-vdec.md` (plan: `...-plan.md`). Current state: [README.md](README.md).

## Layout (`/opt/linuxdev/le-media-kodi-vdec/`)

Full clones made by `scripts/10-vm-clone-main.sh <repo>`. The remotes are in `remotes.tsv`; the prefix is the dir name.

| Dir | Remotes | Branches |
|---|---|---|
| `kodi-rockchip-deb` | `kodideb-armsurvivors` | **`mediatek-genio`** (work); `main` |
| `ffmpeg` | `ffmpeg-rpardini`, `ffmpeg-upstream`, `ffmpeg-kwiboo`, `ffmpeg-chewitt`, `ffmpeg-rpi` (jc-kynesim) | **`armsoc-9.0.2-mediatek`** (work, off chewitt `armsoc-9.0.2`); `backup/…-pre-trailers`; old `mediatek-mm21-v4l2requests-opus` |
| `libreelec` | `le-rpardini`, `le-upstream`, `le-chewitt` | **`mediatek-genio`** (work, off `le-upstream/master`); `mediatek-genio-wip` (PR head) |
| `kodi` | `kodi-rpardini`, `kodi-upstream` (xbmc) | **`mediatek-piers`** (work, off `kodi-upstream/Piers`); `backup/mediatek-piers-pre-msg`; old `with-librelec-patches-and-mediatek-opus` |
| `gstreamer` | `gst-upstream` (monorepo) | detached `main` |
| `mesa` | `mesa-upstream` | detached `main` |
| `fluster` | `fluster-upstream` | detached `master` |
| `linux-firmware` | `linuxfw-upstream`, `linuxfw-armbian` | detached `main` |

Also in `le-media-kodi-vdec/`:
- `out/`: `ffmpeg-build` (out-of-tree, incremental), `ffmpeg-vdec` (install tree), `ccache`
- `fluster-vectors/`
- `results/` (gst-*.md, ffmpeg-*.txt)
- board test scripts: `board-fluster-gst.sh`, `board-ffmpeg-md5.py`, `board-ffmpeg-all.sh`, `board-h264-and-rest.sh`

The FFmpeg working tree is clean again: the cache-hint test hack was reverted on 2026-11-12 once K28 was on the board, and the shipped build is the committed branch tip.

- **Kernel:** `kernel/` with worktrees `kernel-<slug>`. The useful remotes are:
  - `kernel-collabora-mediatek` (fetched 2026-11-12)
  - `kernel-mediatek-aiot` (vendor `mtk-v6.6`, worktree `kernel-genio-mtk`)
- K28 has a worktree at `kernel-vb2-dc-cache`.
- **Armbian:** `armbian-build`, branch `extensions`.
  - Genio edge = 7.3: `patch/kernel/archive/genio-7.3/` (3000 DT, 3100 CEC, **3200 media**).
  - Config `config/kernel/linux-genio-edge.config` (`VIDEO_MEDIATEK_VCODEC=y`, `MDP3=y`, `MTK_SCP=y`, `DRM_PANFROST=y`, `CEC_MTK=m`; all built in).
  - Kernel build: `PREFER_DOCKER=no ./compile.sh rpardini-generic kernel BOARD=radxa-nio-12l BRANCH=edge` (tmux window `radxa-nio-12l-edge`, about 1.5 min with ccache). The debs land in `output/debs/linux-{image,dtb}-edge-genio_*`.
  - 3200 and 3202 are flagged `needs_rebase` against 7.3.4; they apply with an offset. Refresh them sometime.


## Tooling

- `scripts/51-media-image.sh <name>`: builds `scripts/media/<name>.Dockerfile` with docker on the VM, then `docker save | ssh board nerdctl load`. The images are `gst-fluster` (context = fluster clone) and `ffmpeg-run`.
- `scripts/50-media-ffmpeg-build.sh [--reconfigure] [--ship]`: incremental out-of-tree FFmpeg build in `vdec/ffmpeg-dev` (trixie + backports `linux-libc-dev`), ccache, about 90 s cold. `--ship` tars it to the board's `/opt/ffmpeg-vdec`.
- `scripts/30-armbian-b4.sh ext <msgid> <dir> <file> [b4 am args]`: extra args, eg. `-P 3`, take one patch of a series.
- `board-watch.sh <rc-file> [max-min]`: background watcher; ends when the run finishes, or the board is unreachable, rebooted, or has a task stuck in D for 15 s+; board checked every 8 min. `board-retest-k3.sh`: FFmpeg + GStreamer retest. `board-mdp3-soak.sh`: 20 short scale runs with idle gaps + a 21k-frame loop.
- `board-ffmpeg-md5.py <suite.json>`:
  - Pipeline: FFmpeg v4l2request → `hwdownload` (MM21 CPU detile) → md5 vs. the fluster reference.
  - Result codes: `OK`; `SW` = equals FFmpeg's own software decode while the reference differs (counted as a pass); `KO`.
  - Logs `IOMMU-FAULTS=n` per vector and aborts if the board drops.
- **ITU vectors**: fluster's parallel download (2x cores) gets "Request Rejected" from the ITU WAF, which shows up as checksum mismatches. `fluster.py -r <dir> download -j 1 -r 5 <suites>` works.
- **Never run two decode tests at once.** Concurrent runs muddled the early results.


## Test recipes (board; one at a time)

- All board scripts (`kodi-test.sh`, `board-*.sh`, `blade3-*.sh`, …) are versioned in `scripts/media/vdec/` (README) and symlinked into `le-media-kodi-vdec/`.

- **GStreamer**: `nerdctl run --rm --net=host --privileged -v /dev:/dev -v /root/vdec/vectors:/vectors --entrypoint gst-launch-1.0 vdec/gst-fluster filesrc location=X ! parsebin ! v4l2slvp9dec ! v4l2convert ! video/x-raw,format=YUY2 ! fakesink`
- **fluster**: `nerdctl run … -v /root/vdec/results:/results vdec/gst-fluster -ne run -j1 -t 60 -d GStreamer-H.264-V4L2SL -ts JVT-AVC_V1 -s -so /results/x.md`
- **FFmpeg**: `nerdctl run --rm --net=host --privileged -v /dev:/dev -v /opt/ffmpeg-vdec:/opt/ffmpeg-vdec:ro -v /root/vdec/vectors:/vectors vdec/ffmpeg-run ffmpeg -hwaccel v4l2request -hwaccel_output_format drm_prime -i X [-vf scale_v4l2m2m=format=uyvy[:w=W:h=H] | -vf hwdownload,format=nv12] -f null -`
- **MDP3 alone**: `v4l2-ctl -d /dev/video4 --set-fmt-video-out=width=1920,height=1080,pixelformat=NV12 --set-fmt-video=width=1920,height=1080,pixelformat=YUYV --stream-out-mmap=4 --stream-mmap=4 --stream-count=30`
- **Kodi**: `le-media-kodi-vdec/kodi-test.sh <clip> <1=EGL|0=plane> [secs]` (run it through `40-tmux-run.sh` plus `board-watch.sh`). By hand: `docker save kodi-rockchip-gbm:trixie-v4l2requests | ssh board nerdctl load`, then `nerdctl run -it --rm --privileged --network host -v /dev:/dev -v /run:/run -v /srv/kodi:/root/.kodi <image> kodi --logging=console --windowing=gbm --audio-backend=alsa`.
  - Settings > Player: DRM PRIME on; render method EGL (`useprimerenderer=1`) vs DirectToPlane (0).
- After any test: `journalctl -k --since @T0 | grep 'iommu.*fault'`, and check for D-state tasks.


### Kodi test setup (B4), prepared 2026-11-12. The user's answers:
- **No input device on the NIO.** Drive Kodi only over **JSON-RPC/HTTP**: pre-seed `guisettings.xml`/`advancedsettings.xml` with the web server on (port 8080, no auth, `services.webserver=true`, `services.esallinterfaces`), then `Player.Open {"item":{"file":…}}`, `Player.GetProperties`, `Settings.SetSettingValue videoplayer.useprimerenderer` (0 = DirectToPlane, 1 = EGL) and `Application.Quit`.
- **Seeing the output: Blade3 HDMI-RX** (the NIO's HDMI TX is wired to it).
  - Blade3 = CAPT node `root@192.168.66.145`, kernel 7.3.1-edge-rockchip64, mainline `snps_hdmirx` = `/dev/video3`, BGR24 only. v4l2-ctl and ffmpeg 7.1 are on the host. The user says it's free to use.
  - Capture: `v4l2-ctl -d /dev/video3 --set-dv-bt-timings query && v4l2-ctl -d /dev/video3 --stream-mmap=4 --stream-skip=5 --stream-count=N --stream-to=/tmp/f.raw`, then `ffmpeg -f rawvideo -pix_fmt bgr24 -s WxH -i /tmp/f.raw -vf scale=960:540 f%03d.png`. One test grab worked (it showed the NIO's CaptainOS console at 3840x2160@30).
  - For playback checks grab ~60 frames, then (a) look at a few PNGs, (b) check that consecutive frames differ (moving), (c) read the burned frame counter.
- **Output mode: 1080p60**, take over the display and ALSA freely. The NIO console currently runs at 4K30 into the Blade3; set Kodi to 1920x1080@60 (`videoscreen.screenmode` in guisettings, or `Settings.SetSettingValue`).
- **Media: generated test clips.**
  - In a container on the VM (the trixie `ffmpeg` package has libx264/libx265/libvpx/libaom/libsvtav1), from `testsrc2=size=WxH:rate=30` + `drawtext` frame counter (`text='%{n}'`), 30 s each.
  - Codecs H.264 (High), HEVC (Main + one Main10), VP9 (profile 0), AV1 (8-bit), at 1080p and 4K (2160p30).
  - Store in `le-media-kodi-vdec/clips/`, then tar to the NIO `/root/vdec/clips` (mount into Kodi as `/media`).
- **Kodi image**: `kodi-rockchip-gbm:trixie-v4l2requests` (built today with the MTK patches; the EGLImage MTK code is verified compiled in). Load it with `docker save kodi-rockchip-gbm:trixie-v4l2requests | ssh root@192.168.66.83 nerdctl load` (about 1.2 GB).
- **Run** (NIO): `nerdctl run -d --name kodi --privileged --net=host -v /dev:/dev -v /run/udev:/run/udev:ro -v /root/vdec/kodi-home:/root/.kodi -v /root/vdec/clips:/media kodi-rockchip-gbm:trixie-v4l2requests kodi --logging=console --windowing=gbm --audio-backend=alsa`. Check the image's entrypoint/README first (`le-media-kodi-vdec/kodi-rockchip-deb/README.md`, "Install: containers").
  - `kodi-home/userdata/advancedsettings.xml`: `<loglevel>2</loglevel>` (debug) + webserver.
  - `guisettings.xml`: webserver, `videoplayer.useprimerenderer`, DRM PRIME on.
- **Test matrix**: per clip, EGL (1) then DirectToPlane (0).
  - Start under `board-watch.sh` (NIO). Play 20 s, capture 60 frames on the Blade3, stop.
  - Record: plays / one-frame-freeze / garbage; Kodi log lines (`DRMPRIME`, `scale_v4l2m2m`, renderer chosen, EGL import errors); NIO dmesg/IOMMU faults; MDP3 `scale_v4l2m2m` frame sizes vs the plane.
  - Watch for: the aspect-fit scale matching the plane rect, `capture_buffers=12` enough (ENOBUFS in the log?), whether the EGLImage bypass is needed (look for EGL query results in the log), and the 10-bit clip falling back to software.
- **Risk**: MDP3 hangs should be gone (K29), but ask/notify the user before the first DirectToPlane run.
