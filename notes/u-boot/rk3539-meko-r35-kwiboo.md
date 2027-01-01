---
id: U7
title: "Mekotronics R35 U-Boot board on Kwiboo's rk3562, to send to Kwiboo"
status: prepared
next: Re-think U7 completely (user) before anything goes to Kwiboo
todo: decide
updated: 2026-12-25
---

# U7: Mekotronics R35 on Kwiboo's U-Boot branch

Shared note (board, boot chain, safety, tests): [UA4](rk3539-meko-r35-mainline/README.md).

## Resume here

- To be completely re-thought (user, 2026-12-25). The R35 board tests are done. The user sends it to Kwiboo.
- Branch `mainline/rk3539-mekotronics-r35`, worktree `u-boot-rk3539-meko-r35-kwiboo`, three commits:
  - "net: dwc_eth_qos_rockchip: Deassert resets of integrated PHY"
  - "rockchip: boot_mode: Fix download key on newer SARADC"
  - "board: rockchip: Add Mekotronics R35" (with MAINTAINERS and `rockchip.rst` entries)
- Recorded state: builds, savedefconfig clean, checkpatch clean, user's SoB on the commits.
- Open: the branch still sits on Kwiboo's old `rk3562` (`85afc941266`, `backup/kwiboo-rk3562-pre-kwiboo-rebase-20261225`).
  - His `rk3562` was rebased to `f66f1556d34` (2026-12-23).
- Open: the board commit message says eMMC/SD boot is not tested; UA4 has since booted both.
- Open: the SARADC fix is the old small one; on UA4 the U8 series replaced it ([U8 notes](rockchip-download-key/README.md)).

## Log

### 2026-12-11

- Branch made on `uboot-kwiboo-contrib/rk3562`: the 2 fixes + board, detailed messages with test logs, no SoB yet.
- Plan (user): U7 (board on top of Kwiboo's own branch, to contribute) after the board works.

### 2026-12-25

- UA4 rebased to v2027.01-rc5; U7 left untouched, to be re-thought (user).
