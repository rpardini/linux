# RK3588 eMMC HS400: mainline TX DLL tap (blade3c, 2026-12-07)

Started from Shawn Lin's review of K12 v1 3/4 (`mmc-hs200-1_8v` redundant). Question: why HS200 on Blade 3, and
why does vendor 6.1 run HS400 fine when mainline doesn't. **Answer: mainline's RK3588 HS400 TX DLL tap (0xA) is
one tap past the working window; Rockchip moved vendor to 0x9 in March 2022 ("signal test results"), two months
before the mainline port, and the fix never went upstream.**

## Setup

- blade3c (Mixtile Blade 3, rootfs on NVMe; **U-Boot lives on the eMMC, no SPI NOR**: never write below 8 GiB,
  the restored eMMC has U-Boot + an Armbian `p1` up to ~2.85 GiB). eMMC SanDisk DA4128 116 GiB (manfid 0x45,
  02/2022), CARD_TYPE 0x57 (HS400), STROBE_SUPPORT 1.
- Kernels: edge 7.4.0-rc6 (Armbian rockchip64-7.4), vendor 6.1.172 (fork `nyanmisaka-rk-6.1-rkr7.2-fixes`
  13d072474436). extlinux labels `vendor`, `edge-hs200` (default now), `edge-hs400`, `edge-hs400-nocqe`;
  non-interactive (`prompt 0`, no top-level `menu`: noisy UART).
- Debug kernel: worktree `kernel-rk3588-emmc-hs400` (branch `emmc-hs400-debug` = v7.4-rc6 + Armbian rk3576-0013/0014
  + 2 DEBUG commits), exported as `armbian-build/userpatches/kernel/archive/rockchip64-7.4/zzz-local-zdebug-rk3588-emmc-*.patch`
  (uncommitted, local). Knobs (runtime, apply by unbind/bind `fe2e0000.mmc`): `sdhci_of_dwcmshc.dbg_rk3588_vendor_dll`,
  `dbg_hs400_{tx,cmd,strbin}_tap`, `dbg_tap_value_sel`, `dbg_dll_cmd_out`; `cqhci.dbg_ctl_clear_before_doorbell`,
  `cqhci.dbg_hw_reset_after_recovery`. Logs `dbg: clk ... rxclk txclk cmdout strbin` per DLL setup.
- Scripts: [`rk3588-emmc-hs400/`](rk3588-emmc-hs400/) (`blade3c-hs400.sh` read/write tests at 8 GiB with a 3 GiB
  before/after hash, `blade3c-knobs.sh` set knobs + rebind + 4 MiB write, `dllregs.sh` devmem dump of the DLL regs).

## Results

| Kernel / config | HS400 ES reads | HS400 ES writes |
|---|---|---|
| mainline edge (TX 0xA), CQE on | OK, 3x4 GiB identical, 179 MB/s | first write fails: CQE recovery loop ("Failed to halt", spurious TCN + WARNING), I/O errors |
| mainline edge, CQE off (DT) | OK, 238 MB/s | first write fails: `SDHCI_INT_DATA_CRC` (IRQ 0x00208000), -84, 0 bytes |
| mainline edge HS200 (control) | OK | 6x2 GiB OK |
| vendor 6.1 (TX 9, 200 MHz real) | OK, 193 MB/s | ~14 GB OK, one CQE recovery that recovered, 252 MB/s |
| mainline + vendor DLL values | | 2x2 GiB + 2 GiB OK, 0 recoveries, 239 MB/s |

Write data CRC error = the card's CRC status token says it received bad data: host TX timing.

Bisect (vendor DLL set, one field changed; 4 MiB + 256 MiB write/read-back each):
- TX tap **0..9 OK, 10..12 fail**, with and without `TAP_VALUE_SEL`. Mainline's 0xA is the first failing tap.
- `TAP_VALUE_SEL` off, CMDOUT DLL off, CMD tap 10: all still OK with TX 9. Only the TX tap matters here.
- With TX 10, vendor's CQE handling (CTL clear before doorbell, eMMC hw reset after recovery) doesn't help:
  every write fails anyway. The CQE differences only matter for sporadic errors.

