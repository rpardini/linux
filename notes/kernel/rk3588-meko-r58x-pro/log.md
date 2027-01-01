# K30: log

## 2026-11-18

- First board boot (Armbian bleedingedge 7.4.0-rc3); DT reworked from the Armbian DT
- Decisions on prefix description, copyright, uart0, power LED and ordering ([`submission.md`](submission.md))
- SD never answers, dropped from v1; DP alt mode dropped as untested
  - old variant with the LCD inline: `backup/extensions-meko-lcd-inline-20261118`

## 2026-11-19

- Type-C reverse orientation traced to a known usbdp issue; `mode-switch` added on usbdp_phy0 (user)
  - backup: `backup/b4-meko-r58x-pro-pre-mode-switch-20261119`

## 2026-11-20

- NPU fix (`pd_npu` domain-supply), regression review against the Armbian DT, naming review
  - backups: `backup/b4-meko-r58x-pro-pre-{pd-npu,armbian-regress,naming}-20261120`
- v1 sent by the user
- Armbian `extensions` history reworked, not pushed (`backup/extensions-pre-history-rework-20261120`)
- DP alt mode works with an Apple A2119 adapter; folded into local v2 with the three Sashiko v1 fixes (user)
  - backups: `backup/b4-meko-r58x-pro-pre-{v2-sashiko,v2-cover,altmode-v2,altmode-cover}-20261120`
- DP audio works on dp0/dp1; clk core bug found and fixed (K32)

## 2026-11-21

- Tested-by sent for Sebastian's series and the OOB hotplug cache patch

## 2026-11-23

- v2 readiness checked, planned to hold until about 11-27 (user), then sent by the user the same day
  - backups: `backup/b4-meko-r58x-pro-{pre,post}-auto-to-cc-20261123`
- Sashiko v2: no findings

## 2026-11-26

- DP altmode vdo `0x00001c46` and `usbdp_phy0_dp_out` label for v3, retested
  - backups: `backup/k30-pre-vdo-20261126`, `backup/b4-meko-r58x-pro-pre-v3-cover-20261126`

## 2026-12-02

- microSD brought back locally (GPIO0_D5 card power guess), untested
  - backup: `backup/b4-meko-r58x-pro-pre-sdmmc-20261202`

## 2026-12-04

- `PDO_FIXED_DATA_SWAP` added (from K11 Sashiko v2); no board test (user)
  - backups: `backup/b4-meko-r58x-pro-pre-dataswap-20261204`, `backup/b4-meko-r58x-pro-pre-dataswap-cover-20261204`
- es8388 MCLK kept fixed (user)
- Headphone jack found on LOUT2/ROUT2 and fixed (`backup/b4-meko-r58x-pro-pre-lout2-20261204`)
- Board reinstalled: Armbian edge 7.4-rc5 on NVMe
- SD fails on vendor 6.1 too, likely hardware; SD dropped again (user)
  - b4 branch reset to the pre-sdmmc backup; state before that in `backup/b4-meko-r58x-pro-pre-drop-sd-20261204`
  - Armbian commit dropped by rebase (`backup/extensions-pre-drop-meko-sd-20261204`); the armsurvivors fork diverges

## 2026-12-05

- v3 sent by the user
- Sashiko v3: dial polarity. Board test shows the lines are driven push-pull; pull-up dropped for v4
  - backups: `backup/b4-meko-r58x-pro-pre-dial-pull-20261205`, `backup/b4-meko-r58x-pro-pre-v4-cover-sashiko-20261205`

## 2026-12-06

- No reply to Sashiko (user); v4 ready, the user sends it later

## 2026-12-07

- Krzysztof Kozlowski's Acked-by on v3 1/3 and 2/3 picked up (`b4 trailers -u`)

## 2026-12-08

- v4 sent by the user
- eMMC HS400 tested with K36; the old Armbian 7.3.5 install on eMMC was overwritten, U-Boot intact

## 2026-12-14

- U-Boot Recovery key: boot loop, fixed by the U8 series, board-tested from RAM; `ums` fix in the U-Boot DT

## 2026-12-15

- HDMI-In audio (NicoD's report): Armbian carries Igor's DT patches and the cold-start fix (K37); loopback test OK
- Tested-by sent for Igor's 3/4

## 2026-12-16

- NicoD's second report: the source sends no audio; reproduced
- Sound card names by udev rule, Armbian `*edge` only (user); always-on HDMI-In idea not pursued
- Lore check: no replies on v4

## 2026-12-22

- Vendor GNOME + Chrome image with hardware decoding tested OK by the user; Plymouth enabled

## 2026-12-25

- Lore check: no replies on v4

## 2027-01-01

- Note converted to the topic format
