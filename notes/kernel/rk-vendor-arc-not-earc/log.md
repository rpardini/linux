# RK18: log

## 2026-12-15

- Rockchip HDMI ARC/eARC research (RK3588, RK3576, RK3538/RK3539, RK3528); nothing built or tested
  - no STATUS topic yet: notes only (user's choice)
  - answer: HW is there; the board reference circuit is "ARC yes, eARC no", so legacy ARC first
- Main development target: Mixtile Blade 3 `blade3a` (`root@192.168.66.145`), kernels freely switchable (user)
  - HDMI0 (only HDMI TX) is eARC-wired: C440/C441, nets `HDMI0_eARC+/-`; TV does both ARC and eARC
  - ports: HDMI TX0 → `SPDIF_RX0` (0xfde08000), GRF `VO1_CON4`, PHY `hdptxphy0` / `hdptxphy_hdmi0`
  - K12 worktree `kernel-rk3588-mixtile-blade3` already had hdmi0 + `hdmi0_sound` enabled
- Next step options put to the user (all superseded)
  - proof of HW on blade3a (vendor or mainline + debug hacks), legacy ARC then eARC
  - mainline SPDIF RX driver first, based on the vendor `rockchip_spdifrx.c`
  - RFC to dri-devel / linux-sound on modelling eARC RX in DRM bridge + ASoC
- reComputer RK3588 thought ARC-capable only once C192/C193 (TX0) or C203/C205 (TX1) are fitted
- Open questions then
  - TV model, and whether CEC is enabled on it (later: a TCL TV, CEC works)
  - does a Rockchip HW design guide explain "not support eARC": silicon/PHY limit or just this circuit? Not on disk

## 2026-12-16

- blade3a vendor-kernel session, two devmem SError panics; debug kernel built from `kernel-rk61-fixes`
  - state before the ARC debug work: backup `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-arc-20261216` (`746a1a622a0c8`)
- Legacy ARC capture works on blade3a; the user confirmed the audio
- eARC tried: discovery never completes; parked
- STATUS topic RK18 added
- Automatic ARC in the vendor kernel, then simplified: eARC controller handling dropped
- ARC works on reComputer RK3588 HDMI1; HDMI0 DDC dead on that unit
- CEC / PulseAudio / Kodi daemon designed, written and board-tested on the reComputer (see the media note)
- History consolidated to 6 commits; force-pushed with the user's OK
  - old head `29e11d407bdf4` on `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216`
- Sent as armbian/linux-rockchip [#650](https://github.com/armbian/linux-rockchip/pull/650)
  - the user reworded the debugfs commit, signed off all 6, rebased and opened the PR

## 2026-12-25

- Review of #650: EvilOlaf approved, no comments; CI green, CodeRabbit nothing actionable
- Copilot, 2 findings in `phy-rockchip-samsung-hdptx.c`, both fixed and squashed into their original commits
  - debugfs `arc`/`sboff` guard missed eDP: `dp_mode` is only true for the DP submode, never cleared after DP → HDMI
    - now `phy_get_mode(hdptx->phy) == PHY_MODE_DP`; low impact: the file only exists when the HDMI driver created `hdmiN`
  - `status` could be logged uninitialized on a regmap read error: now `u32 status = 0`
    - not Copilot's `if (!ret)`, which would hide the value on a timeout
- User decisions: no testing of this round (not even a build), no replies to the Copilot threads, the user updates the PR
- Rebased onto upstream `rk-6.1-rkr7.2` at "media: v4l2-async: fix type confusion in clr_unready_dev"
  - pre-rebase branch `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-pr650-review-20261225`
