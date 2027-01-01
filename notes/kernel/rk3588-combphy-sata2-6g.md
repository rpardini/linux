---
id: K9
title: RK3588 naneng-combphy SATA pipe_con1 offset (SATA stuck at 1.5 Gb/s)
status: sent v2
next: wait for Vinod Koul to apply v2 (linux-phy)
updated: 2026-12-16
---

# K9: RK3588 naneng-combphy SATA pipe_con1 offset

A wrong register offset leaves RK3588 sata2 at 1.5 Gb/s. U-Boot has the same table and bug: topic U1.

## Resume here

- v2 is on the list since 2026-11-15. Not applied as of 2026-12-16.
- Reviewed-by on v2: Shawn Lin, Manivannan Sadhasivam, Heiko Stuebner. Sebastian Reichel's is in the patch.
  - Shawn's and the later ones came on-list. `b4 trailers -u` picks them up if there is a v3.
- No Tested-by yet from `&sata2` board owners (asked 2026-11-10).
- Sashiko v1 and v2: no findings (`lore/topics/K9/sashiko/`).
- On replies: `scripts/20-lore.sh all K9`.

## The bug

- File: `drivers/phy/rockchip/phy-rockchip-naneng-combphy.c`, table `rk3588_combphy_grfcfgs`.
- `.pipe_con1_for_sata = { 0x0000, 2, 0, 0x00, 0x2 }`: the offset must be `0x0004` (php_grf CON1[2:0] = 2).
  - So CON1 is never written, and SATA trains only at 1.5 Gb/s.
