<!-- notes: old text, kept as is -->
# RK3539 (Meko R35, RK17): HDMI output, rkmpp decode, CEC

Board: see [`README.md`](README.md). Image: Armbian trixie `kodi-gbm` (kodi-rockchip-gbm
`20261211-2310-kodi-Piers-ffmpeg-81rkmpp`), vendor 6.1.172, board on a 4K HDR TV (HDMI 2.x mode).

## HDMI capped at 1080p (found 2026-12-12)

- TV EDID (`edid-decode`): DTD 1 3840x2160@60 (preferred), VICs 93-98 (2160p24/25/30/50/60, 4096x2160@24),
  HF-VSDB max TMDS 600 MHz + SCDC + scrambling, Y420 at 2160p50/60, HDR static metadata (ST2084, HLG), BT2020.
  Physical address 2.0.0.0.
- `/sys/class/drm/card0-HDMI-A-1/modes` tops out at 1920x1080.
- DRM debug (`echo 0x06 > /sys/module/drm/parameters/debug; echo detect > .../status`):
  every mode wider than 1920 is `BAD_HVALUE`, and 1600x1200 (162 MHz) is `CLOCK_HIGH`.
- Neither the HDMI driver nor the PHY rejects them:
  - `dw_hdmi_qp-rockchip.c` `dw_hdmi_rockchip_mode_valid()` allows up to 600 MHz;
  - the inno PHY `rockchip,phy-table` goes up to 594 MHz;
  - the VOP2 VP data for rk3538 says `dclk_max` 600 MHz, `max_output` 4096.
- The cause is in `rockchip_drm_vop2.c` (VP init):
  ```c
  if (cpu_is_rk3538()) { /* RK3538 max support 1920x1080P60 */
      vp->dclk_max = 148500000;
      vp->max_output.width = 1920;
  }
  ```
  `cpu_is_rk3538()` (`include/linux/rockchip/cpu.h`) gets no `rockchip_soc_id` (cpuinfo has no RK3538/9 entry), so it
  falls back to `of_machine_is_compatible("rockchip,rk3538")`. The board DT had
  `"mekotronics,r35", "rockchip,rk3539", "rockchip,rk3538"`; the last one was added only for MPP (below). The earlier
  note that it was harmless (no callers) was wrong: VOP2 is the only caller.
- Nothing else in the tree uses the machine compatible (`cpu_is_rk353x`, `soc_is_rk353x`, `of_machine_is_compatible`).

## MPP SoC detection

- MPP `osal/mpp_soc.c` joins `/proc/device-tree/compatible` and does a `strstr` per table entry. With no match it
  uses `mpp_soc_default` (vdpu1/vdpu2/vepu only): no rkvdec, so no hardware decode for HEVC, AV1, VP9 or H.264.
- Upstream rockchip-linux/mpp has had an `rk3539` entry (vdpu384b_no_avs2 + rkjpegd + vdpu2, "4K decoder") since
  `6736d8a8c0a0` "feat[vdpu384b]: Enable support for RK3539." (2025-12-30). It changes `osal/mpp_soc.c`,
  `osal/inc/mpp_soc.h`, `hal_av1d_com.c`, `hal_h265d_com.c`, `hal_vp9d_com.c`, `hal_jpegd_vpu730.c`. nyanmisaka
  pointed to it (`mpp_soc.c` L1062 at 9b56348cc613).
- kodi-rockchip-deb `Dockerfile.kodi` builds `nyanmisaka/mpp` branch `jellyfin-mpp` (head `848b885f9558`,
  2026-11-03): compared with `6736d8a8c0a0` it has diverged (13 ahead, 6 behind), no rk3539. The board's
  `/usr/local/lib/librockchip_mpp.so.0` has the string `rk3538`, no `rk3539`.
- Handed to the `kodi-rockchip-gbm-updates-nyanmisaka` session (2026-12-12): newer MPP (or a backport of
  `6736d8a8c0a0`), maybe newer FFmpeg and librga too.

