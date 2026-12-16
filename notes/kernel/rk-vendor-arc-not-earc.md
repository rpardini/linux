# RK18: rk-vendor-arc-not-earc: HDMI ARC receive on vendor 6.1 (legacy ARC, not eARC)

- Branch: `nyanmisaka-rk-6.1-rkr7.2-fixes` (worktree `kernel-rk61-fixes`), 6 commits on top of "arm64: dts: rockchip: rk3539-mekotronics-r35: eMMC HS200"
- PR: [armbian/linux-rockchip#650](https://github.com/armbian/linux-rockchip/pull/650), sent 2026-12-16, all 6 commits signed off by the user (maybe rockchip-linux/kernel later)
- History: consolidated 2026-12-16; pre-consolidation commits on `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216`
- Background, tests and the eARC attempt: [`rockchip-hdmi-arc-earc.md`](rockchip-hdmi-arc-earc.md); userspace / CEC daemon: [`../media/kodi-cec-arc-pulse.md`](../media/kodi-cec-arc-pulse.md)

## PR description

**rk3588: HDMI ARC receive (legacy ARC), with example boards and debugfs**

turns out rk3588 can ARC (not eARC) 
all of it Opus 5.5 medium; severely poked every way, and tested, by me, on multiple boards with a single TV
to enable ARC: set `rockchip,hdmi-arc` on `hdmiN` and `hdptxphyN`, enable `spdif_rxN`, and add a `simple-audio-card` capture card with its own `rockchip,dummy-codec` per card
- the board must AC-couple HDMI pins 14 and 19 to the HDPTX sideband (check schematics; or just try)
- debugfs `/sys/kernel/debug/dri/0/hdmiN/phy` accepts `arc` (start the sideband in ARC mode, no DT change needed) and `sboff` (turn it off)
- audio only flows once userspace has done the CEC ARC handshake with the TV
this gets something going, go take it upstream (I won't)


