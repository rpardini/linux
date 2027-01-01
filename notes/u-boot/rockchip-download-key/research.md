<!-- notes: excerpt of old text -->
# U8: review analysis, design, related series

Excerpts of the old single note, as written at the time (2026-12-14 to 2026-12-29); parts are superseded, see [`README.md`](README.md).
Removed: the state, board tests and history. Full text: `git show 7ff5e82:notes/u-boot/rockchip-download-key.md`.

## Kwiboo contrib (2026-12-14)

Kwiboo contrib (fetched 2026-12-14, none upstream): `tpl` (RK3588/RK3568/RK3576 bare U-Boot TPL: would do the flag check itself; SOC_CON1 still needed), `sysreset-bind`/`ci-clk` (sysreset_rockchip rework → keep SOC_CON1 out of the sysreset driver), new SARADC driver data (RK3562, RV1106/RV1103, RV1103B/RV1106B, RV1126B, RK3506). In next: Johan Jonker's MaskROM/back-to-ROM docs (base our doc patch on them), button-adc `get_code()`. Board story: K30 notes, "U-Boot Recovery key"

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

- U-Boot resolutions (driver data): 10-bit rk3399/rk3568/rk3528/rk3562/rv1106/rv1103b; 12-bit rk3588/rk3576;
  13-bit rv1126b/rk3538 (Kwiboo).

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

