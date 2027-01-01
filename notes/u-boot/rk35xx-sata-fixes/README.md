---
id: U1
title: RK3588/RK356x on-board SATA fixes, U-Boot
status: sent v2
next: wait for Quentin Schulz to apply v2
updated: 2026-12-25
---

# U1: RK3588/RK356x on-board SATA fixes, U-Boot

On-board SATA doesn't probe on RK3588 and on RK356x sata1/sata2. Also fixes the disk size and the 1.5 Gb/s link.

## Resume here

- v2 is on the list since 2026-11-27: 4 patches, on upstream `main`.
- All 4 have Quentin Schulz's Reviewed-by.
  - Quentin is the sole U-Boot Rockchip custodian, and applies the series. Details: [Maintainer](#maintainer).
  - The local branch has the tags on 3/4 and 4/4 only. The ones on 1/4 and 2/4 came on-list.
- Tested-by from Igor Velkov: whole series on v2027.01-rc5, RK3568 ODROID-M1 sata2
  ([2026-12-23](https://lore.kernel.org/r/20261223-044500-re-rk356x-sata-7c1e94d2@iav.lv)).
- Not in `main` or `next` as of 2026-12-25.
  - These are fixes, so eligible for v2027.01 `main` (rc5 2026-12-21, release 2027-01-04) or `next`.
- On replies: `scripts/20-lore.sh all U1`.

## Patches (v2)

1. `ata: dwc_ahci: use the first PHY, ignoring phy-names`
2. `ata: dwc_ahci: get the PHY from the sata-port subnodes if any`
   - The lookup is inline in `dwc_ahci_probe()`, no helper (user). Follows Linux's `libahci_platform`, minus its optional PHY and `reg`/port mask.
   - RK356x sata1/sata2 regressed with U-Boot's v7.1 DT sync (`d0a838bdc62`). RK3568 sata0 is not affected.
3. `ata: ahci: return the last LBA from emulated READ CAPACITY`
   - `Fixes: 5f7c06bdc3c6`.
4. `phy: rockchip: naneng-combphy: fix RK3588 SATA pipe_con1 register offset`
   - `Fixes: c5b4a012bca8`. Same change as kernel topic K9, see [its note](../../kernel/rk3588-combphy-sata2-6g.md).

## Open

- 4/4 authorship: consider making Yifeng Zhao the author, with their SoB, as in K9 v2.
  - Decision (user, 2026-11-15): wait until K9 is merged. It keeps the user's authorship until then.
- No record that the drafted reply to iav on Armbian PR #11101 was posted.

## Work tree

- Branch `b4/rk35xx-sata-fixes`, worktree `u-boot-rk35xx-sata-fixes`.
- change-id `20261024-rk3588-sata-fixes-v2027-01-892bf10a3512`.
- Upstream is `uboot-upstream/main`. `master` is frozen at v2026.07.
- Backups: `backup/u1-v1-pre-quentin`, `backup/u1-v2-pre-split`, `backup/u1-v2-dup-sob`.
- b4 quirks:
  - `b4 send` preflight fails with `needs-auto-to-cc` after patch changes, until `b4 prep --auto-to-cc` is rerun.
  - `--auto-to-cc` appends a second To/Cc block after the changelog: delete it. Recipients belong above `---`.
- `git rebase --exec 'git commit --amend -s'` doubles the SoB when a Reviewed-by follows it. Happened on 3/4 and 4/4.

## Decisions (user)

- No `Assisted-by`. The user adds their own SoB.
- Board-neutral text: no Blade 3 (not upstream) and no Armbian. "mSATA SSD on sata2 (combphy2_psu)".
- Recipients from `b4 prep --auto-to-cc`, plus Heiko and Jonas Karlman by hand on the cover.
  - Jonas gets the whole series: not in MAINTAINERS, but wrote much of the RK3588 and combphy support.
- Quentin is Cc'd at both addresses on purpose: `u-boot@0leil.net` and `quentin.schulz@cherry.de`.
- No `Fixes:` tag on 2/4 for the RK356x regression: it would point at a subtree merge.

## Maintainer

- Quentin Schulz (`u-boot@0leil.net`; reviews as `quentin.schulz@cherry.de`).
  - Added 2026-07-07 (`275e9e48275`). Kever Yang removed 2026-11-09 (`07fac80ab48`).
  - The stale `uboot-upstream/master` still lists Kever: read MAINTAINERS from `main`.

## Armbian

- `rk35xx-sata-fixes-v2.patch` in `u-boot/v2026.10` and `u-boot/v2027.01`, in armbian/build main.
- Regenerate with `scripts/30-armbian-b4.sh U1`.
  - `b4 am -t` leaks K9's Reviewed-bys (Shawn Lin, Sebastian Reichel) into 4/4: remove them by hand.

## Testing

- v2 on Blade 3 (2026-11-27): `scsi scan`, correct capacity, UMS and boot from SATA work.
- RK356x: only Igor's test. We built `odroid-m1-rk3568`, but have not run it.
- am57xx (arm32, also uses `dwc_ahci`) not built: no cross toolchain.

## Files

- [blade3-debugging.md](blade3-debugging.md): how the three bugs were found on the Blade 3, logs and proof.
- [log.md](log.md): history, review rounds, old backups.

## Links

- v2: [thread](https://lore.kernel.org/u-boot/20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net/),
  [Patchwork](https://patchwork.ozlabs.org/project/uboot/cover/20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net/)
- v1: [thread](https://lore.kernel.org/u-boot/20261109-rk3588-sata-fixes-v2027-01-v1-0-e54ca8e68f18@pardini.net/),
  [Patchwork](https://patchwork.ozlabs.org/project/uboot/cover/20261109-rk3588-sata-fixes-v2027-01-v1-0-e54ca8e68f18@pardini.net/)
- [All versions](https://lore.kernel.org/all/?q=b%3A20261024-rk3588-sata-fixes-v2027-01-892bf10a3512) (change-id search)
- Sashiko: none, it doesn't cover the U-Boot list.
