---
id: K36
title: "RK3588 eMMC HS400 writes: TX DLL tap 0x9 + clk-phase-mmc-hs400"
status: prepared
next: user sends the series mid-January
updated: 2026-12-25
---

# K36: RK3588 eMMC HS400 TX DLL tap

On some RK3588 boards eMMC writes fail in HS400, while reads work. Mainline's TX tap 0xA is 112.5 degrees;
vendor and U-Boot use 0x9. Found via Shawn Lin's review of K12 v1 3/4.

## Resume here

- Not sent yet. The user sends mid-January (v7.6 material), never Claude.
- The series is cover + 2, SoB on both patches:
  - 1/2: RK3588 HS400 TX tap 0x9 and rename of `DLL_TXCLK_TAPNUM_90_DEGREES`. Fixes c6f361cba51c, Cc stable.
  - 2/2: generic `clk-phase-mmc-hs400` (degrees: in → STRBIN, out → TXCLK) as a per-board knob.
- Rebased onto mmc/next 7cc687aec9c3: W=1 compile clean, not board-tested on this base.
  - Board tests ran on Armbian edge 7.4-rc6 with the series ported.
- The cover has Igor's results (no Tested-by, user) and answers Shawn's `rk_timing_priv` suggestion.
- Waiting: a reply from Rippanda12 about the competing fix.
- After sending: add the lore link to the Armbian commit and to the RK16 driver commit ([rk16.md](rk16.md)).

## Work tree

- Branch `b4/rk3588-emmc-hs400-txtap`, worktree `kernel-rk3588-emmc-hs400-txtap`.
- Armbian port branch `k36-armbian-port-v4`, debug knobs branch `k36-meko-debug`: both in `kernel/`, without a worktree.
  - Their old debug worktree `kernel-rk3588-emmc-hs400` is gone (checked 2027-01-01).
- Auto-to-cc: Ulf, Adrian, Heiko, Yifeng, Sebastian, linux-mmc/arm/rockchip. Shawn Lin is added as To (user).

## Decisions (user)

- 0x9 stays the default for all RK3588, although it fails on the Meko: those boards use the DT knob.
- The knob is the generic `clk-phase-mmc-hs400`, not a raw tap in `rockchip,txclk-tapnum`.
- No RK3576 patch: no board with eMMC. The cover mentions it.
- No binding patch: one only if the binding said HS200-only, and it doesn't. The text says nothing about HS200.
  - `clk-phase-mmc-hs400` is already allowed: `snps,dwcmshc-sdhci.yaml` pulls in `mmc-controller-common.yaml`.
- Keep the 2 patches despite Shawn's "no DT for now, port `struct rk_timing_priv` per SoC".
- Why a DT property, if reviewers ask: the difference is per board (traces).
  - A value per eMMC part is what Jerome Brunet NAKed for Amlogic. See [research.md](research.md).
- The iav `TAP_VALUE_SEL` finding in the Armbian port is not fixed there. See [board-tests.md](board-tests.md#armbian).

## Other people

- Heiko (K12 thread): no unitless tap values in DT. The user's [reply](https://lore.kernel.org/all/7879086d-64e4-4369-b41d-b7666151cc4c@pardini.net/) has the unit math.
  - The reply guesses the constant's name is a mix-up with CMDOUT. That's wrong, the name is stale.
  - Open: whether the follow-up draft (`drafts/kernel/rk3588-emmc-hs400/reply-heiko-k12-v1-3of4-followup-stale-name.txt`) was sent.
- Shawn Lin, K12 thread: [no DT for now](https://lore.kernel.org/r/c94f689d-64ec-4d01-964d-ec30f883d819@rock-chips.com).
- Competing fix by Rippanda12 (Indiedroid Nova, Samsung CUTB42/BJTD4R fail at 0xA).
  - [patch](https://github.com/ameriDroid/linux-rockchip/tree/mainline-emmc-hs400): TX 0x9 + `TAP_VALUE_SEL` on all lines + CMDOUT both edges, RK3588 only.
  - Not known whether 0x9 alone fixes the Nova. The user contacted them on [ameriDroid/images#9](https://github.com/ameriDroid/images/issues/9).
- Li Ruijian's [clock fixes](https://lore.kernel.org/r/20261221064624.129757-1-li.richking@gmail.com) are pending in the same function (`actual_clock` becomes 198 MHz).

## Armbian

- [PR 11777](https://github.com/armbian/build/pull/11777) is merged: `rk3588-0020` (2 patches) and the board DT commits.
- crackerjacques rebases and sends `rk3576-0013` after K36 lands.
- retro98boy offered to rework `rk3576-0014` (RK3562) on top and test on a K3B.

## Open questions

- Is RK3588 "newer silicon" for `CQHCI_CTL[1]`? If not, mainline has neither the doorbell workaround nor the bit.
- Not tested: HS400 without enhanced strobe; 2/2 on RK3568 (it applies to all revisions).
- Margin: 9 is the last good tap on Blade 3. The old note wanted to ask Shawn; no record that anyone did.

## Files

- [board-tests.md](board-tests.md): boards, safety rules, results, tap windows, Armbian commits.
- [analysis.md](analysis.md): DLL registers, vendor history, TRM math, U-Boot.
- [research.md](research.md): lore reports, mainline boards, clock phase prior art, eMMC datasheets.
- [tx-tap-90-degrees.md](tx-tap-90-degrees.md): why the constant is misnamed, with diagrams.
- [rk16.md](rk16.md): topic RK16, the vendor 6.1 port.
- [log.md](log.md): history, backups.
- Scripts: [blade3c-hs400.sh](blade3c-hs400.sh), [blade3c-knobs.sh](blade3c-knobs.sh), [dllregs.sh](dllregs.sh), [k36-boot-test.sh](k36-boot-test.sh), [tap-math-check.py](tap-math-check.py).
- [debug-patches/](debug-patches/): DEBUG kernel patches with the runtime knobs.
- Reply texts: to Shawn (`drafts/kernel/rk3588-emmc-hs400/reply-shawn-k12-v1-3of4.txt`), to Heiko (`drafts/kernel/rk3588-emmc-hs400/reply-heiko-k12-v1-3of4-tap-degrees.txt`).
- Related: [K12 Blade 3](../rk3588-mixtile-blade3/README.md), [K30 Meko R58X-Pro](../rk3588-meko-r58x-pro/README.md).
