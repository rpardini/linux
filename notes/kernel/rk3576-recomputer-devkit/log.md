# K11: log

## 2026-11-23

- Branch created on v7.4-rc4, rebased the same day onto `kernel-mmind/v7.5-armsoc/dts64` (9dc1e2851750e) for `pd_gpu`
  - backup: `backup/b4-recomputer-rk3576-pre-mmind-rebase-20261123`
- Board tested (48/53 items, NPU included); F1 (hp-det) and F2 (maskrom key) amended into 2/2
  - backup: `backup/b4-recomputer-rk3576-pre-board-fixes-20261123`
  - Armbian backup: `backup/extensions-pre-recomputer-rk3576-board-fixes-20261123`
- `&uart5`/`&uart0` order nits fixed before sending
  - backup: `backup/b4-recomputer-rk3576-pre-uart-order-20261123`
- Armbian history reworked, AIC8800 Wi-Fi/BT added; details in [`armbian.md`](armbian.md)
- Vendor 6.1 adc-keys fix committed on the user's fork branch `nyanmisaka-rk-6.1-rkr7.2-fixes` (RK15), tested
  - backup: `backup/nyanmisaka-rk61-fixes-pre-rebase-20261123`

## 2026-12-01

- v1 sent by the user: `20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net`, no Cc to Sebastian
- Shawn Lin on 2/2 asked for `cd-gpios`: `8e4cd322-a3f3-40ac-8c4e-3531f0851251@rock-chips.com`; Sashiko v1: no findings
- Base moved to linux-next next-20261130 (v7.4-rc5 lacks the `pd_gpu` label)
  - old base kept in `b4/rk3576-recomputer-devkit-pre-rebase-20261201`
- v2 prepared with `cd-gpios`
  - backup: `backup/b4-recomputer-rk3576-pre-v2-cd-gpios-20261201`
- Armbian: new `extensions` commit for `cd-gpios` (the submission DT commit was already in armbian-upstream/main)

## 2026-12-04

- `cd-gpios` hot-plug test passed (T-SD1); F5 closed
- [Reply to Shawn](https://lore.kernel.org/all/fc865afc-8813-4127-a512-7f20d1b7ca23@pardini.net/) sent by the user
- `--auto-to-cc` appended a duplicate To/Cc block, removed with `--edit-cover`
  - backup: `backup/b4-recomputer-rk3576-pre-v2-autocc-20261204`
- v2 sent by the user: `20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net`
- Sashiko v2: four findings on 2/2, all taken
  - dropped the redundant `&tsadc`; node renamed to `sound`
  - added `PDO_FIXED_DATA_SWAP`; dynamic ES8311 MCLK (22.05/44.1/48/96k tested)
- v3 prepared; user decided to hold it until human review of v2 or about a week
  - backups: `backup/b4-recomputer-rk3576-pre-v3-20261204`, `backup/b4-recomputer-rk3576-pre-v3-cover-20261204`
- Armbian DT synced to v3, built and installed on the board
- Boot hang (missing headers for aic8800 dkms) fixed
- Intel Mac device mode worked once with the Charkov v2 fusb302 port; port dropped from armbian-build
  - patches kept in `notes/kernel/fusb302-charkov-v2-port/`

## 2026-12-05

- v3 sent by the user: `20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net`

## 2026-12-07

- Krzysztof Kozlowski Acked-by on v3 1/2; Sashiko v3 clean

## 2026-12-08

- Acked-by picked up locally with `b4 trailers -u` (b4 revision 4, not resent)
  - backup: `backup/b4-recomputer-pre-trailers-v3-20261208`
- Heiko applied v3: `c23ef4026e1d` + `3130811628a9`
