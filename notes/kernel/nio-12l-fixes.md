# K8: Radxa NIO 12L DT fixes (mainline)

- Branch `b4/nio-12l-fixes` (b4 prep, cover strategy commit), change-id `20261201-nio-12l-fixes-ad45ec9aff2c`, worktree `kernel-nio-12l-fixes`, base `kernel-torvalds/master` (v7.4-rc5+, 19cc08c1a6a6); merges cleanly with linux-next.
- History: old fork branch `mainline/nio-12l-fixes` / `v7.2-mediatek-nio-12l-fixes` (v7.2: 4 DT commits + ASoC "Keep DAI link references until the card binds"). K7 (`b4/nio-12l-add-i2c-40-pin`, i2c2 + i2c3, sent v1/v2 2026-06-24, no human replies) is parked and folded in here (user, 2026-12-01).
- ASoC commit dropped: upstream fixed it differently (6cb1f09e1f69 "ASoC: mediatek: common: Keep codec references until the card is bound", 50c5d7f3a9b4).
- Backups: `backup/nio-12l-fixes-v7.2` (v7.2 version, with ASoC), `backup/b4-nio-12l-fixes-pre-style-20261201`.

## Resume here

- **v1 prepared 2026-12-01 (not sent; user sends):**
  1. set UFS lanes-per-direction: UFS probe fails since e72323f3b09f (v7.2-rc1); still unfixed in torvalds/linux-next. Board UFS node from d22e9b8c9645.
  2. Drop redundant i2c2 drive-strength (K7 1/2)
  3. Enable i2c3 on 40-pin header (K7 2/2); now with a blank line before `status` (dt-check-style strict)
  4. add onboard LEDs; `pinctrl-0` before `pinctrl-names`; red LED `panic-indicator` instead of `linux,default-trigger = "panic"` (not in leds/common.yaml, CHECK_DTBS warned); message adjusted
- `Assisted-by` stripped from 2; the user's old SoBs are still on all 4.
- Cover drafted by Claude (needs user review): summary bullets, [1] = K7 v2 link. No testing statement (user); no retest (user).
- Checks: CHECK_DTBS W=1 only the SoC-level mt8195 jpgdec/jpgenc unit-address warnings; dt-check-style strict: no new findings vs base; `b4 prep --check` 4/4 clean; `b4 prep --auto-to-cc`: To Rob, Krzysztof, Conor, Matthias, AngeloGioacchino; Cc devicetree, LKML, linux-arm-kernel, linux-mediatek.
- 2026-12-01 user decisions: **no Fixes/stable** on 1; subjects capitalized ("Set UFS …", "Add onboard LEDs"; lore precedent: 151 vs 51 capitalized in mediatek DT subjects since 2025-06, and this file's history is mostly "Add/Enable"); **cover doesn't mention testing** (line dropped). Backup `backup/b4-nio-12l-fixes-pre-casing-20261201`; tree unchanged, `b4 prep --check` 4/4 clean.
- Open (user): cover wording review; SoB; `b4 send -o` check.
