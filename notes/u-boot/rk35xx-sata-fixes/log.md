# U1: log

History, oldest first. Current state: [README.md](README.md).

## 2026-10-24

- Blade 3 mSATA debugging: three bugs found and fixed, boot from mSATA works
  - details: [blade3-debugging.md](blade3-debugging.md)

## 2026-10-25

- Armbian PR #11101 merged, with the first versions of the three fixes (`u-boot/v2026.10/general-*`)

## 2026-11-09

- Armbian PR #11101 feedback, checked
  - iav 1: the dwc_ahci fix also helps RK3568, where it is a regression
    - RK3566/RK3568 sata1/sata2 broke with U-Boot's v7.1 DT sync (`d0a838bdc62`, 2026-07-29)
    - it brought in Linux 5918bf2a17f4 (Heiko, "Add port subnodes to RK356x SATA controllers")
    - only RK3568 sata0 keeps phys on the controller
    - boards with DWC_AHCI: ODROID-M1/M1S, BPI-R2 Pro, QNAP TS433, Radxa E25, 9tripod, graperain
    - patch 1 message and cover point (1) now say so; Linux change linked by msgid; not tested on RK356x
    - user: no `Fixes:` tag (it would point at a subtree merge)
  - iav 2: the READ CAPACITY off-by-one dates from v2025.01
    - Armbian boards still on u-boot v2026.07 (eg. helios4) need it too; Armbian-only, not taken up then
  - CodeRabbit (a), applied: the fallback runs only when phy-names has no "sata-phy"
    - `dev_read_stringlist_search() < 0`; a declared but failing PHY still fails the probe; retested OK
  - CodeRabbit (b), multi-port: not changed; only one PHY is brought up, RK35xx controllers are single-port
  - Heiko added to the cover Cc (user)
  - a reply to iav drafted for the user to post
  - backup: `backup/u1-pre-coderabbit`
- `gh` wasn't logged in: the anonymous API (60/h) works for reading PRs (logged in since 2026-11-16)
- Branch renamed and rebased
  - `rk3588-sata-fixes` to `rk35xx-sata-fixes` (slug too, user)
  - onto upstream `main` 934995f642a (v2027.01-rc1-341), since these are fixes; U-Boot renamed master to main
  - change-id and revision 1 kept from the old branch
  - old fork branch `linuxdev-work/b4/rk3588-sata-fixes-v2027.01` (on v2026.10+): pre-TRM text with Assisted-by
  - backup: `backup/u1-pre-reword` (rebased, pre-reword)
- Series retitled "rockchip: fix on-board SATA on RK3588 and RK356x", since RK356x is affected too
- v1 patches (3)
  - 1/3 `ata: dwc_ahci: fall back to the PHY in the sata-port subnode`, Cc Jonas Karlman
    - the RK3588 DT puts the PHY in `sata-port@0`, so probe always failed
  - 2/3 `ata: ahci: return the last LBA from emulated READ CAPACITY`, Cc Julius Lehmann
    - since 5f7c06bdc3c6 AHCI disks were one sector too large, and UMS died on the backup GPT
    - checked: the +1 is still in `scsi_read_capacity()` on main
    - `scsi_emul.c` was fixed with 5f7c06bdc3c6, so `ahci.c` was the only emulation left unadjusted
  - 3/3 `phy: rockchip: naneng-combphy: fix RK3588 SATA pipe_con1 register offset`, Cc Yifeng Zhao
    - same as K9, sata2 only (TRM V1.0 Part1 §6.17)
    - `Link:` to the BSP commit and to the K9 patch
      `20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net`
  - the cover has the same neutral PCIe link-reset-grant note as K9
- Retest on Blade 3 after the review fixes
  - deb `linux-u-boot-mixtile-blade3-edge … 2026.10-S5508-Pbde9…`, regenerated from the U1 commits on v2026.10
  - flashed to eMMC at 32k; old Pa444 build saved on the board
    - `/root/uboot-emmc-backup-20261109-023606-Pa444.img`
  - `scsi scan` finds the mSATA SSD; capacity 1000215216 x 512 (was 1000215217 on 2026-10-24)
  - "SATA link 0 timeout" was there on 2026-10-24 too
  - UMS not rerun: it worked on Pa444, same READ CAPACITY code; only the probe condition changed
  - 6 Gb/s not retested: combphy code unchanged
- Checks
  - no overlap: lei on the u-boot list since mid-2025 found only unrelated patches
    - on main since the old base: only `8c1d2b441f9` (ahci_generic.c, unrelated)
  - `b4 prep --check`: 3/3 clean
  - `coolpi-cm5-evb-rk3588_defconfig` with `KCFLAGS=-Werror`: clean apart from missing-blob warnings
  - `b4 send --dry-run`: 4 messages, openpgp `X-Developer-Signature`, via B4 Relay
- Recipients from `b4 prep --auto-to-cc`
  - To: u-boot list, Simon Glass, Kever Yang, Eugen Hristev
    - Jon Lin too (author of c5b4a012bca8; b4 re-added them on the auto-to-cc rerun)
  - Cc: Tom Rini, Peng Fan, Quentin Schulz, Heiko Stuebner (by hand), Jonas Karlman (by hand, on the cover)
  - in-patch Cc: Jonas (1/3), Julius, Yifeng
