# K36: board tests

Current state: [README.md](README.md).

## blade3c (Mixtile Blade 3)

- `root@192.168.66.123` (default of `k36-boot-test.sh`). Rootfs on NVMe.
- U-Boot lives on the eMMC, no SPI NOR: **never write below 8 GiB**. The restored eMMC has U-Boot + Armbian `p1` up to ~2.85 GiB.
- **Don't boot a kernel without K36 with an HS400 DTB:** it uses tap 0xA, and eMMC writes fail. Use an HS200 DTB there.
- eMMC: SanDisk DA4128 116 GiB (manfid 0x45, 02/2022), CARD_TYPE 0x57 (HS400), STROBE_SUPPORT 1.
- extlinux is non-interactive (`prompt 0`, no top-level `menu`: noisy UART). Default `edge` at the last K36 test.
  - extlinux backup from before the clk-phase test: `.bak-20261208-pre-k36v2`. DTB variants were in `/boot/dtb-k36test/`.

## Meko R58X-Pro

- `root@192.168.66.175` (`blade3c-knobs.sh` works with `B=` set to it).
- eMMC: Samsung CJTD4R 58.2 GiB (manfid 0x15, 09/2022), CARD_TYPE 0x57, STROBE_SUPPORT 1.
- U-Boot is on the eMMC (RKNS @64, FIT @16384). First 16 MiB backed up (sha256 58b47eb5…):
  - `/opt/linuxdev/runs/meko-emmc-first16M-20261208.img` and on the board in `/root/`.
- The old Armbian 7.3.5 install on `mmcblk0p1` was sacrificed (user) for raw writes at 8 GiB.
- Boots `fdtfile=rockchip/rk3588-mekotronics-r58x-pro.dtb` (packaged, HS400 + `<45 22>`).

## Final test of the series (2026-12-08, build P1c3f, no debug patches, packaged DTBs)

| Board | TXCLK | Writes / reads | Speed (MB/s) |
|---|---|---|---|
| Meko | 0x29000002 (STATUS1: TX 5 elements) | 3x2 GiB + 2 GiB raw, 3x4 GiB reads OK | 200 / 306 |
| blade3c | 0x29000009 | same, OK | 240 / 234 |

- 0 CQE recoveries, 0 I/O errors, loader area unchanged.

## TX tap windows (mainline DLL path, 4 MiB O_DIRECT write at 8 GiB per value, 187.5 MHz actual)

| TX | 0x1C | 0x1D-0x1F | 0x0-0x7 | 0x8 | 0x9 | 0xA |
|---|---|---|---|---|---|---|
| blade3c | | fail at 0x1F (2 recoveries) | OK | OK | OK | fail |
| Meko | fail | OK | OK | fail | fail | fail |

- Common window 0x0-0x7. 0x4 = 45 degrees: blade3c margin 4 below / 5 above, Meko 7 below / 3 above.
- Soak at TX 0x4, both boards in parallel: 3x2 GiB + 2 GiB raw, read back OK, 0 recoveries, 0 I/O errors.
  - First 3 GiB unchanged. Meko 200 MB/s, blade3c 238 MB/s.
- Meko with the vendor DLL set (`dbg_rk3588_vendor_dll=1`: TX 9, TAP_VALUE_SEL, CMDOUT both edges): fails too.
- Meko at 0x9: reads OK (308 MB/s), first writes (ext4 mount/journal) loop in CQE recovery, "Failed to halt", I/O errors.
  - The first attempt ended in an SError panic in `cqhci_request` (via `mmc_cqe_start_req`; serial log not kept).

## clk-phase-mmc-hs400 (2026-12-08, blade3c, edge kernel P0bcb)

| DT | TXCLK | STRBIN | STATUS1 TX / STRBIN | Writes |
|---|---|---|---|---|
| no property | 0x29000009 | 0x09000004 | 24 / 11 | 2x2 GiB + 2 GiB OK, 239 MB/s |
| `<45 101>` | 0x29000009 | 0x09000004 | 24 / 11 | 2x2 GiB + 2 GiB OK, 240 MB/s |
| `<56 90>` | 0x29000008 | 0x09000005 | 22 / 13 | 2x2 GiB + 2 GiB OK, 239 MB/s |
| `<45 112>` | 0x2900000A | 0x09000004 | 27 / 11 | 4 MiB: I/O error, 33 CQE recoveries |

- STATUS1 matches N/32 rounded. First 3 GiB unchanged after every write run.

## First bisect (2026-12-07, blade3c, HS400 ES)