## Fix (2026-12-12)

- Kernel fork `nyanmisaka-rk-6.1-rkr7.2-fixes` `7ef053b2fd242` "arm64: dts: rockchip: rk3539-mekotronics-r35: drop
  the rk3538 compatible" (also drops the DTS header paragraph about it). Squashed into the board commit
  "arm64: dts: rockchip: add Mekotronics R35 (RK3539)" on 2026-12-12.
- Built `O=.build`: `rk3539-mekotronics-r35.dtb` and the userpatches `rk3539-mekotronics-r35-mce-ir.dtb` (the board
  boots the MCE one, extlinux `fdt`). Decompiled, the only difference from the board's dtb is the compatible.
- **Deploy order: MPP with rk3539 first, then the dtb.** The dtb alone loses all rkvdec decode with the current MPP.
- Not done: Armbian rebuild, fork push. Board: dtbs copied by hand (see below).

## Live playback check (2026-12-12, before the fix)

Test media: HEVC (Kodi log: `DRMPRIME::Open - using decoder ... HEVC decoder`, hevc_rkmpp), 3840x2160 10-bit HDR10.

- `/sys/kernel/debug/dri/0/summary`: Esmart0 **NV15 3840x2160** direct to plane, scaled by VOP2 to **1920x1080p24**
  (dclk 74.25 MHz). Kodi's refresh-rate switching to 24p works. No GUI plane during playback.
- Output: `hdr_type[HDR10]`, ST2084, BT.2020, YCbCr limited; HDMI `Color Format: YUV444, Color Depth: 8 bit`.
  Connector `color_depth` = 24bit (enum Automatic/24bit/30bit), `color_format` = ycbcr444. The user says colours look
  great (were darker on the NanoPC-T6 with v4l2requests + mainline). 10-bit output not pursued for now.
- Decode: `/proc/mpp_service/load` (`load_interval` 1000): `fda10100.rkvdec` load 68.5 %, utilization 27.7 %;
  `rkvdec0/task_count` +238 in 10 s = 23.8 fps (real time). `aclk_rkvdec` 297 MHz, `clk_hevc_ca_rkvdec` 594 MHz.
- CPU 88 % idle, kodi-gbm ~17 % of a core; panthor 400 MHz, ~4 % load; DMC 1056 MHz; SoC 47.6 °C.
- dmesg: no VOP underruns, no MPP or IOMMU errors.
- Tools installed on the board for this: `edid-decode`, `v4l-utils` (`cec-ctl`), `libdrm-tests` (`modetest`).

## CEC

- `/dev/cec0`: `dw_hdmi_qp-rockchip`, caps `0x1e` (LOG_ADDRS, TRANSMIT, PASSTHROUGH, RC; **no PHYS_ADDR**: the
  kernel sets the physical address from the EDID). Kodi's libcec claims it: LA 2 (Recording Device 2, libcec's
  default type), vendor Pulse-Eight, CEC 1.4.
- **Physical address 2.0.0.0 = the box is on TV input HDMI 2.**
- TX/RX to the TV works: `cec-ctl -d0 --to 0 --give-device-power-status` → on; `--get-cec-version` → 1.4;
  `--give-device-vendor-id` → `0x6d746b`.
- Kodi shows "HDMI port: 1" (Settings → System → Input → CEC). In `PeripheralCecAdapter.cpp`
  (`SetConfigurationFromLibCEC`), the port and "connected device" settings are shown only when libcec does not report
  `bAutodetectAddress`. libcec's Linux adapter doesn't, so Kodi shows the default port 1. libcec can't set the
  address on this adapter (no `CEC_CAP_PHYS_ADDR`), so the setting has no effect; the bus uses 2.0.0.0.
  `peripheral_data/cec__dev_cec0.xml` has `cec_hdmi_port=1`, `physical_address=2000`.
