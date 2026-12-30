# U8: Rockchip download key → MaskROM (`b4/rockchip-download-key`)

Two worktrees (user, 2026-12-14): `u-boot-rockchip-download-key` = b4 branch on uboot-upstream/next (first rebased from v2026.10, backup `backup/b4-rockchip-download-key-pre-next-20261214`), for sending; `u-boot-v2027.01-rockchip-download-key` = UA5 `armbian-tree/v2027.01-rockchip-download-key`, same patches on v2027.01-rc5 without the b4 cover, source of the Armbian patch file.

Kwiboo contrib (fetched 2026-12-14, none upstream): `tpl` (RK3588/RK3568/RK3576 bare U-Boot TPL: would do the flag check itself; SOC_CON1 still needed), `sysreset-bind`/`ci-clk` (sysreset_rockchip rework → keep SOC_CON1 out of the sysreset driver), new SARADC driver data (RK3562, RV1106/RV1103, RV1103B/RV1106B, RV1126B, RK3506). In next: Johan Jonker's MaskROM/back-to-ROM docs (base our doc patch on them), button-adc `get_code()`. Board story: K30 notes, "U-Boot Recovery key"
([`../kernel/rk3588-meko-r58x-pro.md`](../kernel/rk3588-meko-r58x-pro.md)).


## Resume here (2026-12-29)

- **State, end of 2026-12-29:** v2 (RFC, 8 patches, SoB on all) is ready but **on hold: the user waits for more review and
  discussion on v1 first** (2026-12-29). Before sending: check lore, address new comments, redo `b4 prep --check` and the dry run. Cover wording is final,
  incl. the R35 paragraph (user). Tested on R58X-Pro, reComputer RK3576 and Edge 2, all three flashed with v2027.01-rc5 + the series.
  R35: board away, not run with v2.
- Armbian: one commit per board on `extensions` (R58X-Pro, R35, Edge 2, reComputer); the user cuts **one PR per board with prtool**.
  Each one applies on its own to armbian/build main (checked 2026-12-29, 97f46866ed).
- Next: watch v1 on lore for replies; when v2 is sent, its link into the Armbian patches; R35 when it's back;
  dt-schema PR for the `/options/u-boot` properties; maybe send `gpio: pca953x: Enable the vcc-supply` (reComputer USB) upstream (ask the user).
- **Why not PSCI reset?** (2026-12-30) [`rockchip-download-key-psci.md`](rockchip-download-key-psci.md): PSCI alone doesn't keep the flag on RK3588, keep the
  hook. New suspect for the RK3588 loss: the RK806 reset mode (not proven; may affect the "Presumably" sentence in patch 1/8). No test planned (user).
- Older entries below.

- U8 `b4/rockchip-download-key` rebased onto uboot-upstream/next 76e22b74997 (v2027.01-rc5+): 6 patches + cover, range-diff
  identical, generic-rk3588 + generic-rk3568 build. Prefix RFC, SoB on all 6. **v1 (RFC) SENT 2026-12-26:** <https://lore.kernel.org/r/20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>;
  b4 bumped the branch to v2.
- UA5 renamed `armbian-tree/v2027.01-rockchip-download-key` (worktree `u-boot-v2027.01-rockchip-download-key`), on v2027.01-rc5.
- The R35 (UA4) now carries the U8 patches with `/options/u-boot recovery-button`. On Kwiboo's tree the RK3588 SOC_CON1 hook
  needs a small resolution (he dropped the `#ifndef CONFIG_TPL_BUILD` around it).
- button-adc needs no DT change on the R35: "pressed" is below the midpoint of press and keyup thresholds (~908 mV); pressed
  reads 20 mV, released 1.8 V.
- U7 is left on Kwiboo's old branch: completely re-thought after this (user, 2026-12-25).