- Rockchip fixed it in its BSP in 2022: "config sata2 rate to 6G for rk3588", rockchip-linux/kernel `2f5fe2c0bbd4`.
- `Fixes:` target: `a03c44277253` (v6.4, Lucas Tanure,
  [PCIe2 series v2](https://lore.kernel.org/all/20230314135555.44162-4-lucas.tanure@collabora.com/)).
- Still wrong in `kernel-torvalds/master` and next-20261105 (checked 2026-11-08). lore had no earlier patch.

## TRM (RK3588 TRM V1.0 Part1, 6.17 PHP_GRF)

- PDFs in `~/linuxdev/reference-material`, text via `pdftotext`.
- `PHP_GRF_PHP_CON0` (0x0000): sata0_phy_spdmode [6:5], rx_err [7]; sata1_phy_spdmode [10:9], rx_err [11].
  - `pipe_con0_for_sata` already sets both to 6G.
  - PCIe link_rst_grt bits [4:0]: pie4l=pcie3x4, pcie2l=pcie3x2, pcie1l0/1/2.
- `PHP_GRF_PHP_CON1` (0x0004): only sata2_phy_rx_err [2] and sata2_phy_spdmode [1:0]. So the bug is **sata2-only**.
- The stray 0x2 write to CON0[2:0] turns on the pcie3x2 link reset grant.
  - No known effect: no driver uses these bits, and dw-rockchip re-inits the RC on link-down.
  - The commit message mentions it neutrally (user, 2026-11-09; Sebastian asked for it there).

## Testing

- By the user, mSATA SSD on sata2 (combphy2_psu): 1.5 → 6.0 Gb/s, O_DIRECT reads 124 → 421 MB/s.
- Only sata2 was tested.
- `make W=1` of the driver object is clean.
  - arm64 defconfig plus `PHY_ROCKCHIP_NANENG_COMBO_PHY=y`, build dir `.build`.
- In mainline, RK3588 `&sata2` is enabled only on Firefly ITX-3588J and ROC-RK3588-RT (v7.4-rc1, 2026-11-08).
  - DTS: `rk3588-firefly-itx-3588j.dts`, `rk3588-roc-rt.dts`.
  - The other `&sata2` users are RK356x, which uses another grfcfg table and isn't affected.

## Work tree

- Branch `b4/rk3588-combphy-sata2-6g` on v7.4-rc1, worktree `kernel-rk3588-combphy-sata2-6g`.
- Single patch with a b4 cover. Author: Yifeng Zhao, with their SoB and `[rewrite commit message]`.
- change-id `20261024-rk3588-combphy-sata2-6g-03bb30151552`.
- Sent tags: `sent/20261024-rk3588-combphy-sata2-6g-03bb30151552-v1` and `-v2`.
- Backups: `backup/k9-pre-v2`, `backup/rk3588-combphy-sata2-6g-pre-v2-recipients-20261115`.

## Recipients (user, 2026-11-15)

- To: Vinod Koul, Neil Armstrong, Manivannan Sadhasivam, Heiko Stuebner.
- Cc: Lucas Tanure (`tanure@linux.com`), linux-phy, linux-arm-kernel, linux-rockchip, LKML.
  - From the trailers: Yifeng Zhao (`yifeng.zhao@rock-chips.com`), stable, Sebastian Reichel.
- `lucas.tanure@collabora.com` is replaced: silent on lore since 2023-03.
- Andrew Powers-Holmes (`aholmes@omnom.net`) is dropped: only Co-developed-by on the Fixes commit, silent since 2022-11.
- Yifeng stays Cc'd from their SoB, though silent since 2022-02: a bounce is harmless.
- `--auto-to-cc` re-adds both old addresses (`blamed_fixes` on `a03c44277253`), which undoes this.
  - Check with `b4 send -o <dir>` before sending.
- b4 0.16 bug: don't run `b4 prep --auto-to-cc` when the cover has a `---` Changes section.
  - Send reads To/Cc above the `---`, but auto-to-cc reads the raw cover and finds nothing.
  - It then appends a duplicate block at the end, which leaks into the mail body.

## Decisions (user)

- `Fixes:` and `Cc: stable` (2026-11-09).
- Keep the Mixtile Blade 3 out of commit message and cover: it isn't in mainline.
- Ignore Arthur Fabre's 2026-02-21 report "Rock 5 ITX shared SATA broken by 'fix phy reset'".
  - It is about sata1, bisected to `fbcbffbac994`. It may be related, but that is unproven.
- No `Assisted-by:`.
- Don't re-sign the commits that b4 rewrites (2026-11-09).
- U1's twin patch: wait until K9 is merged before changing its authorship (2026-11-15).

## Armbian

- `914-*` in `kernel/archive/rockchip64-7.3` and `rockchip64-7.4`.
- Don't regenerate it from v2. Do that once K9 is merged (user, 2026-11-15).

## Links

- [v2 thread](https://lore.kernel.org/all/20261115-rk3588-combphy-sata2-6g-v2-1-778e0e8011fe@pardini.net/)
- [v1 thread](https://lore.kernel.org/all/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/)
  (Sebastian's review and the Tested-by request)
- [All versions](https://lore.kernel.org/all/?q=b%3A20261024-rk3588-combphy-sata2-6g-03bb30151552) (change-id search)
- v1 Patchwork:
  [linux-phy](https://patchwork.kernel.org/project/linux-phy/patch/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/),
  [linux-rockchip](https://patchwork.kernel.org/project/linux-rockchip/patch/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/)
- Sashiko:
  [v1](https://sashiko.dev/#/patchset/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a%40pardini.net),
  [v2](https://sashiko.dev/#/patchset/20261115-rk3588-combphy-sata2-6g-v2-1-778e0e8011fe%40pardini.net)
- U-Boot twin: [U1 note](../u-boot/rk35xx-sata-fixes/README.md)

## Log

### 2026-11-08

- Initial decisions (user): no `Fixes:` and no stable (reversed the next day).
- The never-sent `b4/rk3588-combphy-sata2-6g-v7.3.y` branch (on v7.3) was deleted, locally and on the fork.
  - The change-id was renamed from the `…-v7-3-y-…` one.

### 2026-11-09

- After the TRM confirmation, added `Fixes: a03c44277253` and `Cc: stable@vger.kernel.org`.
  - Per `submitting-patches.rst` and `stable-kernel-rules.rst`.
  - Dropped the cover's no-Fixes paragraph and the thread link.
  - auto-to-cc then added the Fixes authors, Andrew Powers-Holmes and Lucas Tanure, as To.
- v1 sent by the user via b4: `20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net`
  - [patch.msgid.link](https://patch.msgid.link/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net)
  - Before sending: SoB, patatt signature (openpgp-sha256 `X-Developer-Signature`), `b4 prep --check` 1/1.
  - The sent tag is GPG-signed.
  - Recipients from `b4 prep --auto-to-cc`: Vinod, Neil, Mani, Heiko, Andrew Powers-Holmes, Lucas Tanure.
    - Plus linux-phy, linux-arm-kernel, linux-rockchip, LKML; stable and Yifeng Zhao from inside the patch.
- Sashiko v1: "No issues found". No list replies: lore had 4 list copies of the patch. Same in the afternoon.
- Backup branch `backup/k9-pre-trm-reword` deleted.
- b4 bumped the local branch to revision 2, which left both commits unsigned (pygit2 rewrite).
  - That's fine: the mails are patatt-signed and the sent tag is still signed.

### 2026-11-10

- v1 review by Sebastian Reichel (`avJULe_00cHwMh4X@venus`), all done in v2.
  - `Reviewed-by: Sebastian Reichel <sebastian.reichel@collabora.com>`, conditional on:
  - Authorship: the patch is 1:1 from Yifeng Zhao, who should be the author.
    - Trailers: `Fixes:`, `Cc: stable`, Yifeng's SoB, bracket note, the user's SoB.
    - Sebastian's example drops the BSP `Link:` and the `Cc: Yifeng`.
  - Drop "Rockchip fixed this in their BSP kernel in 2022 ...": irrelevant in the git log.
  - Put the pcie3x2 link reset grant side effect in the commit message.
  - Below the fold: drop the three paragraphs that repeat it. Keep "only sata2 tested / U-Boot fix sent separately".
- User replied (`f225b5f6-13eb-40d0-a9ca-7efab0e6876c@pardini.net`): thanks, v2 prepared, waiting before sending.
  - Asked `&sata2` board owners for Tested-by. Lucas Tanure (v1 To:) was not on the reply's Cc.
- v2 prepared.
  - Yifeng's SoB copied word for word from BSP commit `2f5fe2c0bbd4`.
  - `[rewrite commit message]` is the user's choice; precedents `c9211fa2602b`, `feb69bccf5d3`, `98dcc6be3859`.
  - R-b collected with `b4 -n trailers -u` (DKIM failed for collabora.com).
  - Below the fold: sata2-only note, `[1]` link to U1 v1, Changes in v2.
  - Backup branch `backup/k9-pre-v2`. `b4 prep --check` clean, `b4 send --dry-run` OK.

### 2026-11-15

- No Tested-by on v1 by the v2 send (`scripts/20-lore.sh all K9`).
- Changed the recipients in the cover with `b4 prep --edit-cover`; `b4 prep --check` 1/1 clean.
  - Lucas is active as `tanure@linux.com` (Amlogic T7, iommu/rockchip, 2026-11).
- v2 sent by the user at 16:48: `20261115-rk3588-combphy-sata2-6g-v2-1-778e0e8011fe@pardini.net`
  - On lore with the planned recipients and a patatt signature. Sashiko v2: no findings.

### 2026-11-16

- `Reviewed-by: Shawn Lin <shawn.lin@rock-chips.com>`, no comments
  (`eb51e0bf-148a-4d8b-8110-b65094fa1b43@rock-chips.com`).

### 2026-11-19

- Checked lore: no other replies, not applied, no Tested-by.

### 2026-11-27

- `Reviewed-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>`, no comments
  (`179578795149.13164.15084635377833975036.b4-reply@b4`).

### 2026-11-29

- `Reviewed-by: Heiko Stuebner <heiko@sntech.de>`, no comments (`i-wwXwYMQ-qNwLCAxm5RIw@sntech.de`).

### 2026-12-01

- Checked lore: not applied, no Tested-by.

### 2026-12-05

- Checked lore: not applied.

### 2026-12-16

- Checked: not applied (3 R-b, nothing from Vinod).