| Kernel / config | Reads | Writes |
|---|---|---|
| mainline edge (TX 0xA), CQE on | 3x4 GiB identical, 179 MB/s | first write fails: CQE recovery loop ("Failed to halt", TCN + WARNING), I/O errors |
| mainline edge, CQE off (DT) | 238 MB/s | first write fails: `SDHCI_INT_DATA_CRC` (IRQ 0x00208000), -84, 0 bytes |
| mainline edge HS200 (control) | OK | 6x2 GiB OK |
| vendor 6.1.172 (TX 9) | 193 MB/s | ~14 GB OK, one CQE recovery that recovered, 252 MB/s |
| mainline + vendor DLL values | | 2x2 GiB + 2 GiB OK, 0 recoveries, 239 MB/s |

- A write data CRC error means the card received bad data: host TX timing.
- Vendor DLL set, one field changed (4 MiB + 256 MiB write/read-back each):
  - TX tap 0..9 OK, 10..12 fail, with and without `TAP_VALUE_SEL`.
  - `TAP_VALUE_SEL` off, CMDOUT DLL off, CMD tap 10: all still OK with TX 9. Only the TX tap matters.
  - With TX 10 the vendor's CQE handling doesn't help: every write fails. It only matters for sporadic errors.
- Vendor kernel: fork `nyanmisaka-rk-6.1-rkr7.2-fixes` 13d072474436.

## Debug kernel knobs

- Apply by unbind/bind of `fe2e0000.mmc`.
- `sdhci_of_dwcmshc.dbg_rk3588_vendor_dll`, `dbg_hs400_{tx,cmd,strbin}_tap`, `dbg_tap_value_sel`, `dbg_dll_cmd_out`.
- `cqhci.dbg_ctl_clear_before_doorbell`, `cqhci.dbg_hw_reset_after_recovery`.
- Each DLL setup logs `dbg: clk ... rxclk txclk cmdout strbin`.

## Armbian

- In `armbian-build` `extensions`, merged upstream as [PR 11777](https://github.com/armbian/build/pull/11777):
  - "rockchip64-7.4: sdhci-of-dwcmshc: fix RK3588 HS400 eMMC writes (TX DLL tap 0x9)"
    - `patch/kernel/archive/rockchip64-7.4/rk3588-0020-mmc-dwcmshc-hs400-txtap.patch` (2 patches, on rk3576-0013/0014)
    - The patcher flags it `needs_rebase` (cosmetic).
  - "rockchip64-7.4: mixtile-blade3: eMMC: HS400 with enhanced strobe"
  - "mekotronics-r58x-pro: eMMC: HS400 with enhanced strobe" (`clk-phase-mmc-hs400 = <45 22>`)
  - "rock-5b: eMMC: HS400 at 200 MHz again (drop the 150 MHz cap)"
- Tested by Igor (7.4-rc6 + port, HS400 ES 200 MHz, tap 0x9, 8 GiB written/read back, 0 errors):
  - Rock 5B x2 (SOD16G, D9D16G), Rock 5T (DV4032), Banana Pi M7 (ARV11X).
- Merged but untested, one commit per board (user picks):
  - Rock 5 ITX (`board-rock-5-itx-emmc-hs400-200mhz.patch`, drops the upstream 150 MHz cap)
  - Sige7 (`board-armsom-sige7-emmc-hs400es.patch`; Sige7S is already HS400 ES via coolpi-4b)
  - NanoPi R6S/R6C (`board-nanopi-r6-emmc-hs400es.patch`, shared `rk3588s-nanopi.dtsi`)
  - NanoPi M6 and reComputer RK3588 (Armbian-only DTs, HS200 → HS400 ES; the reComputer is in production, can't test)
  - Patches were written on branch `armbian-rk3588-emmc-dts`.
- Not changed (user): r58x-4g / r58-4x4 (HS400 at tap 9, likely broken too), Core3588E, NanoPC-T6 150 MHz opt-in overlay.
- NanoPC-T6 LTS is production: hands off.
- iav's finding on PR 11777: with `clk-phase-mmc-hs400` on RK3576/RK3562, STRBIN is written without `DLL_TAP_VALUE_SEL`.
  - Only in the Armbian port: the phase branch skips the `rk3576-0013` / `rk3576-0014` branches. Mainline K36 isn't affected.
  - No impact today (every DT with the property is RK3588). Likely a no-op anyway; RK3576/RK3562 TRMs not checked.
  - Fix if ever wanted: one `tap_value_sel` bool shared by TXCLK and STRBIN, including the phase path.
  - User: won't fix in Armbian.
