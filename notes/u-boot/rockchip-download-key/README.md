---
id: U8
title: "U-Boot: Rockchip download key to MaskROM"
status: sent v1
next: "watch v1 on lore for replies; v2 stays on hold until v1 gets more review"
updated: 2026-12-29
---

# U8: Rockchip download key → MaskROM

Holding the Recovery key gets a board with mainline U-Boot into MaskROM mode. RFC series on Jonas Karlman's 2024
[RFC](https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se) "Reset to bootrom download mode on hang" (never merged).

## Resume here

- v1 (RFC, 6 patches) sent 2026-12-26: [lore](https://lore.kernel.org/r/20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net).
  - Massimo Pegorer [reviewed 1/6](https://lore.kernel.org/r/CAC928HbQHNDMq0cB4WySLMg3qpWSww5BqAaJrtJm5CkomqNUUA@mail.gmail.com) (2026-12-28).
  - The user's [reply](https://lore.kernel.org/r/ee40ad9b-885b-4b61-9d1e-fbcd57477340@pardini.net) (2026-12-29) is on the list. Don't resend it.
- v2 (RFC, 8 patches, SoB on all) is ready and **on hold: the user waits for more review of v1** (2026-12-29). Don't push to send.
- Before sending v2: check lore (`scripts/20-lore.sh all U8`), address new comments, redo `b4 prep --check` and the dry run.
  - Cover wording is final, incl. the R35 paragraph (user). The user sends.
  - Open: no recorded user review of the v2 commit messages.
- After sending v2: put its lore link into the Armbian commits/PRs.
- Also to do:
  - R35 board test of v2, when the board is back.
  - dt-schema PR for `recovery-button`, `recovery-action`, `recovery-action-args` in `options/u-boot.yaml` (user sends).
  - Ask the user: send `gpio: pca953x: Enable the vcc-supply` (reComputer USB) upstream?
  - Add the R58X-Pro U-Boot board upstream once the K30 DT is in dts/upstream.

## What the series does (v2)

1. Jonas: keep the boot mode register across the download mode reset (per-SoC hook, RK3568 and RK3588).
2. Jonas: reset to MaskROM on hang (default n, no defconfigs).
3. Download key actions: MaskROM (`"bootrom"`, default), `ums`, `rockusb`.
4. Opt-in SARADC download key (`ROCKCHIP_RECOVERY_ADC`; 10/12/13-bit).
5. `/options/u-boot recovery-button` (UCLASS_BUTTON).
6. `rbrom` command.
7. rockusb `rd 3` (`rkdeveloptool rd 3`) resets to MaskROM.
8. Documentation.

## Why the hook is needed (tested 2026-12-29)

- RK3588 (mainline BL31 v2.13.0): reset width `0xffff` in SOC_CON1 turns the global reset into something like a power-on reset.
  - Width 0 or 1 keeps the register.
- RK3568 (vendor BL31 v1.44): with the reset hold bit set, the boot mode register is lost; cleared, the flag works. Mainline TF-A doesn't set it.
- RK3576 (vendor BL31 v1.24): works as is through PSCI reset. No hook.
- PSCI reset alone doesn't keep the flag on RK3588: keep the hook ([`psci.md`](psci.md)).

## Open questions

- RK3588: the tsadc_shut/NPOR path isn't proven; the RK806 reset mode is another suspect.
  - It may affect the "Presumably" sentence in patch 1/8. No test planned (user).
- RK3568: why is OS_REG0 lost and OS_REG11 isn't?
- None of the hooks were tested together with `SYSRESET_PSCI`.
- RK3576 SPL: nothing copies the flag to OS_REG0, so reset on hang isn't expected to work there (from code, not tested).
- Edge 2: `ums` needs VBUS, not seen with the x13s hub port's power off; Armbian carries a force-vbus patch (not for U8, not upstream).
- Not board-tested: ADC opt-in path in v1 (the log line and readings are from the older SARADC patch), reset on hang from SPL.

## Decisions (user, 2026-12-14 unless dated)

- Don't change or count on mainline TF-A changing; must work with vendor DDR/BL31 blobs.
- Default builds behave exactly as before unless DT or Kconfig opt in.
- The 10/12/13-bit SARADC subject goes in the cover and in the commit it applies to.
- The series is an RFC.
- (2026-12-15) The R58X-Pro key enters MaskROM; `recovery-action = "ums"` stays commented out in its `-u-boot.dtsi`.
- (2026-12-25) Spelling is "MaskROM"; kept: `"bootrom"` as the DT value, identifiers, the title of Jonas's RFC.
- (2026-12-29) `rbrom` (vendor name), default y where there's a BOOT_MODE_REG; rockusb `rd 3` as a separate patch.
  - The RK3576 SPL hang gap is only documented (Kconfig help, cover, doc).
- (2026-12-29) The reComputer's Recovery key starts rockusb (`rockusb 0 mmc 0` = microSD), not MaskROM.
- (2026-12-29) Armbian: one commit per board on `extensions`; the user cuts one PR per board with prtool.

## Boards

| Board | v2 state (2026-12-29) |
|---|---|
| Mekotronics R58X-Pro (RK3588) | flashed to eMMC; key and `rd 3` tested from RAM only |
| Seeed reComputer RK3576 | flashed to SPI, tested; microSD and second Ethernet port not tried in U-Boot |
| Mixtile Edge 2 (RK3568) | flashed to eMMC; key press can't be tested (closed case): don't ask |
| Mekotronics R35 (RK3539) | away; only v1's patches were board-tested (2026-12-25) |

- Details: [`board-tests.md`](board-tests.md). R35 checklist: [`../rk3539-meko-r35-mainline/ramboot-checklist.md`](../rk3539-meko-r35-mainline/ramboot-checklist.md).
- R58X-Pro story: [K30 notes](../../kernel/rk3588-meko-r58x-pro/armbian.md), "U-Boot Recovery key".

## Bench safety

- All three boards are on the x13s (UART + OTG). UART port by path: RK3568 `1.4.1`, RK3588 `1.4.2`, RK3576 `1.4.3`.
- Flash a board only with the user's OK, with a backup first.
- Keep the hub ports' power switch off: OTG back-powers the Edge 2. To see that it really lost power, check that an old marker is gone.
- rkusbboot takes the first MaskROM device: only one board in MaskROM at a time.
- Don't start two Armbian `compile.sh` at once: they race for the host's dpkg lock.
- UART logs: [`scripts/70-uart-log.sh`](../../../scripts/70-uart-log.sh) (installed as `/root/uart-log.sh`), logs in `/root/uart-logs/`.
- Backups of the first 16 MiB (in `~/linuxdev`):
  - `runs/backups/r58x-pro-emmc-first16MiB-20261229.img`, `runs/backups/mixtile-edge2-emmc-first16MiB-20261229.img`.
  - R58X-Pro before rc5 (with boot0, boot1): `dumps/meko-r58x-pro/uboot-backup-20261225-pre-rc5/`.
  - reComputer SPI: no backup (user's choice).

## Branches and Armbian

- `b4/rockchip-download-key`, worktree `u-boot-rockchip-download-key`: for sending, on uboot-upstream/next 76e22b74997.
- UA5 `armbian-tree/v2027.01-rockchip-download-key`, worktree `u-boot-v2027.01-rockchip-download-key`: v2027.01-rc5, no b4 cover.
  - Source of the Armbian patch file. Keep it in sync with U8; UA4 (R35) carries the patches too.
- Merged in armbian/build: the 5-patch v2026.10 R58X-Pro version ([PR 11884](https://github.com/armbian/build/pull/11884)).
  - The R35 there still has the older SARADC patch. The v2027.01 versions were not upstream (2026-12-25).
- More possible users (seen 2026-12-25): armbian/build boards with their own patches for the same problems.
  - `board_eltay-rm66` (Sergey Braumann, 2026-11-24): SARADC channel 0, SOC_CON1 clear on RK356x.
  - `board_h96-max-v58` (Viktor Oreshkin, 2026-12-03): RK3588, `adc@` name, 0-30 threshold (reads 37-44 pressed).
- Each of the four per-board commits applies on its own to armbian/build main (checked 2026-12-29, 97f46866ed).

## Texts

- The current (v2) cover is the b4 cover commit.
- **[`cover.txt`](cover.txt) is stale (seen 2027-01-01): it has the v1 text. Don't apply it over the b4 cover.**
  - The user edits that file directly. To use it again: first copy the b4 cover text into it.
  - Then apply with `GIT_EDITOR="cp <that file>" b4 prep --edit-cover` in the b4 worktree (backup branch first).
- `drafts/u-boot/rockchip-download-key/reply-massimo.txt`: the reply as drafted (sent).

## Files

- [`board-tests.md`](board-tests.md): board test results.
- [`reset-tests.md`](reset-tests.md): does the boot mode register survive the reset (R58X-Pro, Edge 2, reComputer), with rules.
- [`psci.md`](psci.md): why not reset through PSCI.
- [`research.md`](research.md): review analysis, design, related series, `rbrom` research.
- [`log.md`](log.md): history.
