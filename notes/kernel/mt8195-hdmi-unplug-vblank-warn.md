---
id: K25
title: "MT8195 HDMI: vblank timeout WARN + runtime PM underflow on CRTC disable"
status: parked
next: "prove it's pre-existing (build without K23 3102), check lore, analyze"
branch: none
updated: 2026-11-14
---

# K25: MT8195 HDMI vblank timeout WARN + runtime PM underflow (ETHDR / MDP-RDMA)

## Resume here

- Parked (user, 2026-11-14). Not analyzed yet. No branch.
- **Likely pre-existing, not caused by K23: unverified.**
- Not specific to HPD: it fires on unplug and on reboot.
- Matters for the TV test: switching TV inputs or turning the TV off can drop HPD the same way as an unplug.

## Symptom on unplug (2026-11-12, K23 hotplug test)

- NIO-12L, Armbian `7.3.4-edge-genio` + genio-7.3 `3100..3104` (K23 CEC).
  - CAPT-k8s image: no desktop, fbdev console on HDMI.
- On every HDMI unplug (TX to Blade 3 HDMI IN):
  - `mediatek-drm mediatek-drm.9.auto: [drm] vblank wait timed out on crtc 0`
  - `WARNING: drivers/gpu/drm/drm_vblank.c:1329 at drm_crtc_wait_one_vblank`
  - then 9× `Runtime PM usage count underflow!`:
    - `mediatek-disp-ethdr 1c114000.hdr-engine`
    - `mediatek-mdp-rdma 1c104000..1c10b000.dma-controller`
- Replug works: the picture comes back (Blade 3 locks 3840×2160@30) and CEC re-claims its address.
- Logs:
  - [dmesg](mt8195-cec/2026-11-12-hotplug-dmesg.txt)
  - [state](mt8195-cec/2026-11-12-hotplug-state.txt)
  - [CEC monitor](mt8195-cec/2026-11-12-hotplug-cec-monitor.txt)

## Trace (both times the same)

```
drm_crtc_wait_one_vblank
mtk_crtc_atomic_disable
drm_atomic_helper_commit_crtc_disable
drm_atomic_helper_commit_tail_rpm
...
drm_client_modeset_commit
__drm_fb_helper_restore_fbdev_mode_unlocked
drm_fb_helper_set_par
drm_fb_helper_hotplug_event
drm_fbdev_client_hotplug
drm_client_dev_hotplug
drm_helper_hpd_irq_event
__mtk_hdmi_v2_isr_thread
mtk_hdmi_v2_isr_thread
```

## Second trigger: reboot (2026-11-14, LE image #4, kernel 7.3.4)

- UART on reboot, HDMI connected to the TV (no unplug): the same WARN on crtc 0 at `drm_vblank.c:1329`.
  - Path: `mtk_crtc_atomic_disable` ← `drm_atomic_helper_disable_all` ← `drm_atomic_helper_shutdown`
    ← `mtk_drm_shutdown` ← `device_shutdown` ← `kernel_restart`.
- The user says it had happened before, so it's not caused by the 2026-11-14 CEC/MDP3 fixes. The reboot still completes.

## Reading so far

- **Any CRTC disable on crtc 0 (the vdosys1 HDMI path) misses the vblank.**
- Suspects:
  - the vblank IRQ source for vdosys1 (ovl_adaptor/mutex) is stopped or gated before `mtk_crtc_atomic_disable` waits
  - or the wait is done after the pipe is stopped
- The vdosys1 components (ETHDR, MDP-RDMA via `mtk_disp_ovl_adaptor`) get one runtime-PM put too many.
- K23 patch 3 (`drm/mediatek: hdmi: register a CEC notifier for HDMI v2`) is not in the trace.
  - It only sets `DRM_BRIDGE_OP_HDMI_CEC_NOTIFIER` + `hdmi_cec_dev`; the notifier runs on detect/HPD and only touches the CEC physical address.
- Nothing upstream since v7.3 but refactors (checked 2026-11-14), in:
  - `mtk_crtc.c`, `mtk_disp_ovl_adaptor.c`, `mtk_ethdr.c`, `mtk_drm_drv.c`

## To do

1. Prove it's pre-existing: build genio edge without `3102` (or without all of `310x`), unplug once, check dmesg.
   - Or check on the TV session with a stock kernel.
2. Check upstream / lore (v7.4+ may already have a fix) for MT8195 HDMI:
   - `mtk_crtc_atomic_disable` vblank timeout
   - `ovl_adaptor` / `ethdr` runtime PM underflow
3. Look at `mtk_crtc_atomic_disable()` (vblank wait while the pipe is already stopped).
4. Check the `pm_runtime_put` balance in `mtk_disp_ovl_adaptor.c` / `mtk_ethdr.c` / `mtk_mdp_rdma.c`.

## Links

- K23 test notes: [mt8195-cec](mt8195-cec/README.md).

## Log

### 2026-11-12

- Found during the K23 hotplug test: WARN and underflow on every HDMI unplug.
  - First reading: after HPD low, fbdev disables the CRTC and the vblank never arrives because the HDMI link is gone.
  - Superseded on 2026-11-14: it isn't about HPD.

### 2026-11-14

- Same WARN on reboot with HDMI connected.
- Checked upstream since v7.3: only refactors.
- Parked (user).