- **2026-12-28: Massimo Pegorer reviewed 1/6** (<https://lore.kernel.org/r/CAC928HbQHNDMq0cB4WySLMg3qpWSww5BqAaJrtJm5CkomqNUUA@mail.gmail.com>):
  asks who sets SOC_CON1 and what it does, plus code suggestions (all accepted for v2).
- **Reset tests done 2026-12-29** on three boards ([`rockchip-download-key-reset-tests.md`](rockchip-download-key-reset-tests.md)):
  - RK3588 (R58X-Pro, mainline BL31 v2.13.0): reset width `0xffff` turns the global reset into something like a power-on reset;
    0 and 1 keep the register. Hook needed.
  - RK3568 (Edge 2, vendor BL31 v1.44): with the reset hold bit set, the boot mode register is lost although the reset is warm; cleared,
    the flag works. Hook needed. Mainline TF-A doesn't set the bit.
  - RK3576 (reComputer, vendor BL31 v1.24): works as is through PSCI reset. No hook.
  - The old wording "TF-A sets SOC_CON1, which clears the register" was wrong for RK3588 and named the wrong firmware for RK3568.
- Reply to Massimo **sent by the user 2026-12-29** (<https://lore.kernel.org/r/ee40ad9b-885b-4b61-9d1e-fbcd57477340@pardini.net>), held by the U-Boot
  list for moderation (post by non-member). Don't resend. Text: [`rockchip-download-key-reply-massimo.txt`](rockchip-download-key-reply-massimo.txt).
- **v2 prepared 2026-12-29** (local, not reviewed by the user yet, not sent): 1/6 reworked as Massimo asked, detailed commit message with the test
  results, short code comments in 1 and 3-5, cover + changelog updated, Massimo in Cc. Register values unchanged (checked in the disassembly).
  Builds with `-Werror`: generic-rk3588 + rock-pi-4-rk3399 at every commit, generic-rk3568 at 1 and 6, ADC/button/hang/ums all on.
  Not run on a board. Backup: `backup/b4-rockchip-download-key-pre-v2-rework-20261229`.
  Synced 2026-12-29 to UA5, UA4 (R35) and both Armbian patch files (committed on `extensions`, both `uboot` debs build).
  Backups: `backup/v2027.01-rockchip-download-key-pre-dnl-v2-20261229`, `backup/v2027.01-rk3538-meko-r35-pre-dnl-v2-20261229`.
  Left: board tests (R58X-Pro, R35), user review of the U8 commit messages.
- **Bumped 2026-12-29** on `extensions` (user: patch copy per board, MaskROM action, later rockusb on the reComputer; merged mainline DT there): `mixtile-edge2` and
  `recomputer-rk3576-devkit` edge to v2027.01-rc5 + this series. Both build; **not board-tested**. Edge 2 key: `gpio-keys/key-recovery`
  (GPIO0_D6); reComputer: `adc-keys-1/button-recovery`, DT without `&pd_gpu` (no label in v2027.01's rk3576.dtsi).
  Next: RAMBOOT all from the x13s (`EXT=rkusbboot`, `/opt/build_armbian/extensions` there needs the new commits), then flash (Edge 2 eMMC,
  reComputer SPI) only with the user's OK, with a backup first.
- Don't start two Armbian `compile.sh` at once: they race for the host's dpkg lock.
- Open: RK3568, why OS_REG0 is lost and OS_REG11 isn't; RK3588, the tsadc_shut/NPOR path isn't proven; Edge 2 `ums` wasn't seen by the
  x13s with the hub port's power off; none of the hooks tested together with `SYSRESET_PSCI`.
- Bench: all three boards on the x13s (UART + OTG). UART port by path: RK3568 `1.4.1`, RK3588 `1.4.2`, RK3576 `1.4.3`. Timestamped logs:
  [`scripts/70-uart-log.sh`](../../scripts/70-uart-log.sh) (installed as `/root/uart-log.sh`), logs in `/root/uart-logs/`.
  Keep the hub ports' power switch off: OTG back-powers the Edge 2.

Next:
1. Board tests done, both boards on v2027.01-rc5. **R35 key test OK 2026-12-25** (rc5 on the eMMC, key held → `2207:351b`; released → boots). Cover updated with it (user OK).
   R58X-Pro on rc5 (UA5), RAMBOOT 2026-12-25 (user), `P6eab`: prompt reached, 16 GiB, env from the eMMC, eth0 + eth1, key `released` OK.
   Linux (vendor 6.1.172, NVMe) from that RAMBOOT: not tainted. Then `P6eab` written to its eMMC over SSH (user asked; read back OK), as the `vendor` deb (`V4ee8`; the image is BRANCH=vendor and the edge deb conflicts; same config as the RAMBOOTed edge build).
   Backup (first 16 MiB, boot0, boot1): `dumps/meko-r58x-pro/uboot-backup-20261225-pre-rc5/`.
   **eMMC boot + key test OK 2026-12-25** (user): `released` → prompt; held at power-on → `pressed`, reset, x13s sees `2207:350b`.
   Left there: ums action with the simple parser (ideally modern Hush). R35 checklist: [`rk3539-meko-r35-ramboot-checklist.md`](rk3539-meko-r35-ramboot-checklist.md).
2. Watch for replies: `scripts/20-lore.sh all U8`. If someone asks:
   the ums action is only build-tested since the switch to `cli_simple_run_command()`; the Kconfig SARADC option (`ROCKCHIP_RECOVERY_ADC`) is build-tested only in v1, its log line and
   readings are from the older SARADC patch. Lore link is in the two Armbian bump commits.
3. dt-schema PR for recovery-button / recovery-action / recovery-action-args (options/u-boot.yaml).

## In Armbian upstream (local check of main, 2026-12-25)

- Our 5 patches for the R58X-Pro (v2026.10, `rockchip-boot_mode-download-key-to-maskrom.patch`) are merged, committed 2026-12-24
  (PR branch `pr/mekotronics-r58x-pro-mainline-u-boot-DT-from-v4-front-panel-Recovery-button-gives-Maskrom-mode`; <https://github.com/armbian/build/pull/11884>,
  approved by Igor). The R35 there still has the older SARADC patch. The v2027.01 versions are not upstream.
- **Review finding on PR 11884, fixed 2026-12-25** (CodeRabbit, checked in the code: valid): the ums/rockusb actions call `run_command()` from
  `board_late_init()`, before `cli_init()`; with modern Hush that uses uninitialised parser state. Not hit by our builds (action =
  bootrom, old Hush). The user answered on the PR: fix it with the v2027.01 bump. Fixed in patch 3 of U8, UA4, UA5 with
  `cli_simple_run_command()` (no Hush state needed) and folded into the two Armbian bump commits. Built with old Hush + ums, modern + ums,
  both + rockusb; both debs build. **Not tested on a board** (ums with the key held). Backups: `backup/*-pre-cli-simple-20261225`.
- Other boards there carry their own patches for the same problems, more users for U8:
  - `board_eltay-rm66` (Sergey Braumann, 2026-11-24): key on SARADC channel **0**, and the SOC_CON1 clear on RK356x, from Jonas's 2024 RFC.
  - `board_h96-max-v58` (Viktor Oreshkin, 2026-12-03): RK3588, `adc@` name and the 0-30 threshold (reads 37-44 pressed, 4081-4094 released).

## Lore check (2026-12-25)

Kwiboo's remote: no branch newer than 2026-12-23. No new mail on `boot_mode.c`, the 2024 RFC, or RK3538/RK3539. Related, none merged:

- Weihong Guan, SPL loaded over USB returns to the BootROM when the flag is still set (withdrawn by the author):
  <https://lore.kernel.org/r/20261203114139.678360-1-weihong.guan@gmail.com>. Jonas: the first blob after the BootROM checks the
  flag, clears it and returns; SPL need not check with ROCKCHIP_EXTERNAL_TPL
  (<https://lore.kernel.org/r/2e4c5f16-6015-42c1-8827-b0d38d5fd02b@kwiboo.se>). The RV1106 DDR blob does **not** clear it, so on
  an RV1103 the next warm reset after a USB recovery is back in MaskROM. Open question there: clear it in common SPL code?
  U8 is not affected on paper (`setup_boot_mode()` always writes BOOT_NORMAL); check on the R35: after key → MaskROM →
  RAMBOOT, a plain `reset` must boot normally.
- zjm54321 v2, same fix for RK3308 plus a BootROM USB IRQ cleanup:
  <https://lore.kernel.org/r/OS9PR01MB15774C1AA742F4161D62243C8C9542@OS9PR01MB15774.jpnprd01.prod.outlook.com>
- Massimo Pegorer, ROCKCHIP_BROM_HELPER per xPL phase: <https://lore.kernel.org/r/20261201-brom-v1-0-06f157a269fd@gmail.com>
- Pablo Mazzini, restore BootROM mode and vectors (armv7): <https://lore.kernel.org/r/20261211012032.419568-1-pmazzini@gmail.com>
- Quentin Schulz (custodian), docs follow-up: "BootROM" and "MaskROM" as the spelling everywhere, suggested by Jonas:
  <https://lore.kernel.org/r/20261117-rk-doc-follow-up-v1-0-2cc0910f9455@cherry.de>. Massimo questions MaskROM. **Done 2026-12-25**:
  U8 (cover too), UA5, UA4 and the Armbian patches use it. Kept: `"bootrom"` as the DT value, identifiers, the title of Jonas's RFC.
  Backups: `backup/*-pre-maskrom-wording-20261225`.

U8 applies cleanly on next with the docs, BROM_HELPER or zjm54321 series applied first (tested one at a time).

## Series (2026-12-14)

1. Jonas Karlman, "rockchip: Reset to bootrom download mode on hang" (RFC 2024-02-02, never merged,
   <https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se>), rebased onto v2026.10
   (`XPL_BUILD`, no `common.h`, defconfig lines via savedefconfig) + Kconfig help texts, noted as
   `[rpardini: rebased onto v2026.10, add Kconfig help texts]`. The `#if CONFIG_IS_ENABLED(ROCKCHIP_HANG_TO_BROM)`
   checkpatch warning stays: `show_boot_progress` is a macro when SHOW_BOOT_PROGRESS is off (`include/bootstage.h`).
2. Our SARADC download key fix (driver-name match, resolution scaling, boot print); console quote updated to
   Jonas's two-line output. R58X-Pro test result still to add.

- Compile: generic-rk3588 + generic-rk3568 OK; `show_boot_progress`/`rockchip_reset_to_dnl_mode` in SPL and proper.
- Armbian: R58X-Pro only, `patch/u-boot/v2026.10/board_mekotronics-r58x-pro/rockchip-boot_mode-download-key-to-maskrom.patch`
  (format-patch of both, replaces `rockchip-boot_mode-dnl-key-newer-saradc.patch`; the R35 keeps its own copy). Build OK.
- Backup before the checkpatch/message edits: `backup/b4-rockchip-download-key-pre-checkpatch-20261214`.

## Review analysis (RFC thread + related threads)

Sources:
- RFC thread: Dragan Simic, Quentin Schulz, Jonas, Eugen Hristev, Kever Yang, Dragan again (2024-02-02..06).
- Tianling Shen "rockchip: boot_mode: fix download key detection"
  <https://lore.kernel.org/r/20260610030154.173455-1-cnsztl@gmail.com> (Jonas, Quentin, 2026-06/07).
- Weihong Guan / Jonas on the BROM helper <https://lore.kernel.org/r/20261204003411.770363-1-weihong.guan@gmail.com> (2026-12).

### A. Feature wanted at all?
- Dragan: useful (development), supports polishing it. Kever: handy, no reset + key press needed.

### B. Mechanism for "hang → MaskROM"
- Quentin: simpler to add a `"bootrom"` entry to `u-boot,spl-boot-order` → `BOOT_DEVICE_BOOTROM` → `spl_return_to_bootrom()`.
- Jonas: did that first, works for SPL, but U-Boot proper's `hang()` (failed initcall) only has the
  `show_boot_progress()` hook, so one hook for all phases. Open question (Jonas): every `hang()`, or only at
  controlled points (no FIT loadable)?
- Eugen: alternative is DFU in SPL (his 2023 series, not merged).

### C. Policy
- Kever: release builds → MaskROM after N (3) failed boots (boot counter); debug builds → stack dump on hang
  (vendor behavior).
- Dragan: security: falling back to BROM gives low-level access; must not be default, leave it to board configs.
  The RFC enables it in generic-rk3568/rk3588 defconfigs, which goes against this.

### D. BOOT_MODE_REG lost on reset (the part that fixes our board)
- RFC: clear SOC_CON1 before reset (RK3568 0xFDC20104 = 0x40000, RK3588 0xFD58A004 = 0xFFFF0000), magic numbers,
  `IS_ENABLED()` chain in common code. Jonas asked: or `SYSRESET_PSCI` + TF-A that preserves the register?
- Eugen: TF-A is open source now, fix it there.
- Today: mainline TF-A `plat/rockchip/rk3588/drivers/soc/soc.c` `system_reset_init()` writes
  `PMU1GRF_SOC_CON(1) = 0xffffffff`; unchanged upstream. U-Boot doesn't use PSCI reset here (CRU first global
  reset, `rockchip_sysreset`), so a TF-A-only fix needs U-Boot to switch to `SYSRESET_PSCI` as well.
- Mainline Linux rk3588-base.dtsi has no reboot-mode node, so no `reboot loader` user is affected today.

### E. Download key detection (patch 2)
- Jonas (Tianling thread): Jonas kept this path disabled on RK35xx on purpose: fixing the name match makes every
  board sample SARADC ch1 at boot (side effects on boards where ch1 is something else). Wants a per-board
  recovery button: `u-boot,config`/options node + `UCLASS_BUTTON`.
- Tianling: prototype `recovery-key` in `/options/u-boot` → path/alias → `button_get_state()`; BUTTON isn't in SPL
  (fine: the check runs in proper); 0-30 too strict (DshanPi A1 reads 45-47 pressed).
- Quentin: phandle, not path; binding unclear; all boards using the old path must keep working; compromise: a
  Kconfig symbol for the channel, or disable it at SoC level so it's opt-in once tested.
- Weihong/Jonas: with an external TPL the DDR blob checks the flag, SPL must not (we agree: BROM-helper attempt
  dropped). RV1106 v1.20 blob doesn't clear the flag → after a USB recovery the next warm reset may go back to
  MaskROM unless something clears it (U-Boot proper's `setup_boot_mode()` writes BOOT_NORMAL; only SPL-stage resets
  are exposed). Check on RK3588.

### F. Nobody named the ADC resolution
- KEY_DOWN_MAX_VAL 30 = ~3% of a 10-bit SARADC (RK3288/RK3399 era). SARADCv2 (RK3568/RK3576/RK3588) is 12-bit
  (R58X-Pro: 4088 idle, 42 pressed), RK3538/RK3539 13-bit (8190 idle, 91 pressed).
- Tianling's DshanPi A1 "45-47 pressed, 30 too strict" is the same thing (12-bit SoC: ~11-12 in 10-bit terms), read
  as board variance. Jonas: "channel may not fit all boards/SoCs"; Quentin: "SARADC is SoC-specific IP": about the
  channel, not the scale. Our patch scales with `adc_data_mask()`; a mV threshold (Kconfig) or `press-threshold-microvolt`
  (DT button) removes raw counts altogether. Say it explicitly in the cover/commit.

## Implementation options

1. Split the series:
   - a. SOC_CON1 fix alone (no new feature): the bug fix for the download key / `rbrom`-style resets on RK3568/RK3588.
     Move it to per-SoC code (eg. a weak `rockchip_reset_to_bootrom_prepare()` in `boot_mode.c`, overridden in
     `rk3588/rk3588.c` and `rk3568/rk3568.c` with `PMU1GRF_BASE + PMU1GRF_SOC_CON1`-style defines), or into
     `rockchip_sysreset` (only for the download path, not every reset: SOC_CON1 = reset width, TF-A sets it on purpose).
     Optionally a TF-A patch too (clear it in `rockchip_soc_soft_reset()` when BOOT_MODE_REG holds the flag), but
     U-Boot needs its own fix while it uses CRU reset.
   - b. HANG_TO_BROM as Jonas's feature: `default n`, drop the generic defconfig hunks (Dragan), board opt-in. Maybe
     only at controlled points (SPL "failed to boot from all boot devices", Quentin's spl-boot-order `"bootrom"`),
     with the `show_boot_progress()` hook for proper as an extra option. Kever's boot counter = later, separate.
   - c. Download key, per board (below).
2. Download key gating (patch 2), from least to most work:
   - Kconfig: `ROCKCHIP_DOWNLOAD_KEY` (bool, default n), `ROCKCHIP_DOWNLOAD_KEY_ADC_CHANNEL` (int, default 1),
     threshold in mV (`..._MAX_MV`, default ~ 30/1024 of vref) instead of raw counts. Boards opt in from defconfig
     (our `mekotronics-r58x-pro-rk3588_defconfig`). Quentin's suggested compromise; no DT binding needed. Keeps the
     old `saradc*` name path working for existing boards (no behavior change for them).
   - DT: `/options/u-boot { recovery-key = <&{/adc-keys/button-recovery}>; }` in the board `-u-boot.dtsi`. A dtc
     path reference gives a phandle without a label in the kernel DTS (answers Tianling's "no alias" problem and
     Quentin's "phandle not path"). Threshold comes from `adc-keys` `press-threshold-microvolt` (per board, no magic
     30/120). Needs `recovery-key` added to dtschema `schemas/options/u-boot.yaml` (it exists in dt-schema, so there
     IS a binding home, Quentin couldn't find one), `BUTTON` + `BUTTON_ADC` in proper. Our v4 DT already has the
     `adc-keys`/`button-recovery` node.
   - Both: DT button if `recovery-key` is set, else legacy ADC path only for `saradc*`-named devices (today's
     behavior), so nothing changes silently for boards that never matched.
3. Our current SARADC patch (driver-name match for all boards) is what Jonas/Quentin objected to in Tianling's
   thread: as-is it won't be accepted upstream. Fine for Armbian (board-scoped).

## Design (agreed with the user, 2026-12-14)

Constraints (user): don't change or count on mainline TF-A changing; must work with vendor blobs (DDR/BL31); default
builds behave exactly as today unless DT or Kconfig opt in; 10/12/13-bit SARADC subject goes in the cover and in the
commit it applies to.

Key source, in order of precedence:
1. DT `/options/u-boot { recovery-button = <&{/adc-keys/button-recovery}>; }` → UCLASS_BUTTON, threshold from the
   button's own `press-threshold-microvolt`. dtc path reference = phandle without a label in the kernel DTS.
   Precedent in dt-schema `options/u-boot.yaml`: `boot-led`/`activity-led` phandles. Credit: `Suggested-by:` Tianling
   Shen + Link to his thread.
2. `ROCKCHIP_RECOVERY_ADC=y` (default n): SARADC matched by driver (`rockchip_saradc`), `ROCKCHIP_RECOVERY_ADC_CHANNEL`
   (default 1); threshold `ROCKCHIP_RECOVERY_ADC_MAX_MV` if > 0 (via adc_raw_to_uV), else 30/1024 of full scale scaled
   by `adc_data_mask()` (10-bit 0-30, 12-bit 0-120, 13-bit 0-240).
3. Otherwise today's legacy path, unchanged (`saradc*` name, ch1, raw 0-30).

Action: Kconfig choice `ROCKCHIP_RECOVERY_ACTION_{BOOTROM (default), UMS, ROCKUSB}` + `ROCKCHIP_RECOVERY_ACTION_ARGS`
(string, default "mmc 0"); DT `recovery-action` ("bootrom"|"ums"|"rockusb") and `recovery-action-args` override.
ums/rockusb run from `preboot` (no reset, so no SOC_CON1 dependency), like the existing BOOT_UMS. DFU later.
BOOT_UMS (`ums mmc 0`, 2016, accidental arg parse) left alone.

Jonas's RFC split: (a) SOC_CON1 clear before the download reset, in per-SoC code with named defines (author Jonas,
`[rpardini: split from RFC, ...]`); (b) HANG_TO_BROM, default n, generic defconfig hunks dropped (Dragan).

Board user: add the R58X-Pro U-Boot board upstream (defconfig + -u-boot.dtsi) once the kernel DT (K30) is in
dts/upstream. dt-schema: PR adding recovery-button/recovery-action/recovery-action-args to options/u-boot.yaml
(user sends).

Testing (user): eMMC kept as is (valid MaskROM test, like R35 Round 5 which ran before the R35 eMMC wipe); enter
MaskROM via `mw.l 0xfd58a004 0xffff0000; mw.l 0xfd588080 0xef08a53c; reset`; user runs Armbian `compile.sh ... uboot
EXT=rkusbboot` on the x13s from committed armbian-build (rkusbboot RAMBoots usb471/usb472). Pass = key held in the
RAMBOOTed U-Boot → MaskROM again; fail = old eMMC U-Boot boots.

## Implementation (2026-12-14)

b4 branch on next, 6 patches (backups `backup/b4-rockchip-download-key-pre-{rework,fixup}-20261214`):
1. Jonas: "rockchip: Keep boot mode register across the download mode reset" (weak `rockchip_boot_mode_prepare_dnl_reset()`,
   rk3588.c PMU1GRF_SOC_CON1 ← 0xffff0000, rk3568.c PMUGRF_SOC_CON1 ← 0x00040000).
2. Jonas: "rockchip: Reset to bootrom download mode on hang" (default n, no defconfigs, help incl. security note).
3. "rockchip: boot_mode: Add download key actions" (choice BOOTROM/UMS/ROCKUSB, ROCKCHIP_RECOVERY_ACTION_ARGS "mmc 0",
   run_command()).
4. "rockchip: boot_mode: Add opt-in SARADC download key" (ROCKCHIP_RECOVERY_ADC/_CHANNEL/_MAX_MV; 10/12/13-bit text).
5. "rockchip: boot_mode: Support a recovery button in /options/u-boot" (Suggested-by Jonas + Tianling, Link).
6. "doc: rockchip: Document the download key options".

- U-Boot resolutions (driver data): 10-bit rk3399/rk3568/rk3528/rk3562/rv1106/rv1103b; 12-bit rk3588/rk3576;
  13-bit rv1126b/rk3538 (Kwiboo).
- checkpatch: only unavoidable `#if` warnings (2: show_boot_progress macro; 4: int Kconfig symbols) + missing SoB.
- Builds (KCFLAGS=-Werror): generic-rk3588 + rock-pi-4-rk3399 at every commit; generic-rk3568 at tip; savedefconfig
  unchanged for all three; all-on config (ADC opt-in + mV, BUTTON_ADC, HANG_TO_BROM + SPL, UMS action) OK.
  First run caught a `ret` redeclaration in patch 5 on ADC-enabled builds (fixed).
- UA5: patches 1-5 on v2026.10 (doc skipped: Johan's section not in v2026.10), code identical to the b4 branch.
- Armbian: committed on `extensions` 2026-12-14 ("mekotronics-r58x-pro: mainline u-boot: Recovery key (download key)"); patch file regenerated; R58X-Pro -u-boot.dtsi `/options/u-boot
  { compatible = "u-boot,config"; recovery-button = <&{/adc-keys/button-recovery}>; }`. button-adc range for the
  board DT (press 17000 µV, keyup 1.8 V): pressed 0-908.5 mV; readings 18.5 mV pressed / 1797 mV released.
- Cover (user: "reads fine", 2026-12-14): in the b4 cover commit and [`rockchip-download-key-cover.txt`](rockchip-download-key-cover.txt); "Tested on" filled after the board test. Series is an RFC (`b4 prep --set-prefixes RFC`, user). Backup before: `backup/b4-rockchip-download-key-pre-cover-20261214`.

## Board test (2026-12-14): PASS

R58X-Pro, Armbian build from `extensions` (user pushed + ran `EXT=rkusbboot` on the x13s), MaskROM via the mw.l line,
old U-Boot on eMMC. Key held: `download key: button-recovery pressed` → `entering download mode ...` → reset → MaskROM
(RAMBOOTed again, same build, `Trying to boot from RAM`; a lost flag would have booted the eMMC U-Boot). Released:
`download key: button-recovery released`, autoboot. Log: `rk3588/meko-r58x-uart-logs-ramboot-with-and-without-button.txt`.
ums action (2026-12-14, PASS): Armbian test commit "Recovery key runs ums" (`recovery-action = "ums"` in the
-u-boot.dtsi, maybe discarded later) + usbdp_phy0 high-speed fix: key held → `running "ums 0 mmc 0" ...`, UMS LUN 0 =
eMMC, spinner running; host (x13s): `2207:0010` "USB download gadget", `sda` 122142720 blocks (= 0x747c000, 58.2 GiB) with `sda1`, high-speed. Not tested: rockusb action, ADC opt-in path, HANG_TO_BROM (RK3568: tested by hand at the prompt 2026-12-29).

Armbian history rewritten 2026-12-14 (user): the 4 R58X-Pro U-Boot commits are now 3 on `extensions`:
"mekotronics-r58x-pro: mainline u-boot: DT from v4" (v4 DTS, -u-boot.dtsi file with gadget nodes + usbdp_phy0
high-speed, PREBOOT LED names), "... Recovery key (download key)" (patch file, defconfig ADC/BUTTON, saradc vdd,
recovery-button), "... Recovery key runs ums" (recovery-action = "ums"; folded on 2026-12-15, see below). Same final tree.
Backup: `backup/extensions-pre-meko-uboot-squash-20261214`. armbian-armsurvivors/extensions needs a force-push (user).

2026-12-15 (user): "Recovery key runs ums" folded into "mekotronics-r58x-pro: mainline u-boot: Recovery key (download key)";
the dtsi keeps `/* recovery-action = "ums"; */` commented out (tested, uncomment to use), so the board's key enters
Mask ROM mode. Now 2 commits on `extensions`. Backup: `backup/extensions-pre-meko-ums-fold-20261215`. Fork needs a
force-push (user).

Cover workflow: the user edits [`rockchip-download-key-cover.txt`](rockchip-download-key-cover.txt) directly (it is
the b4 cover text without the tracking block, in sync with the b4 branch as of 2026-12-15); then apply it with
`GIT_EDITOR="cp <that file>" b4 prep --edit-cover` in `u-boot-rockchip-download-key` (backup branch first).

## `rbrom` command and rockusb `rd 3` (patches 6 and 7 of v2, 2026-12-29)

- Vendor v5 (`uboot-rockchip-linux/v5`, 2025.04 based): `cmd/download.c` `rbrom` = write 0xEF08A53C to `ROCKCHIP_BOOT_MODE_REG` + `do_reset()`.
  Same command in 2017.09 next-dev (`cmd/boot.c`). Also `reset bootrom` through a `syscon-reboot-mode` sysreset driver, and rockusb's reboot
  (`rkdeveloptool rd 3`) sets the same flag. No RK3568/RK3588 reset hold/width handling anywhere in it.
- 2022 attempt, never merged: Michal Suchanek, https://lore.kernel.org/r/cover.1656875482.git.msuchanek@suse.de
  - Andre Przywara: a platform command in its own file with a Kconfig option is fine, not in cmd/boot.c.
  - Samuel Holland: rather `reset <mode>` through UCLASS_REBOOT_MODE.
- Mainline precedent: Tegra `enterrcm` (`arch/arm/mach-tegra/cmd_enterrcm.c`, `CMD_ENTERRCM`).
- Mainline rockusb calls a weak `rkusb_set_reboot_flag()` that nobody implements: `rkdeveloptool rd 3` can't reach MaskROM today.
- **TF-A v2.13 rk3576 pmu.c `rockchip_soc_soft_reset_check_rstout()` states the mechanism**: the BootROM reads OS_REG0, "which will be reset by
  NPOR. So disable tsadc_shut_m0 if we want to maskrom-usb mode". For the download flag it writes OS_REG0, disables the first/tsadc/wdt reset
  output and clears the reset holds. TF-A's rk3588 has no such handling (it sets width 0xffff at init, and soft reset is the plain CRU write), so
  PSCI wouldn't fix RK3588 with this TF-A. This supports the tsadc_shut/NPOR explanation, on RK3576; still not proven on RK3588/RK3568.
- User's choices: `rbrom` (vendor name), default y where there's a BOOT_MODE_REG, rockusb `rd 3` as a separate patch, RK3576 SPL hang gap only
  documented (Kconfig help, cover, doc). v2 is now 8 patches: 1-5 as before, 6 rbrom, 7 rockusb, 8 doc. New patches have no SoB yet.
- RK3576 SPL gap: SPL has no TF-A below it, so nothing copies the flag from OS_REG16 to OS_REG0. The vendor's SPL does it itself
  (`reset_misc()`). From reading code, not tested.
- UA5, UA4/R35 and the four Armbian boards have patches 1-7. Backups: `backup/*-pre-rbrom-20261229`.
- reComputer (user, 2026-12-29): the Recovery key goes to **rockusb**, not MaskROM. It runs `rockusb 0 mmc 0` = microSD (no eMMC). NVMe isn't
  scanned that early in boot, so `nvme 0` can't work as an action yet. The disk is looked up on the first read/write, so rockusb and `rd 3` should
  work without a card (from the code).
- Board tests to do: `rbrom` at the prompt (Edge 2, R58X-Pro, R35, reComputer); reComputer Recovery key -> rockusb, `rkdeveloptool ld`, `rd 3`
  -> MaskROM.

## Edge 2: `ums` needs the hub port's power switch on (user, 2026-12-29; override works)

- MaskROM works with the hub switch off; `ums 0 ...` doesn't. The R58X-Pro and the reComputer do `ums` with the switch off.
- Theory: no VBUS from the hub -> the USB2 PHY reports bvalid = 0 -> dwc3 doesn't connect. U-Boot's `phy-rockchip-inno-usb2.c` neither checks nor
  overrides it. The USBDP PHY driver's bvalid override (RK3576/RK3588) is `__maybe_unused` and never called, so that isn't the difference.
- Open: do the other two feed their own VBUS (USB-C + fusb302 + `vcc5v0_otg`; the Edge 2 OTG port, also USB-C, has no such supply in its DT), or
  do the SoC defaults differ? The user can't measure VBUS.
- Test, hub switch off, approved by the user (reads on all three, write on the Edge 2):
  - bvalid status: Edge 2 `md.l 0xfdca00c0 1` bit 9; R58X-Pro `md.l 0xfd5d00c0 1` bit 6; reComputer `md.l 0x2602e080 1` bit 0
  - Edge 2 override: `mw.l 0xfdca0008 0xc000c000` (vendor 6.1 `bvalid_grf_sel` = { 0x0008, 15, 14, 0, 3 }), then `ums 0 mmc 0`
- If confirmed, the fix goes in Armbian, Edge 2 only (user); not in U8, not upstream.
- **Results, 2026-12-29, hub switch off:**
  - Edge 2: status 0x00737048; `ums 0 mmc 0` not seen by the host. After the override: status 0x00737859, and the host gets `2207:0010`, 29.1 GB
    disk. Bit 9 stayed 0: the status register seems to show the PHY's own detection, not the overridden value (bit 11 and others did change).
  - Right after the `mw.l`, before the second `ums`, the host saw failing full-speed enumerations: probably the controller left connected by the
    first `ums`. So the patch also drops the override on power off.
  - R58X-Pro: 0x000008c0, bit 6 = 1. reComputer: 0x000000cb, bit 0 = 1. Both report VBUS valid with the hub off. Still open whether the board
    feeds it or it's the SoC's default.
- Fix: Armbian `board_mixtile-edge2/phy-rockchip-inno-usb2-rk3568-otg-force-vbus-valid.patch`, build-tested. To test: `ums` on the new U-Boot with the
  hub switch off, and USB on the OTG port in Linux after `ums` + boot.

## Edge 2 RAMBOOT on v2027.01-rc5, 2026-12-29 (`P9024`, `EXT=rkusbboot`, hub switch off)

- [x] Boots to the prompt, vendor BL31 v1.44. The default env is expected on RAMBOOT (SPL reports the SD as boot device, as on the R35).
  Confirmed 2026-12-29: `/chosen/u-boot,spl-boot-device = "/mmc@fe2b0000"` (SD, no card), hence `Card did not respond` + default env.
- [x] `Pa994` from RAM: `rockusb 0 mmc 0` + `rkdeveloptool rd 3` -> MaskROM (first time on RK3568); Linux 7.4-rc5 boots from eMMC.
- **Flashed to eMMC 2026-12-29** (`Pa994-Hd4dd`, from its own Linux, read back identical, GPT and env unchanged).
  Backup of the first 16 MiB: `runs/backups/mixtile-edge2-emmc-first16MiB-20261229.img`.
  - [x] from eMMC (reboot, no cold boot done): env OK, `ums 0 mmc 0` seen by the x13s (hub off), `rbrom` -> MaskROM, power cycle -> Linux.
  - The saved env boots the NVMe install; from RAM (default env) it boots the eMMC one. Not a regression.
- [x] `ums 0 mmc 0` without the manual override: 29.1 GB disk on the host. After Ctrl+C `0xfdca0008` = 0, so the override is dropped.
- [x] `rbrom` -> `2207:350a`. First run of the RK3568 `rockchip_dnl_flag_retain_on_reset()` hook on a board.
- [x] Recovery key reads `released`.
- [ ] Recovery key **pressed**: can't be tested, the key isn't reachable from outside the case and the user won't open it. Don't ask again. The reset
  part is the same function as `rbrom`; that GPIO0_D6 is really this key is only known from the DT.
- Not flashed; the eMMC still has v2026.10.
- For the U8 cover before v2 goes out: add the Edge 2 `rbrom` result to the "Tested on" part.
- x13s: `build_armbian rpardini-generic uboot BOARD=... BRANCH=edge EXT=rkusbboot ARTIFACT_IGNORE_CACHE=yes` (pulls `extensions` itself with the user's
  SSH agent; it goes on with the old tree if the pull fails). rkusbboot takes the first MaskROM device: only one board at a time.

## reComputer RK3576 RAMBOOT on v2027.01-rc5, 2026-12-29 (`P9024`, vendor BL31 v1.24, hub switch off)

- [x] Boots to the prompt, 8 GiB, env loaded from SPI NOR. (`pca953x gpio@21: Error reading output register` twice, same as on v2026.07.)
- [x] Recovery key (ADC, `button-recovery`): `released`, and `pressed` when held. So the saradc works with its vref from the RK806.
- [x] `rbrom` -> `2207:350e`, through PSCI, without a SoC hook.
- [x] Key held -> `rockusb 0 mmc 0`, seen by the host. `rkdeveloptool ld` calls it "Maskrom" even so; iProduct "USB download gadget" tells them
  apart. Probably because the gadget has bcdUSB 2.00 and rkdeveloptool looks at its low bit (from memory, not checked).
- [x] `rkdeveloptool rd 3` from there -> MaskROM, then rkusbboot boots (second try; the first one failed, see below) (bcdDevice 1.00, no strings); the tool says "Reset Device OK". The UART shows one
  `dwc3-generic-peripheral ...: request ... was not queued to ep1in-bulk` before the reset; cause not looked into, no visible effect.
  - rkusbboot sent usb471 and usb472 ("Done." twice), but no UART output at all, not even from the DDR blob, and the device stayed enumerated.
    After `rbrom` the same command booted fine. Cause unknown: `rd 3` itself (reset with the dwc3 gadget active), or Claude's `lsusb -v` on the
    MaskROM device in between, or a one-off. Repeated without
    `lsusb -v`: U-Boot booted. One failure and one success, so `rd 3` works, but the cause of the first failure isn't proven.
- [ ] Reading/writing the microSD over rockusb.
- [x] New DT: NVMe OK; `ethernet@2a220000` gets a DHCP lease; Linux (6.12 vendor-next) boots from NVMe, both Ethernet links up at 1 Gbps.
- [ ] microSD: no card in the slot. `ethernet@2a230000` not tried in U-Boot.
- [x] **USB host in U-Boot, fixed.** At first only the root hub, while Linux finds the on-board 05e3:0610 hub and a dongle. Suspect: `pca953x gpio@21: Error reading
  output register`; that expander switches `vcc5v0_usb30_host`. v2026.07 prints the same error, but its USB host wasn't tested.
  - Cause (code + `dm tree`): boot-on regulators probe in DT order; `vsys_3v3_exp` (the expander's supply) is last, so the expander isn't powered
    when `vcc5v0_host` / `vcc5v0_usb30_host` ask for their GPIO, and they aren't retried. Also GPIO_HOG was off, so the hub reset hog did nothing.
  - Fix in Armbian (**board-tested OK 2026-12-29**, `Pa994`, RAMBOOT: no expander errors, both hubs, dongle, USB 3 stick at 5 Gb/s; core
    init about 0.4 s faster without the I2C timeouts): `gpio-pca953x-enable-vcc-supply.patch`, 5 ms startup delay, GPIO_HOG=y. The driver patch is generic, a candidate for upstream (ask the user).
- **Flashed to SPI 2026-12-29** from Linux (`flashcp -p`, `Pa994-Haa3a`, no backup, user's choice); read back identical, env at 0xc00000 unchanged.
  - [x] Cold boot from SPI: `Pa994-Haa3a`, env OK, no expander errors, key `released`, Linux from NVMe, both Ethernet links up.
  - [x] From SPI, after a power-off: Recovery key held at power-on -> rockusb, `rd 3` -> MaskROM (bcdDevice 1.00), power cycle -> normal boot.
  - reComputer done, except microSD and the second Ethernet port in U-Boot.
- U8 cover: add the reComputer results (rbrom, key, rd 3) before v2 goes out.


### R58X-Pro (RK3588), updated series, RAMBOOT 2026-12-29

- `P8d98-H1b10`, from RAM (`EXT=rkusbboot`), hub power switch off. eMMC not written, it still has the 2026-12-25 build (`P6eab`, no `rbrom`).
- [x] env from eMMC OK; key `released` -> prompt
- [x] `rbrom` -> MaskROM (`2207:350b`, bcdDevice 1.00)
- [x] Recovery key held -> `pressed` -> MaskROM
- [x] `rockusb 0 mmc 0` (bcdDevice 7e.b1), `rkdeveloptool rd 3` -> MaskROM
- Same `request ... was not queued to ep1in-bulk` line on `rd 3` as on the reComputer, so not RK3576-specific; harmless here, cause not looked into.
- **Flashed to eMMC 2026-12-29** from Linux on NVMe (`P8d98-H1e62`, read back identical, GPT and env unchanged).
  Backup of the first 16 MiB: `runs/backups/r58x-pro-emmc-first16MiB-20261229.img`.
  - [x] from eMMC: starts, env OK, `rbrom` -> MaskROM, power cycle -> Linux from NVMe. Key and `rd 3` were tested from RAM; not repeated from eMMC.
- R35 not tested with the updated series: board away (user, 2026-12-29).

### `request ... was not queued to ep1in-bulk` on `rd 3`: old, harmless (code read, 2026-12-29)

- `rockusb_tx_write()` calls `usb_ep_dequeue()` on the IN request before queueing every reply, in case the previous one is still pending; the return value is ignored.
- Nothing pending (eg. the first reply): dwc3's `dwc3_gadget_ep_dequeue()` doesn't find it in its lists and logs that error. The reply is then queued normally.
- In f_rockusb since bf2b72bef14 (2017), copied from f_fastboot (bc9071c9f31, 2015). The series doesn't touch it; we only see it because `rd` is the first command we send.
- Expected with other commands, too, and without patch 7 (not tested). A fix would be a separate usb: gadget patch, not part of this series.

### v2 ready to send (2026-12-29)

- SoB on all 8 patches, cover has the RK3588/RK3576/RK3568 results, `b4 prep --check` OK (known warnings only), merges cleanly with upstream main af98660d596, no new replies.
- `b4 prep --auto-to-cc` added Marek Vasut, but as a second To/Cc block below the changelog (shown in the mail body): merged by hand into the first block.
- The reply to Massimo is on the list: https://lore.kernel.org/r/ee40ad9b-885b-4b61-9d1e-fbcd57477340@pardini.net
- After the send: update the Armbian commits/PRs with the v2 lore link.
