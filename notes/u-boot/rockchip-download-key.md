# U8: Rockchip download key → MaskROM (`b4/rockchip-download-key`)

Two worktrees (user, 2026-12-14): `u-boot-rockchip-download-key` = b4 branch on uboot-upstream/next (673981ba930; rebased from v2026.10, backup `backup/b4-rockchip-download-key-pre-next-20261214`), for sending; `u-boot-v2026.10-rockchip-download-key` = UA5 `armbian-tree/v2026.10-rockchip-download-key`, same patches on v2026.10 without the b4 cover, source of the Armbian patch file.

Kwiboo contrib (fetched 2026-12-14, none upstream): `tpl` (RK3588/RK3568/RK3576 bare U-Boot TPL: would do the flag check itself; SOC_CON1 still needed), `sysreset-bind`/`ci-clk` (sysreset_rockchip rework → keep SOC_CON1 out of the sysreset driver), new SARADC driver data (RK3562, RV1106/RV1103, RV1103B/RV1106B, RV1126B, RK3506). In next: Johan Jonker's MaskROM/back-to-ROM docs (base our doc patch on them), button-adc `get_code()`. Board story: K30 notes, "U-Boot Recovery key"
([`../kernel/rk3588-meko-r58x-pro.md`](../kernel/rk3588-meko-r58x-pro.md)).


## Resume here (2026-12-15)

State: U8 RFC ready to send except SoB/checks. b4 branch `b4/rockchip-download-key` on uboot-upstream/next 673981ba930,
6 patches + cover (user-approved after two rounds of editor's notes; editable source
[`rockchip-download-key-cover.txt`](rockchip-download-key-cover.txt), apply with `GIT_EDITOR="cp <file>" b4 prep
--edit-cover`). Prefix RFC. Board-tested on the R58X-Pro (Mask ROM + ums). Armbian: 2 R58X-Pro U-Boot commits on
`extensions` (force-push pending, user).

Next (user, for 2026-12-15+):
1. Rebase Kwiboo's new-SoC work (`uboot-kwiboo-contrib/rk3562`: RK3538/RK3539, RK3562, RV1106, ... based on v2026.10)
   onto the same base as U8 (uboot-upstream/next, v2027.01-rcX+). Check what his newer `rk3506` branch (already on
   rc4) carries first; it may be a better starting point.
2. Port RK17 (Meko R35, RK3539) onto it: today on UA4 `armbian-tree/v2026.10-rk3538-meko-r35` / U7
   `mainline/rk3539-mekotronics-r35` (worktrees `u-boot-rk3538-meko-r35`, `u-boot-rk3539-meko-r35-kwiboo`).
3. Apply U8 on top; R35 -u-boot.dtsi gets `/options/u-boot recovery-button` (R35 key is SARADC ch1, 13-bit).
4. Full RAMBOOT test on the R35 (eMMC holds mainline U-Boot now, so the key → Mask ROM test is valid): key → Mask ROM,
   released → boot; maybe ums.
Then: SoB (one-liner in [[sob-oneliner-when-asking]] style), `b4 prep --auto-to-cc`, `--check`, `b4 send -o`; user sends.
Also: dt-schema PR for recovery-button / recovery-action / recovery-action-args (options/u-boot.yaml).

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
eMMC, spinner running; host (x13s): `2207:0010` "USB download gadget", `sda` 122142720 blocks (= 0x747c000, 58.2 GiB) with `sda1`, high-speed. Not tested: rockusb action, ADC opt-in path, HANG_TO_BROM, RK3568.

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
