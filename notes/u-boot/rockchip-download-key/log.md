# U8: log

## 2026-12-14

- New series U8 `b4/rockchip-download-key` (user): Jonas's RFC (SOC_CON1 clear + HANG_TO_BROM) + our SARADC key fix, for the R58X-Pro boot loop
- Two worktrees (user); first on v2026.10, then the b4 branch rebased to uboot-upstream/next
  - backup: `backup/b4-rockchip-download-key-pre-next-20261214`
- First 2-patch version: compiled generic-rk3588 + generic-rk3568; replaced `rockchip-boot_mode-dnl-key-newer-saradc.patch` in Armbian
  - backup: `backup/b4-rockchip-download-key-pre-checkpatch-20261214`
- Design agreed with the user; reworked into 6 patches
  - backups: `backup/b4-rockchip-download-key-pre-rework-20261214`, `backup/b4-rockchip-download-key-pre-fixup-20261214`
- Builds with `-Werror` OK; a `ret` redeclaration in patch 5 on ADC-enabled builds fixed
  - checkpatch: only the unavoidable `#if` warnings and the then missing SoB
- UA5: patches 1-5 on v2026.10 (doc skipped); Armbian "mekotronics-r58x-pro: mainline u-boot: Recovery key (download key)"
- Board test PASS on the R58X-Pro, RAMBOOT, old U-Boot on eMMC: key held → MaskROM, released → autoboot
- `ums` action PASS, with a temporary Armbian commit "Recovery key runs ums" and the usbdp_phy0 high-speed fix
- Cover approved by the user ("reads fine"); series set to RFC
  - backup: `backup/b4-rockchip-download-key-pre-cover-20261214`
- Armbian history rewritten by the user: the 4 R58X-Pro U-Boot commits became 3 on `extensions`
  - backup: `backup/extensions-pre-meko-uboot-squash-20261214`

## 2026-12-15

- "Recovery key runs ums" folded into the Recovery key commit (user), now 2 commits on `extensions`
  - backup: `backup/extensions-pre-meko-ums-fold-20261215`
- `cover.txt` in sync with the b4 branch

## 2026-12-24

- The 5-patch R58X-Pro version (v2026.10) merged in armbian/build: [PR 11884](https://github.com/armbian/build/pull/11884), approved by Igor
  - PR branch: `pr/mekotronics-r58x-pro-mainline-u-boot-DT-from-v4-front-panel-Recovery-button-gives-Maskrom-mode`

## 2026-12-25

- CodeRabbit finding on PR 11884 (valid): ums/rockusb call `run_command()` before `cli_init()`; not hit by our builds
  - The user answered on the PR: fix with the v2027.01 bump
  - Fixed in patch 3 of U8, UA4, UA5 with `cli_simple_run_command()`, folded into the two Armbian bump commits
  - Built with old Hush + ums, modern + ums, both + rockusb; not tested on a board
  - backups: `backup/*-pre-cli-simple-20261225`
- Rebased onto uboot-upstream/next 76e22b74997; UA5 renamed to `armbian-tree/v2027.01-rockchip-download-key`, on v2027.01-rc5
- R35 (UA4) now carries the patches; on Kwiboo's tree the RK3588 SOC_CON1 hook needed a small resolution
  - button-adc needs no DT change on the R35: pressed below ~908 mV; reads 20 mV pressed, 1.8 V released
  - U7 left on Kwiboo's old branch, to be re-thought (user)
- R35 key test OK from eMMC (key held → `2207:351b`, released → boots); cover updated with it (user OK)
- R58X-Pro also booted Linux (vendor 6.1.172, NVMe) from the rc5 RAMBOOT, not tainted
- R58X-Pro on rc5: RAMBOOT, then written to eMMC over SSH (user asked), as the `vendor` deb (`V4ee8`); eMMC boot + key OK
  - Left there: ums action with the simple parser (ideally modern Hush)
  - backup: `dumps/meko-r58x-pro/uboot-backup-20261225-pre-rc5/`
- Lore check: related series listed in [`research.md`](research.md); U8 applies cleanly with the docs, BROM_HELPER or zjm54321 series first
- "MaskROM" wording applied to U8 (cover too), UA5, UA4 and the Armbian patches
  - backups: `backup/*-pre-maskrom-wording-20261225`

## 2026-12-26

- v1 (RFC, 6 patches, SoB on all) sent: `20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net`
  - range-diff identical after the rebase; generic-rk3588 + generic-rk3568 build; b4 bumped the branch to v2

## 2026-12-28

- Massimo Pegorer reviewed 1/6: who sets SOC_CON1 and what it does, plus code suggestions (all accepted for v2)

## 2026-12-29

- Reset tests on three boards ([`reset-tests.md`](reset-tests.md))
  - the old wording "TF-A sets SOC_CON1, which clears the register" was wrong for RK3588 and named the wrong firmware for RK3568
- Reply to Massimo sent by the user, held for moderation (non-member), later on the list
- v2 prepared: 1/6 reworked, test results in the message, short comments in 1 and 3-5, cover + changelog, Massimo in Cc
  - register values unchanged; builds with `-Werror`
  - backup: `backup/b4-rockchip-download-key-pre-v2-rework-20261229`
  - synced to UA5, UA4 and both Armbian patch files
  - backups: `backup/v2027.01-rockchip-download-key-pre-dnl-v2-20261229`, `backup/v2027.01-rk3538-meko-r35-pre-dnl-v2-20261229`
- `rbrom` and rockusb `rd 3` added as patches 6 and 7 (8 patches now); UA5, UA4 and four Armbian boards carry 1-7
  - backups: `backup/*-pre-rbrom-20261229`
- Edge 2 and reComputer bumped on `extensions` to v2027.01-rc5 + this series (patch copy per board, merged mainline DT)
  - Edge 2 key: `gpio-keys/key-recovery` (GPIO0_D6); reComputer: `adc-keys-1/button-recovery`, DT without `&pd_gpu`
- All three boards RAMBOOT tested and flashed ([`board-tests.md`](board-tests.md))
- SoB on all 8 patches, `b4 prep --check` OK, merges cleanly with upstream main af98660d596
  - `b4 prep --auto-to-cc` added Marek Vasut as a second To/Cc block; merged by hand into the first
- v2 put on hold until v1 gets more review (user)

## 2026-12-30

- PSCI research ([`psci.md`](psci.md)): keep the hook; new suspect for RK3588 is the RK806 reset mode; no test planned (user)
