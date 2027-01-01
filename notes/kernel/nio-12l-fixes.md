---
id: K8
title: "Radxa NIO 12L DT fixes: UFS lanes, i2c2, i2c3 on 40-pin, LEDs"
status: prepared
next: "user: review the cover wording, add SoB, check b4 send -o; the user sends"
updated: 2026-12-01
---

# K8: Radxa NIO 12L DT fixes (mainline)

4 DT patches and a cover.

## Resume here

- v1 is prepared, not sent; the user sends. No board retest (user).
- Open (user): cover wording review (Claude's draft), SoB, `b4 send -o` check.
  - The user's old SoBs were still on all 4 patches on 2026-12-01.

## Branch

- `b4/nio-12l-fixes` (b4 prep, cover strategy commit), worktree `kernel-nio-12l-fixes`.
- change-id `20261201-nio-12l-fixes-ad45ec9aff2c`.
- Base: `kernel-torvalds/master` (v7.4-rc5+, 19cc08c1a6a6); merged cleanly with linux-next.
- Backups:
  - `backup/nio-12l-fixes-v7.2`: v7.2 version, with ASoC.
  - `backup/b4-nio-12l-fixes-pre-style-20261201`.
  - `backup/b4-nio-12l-fixes-pre-casing-20261201`.

## Patches

1. Set UFS lanes-per-direction.
   - UFS probe fails since e72323f3b09f (v7.2-rc1); unfixed in torvalds/linux-next on 2026-12-01.
   - The board's UFS node is from d22e9b8c9645.
2. Drop redundant i2c2 drive-strength (K7 1/2).
3. Enable i2c3 on the 40-pin header (K7 2/2), with a blank line before `status` (dt-check-style strict).
4. Add onboard LEDs.
   - `pinctrl-0` before `pinctrl-names`.
   - Red LED uses `panic-indicator`: `linux,default-trigger = "panic"` is not in leds/common.yaml and CHECK_DTBS warned.

- `Assisted-by` is stripped from patch 2.
- Cover: summary bullets; [1] is the K7 v2 link.

## Decisions (user, 2026-12-01)

- No Fixes/stable tag on patch 1.
- Subjects are capitalized ("Set UFS …", "Add onboard LEDs").
  - Lore precedent: 151 vs 51 capitalized in mediatek DT subjects since 2025-06; this file's history is mostly "Add/Enable".
- The cover doesn't mention testing.
- No retest on the board.
- K7 (`b4/nio-12l-add-i2c-40-pin`) is parked and folded in here.

## Checks (2026-12-01)

- CHECK_DTBS W=1: only the SoC-level mt8195 jpgdec/jpgenc unit-address warnings.
- dt-check-style strict: no new findings vs base.
- `b4 prep --check`: 4/4 clean.
- `b4 prep --auto-to-cc` done:
  - To: Rob, Krzysztof, Conor, Matthias, AngeloGioacchino.
  - Cc: devicetree, LKML, linux-arm-kernel, linux-mediatek.

## Armbian

- The old `STATUS.md` row named `kernel/archive/genio-7.3/300{3,4}-*`.
- At conversion (2027-01-01) the checkout has this board's patches as `3000` to `3003`, and no `3004`.

## Links

- K7 v2 (sent 2026-06-24, Sashiko only, no human replies):
  <https://lore.kernel.org/all/20260624-nio-12l-add-i2c-40-pin-v2-0-cf3707a6aaf1@pardini.net/>
- K7 change-id: `20260624-nio-12l-add-i2c-40-pin-19e0482fd835`.

## Log

### 2026-12-01

- v1 prepared as a new b4 series, not sent.
  - K7 (i2c2 + i2c3, sent v1/v2 2026-06-24) folded in (user).
  - Old fork branch: `mainline/nio-12l-fixes` / `v7.2-mediatek-nio-12l-fixes` (v7.2: 4 DT commits + 1 ASoC commit).
- ASoC commit "Keep DAI link references until the card binds" dropped: upstream fixed it differently.
  - 6cb1f09e1f69 "ASoC: mediatek: common: Keep codec references until the card is bound"
  - 50c5d7f3a9b4
- User decided: no Fixes/stable, capitalized subjects, no testing line in the cover.
  - backup before recasing: `backup/b4-nio-12l-fixes-pre-casing-20261201`; tree unchanged, `b4 prep --check` 4/4 clean.
