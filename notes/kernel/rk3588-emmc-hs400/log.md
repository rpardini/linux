# K36: log

History, oldest first. Current state: [README.md](README.md).

## 2026-12-07

- Started from Shawn Lin's review of K12 v1 3/4 (`mmc-hs200-1_8v` redundant): why HS200 on Blade 3, why is vendor HS400 fine
  - bisect on blade3c: mainline's TX tap 0xA is the first failing tap; vendor moved to 0x9 in 2022-03
  - debug kernel: branch `emmc-hs400-debug` = v7.4-rc6 + Armbian rk3576-0013/0014 + 2 DEBUG commits
  - debug patches exported to userpatches as `zzz-local-zdebug-rk3588-emmc-*.patch`
- First series: cover + 2 on v7.4-rc6 (driver identical on torvalds master)
  - 1: per-SoC `hs400_txclk_tapnum`, RK3588 0x9, RK3576 0xA; 2: honour `rockchip,txclk-tapnum` in HS400
  - Shawn Lin added as To (user); no binding patch
- Board test of the Armbian port (branch `k36-armbian-test`; board kernel choice by the user, not pure v7.4-rc6)
  - TXCLK 0x29000009; read 3x4 GiB identical 244 MB/s; 5 + 2 write passes (14 GiB) 239 MB/s, 0 recoveries
  - DT override `[0a]`: writes fail (24 recoveries); `[05]` (TXCLK 0x29000005): 2 passes OK, 231 MB/s
- Clean re-test, build P79f7: stock DTB without `mmc-hs200-1_8v` gives HS200 (Shawn's point confirmed)
  - HS400 ES: 26 GiB written ~238 MB/s, 1 CQE recovery (silent, at 174 s), none in the last 12 GiB
- Armbian commits on `extensions` (user: now, lore link to follow)
  - also "... eMMC: drop redundant mmc-hs200-1_8v" (K12 v2 sync); no eMMC userpatches left
  - build from committed state: HS400 ES, TXCLK 0x29000009, read 242 MB/s, writes 236 MB/s, 0 recoveries
- Research: lore reports, TRM, mainline board survey, Amlogic prior art
  - STATUS1 read on blade3c: delay = N/32, so 0xA = 112.5 degrees
  - Heiko objects to unitless taps in DT, which put the old 2/2 in question
  - Claude recommended 1/2 alone, `clk-phase-mmc-hs400` as a follow-up
- [Reply to Heiko](https://lore.kernel.org/all/7879086d-64e4-4369-b41d-b7666151cc4c@pardini.net/) sent by the user (23:40)
  - text as sent is about `reply-heiko-k12-v1-3of4-tap-degrees.txt`; the user may have edited it further

## 2026-12-08

- The TX constant's name found to be stale (born as 0x8, retuned without a rename), not a CMDOUT mix-up
- Reworked to 3 patches (user): 0x9 fix, rename to `DLL_TXCLK_TAPNUM_RK3576_HS400`, `clk-phase-mmc-hs400` in + out
  - replaces `rockchip,txclk-tapnum` in HS400; RK3576 left alone
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-pre-degrees-20261207` (d61a81aacda6)
- 3-patch board test on blade3c passed; user added SoB to all 3
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-3patch-sob-20261208`
  - Armbian port `k36-armbian-port-v2`, `rk3588-0020` regenerated
  - armbian backup: `backup/extensions-pre-k36-3patch-20261208`
- Simplified to a single patch (user): fix + rename, no DT knob
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-pre-single-20261208`
  - user SoB added (K36 2604a05b1f9b); Armbian port `k36-armbian-port-v3`, not re-tested on the board
  - armbian backup: `backup/extensions-pre-k36-single-20261208`
- Meko R58X-Pro: the single patch (0x9) is not enough; TX windows measured on both boards, 0x4 soaked OK
  - debug branch `k36-meko-debug`, userpatches `zzz-local-zdebug-k36-meko-{1,2,3}-*.patch`, build Pea48
  - open then: change the default to 0x4?
- User: keep 0x9 as default, bring the `clk-phase-mmc-hs400` knob back as 2/2, no RK3576 patch
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-pre-knob-20261208`
  - Armbian port `k36-armbian-port-v4`; backup `backup/extensions-pre-k36-knob-20261208`
  - Meko HS400 DT commit added to Armbian; K30 unchanged (user)
- Final test on both boards passed (build P1c3f)
- Final wording; cover last edited by the user
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-pre-wording-20261208`
  - patch 1 no longer says "data CRC" (the Meko shows CQE errors); Armbian `rk3588-0020` in sync
- RK16: ported 2/2 to vendor 6.1 for the Meko
- Rock 5B: Armbian 150 MHz cap dropped, untested; more boards switched to HS400 in Armbian, untested
  - plan: the user sends Blade 3 + Meko + K36 + Rock 5B to Armbian as one PR

## 2026-12-09

- iav asked on Armbian PR 11777 about STRBIN `TAP_VALUE_SEL`: correct for the Armbian port only; user: won't fix

## 2026-12-25

- Armbian PR 11777 merged by Igor, with his test results
- K36 rebased onto mmc/next 7cc687aec9c3 by the user, patches unchanged
  - backup: `backup/b4-rk3588-emmc-hs400-txtap-pre-mmc-next-20261225`
- Cover: Igor's results added, answer to Shawn's `rk_timing_priv` suggestion
- User contacted Rippanda12 on ameriDroid/images#9