- v1 sent by the user (SoB added by rebase, then auto-to-cc rerun)
  - msgid `20261109-rk3588-sata-fixes-v2027-01-v1-0-e54ca8e68f18@pardini.net`
  - tag `sent/20261024-rk3588-sata-fixes-v2027-01-892bf10a3512-v1`
  - old fork branch `linuxdev-work/b4/rk3588-sata-fixes-v2027.01` deleted, `backup/u1-*` of that time too
  - Sashiko: no patchset (API 404), at send time and in the afternoon
  - lore in the afternoon: no replies
- To do at that point: Armbian PR with the v1 dumps, and post the iav reply there with a link to the series

## 2026-11-10

- K9 v1 review (Sebastian Reichel): make Yifeng Zhao the author with their SoB, drop the BSP sentence
  - probably applies to 3/3 here too

## 2026-11-15

- User: wait for K9 to be merged before changing 3/3 here (K9 v2 sent the same day)

## 2026-11-18

- Lore: still no replies (b4 mbox: 4 messages)

## 2026-11-26

- Quentin Schulz's v1 review
  - `Reviewed-by` on 2/3 and 3/3, added by hand (`b4 trailers -u` hung on lore)
  - 1/3: ignore phy-names and take the first PHY, like Linux
  - 1/3: no fallback: subnodes only if there are any, else the controller node, like Linux
- What Linux does: `ahci_platform_get_resources()` in `drivers/ata/libahci_platform.c`
  - shared by ~15 AHCI drivers, incl. `ahci_dwc.c` for `snps,dwc-ahci`; nothing Rockchip-specific
  - `of_get_child_count()`: enabled children only, else the controller node
  - `devm_of_phy_get(dev, node, NULL)`: the first PHY
  - `ahci-common.yaml`: `phys` maxItems 1, `phy-names` optional const `sata-phy`, so index 0 is the same
  - in-tree: RK3576, RK3568 sata0, TI dra7 have no subnodes; RK3588 and RK356x sata1/2 do
- v2 first form, one patch worded close to Linux (user)
  - new `dwc_ahci_get_phy()`: `generic_phy_get_by_index()`, or the first enabled subnode's PHY
    - its error fails the probe, as in Linux; else `-ENODEV`
    - left out: Linux's optional PHY, and `reg`/port mask
  - retitled "ata: dwc_ahci: get the PHY like Linux's libahci_platform"
  - then shortened (user): one-line comment, commit message only says what it does and which SoCs it fixes
  - reasoning and "Only tested on RK3588" moved into cover point (1) and the Tested paragraph
- 3/3 keeps the user's authorship (K9 still not applied)
- Built rock5b-rk3588 and odroid-m1-rk3568 (`.build-<defconfig>`): clean; am57xx not built
- `b4 prep --check` clean; `b4 send -o` recipients as v1, plus Quentin's cherry.de address
- Backup: `backup/u1-v1-pre-quentin`
- Armbian: `rk35xx-sata-fixes-v2.patch` as a `b4 am -T` dump of the local v2 (placeholder Message-Ids)

## 2026-11-27

- Quentin's 2nd reply (`d76caaa3-8dc0-4eb5-80de-a412888ec046@0leil.net`): split 1/3 in two
  - 1/4 use the first PHY (one-liner, by_name to by_index 0)
  - 2/4 sata-port subnodes (`Link:` to Heiko's DT change, Cc Jonas, "fixes probing" wording)
  - no helper function anymore (user); diff to `backup/u1-v2-pre-split` is helper to inline only
  - final code behaves the same as the one-patch v2
  - 3/4 and 4/4 unchanged (with Quentin's R-b); cover point (1) and changelog updated
  - built rock5b at 1/4 and at the tip, odroid-m1 at the tip: clean; `b4 prep --check` clean
  - backup: `backup/u1-v2-pre-split`
- Armbian dump regenerated, 4 patches: "SATA fixes: v2: split dwc_ahci PHY patch"
- User added SoB; `rebase --exec -s` doubled it on 3/4 and 4/4 after the R-b
  - duplicates dropped, backup `backup/u1-v2-dup-sob`; Armbian dump regenerated with SoBs
- Blade 3 test: CaptainOS, root on the mSATA SSD, U-Boot `Pc721` on eMMC
  - installed with `linux-u-boot-mixtile-blade3-edge` + `write_uboot_platform … /dev/mmcblk0`
  - env in boot0/boot1 untouched
  - `scsi scan` finds the SSD, no PHY error, 1000215216 x 512
  - user: UMS and booting from SATA both work
- v2 sent by the user
  - msgid `20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net`
  - tag `sent/20261024-rk3588-sata-fixes-v2027-01-892bf10a3512-v2`
- Armbian `rk35xx-sata-fixes-v2.patch` regenerated from lore
  - K9's R-bs (Shawn Lin, Sebastian Reichel) that `-t` leaked into 4/4 removed by hand
- Quentin's `Reviewed-by` on 1/4 and 2/4, no comments
  - msgids `05416c2e-a62d-4bd2-af9f-094efbb3e7ef@cherry.de`, `93a0cc9d-4705-4fba-b55e-074aaa66f701@cherry.de`

## 2026-12-01

- Lore: all 4 patches reviewed; nothing from Kever

## 2026-12-16

- Lore: nothing new, not applied
- Found: Quentin is the Rockchip custodian, not Kever

## 2026-12-23

- Tested-by from Igor Velkov, whole series on v2027.01-rc5, RK3568 ODROID-M1 sata2

## 2026-12-25

- Not in `main` or `next`