DLL registers in HS400 ES (devmem / dbg print):

| | vendor 6.1 | mainline |
|---|---|---|
| RXCLK 0x804 | 0x8A005400 (ORI_GATE, TAP_VALUE_SEL 0x54) | 0x08000000 |
| TXCLK 0x808 | 0x2B005409 (tap 9) | 0x2900000A (tap 10) |
| STRBIN 0x80c | 0x0B005404 | 0x09000004 |
| CMDOUT 0x810 | 0x5B005408 (BOTH_CLK_EDGE, SRC_CLK_NEG) | 0x39000008 (EN_SRC_CLK_NEG, SRC_CLK_NEG) |
| DLL lock | 0x2A..0x26 | 0x2A..0x2B |

Clock: vendor real 200 MHz, mainline 187.5 MHz (`actual clock`), same 200 MHz request.

## History of the TX tap (vendor rk-6.1 tree)

- c15a5d1c916da 2021-07-29 Yifeng Zhao "support for rk3588": `DLL_TXCLK_TAPNUM_90_DEGREES 0x8`
- bed242ece6e08 2021-12-07 Yifeng Zhao "fix some config for rk3588": 0xA
- ed08d01ec6a94 2022-03-15 Yifeng Zhao "configure the TX DLL TAP value for HS400": **0x9**, "According to the signal
  test results, it is recommended to configure the value of TX DLL TAP as 0x9 for HS400."
- mainline c6f361cba51c 2022-05-04 "add support for rk3588" ("[port from vendor BSP]", via Sebastian Reichel): **0xA**
- vendor 69325a369b8ea 2022-11-22 (rk3528): per-SoC `hs400_tx_tap`, rk3588 = 9 (rk3568 8, rk3528 4)

Mainline today: revision-1 SoCs in HS400 force `DLL_TXCLK_TAPNUM_90_DEGREES` (0xA) and ignore `rockchip,txclk-tapnum`.
RK3576 is also revision 1; vendor uses 7 there (Armbian `rk3576-0013`, "fix eMMC HS400 timeouts").

## Other vendor-only differences (not the cause here)

- CQE: `cqhci_writel(0, CQHCI_CTL)` before the doorbell (rockchip-linux 4b7ea0500a1a); mainline instead has
  7e355997ddea (Shawn, 2026-09) `CQHCI_SW_ERR_HALT_REQ_DISABLE`, "reserved, no-op on older SoCs" (RK3588?).
- CQE: `mmc_hw_reset()` after recovery (vendor 4d970531648b, Yifeng, 2024-11).
- DLL: `TAP_VALUE_SEL` + 2x lock value on all lines, RXCLK ORI_GATE, CMDOUT BOTH_CLK_EDGE; ddr50 strbin delay 16 vs 0x16.

## Open

- Fix for upstream (ask Shawn): `Fixes: c6f361cba51c`, RK3588 HS400 TX tap 0x9 per ed08d01ec6a94, or per-SoC
  value / honour `rockchip,txclk-tapnum` in HS400. 9 is the *last* good tap on this board: ask about margin
  (window 0..9 here, 0 still passes).
- Is RK3588 "newer silicon" for CQHCI_CTL[1]? If not, mainline has neither the doorbell workaround nor the bit.
- Other boards: rock-5b (Armbian `rk3588-1010-...Slow-down-emmc-to-hs200`), Rock 5 ITX (b36402e4a077), NanoPC-T6
  A3A444 reports may be the same tap issue.
- Not tested: HS400 without enhanced strobe; long soak at TX 9 and at a centred tap.

## K36: the fix (2026-12-07)

- `b4/rk3588-emmc-hs400-txtap` (worktree `kernel-rk3588-emmc-hs400-txtap`, base v7.4-rc6, driver identical on
  torvalds master), 2 patches + cover; `b4 prep --check` clean, auto-to-cc: Ulf, Adrian, Heiko, Yifeng, Sebastian,
  linux-mmc/arm/rockchip. Shawn Lin not picked up automatically.
  1. "mmc: sdhci-of-dwcmshc: Fix RK3588 HS400 TX DLL tap": per-SoC `hs400_txclk_tapnum` in `rockchip_pltfm_data`,
     RK3588 0x9, RK3576 0xA (unchanged). Fixes c6f361cba51c, Cc stable.
  2. "mmc: sdhci-of-dwcmshc: Honour rockchip,txclk-tapnum in HS400": DT value wins in HS400 when present (no
     in-tree users of the property; binding text unchanged).
