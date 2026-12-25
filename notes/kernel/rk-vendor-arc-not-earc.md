# RK18: rk-vendor-arc-not-earc: HDMI ARC receive on vendor 6.1 (legacy ARC, not eARC)

- Branch: `nyanmisaka-rk-6.1-rkr7.2-fixes` (worktree `kernel-rk61-fixes`), the 6 commits at the top, above 4 other local ones; rebased 2026-12-25 onto upstream `rk-6.1-rkr7.2` at "media: v4l2-async: fix type confusion in clr_unready_dev"
- PR: [armbian/linux-rockchip#650](https://github.com/armbian/linux-rockchip/pull/650), sent 2026-12-16, all 6 commits signed off by the user (maybe rockchip-linux/kernel later)
- History: consolidated 2026-12-16; pre-consolidation commits on `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216`
- Background, tests and the eARC attempt: [`rockchip-hdmi-arc-earc.md`](rockchip-hdmi-arc-earc.md); userspace / CEC daemon: [`../media/kodi-cec-arc-pulse.md`](../media/kodi-cec-arc-pulse.md)

## Review of #650 (2026-12-25)

- EvilOlaf approved, no comments. CI green, CodeRabbit nothing actionable.
- Copilot, 2 findings, both in `phy-rockchip-samsung-hdptx.c`, both fixed and squashed into their original commits:
  - debugfs `arc`/`sboff` guard missed eDP: `dp_mode` is only true for the DP submode, and is never cleared after a DP to HDMI switch. Now `phy_get_mode(hdptx->phy) == PHY_MODE_DP`. Low impact: the file only exists when the HDMI driver has created `hdmiN`.
  - `status` could be logged uninitialized on a regmap read error: now `u32 status = 0`. Not Copilot's `if (!ret)`, which would hide the value on a timeout.
- User decisions: no testing of this round (not even a build), no replies to the Copilot threads, the user updates the PR.
- Pre-rebase branch: `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-pr650-review-20261225`

## PR description

**rk3588: HDMI ARC receive (legacy ARC), with example boards and debugfs**

turns out rk3588 can ARC (not eARC) 
all of it Opus 5.5 medium; severely poked every way, and tested, by me, on multiple boards with a single TV
to enable ARC: set `rockchip,hdmi-arc` on `hdmiN` and `hdptxphyN`, enable `spdif_rxN`, and add a `simple-audio-card` capture card with its own `rockchip,dummy-codec` per card
- the board must AC-couple HDMI pins 14 and 19 to the HDPTX sideband (check schematics; or just try)
- debugfs `/sys/kernel/debug/dri/0/hdmiN/phy` accepts `arc` (start the sideband in ARC mode, no DT change needed) and `sboff` (turn it off)
- audio only flows once userspace has done the CEC ARC handshake with the TV
this gets something going, go take it upstream (I won't)