- Remote passthrough not tested: no CEC remote at hand (user).

## Deployed and tested (2026-12-12)

- kodi-rockchip-deb 90rkmpp (local build by the nyanmisaka-updates session): `20260513-kodi-Piers-ffmpeg-90rkmpp`,
  `Kodi Piers @ada4306739, ffmpeg-rockchip 9.0 @12b8e9618e, dav1d 1.5.5, MPP @a838ef8bb5, RGA @1d330cc285`
  (MPP = `armsurvivors/mpp` `jellyfin-mpp-develop-port`, jellyfin-mpp rebased onto rockchip-linux/mpp develop
  9b56348c). Installed with `apt install --allow-downgrades` (local version < CI version).
  - Its maintainer scripts stop `kodi.service` (stop timed out → SIGKILL), so installing it interrupts playback.
- Both dtbs on the board (`/boot/dtb/rockchip/`, old ones `*.dtb.bak-rk3538compat`), rebooted: compatible
  `mekotronics,r35 rockchip,rk3539`, modes up to 3840x2160 (also 2560x1440, 1600x1200), Kodi GUI 3840x2160p60
  (594 MHz, AFBC AR24 on Cluster0), YUV444 8-bit.
- One burst of 10 VOP `POST_BUF_EMPTY` at 25.6 s (Plymouth → Kodi handover at 4K60), none after.
- HEVC Main10 4K HDR10 (same kind of media): hevc_rkmpp through the MPP rk3539 entry; **3840x2160p24** (297 MHz),
  Esmart0 NV15 3840x2160 1:1 (no scaling), HDR10 ST2084/BT.2020, YUV444 8-bit; rkvdec 23.8 fps, load 52-86 %,
  utilization 26-30 %; CPU ~94 % idle, kodi-gbm ~8 %; GPU 16 % at 400 MHz; SoC 48-51 °C; no underruns in 70 s+, no
  MPP/IOMMU errors.
- AV1 4K 10-bit HDR10 (short clip, ended on its own): av1_rkmpp via the MPP rk3539 entry; **3840x2160p60** (594 MHz),
  NV15 1:1 to plane; ~59 fps decoded (real time); rkvdec load 46-63 %; CPU ~91 % idle, GPU 0-2 %, SoC 52-54 °C; no
  underruns, no MPP/IOMMU errors. One Kodi `OutputPicture - timeout waiting for buffer` warning around the
  HEVC→AV1 switch.

## Next

1. ~~New MPP, dtbs, 4K re-test~~ done 2026-12-12 (above).
2. VP9 at 4K on the new MPP (AV1 done).
3. Armbian: rebuild the kernel package from the fork (dtb change), CI build of kodi-rockchip-deb 90rkmpp.
4. ~~DONE 2026-12-12: armbian-build `extensions` 74214e5bb8 "kodi-gbm: use kodi-rockchip-deb's stable .deb names" (release
   20261212-0430, not pushed)~~ `extensions/kodi-gbm.sh`: kodi-rockchip-deb .deb names are now stable (user decision, kodi-rockchip-deb
   `a136fc1`): `kodi-rockchip-gbm_${ARCH}_${FLAVOR}_${RELEASE}.deb` and `ffmpeg-kodi-rockchip-gbm_...` (same scheme).
   Drop `KODI_GBM_FFMPEG_ID` and `KODI_GBM_KODI_BRANCH` (docs ~12-13, defaults 40-41, `deb_file` at 103), use
   `deb_file="kodi-rockchip-gbm_${ARCH}_${KODI_GBM_FLAVOR}_${RELEASE}.deb"`; releases/latest resolution can stay (or
   `${repo_url}/releases/latest/download/${deb_file}`). **Only after** kodi-rockchip-deb is pushed and a kodi-latest
   run has published a release with the new names (no fallback: user). Commit bullet links the kodi-rockchip-deb
   release/commit (no lore). Last time the ordering matters.