- Board test (Armbian edge port on top of rk3576-0013/0014: `userpatches/.../zzz-local-k36-rk3588-emmc-hs400-txtap-test.patch`,
  branch `k36-armbian-test` in the debug worktree): regs = mainline except TXCLK 0x29000009. Read 3x4 GiB identical
  244 MB/s; writes 5 passes + 2 (14 GiB) at 239 MB/s, 0 CQE recoveries / I/O / CRC errors. DT override:
  `[0a]` → TXCLK 0x2900000A, writes fail (24 recoveries); `[05]` → 0x29000005, 2 passes OK 231 MB/s.
- blade3c labels `edge-hs400-tap0a`, `edge-hs400-tap05` added; default back to `edge-hs200` (a stock edge kernel
  would bring back 0xA). The debug patches moved from userpatches to [`rk3588-emmc-hs400/debug-patches/`](rk3588-emmc-hs400/debug-patches/).

## K36 clean re-test + follow-ups (2026-12-07, later)

- K36 cover: Shawn Lin added as To (user). No binding patch: the text says nothing about HS200 (user rule).
- armbian-build: debug + test userpatches removed; only `userpatches/kernel/archive/rockchip64-7.4/zzz-local-k36-rk3588-emmc-hs400-txtap.patch`
  (= branch `k36-armbian-test`, K36 port onto rk3576-0013/0014, uncommitted) for the board kernel (user chose this over pure v7.4-rc6 + K36).
- Clean edge build P79f7 on blade3c: stock DTB without `mmc-hs200-1_8v` → "new HS200 MMC card" (Shawn's point confirmed).
  HS400 ES DTB: TXCLK 0x29000009; read 3x4 GiB identical 235 MB/s; writes 2+1, 3+1, 5+1 passes of 2 GiB (26 GiB) all OK
  ~238 MB/s, **1 CQE recovery** (at 174 s, first pass, recovered silently, no I/O error) and none in the last 12 GiB
  (cqhci "error IRQ" dyndbg on: nothing logged). Vendor had 1 in ~14 GB too. Margin question for Shawn stands (9 is the
  last good tap here; 5 also clean over 4 GiB).
- blade3c: extlinux labels `vendor`, `edge-hs200` (default), `edge-hs400`; the dtb package wiped the extra test DTBs.

## Armbian commits (2026-12-07, user: now, lore link to follow)

- armbian-build `extensions` (local, not pushed):
  - "rockchip64-7.4: sdhci-of-dwcmshc: fix RK3588 HS400 eMMC writes (TX DLL tap 0x9)": `patch/kernel/archive/rockchip64-7.4/rk3588-0020-mmc-dwcmshc-hs400-txtap.patch`
    (user's name), 2 patches = K36 1/2 + 2/2 ported onto rk3576-0013/0014 (branch `k36-armbian-port` in the debug worktree,
    tree == tested `k36-armbian-test`). No SoB in the file yet: regenerate from K36 after the user's SoB, and add the lore link
    to the commit bullets after sending. Patcher flags it `needs_rebase` (cosmetic).
  - "rockchip64-7.4: mixtile-blade3: eMMC: HS400 with enhanced strobe" (`mmc-hs400-1_8v` + `mmc-hs400-enhanced-strobe`).
  - Earlier: "... eMMC: drop redundant mmc-hs200-1_8v" (K12 v2 sync).
- Userpatches: none left for eMMC.
- Build from the committed state (no userpatches) on blade3c: stock DTB → "new HS400 Enhanced strobe", TXCLK 0x29000009,
  read 242 MB/s, 2 write passes + 1 OK 236 MB/s, 0 recoveries. extlinux now `vendor` + `edge` (stock DT, default).
