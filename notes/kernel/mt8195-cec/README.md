---
id: K23
title: "MT8195 HDMI CEC: binding, driver, HDMI v2 notifier, DT (NIO-12L)"
status: prepared
next: user reviews the wording and adds SoB, then b4 send --dry-run; the user sends
updated: 2026-11-15
---

# K23: MediaTek MT8195 HDMI CEC (Radxa NIO-12L)

The MT8195 has an HDMI CEC controller and mainline has no driver for it.
On the NIO-12L, mainline logs "Failed to find CEC node" (`mtk_cec.c` only does MT8173 hotplug detection).

## Resume here

- v1 is prepared and unsent: 6 patches + cover, base v7.4-rc2.
- Before sending: the user's SoB (`git rebase --signoff` on the 6 patches + cover), `b4 send --dry-run`, then send.
  - `b4 prep --check` only flags the missing SoB on patch 1, plus the usual MAINTAINERS note.
- MT8188 is untested; the cover says so.
- A TV test is optional. Suspend/resume skipped (user: not relevant for CEC use).
- The cover's test claims predate the CodeRabbit fixes (user: no re-test before v1).
- Open: the cover says "not tested: a TV (beyond basic use with Kodi)"; the old note says no real TV was tested.
- Open: no cec-compliance re-test against the Blade 3 since the CodeRabbit fixes (optional, needs the bench).
- Open: the worktree `/opt/linuxdev/kernel-genio-mtk` (vendor reference) doesn't exist (2027-01-01).

## Safety

- **Never touch the CEC registers via /dev/mem while the adapter is unconfigured** (clocks gated).
  - The bus hangs and the watchdog resets the board, with nothing on the UART.
- Before installing a kernel on the CAPT boards: fix the versions in `/boot/extlinux/extlinux.conf` first (it pins them).

## Series

- Branch `b4/mt8195-cec` on v7.4-rc2 (`7475ea8b5861`), worktree `/opt/linuxdev/kernel-cec`.
- change-id `20261108-b4-mt8195-cec-7f2840a477aa`, cover strategy `commit`.
- Recipients are in the cover (from `b4 prep --auto-to-cc`); Tommy Chen via trailers.

1. `dt-bindings: media: cec: add MediaTek MT8195 HDMI CEC controller`
2. `media: cec: add MediaTek MT8195 HDMI CEC driver` (Co-developed-by + SoB Tommy Chen, vendor `737f4ade54b2`)
3. `drm/mediatek: mtk_hdmi: Register a CEC notifier for HDMI v2`
4. `arm64: dts: mediatek: mt8195: Add HDMI CEC controller`
5. `arm64: dts: mediatek: mt8395-radxa-nio-12l: Enable HDMI CEC`
6. `arm64: defconfig: Enable MediaTek HDMI CEC`

- Binding `media/cec/mediatek,mt8195-cec.yaml`: `mediatek,mt8195-cec`, or `mediatek,mt8188-cec` with that fallback.
  - Clock names `cec-66m-h`, `cec-66m-b`, `hdmi-32k`, `hdmi-26m` (gate names; roles unknown without a datasheet).
  - `hdmi-phandle` required. Maintainer: the user, also in the MAINTAINERS entry.
- Driver `drivers/media/cec/platform/mediatek/mtk-hdmi-cec.c`, `CEC_MTK` (selects `CEC_CORE`, `CEC_NOTIFIER`).
- Patch 3: only HDMI v1 (`mtk_hdmi_ver_conf.has_cec_hpd`) still looks up the `mediatek,mt8173-cec` node.
  - v2 sets `DRM_BRIDGE_OP_HDMI_CEC_NOTIFIER` + `bridge.hdmi_cec_dev`, so the physical address follows the EDID.
  - No DRM Kconfig change: `DRM_DISPLAY_HDMI_CEC_NOTIFIER_HELPER` is `def_bool CEC_NOTIFIER`.
  - It ends "mediatek-drm-hdmi-v2 1c300000.hdmi-tx: error -EOPNOTSUPP: Failed to find CEC node".

## Driver design

- Modelled on `s5p_cec.c` / `tegra_cec.c`: CEC notifier, threaded IRQ, one spinlock for registers and TX state.
  - `cec_received_msg()` / `cec_transmit_attempt_done()` are called outside the lock. TX is reported before RX.
- Caps `CEC_CAP_DEFAULTS | CEC_CAP_CONNECTOR_INFO`, 1 logical address (slots 2/3 set to 0xf).
  - `CEC_CAP_NEEDS_HPD` not set: separate block; not tested with a TV that drops HPD in standby.
- Retries: hardware retransmit counts are 0, the core retries.
- Signal free time: the hardware doesn't wait on an idle bus, so the driver does (`signal_free_time` × 2.4 ms).
- Power off uses `disable_irq_nosync()`; the IRQ thread returns `IRQ_NONE` while not enabled.
  - `remove()` does `disable_irq()` before `cec_unregister_adapter()`.
- Suspend: `pm_lock` + `suspended` flag; enable/disable and the address are only recorded while off; TX gives `-EIO`.
  - No CEC wakeup.
- Open: the TX status mapping was written from the vendor code; only part of it (NACK) was seen on hardware.

## Decisions (user)

- From: the user, "Based on the MediaTek vendor driver by Tommy Chen"; keep MediaTek's copyright; Cc Tommy.
- No monitor-all (`CEC_BYPASS`), no 3 logical addresses, no wakeup from suspend in v1.
- No `Assisted-by:`. No AI `Signed-off-by`; the user adds theirs.
- Base v7.4-rc2, over media-committers `next`.

## Armbian

- `kernel/archive/genio-7.3/3100…3104-*.patch` = patches 1–5; `CONFIG_CEC_MTK=m` in `linux-genio-edge.config`.
  - Commit "genio: edge: HDMI CEC for MT8195 (NIO-12L)" on `extensions`.
  - `MEDIA_CEC_SUPPORT`, `CEC_CORE` and `CEC_NOTIFIER` are already on (via `CEC_CROS_EC=y`).
- `CONFIG_MEDIA_CEC_RC` is off in genio edge and rockchip64 edge: no remote-key input device. Decide later.
  - libcec/Kodi don't need it.

## Later

- TV test: `cec-ctl -d0 --playback` + `cec-ctl -M` while pressing remote keys; `--image-view-on` / `--standby` to 0.
  - Input switching, TV off/on (PA and the [K25](../mt8195-hdmi-unplug-vblank-warn.md) WARN), `cec-compliance -r 0`.
  - Kodi with `cec-client -l` showing a Linux adapter.
- If TX status or RX misbehaves: compare with the vendor flow (start-bit workaround, broadcast ACK semantics).
- Check whether the new `HPD_PRESENT` CEC feature affects notifier-based drivers, before a v2.
- Monitor-all, 3 logical addresses, CEC wakeup; MT8188/MT8370 DT nodes by someone with hardware.
- Canonical tree (remote `kernel-canonical-linux-mtk`, fetched): worktree + Armbian vendor patches (low priority).

## Files

- [hardware.md](hardware.md): registers, clocks, IRQ, vendor trees and how to fetch them, vendor driver issues.
- [testing.md](testing.md): board test of 2026-11-12, setup and results. Logs: `2026-11-12-*.txt`.
  - SFT measurement: [sft_test.py](sft_test.py) (NIO) and [sft_rx.py](sft_rx.py) (receiver).
- [references.md](references.md): lore and documents used for v1; saved in `/opt/linuxdev/lore/topics/K23/refs/`.
- [log.md](log.md): history.
- Related: [K24](../snps-hdmirx-cec-phys-addr.md), Armbian PR review drafts (`drafts/media/le-media-kodi-vdec/armbian-pr-11362-11363-review.md`).
