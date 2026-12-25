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

## Research (2026-12-07, evening): lore, TRM, K12 replies, board survey

### K12 v1 3/4 thread (lore, `20-lore.sh all K12`)

- User replied to Shawn (16:42): found the 0xA → 0x9 vendor change, asked whether to send a separate mmc series (0x9
  default + DT override), Cc Sebastian. **Shawn has not answered yet.**
- Heiko (17:01): the hard part is not bleeding controller internals into DT. Like the gmac `tx_delay`/`rx_delay`
  values (which get flak), a "tap" is a delay element number with no unit. A DT value needs a unit the driver converts;
  "random settings of 0xa or 0x9 in the DT won't fly".
- Heiko (17:24, after reading the code): 0xa is `DLL_TXCLK_TAPNUM_90_DEGREES`, so the unit may be degrees, "though
  finding the degree -> register value might get interesting - i.e. what number of degrees is each value-step".
- Impact on K36: 1/2 (per-SoC default, no DT) is unaffected. **2/2 (honour `rockchip,txclk-tapnum` in HS400) goes
  against Heiko's point.** The property exists already (binding: "Specify the number of delay for tx sampling", uint8,
  no unit, no in-tree DT users), but 2/2 extends its reach.

### RK3588 TRM (`reference-material/Rockchip RK3588 TRM V1.0 Part2.pdf`, PDF page = printed footer page)

Checked by hand with `pdftotext -layout -f N -l N`:
- **p.697**, Chapter 4 eMMC, `EMMC_DLL_TXCLK` (0x0808, the table starts at the bottom of p.696):
  - bit 24 `TX_TAP_NUM_SEL`: "1'b0: Tap number is 8 / 1'b1: Tap number comes from software (TX_TAP_NUM)".
  - [15:8] `TX_TAP_VALUE`: "Tap value for transmit clock. It denotes delay element number for transmit clock cycle."
  - **[4:0] `TX_TAP_NUM`: "Every clock is divided into 32 taps equably. The selected tap number is TX_TAP_NUM+1."**
  - The same sentence appears for RXCLK (p.696), STRBIN (p.698) and CMDOUT (p.699).
- **p.699**, `EMMC_DLL_STATUS0` (0x0840) [7:0] `DLL_LOCK_VALUE`: "Delay line lock value for half card clock cycle. It
  denotes the delay element number needed for delay line locked." `EMMC_DLL_STATUS1` (0x0844) is read-only and holds
  the delay element counts in use: [7:0] TXCLK, [15:8] RXCLK, [23:16] STRBIN.
- **p.700**, §4.6.1 Clock Adjustment:
  - "tap value equals to (DLL_LOCK_VALUE*2)%256" (when `XX_TAP_VALUE_SEL`=0)
  - "delay element number equals to tap value* tap number"
  - "The delay time of every element is in the range of 36ps~68ps".
  - (p.635 has the same 36-68 ps sentence, but that's §3.6.7 of the SD/MMC chapter, a different controller.)

Calculation (an interpretation: the TRM gives no "N degrees" figure):
- Tap value = LOCK·2 = delay elements in one full cycle. On blade3c LOCK = 0x2A = 42 → 84 elements. At 187.5 MHz
  (5.33 ns) that's ~63 ps per element, inside the 36-68 ps range, so "full cycle" checks out.
- 32 taps per cycle → one tap = 84/32 ≈ 2.6 elements ≈ 167 ps = 360°/32 = **11.25°**.
- The §4.6.1 formula "tap value * tap number" can't be literal: 84·10 = 840 elements, more than the 8-bit
  `*_DELAY_NUM` field and ~10 cycles. It must mean tap value·tap number/32.
- Off-by-one: is "tap number N+1" a delay of (N+1)/32 or N/32 of a cycle? **Settled on the board (below): N/32.**

**Measured 2026-12-07** (blade3c, Armbian edge 7.4.0-rc6 + K36 port, HS400 ES, actual 187.5 MHz, `dllregs.sh`):
- STATUS0 0x0016012B: LOCK=1, LOCK_VALUE 0x2B = 43 → tap value 86; CMDOUT delay [23:16] 0x16 = 22.
- STATUS1 0x000B0118: TXCLK [7:0] 0x18 = 24, RXCLK [15:8] 0x01, STRBIN [23:16] 0x0B = 11.

| line | field N | 86·N/32 | 86·(N+1)/32 | HW reports |
|---|---|---|---|---|
| TXCLK | 0x9 | 24.2 | 26.9 | **24** |
| CMDOUT | 0x8 | 21.5 | 24.2 | **22** |
| STRBIN | 0x4 | 10.75 | 13.4 | **11** |

All three match N/32 (rounded to nearest), none match (N+1)/32. So **delay = N/32 of the card clock cycle, one step
= 11.25°**, and "tap number N+1" just counts taps from 1 (tap 1 = zero delay). One element ≈ 2.667 ns / 43 ≈ 62 ps.

| field | phase | delay at 200 MHz |
|---|---|---|
| TX 0x7 (U-Boot RK3576, vendor RK3576) | 78.75° | 1.09 ns |
| TX 0x8 (U-Boot RK3568, HW default "Tap number is 8") | **90°** | 1.25 ns |
| TX 0x9 (vendor/U-Boot RK3588, K36) | 101.25° | 1.41 ns |
| TX 0xA (mainline `DLL_TXCLK_TAPNUM_90_DEGREES`) | **112.5°** | 1.56 ns |
| CMDOUT 0x8 (mainline `DLL_CMDOUT_TAPNUM_90_DEGREES`) | **90°** (name correct) | |
| STRBIN 0x4 (a28352cf2d2f) / old 0x8 | 45° / 90° | |

- Mainline's TX name is wrong: 0xA is 112.5°. Likely copied from the CMDOUT constant.
- blade3c TX window 0..9 = 0°..101.25° works, 0xA..0xC = 112.5°..135° fails, so 0x9 is at the edge (one 156 ps step).
- For Heiko: the TRM unit is 1/32 of the card clock cycle (11.25°); a degrees property maps as N = deg/11.25.
- `TAP_VALUE_SEL`: vendor writes 0x54 = 84, the same value the HW computes, so it's a no-op (matches the bisect).
- CMDOUT [30:29] `CMDOEN_SRC_SEL`: vendor 10 = both edges, mainline 01 = falling edge.
- No recommended HS400/HS200 values, no "90 degrees" text, no HS400 max frequency in the TRM.

### U-Boot mainline already uses 0x9 (since 2023)

- `drivers/mmc/rockchip_sdhci.c`: per-SoC `hs400_txclk_tapnum`: **rk3588 0x9** (Jonas, a3cab289f6f, 2023-04, "based
  on the mainline linux and vendor kernel driver"), rk3568 0x8 (Jonas, 5c053f3adc6, 2024-02, "Fix HS400 mode write
  on RK3568": writes errored), rk3576 **0x7** (Heiko, 0384ee988d4, 2025-04, "taken from the vendor-u-boot"),
  rk3528 0x6.
- So Linux is the odd one out on RK3588 (0xA) **and on RK3576** (0xA; U-Boot and vendor use 7, Armbian `rk3576-0013`
  "fix eMMC HS400 timeouts"). Worth a RK3576 0x7 patch too (needs a RK3576 board: reComputer K11?).
- Jonas, 2023-11-23, "eMMC errors on RK3588 (rock5b)" (u-boot list): "rk3568: change txclk tapnum to fix write at hs400
  speed / rk3588: drop hs400 mode to fix write". This is the same write-side symptom in U-Boot.

### Other lore reports (lei results in `lore/research/hs400-*.mbx`, `emmc-rk3588-crc.mbx`)

| When | Board | Symptom | Fix taken | Fits TX tap? |
|---|---|---|---|---|
| 2023-12 | Rock 5B (Armbian, amazingfate 02ef17a3a0) | unstable eMMC | Armbian `max-frequency` 150 MHz (`rk3588-1010-…Slow-down-emmc-to-hs200`, still HS400) | likely |
| 2025-02 | Rock 5 ITX (b36402e4a077, Jianfeng Liu) | "heavy write there will be I/O Error", fio randwrite | mainline 150 MHz | **yes: writes** |
| 2025-10 | NanoPC-T6, Foresee A3A444 (Tianling Shen) | I/O errors, corruption in HS400 | Shawn's a28352cf2d2f STRBIN 0x8 → 0x4 ("not stable after massive test"), fixed it per 50x dd; DT downgrade dropped | read side (strobe) |
| 2025-11 | Cherry Tiger (Quentin, baa18d577cd4, Cc stable) | random eMMC errors on some units; a28352cf2d2f "made things worse"; HW: long traces, marginal SI; 150 MHz also worked | HS400 removed (kernel + U-Boot defconfig, Kever R-b) | possibly (margin) |
| 2025-11 | Rock 5B (Anand Moon) | ENH_STROBE bit patch, NAK by Shawn (HS400ES works since c6f361cba51c) | - | - |
| 2026-05 | barebox HS400(ES) for rk3568/rk3588 (Sascha Hauer), tested on Rock 5T | - | - | check its TX tap |

- Dragan (2025-11-01) wanted Rock 5 ITX tested at 200 MHz HS400 after a28352cf2d2f, to revert b36402e4a077. No
  follow-up on lore.
- The 150 MHz "fixes" fit a TX phase problem. The tap stays at 123.75° (the DLL scales to the cycle), but the
  cycle and the card's setup/hold slack grow in ns, so a late launch can fall back inside the window.

### Mainline RK3588 boards without HS400 (torvalds master 693c2e04e3f1)

Of 41 RK3588/RK3588S DTs with an enabled `&sdhci`:
- **HS200 only:**
  - `rk3588-tiger.dtsi`: justified (Quentin: SI / long traces, field reports).
  - `rk3588-armsom-sige7.dts`: `mmc-hs200-1_8v` since the board was added (81c828a67c78, Jianfeng Liu 2024-04), no
    reason given.
  - `rk3588s-nanopi.dtsi` (R6S/R6C/M6): `mmc-hs200-1_8v` since R6S (f1b11f43b3e9, 2023-12), no reason given.
    FriendlyELEC's vendor `rk3588-nanopi6-common.dtsi` runs HS400 + ES on all of them.
- **HS400 capped at 150 MHz:**
  - `rk3588-rock-5-itx.dts`: write I/O errors.
  - `rk3588-quartzpro64.dts`: since the board was added (8152d3d070a9, 2023), no reason given.
  - `rk3588-firefly-icore-3588q.dtsi` (MNT Reform): since added (5324af2d029d), no reason given.
- Orange Pi 5 Pro / 5B only set `status`; they inherit HS400 ES from `rk3588s-orangepi-5.dtsi`.
- Everyone else: HS400 + ES, max 200 MHz (from `rk3588-base.dtsi`).

### Armbian (rockchip64-7.4)

- Removes speed: `rk3588-1010-arm64-dts-rock-5b-Slow-down-emmc-to-hs200.patch` (150 MHz on Rock 5B/5B+/5T, 2023-12).
- Armbian-only DTs at HS200: `rk3588-mekotronics-r58x-pro` (K30, ours; Armbian said HS400 "causes immediate
  trouble"), `rk3588-mixtile-core3588e` (evtest-hash), `rk3588-recomputer-devkit` (ours), `rk3588s-nanopi-m6`.
- HS400 at 200 MHz: blade3 (now, with K36), blueberry ×2, cyber-aib, easepi-r2, hinlink-h88k, youyeetoo-r1.
- Adds speed: blade3 (our K36 Armbian commits) only.

### Candidates to test K36 on (more Tested-by, stronger case)

- Meko R58X-Pro (K30): "immediate trouble" sounds like the TX tap.
- reComputer RK3588 devkit (ours, HS200).
- Rock 5B / Rock 5 ITX if available: would justify reverting the 150 MHz caps.
- NanoPC-T6 LTS: **hands off** (production).

## Prior art: clock phase in DT (Amlogic, generic mmc, 2026-12-07)

lei results in `lore/research/aml-*.mbx`, `clk-phase-generic.mbx`.

### Generic mmc binding already has degrees (answer to Heiko's unit question)

- `mmc-controller-common.yaml`: `clk-phase-{legacy,sd-hs,mmc-hs,mmc-ddr52,mmc-hs200,mmc-hs400,uhs-*}` = uint32 pair
  `<in out>`, 0-359, "Set the clock (phase) delays ... in pair of degrees" (pattern last touched by Neil
  Armstrong, 3aee3eec6d2a1). Parser: `mmc_of_parse_clk_phase()` (core/host.c) → `struct mmc_clk_phase_map`
  (`in_deg`/`out_deg` per timing).
- Users:
  - `sdhci-of-aspeed` (`aspeed_sdhci_phase_to_tap()`, many IBM BMC DTs).
  - `sdhci-of-arasan`: Xilinx ZynqMP/Versal convert with `tap_delay = (degrees * tap_max) / 360`, the same shape
    we'd need (tap = deg·32/360).
  - `dw_mmc` (SoCFPGA): **Shawn Lin** converted it to `phase_map` himself (3f1628baa51e, 2026-03), and a
    follow-up fix was on the list 2026-11 ("Read clk-phase DT settings earlier", Ulf, Shawn).
- So a K36 2/2 rewrite could drop `rockchip,txclk-tapnum` in HS400 and use `clk-phase-mmc-hs400 = <in out>`:
  out → TXCLK tap = round(out·32/360), maybe in → STRBIN. No new binding: the property is generic, and
  `snps,dwcmshc-sdhci.yaml` already pulls in mmc-controller-common.
- Rockchip precedent in degrees: dw_mmc `rockchip,default-sample-phase` (0-360).

### Amlogic meson-gx: per-board phase in DT got NAKed (twice)

- 2022-11, Vyacheslav Bocharov (JetHome), `amlogic,mmc-phases` = 3 register codes for core/tx/rx (0..3 = 0/90/180/270),
  AXG core 270 (JetHub J100/J110):
  - Martin Blumenstingl: no register values in bindings, use human-readable degrees; if it's per-SoC, put it in
    `struct meson_mmc_data`, not DT.
  - Krzysztof: convert the binding to schema first.
  - **Jerome Brunet: NAK the idea.** "Trying to solve the instabilities of this IP/driver by tweaking the phase has
    proven to be dead-end": per eMMC vendor, multi-sourcing, SDIO modules, SD cards → "Make one DT per PCB/eMMC
    chip combination? It is wrong and does not scale." The setting is about the mode, not the board. Amlogic HW
    designers said keep core/TX 180° apart, leave RX alone. "Blindly poking these value until you get something
    stablish for 1 particular use case is a recipe for disaster."
  - Never merged. Armbian/HAOS carry core-270 patches (Neil's).
- 2019-04, Jerome, "mmc: meson-gx: disable HS400": never reliable on Amlogic. Resampling granularity collapses at
  HS400; data strobe should handle RX.
- 2023-09, Jerome (U-Boot RFT): core 270 only during identification, then 180. Mixed results on reboot.
- 2026-10, Christian Kövér-Draxl, `amlogic,core-phase-degrees` (S905W2 SD CRC at 50 MHz at 180°, 270° OK as vendor):
  Krzysztof: **"Is this the same as clk-phase- properties from mmc schema?"** No follow-up on lore yet.

Links:
- 2022 `amlogic,mmc-phases`: [cover](https://lore.kernel.org/all/20221110150035.2824580-1-adeep@lexina.in/),
  [Jerome NAK](https://lore.kernel.org/all/1jk03y37vs.fsf@starbuckisacylon.baylibre.com/),
  [Vyacheslav reply](https://lore.kernel.org/all/c31cc8a3-8adc-3e93-f6fe-73cd7482429d@lexina.in/),
  [Jerome 2nd](https://lore.kernel.org/all/1j7czj2s8r.fsf@starbuckisacylon.baylibre.com/),
  [Martin 1/4 per-SoC data](https://lore.kernel.org/all/CAFBinCAQb1BXUp_Tou-UoS5AHFFE76cwv6mynoDUZp0ySwPeeQ@mail.gmail.com/),
  [Martin 2/4 degrees](https://lore.kernel.org/all/CAFBinCA1a_ZaG0Pb7z=oBgrvfYJ4oJ_uJ3SY-ddjAmzCSbGmVw@mail.gmail.com/),
  [Krzysztof 4/4](https://lore.kernel.org/all/a7ee14ae-3bbb-bc8a-a118-9721336d72ff@kernel.org/)
- 2019 disable HS400: [Jerome](https://lore.kernel.org/all/936229765eac2bcdacf9a53925bb17c38ea18e3a.camel@baylibre.com/)
- 2023 U-Boot core 270 during identification: [RFT](https://lore.kernel.org/all/20230915160130.352099-3-jbrunet@baylibre.com/)
- 2026 `amlogic,core-phase-degrees`: [cover](https://lore.kernel.org/all/20261025192059.208792-1-christian.koever-draxl@student.uibk.ac.at/),
  [Krzysztof](https://lore.kernel.org/all/20261030-sarcastic-sophisticated-tortoise-a7a8ea@quoll/)

### Takeaways for K36

- 1/2 (per-SoC default 0x9, like U-Boot's per-SoC table, like Martin's `meson_mmc_data` advice) fits what
  maintainers accept. A plain board→value fudge is what Jerome NAKed.
- 2/2 as-is (raw tap in a Rockchip property) hits Heiko's and Martin's objection. If an override is wanted, use the
  generic `clk-phase-mmc-hs400` in degrees (what Krzysztof would ask). It still meets Jerome's "per eMMC chip"
  objection, so keep it as a separate optional patch, or drop it. **Recommend: send 1/2 alone (+ rename), offer
  clk-phase-mmc-hs400 as a follow-up if Tiger/ITX-like boards need it.**

## K36 reworked (2026-12-08): 3 patches, clk-phase-mmc-hs400

User decisions: 0x9 default for all RK3588 (Fixes/stable), the rename in a separate cleanup patch, old 2/2
(`rockchip,txclk-tapnum` in HS400) replaced by the generic `clk-phase-mmc-hs400` with in + out, RK3576 left
alone (mentioned in the cover).

- Backup of the old 2-patch layout: `backup/b4-rk3588-emmc-hs400-txtap-pre-degrees-20261207` (d61a81aacda6).
- `b4/rk3588-emmc-hs400-txtap` (v7.4-rc6 + cover + 3):
  1. "Fix RK3588 HS400 TX DLL tap": code unchanged; message adds U-Boot 0x9 and 112.5 vs 101.25 degrees.
     Has the user's SoB (re-check the reworded message).
  2. "Rename the RK3576 HS400 TX DLL tap": `DLL_TXCLK_TAPNUM_90_DEGREES` → `DLL_TXCLK_TAPNUM_RK3576_HS400` (0xA),
     comment on the tap unit (N/32 of a cycle); TRM quote + STATUS1 numbers in the message. No functional change.
  3. "Support clk-phase-mmc-hs400 on Rockchip": `mmc_of_parse_clk_phase()` in `dwcmshc_rk35xx_init()`; in HS400,
     in → STRBIN tap, out → TXCLK tap, `DIV_ROUND_CLOSEST(deg*32, 360) % 32` (360 wraps to 0; all 32 taps reachable
     from integer degrees, max error 5.6°; 101/102 → 0x9). All revisions (also RK3568, untested). No binding patch:
     `snps,dwcmshc-sdhci.yaml` → mmc-controller.yaml → mmc-controller-common.yaml already allows it.
- Cover: 3 patches explained, RK3576 0xA vs vendor/U-Boot 0x7 note, Heiko link [2]; **test list has a TODO line
  for the clk-phase board test**.
- Checks: W=1 build of sdhci-of-dwcmshc.o clean (O=.build, defconfig); `b4 prep --check` 0/0; checkpatch --strict
  clean except missing SoB on 2/3 and 3/3 (user).
- TODO before sending: board test 3/3 on blade3c (e.g. `clk-phase-mmc-hs400 = <45 101>` → STRBIN 4/TX 9 like the
  default, `<45 112>` → TX 10 must fail, maybe `<56 90>`), check with dllregs.sh; regenerate the Armbian
  `rk3588-0020-mmc-dwcmshc-hs400-txtap.patch` from the new branch; SoB on 2/3 and 3/3.

## K36 3-patch board test (2026-12-08, blade3c)

- User added SoB to all 3 (cover none). Backup of that state: `backup/b4-rk3588-emmc-hs400-txtap-3patch-sob-20261208`.
- Armbian port: branch `k36-armbian-port-v2` in the debug worktree (rk3576-0013/0014 base; 1/3 = old port resolution,
  2/3 context conflict with `needs_hs400_dll_calibration`, 3/3 strobe chain: clk-phase wins first via
  `strbin_from_phase`, TX phase block already after all per-SoC overrides). W=1 build clean.
  `rk3588-0020-mmc-dwcmshc-hs400-txtap.patch` regenerated (3 patches) and amended into the armbian-build commit
  "rockchip64-7.4: sdhci-of-dwcmshc: fix RK3588 HS400 eMMC writes (TX DLL tap 0x9)" (backup
  `backup/extensions-pre-k36-3patch-20261208`). Patcher applied all 3.
- blade3c: edge kernel P0bcb, DTB variants in `/boot/dtb-k36test/`, extlinux labels `k36-p45-101`, `k36-p56-90`,
  `k36-p45-112` (default back to `edge`; extlinux backup `.bak-20261208-pre-k36v2`). Script
  [`k36-boot-test.sh`](rk3588-emmc-hs400/k36-boot-test.sh).

| DT | TXCLK | STRBIN | STATUS1 (TX / STRBIN elements) | writes |
|---|---|---|---|---|
| stock (no property) | 0x29000009 | 0x09000004 | 24 / 11 | 2x2 GiB + 2 GiB OK, 239 MB/s |
| `<45 101>` | 0x29000009 | 0x09000004 | 24 / 11 | 2x2 GiB + 2 GiB OK, 240 MB/s |
| `<56 90>` | 0x29000008 | 0x09000005 | 22 / 13 | 2x2 GiB + 2 GiB OK, 239 MB/s |
| `<45 112>` | 0x2900000A | 0x09000004 | 27 / 11 | 4 MiB: I/O error, 33 CQE recoveries |

- STATUS1 again matches N/32 rounded (86·8/32 = 21.5 → 22, 86·5/32 = 13.4 → 13, 86·10/32 = 26.9 → 27).
- First 3 GiB of the eMMC unchanged after every write run (bootloader safe).
- Cover TODO line replaced with these results. Note: the cover says "v7.4-rc6", but all board tests ran on Armbian's
  edge 7.4-rc6 with the series ported (as before).

## Why the TX constant is called 90_DEGREES (2026-12-08)

Diagrams: [`rk3588-emmc-hs400/tx-tap-90-degrees.md`](rk3588-emmc-hs400/tx-tap-90-degrees.md). Vendor history: TX and
CMDOUT 90-degree constants were both born as 0x8 (c15a5d1c916da, 2021-07, correct), the TX *value* was retuned to
0xA (bed242ece6e08, 2021-12) and 0x9 (ed08d01ec6a94, 2022-03) without a rename, mainline ported the 0xA snapshot
(c6f361cba51c, 2022-05). So it's a stale name, not a "confusion with CMDOUT" (the Heiko draft's guess).

## Reply to Heiko: sent (2026-12-07 23:40, by the user)

- https://lore.kernel.org/all/7879086d-64e4-4369-b41d-b7666151cc4c@pardini.net/ (sent before the TX-name history was
  checked). Text as sent ≈ [`reply-heiko-k12-v1-3of4-tap-degrees.txt`](rk3588-emmc-hs400/reply-heiko-k12-v1-3of4-tap-degrees.txt)
  (last committed state; the user may have edited further before sending).
- Its "(I guess!) ... confusion with DLL_CMDOUT_TAPNUM_90_DEGREES" is wrong: the name is stale (TX was 0x8 = 90 degrees
  at birth, 2021-07; retuned to 0xA/0x9 without a rename). See [`tx-tap-90-degrees.md`](rk3588-emmc-hs400/tx-tap-90-degrees.md).
  Correct it in the K36 cover letter or a follow-up mail. No replies as of 2026-12-08.

## K36 simplified to a single patch (2026-12-08, user)

- Backup of the 3-patch state: `backup/b4-rk3588-emmc-hs400-txtap-pre-single-20261208`.
- Now cover + 1: "Fix RK3588 HS400 TX DLL tap" = old 1/3 + 2/3 squashed: per-SoC `hs400_txclk_tapnum`,
  RK3588 `DLL_TXCLK_TAPNUM_RK3588_HS400` 0x9, RK3576 `DLL_TXCLK_TAPNUM_RK3576_HS400` 0xA (unchanged), one-line
  tap-unit comment. Fixes c6f361cba51c, Cc stable. **No DT knob** (clk-phase-mmc-hs400 dropped, user).
- Cover: vendor history with GitHub links (0x8 → 0xA → 0x9, then per-SoC), mainline took the 0xA snapshot, TRM +
  STATUS1 tap math, tests, one link to the Blade 3 review. No U-Boot/RK3576/clk-phase/[3]-correction text (user).
- W=1 build clean, `b4 prep --check` clean; needs the user's SoB (removed by the rewrite).
- User SoB added (K36 2604a05b1f9b). Armbian: branch `k36-armbian-port-v3` in the debug worktree (1 patch on rk3576-0013/0014 base, W=1 clean); `rk3588-0020-mmc-dwcmshc-hs400-txtap.patch` regenerated and amended into the armbian-build commit (backup `backup/extensions-pre-k36-single-20261208`). Not re-tested on the board (same TX 0x9 as tested). Lore link still to add after sending.

## Meko R58X-Pro: 0x9 is NOT enough (2026-12-08)

- Meko eMMC: Samsung CJTD4R 58.2 GiB (manfid 0x15, 09/2022), CARD_TYPE 0x57, STROBE_SUPPORT 1. U-Boot on the eMMC
  (RKNS @64, FIT @16384); first 16 MiB backed up: `/opt/linuxdev/runs/meko-emmc-first16M-20261208.img` + Meko
  `/root/` (sha256 58b47eb5…). The old Armbian 7.3.5 install on mmcblk0p1 was **sacrificed** (user) for raw writes at 8 GiB.
- Armbian: Meko DT HS200 → HS400 + ES in the armbian-build **working tree only** (uncommitted, pending the tap decision).
- K36 single-patch kernel (TX 0x9) on the Meko: reads fine (308 MB/s), first writes (ext4 mount/journal) → CQE
  recovery loop, "Failed to halt", spurious TCN, write I/O errors. First attempt ended in an **SError panic** in
  `cqhci_request` (serial log from the user, not kept; trace: SError in `cqhci_request` via `mmc_cqe_start_req`), i.e. the same bad-TX
  failure, escalated.
- blade3c: K36 single-patch kernel passes (4×2 GiB raw + 3×4 GiB reads + 8×512 MiB file-based on its 2.8 GiB ext4).
- Debug kernel: branch `k36-meko-debug` (debug worktree) = `k36-armbian-port-v3` + old DEBUG knobs + mainline-path
  `dbg_hs400_{tx,cmd,strbin}_tap` overrides; Armbian userpatches `zzz-local-zdebug-k36-meko-{1,2,3}-*.patch`
  (uncommitted, local; build Pea48). Both boards run it now. `blade3c-knobs.sh` works for the Meko with `B=root@192.168.66.175`.

TX tap windows (mainline DLL path, 4 MiB O_DIRECT write at 8 GiB per value, 187.5 MHz actual):

| TX | 0x1C | 0x1D-0x1F | 0x0-0x7 | 0x8 | 0x9 | 0xA |
|---|---|---|---|---|---|---|
| blade3c (SanDisk DA4128) | | fail at 0x1F (2 recoveries) | OK | OK | OK | fail |
| Meko (Samsung CJTD4R) | fail | OK | OK | fail | fail | fail |

- Meko with the vendor DLL set (`dbg_rk3588_vendor_dll=1`, TX 9, TAP_VALUE_SEL, CMDOUT both edges): fails too.
- Common window 0x0-0x7; 0x4 = 45°: blade3c margin 4 below/5 above, Meko 7 below/3 above.
- Soak TX 0x4, both boards in parallel: 3×2 GiB + 2 GiB raw at 8 GiB, read back OK, 0 recoveries, 0 I/O errors,
  first 3 GiB unchanged; Meko 200 MB/s, blade3c 238 MB/s.
- Open: K36 default 0x9 → 0x4? (needs a rationale beyond vendor/U-Boot 0x9); more boards; 0x3 soak.

## K36 = 0x9 + clk-phase knob (2026-12-08, user decision)

- User: keep 0x9 as the default; boards need a knob → old `clk-phase-mmc-hs400` patch back as K36 2/2. **No RK3576 patch**
  (no board; vendor/U-Boot/Armbian rk3576-0013 use TX 7, CMDOUT 7 both edges, STRBIN 5). Clock: both kernels run
  `cclk_emmc` at 198 MHz (gpll 1188/6); mainline's "actual clock 187.5" is sdhci_calc_clk fiction, not a real difference.
- K36 branch (backup `backup/b4-rk3588-emmc-hs400-txtap-pre-knob-20261208`): cover + 1/2 (0x9 + rename) + 2/2
  clk-phase (message: board dependence = traces/edges/eMMC setup-hold, both windows). User SoB on both. Cover: per-board
  tests incl. Meko `<45 22>` result. `b4 prep --check` clean. **Ready for the user to send.**
- Armbian: port branch `k36-armbian-port-v4` (debug worktree); `rk3588-0020` = 2 patches; commits on `extensions`
  (backup `backup/extensions-pre-k36-knob-20261208`): K36 commit amended (knob bullet) + new "mekotronics-r58x-pro: eMMC:
  HS400 with enhanced strobe" (`clk-phase-mmc-hs400 = <45 22>`). K30 itself unchanged (user).
- Final test (build P1c3f, no debug patches, stock packaged DTBs): Meko TXCLK 0x29000002 (STATUS1 TX 5 elements),
  blade3c 0x29000009; both 3×2 GiB + 2 GiB raw writes + 3×4 GiB reads OK, 0 recoveries/I/O errors, loader area unchanged.
  Meko 200/306 MB/s, blade3c 240/234 MB/s.
- Meko boots `fdtfile=rockchip/rk3588-mekotronics-r58x-pro.dtb` (packaged, HS400 + <45 22>); test DTBs wiped by the dtb package.

## K36 final wording (2026-12-08, ready to send)

- Patch 1: "On some RK3588 boards, eMMC writes fail in HS400 mode, while reads work" (no "data CRC": the Meko shows
  CQE errors); HS200/vendor-kernel sentence scoped to the Blade 3. Patch 2: default stated as `<45 101>` (= STRBIN 0x4,
  TX 0x9). Backup before rewording: `backup/b4-rk3588-emmc-hs400-txtap-pre-wording-20261208`.
- Cover (last edited by the user): patch 1/2 paragraphs, vendor history [1]-[4], short TRM paragraph ("so 0x8 is 90 degrees,
  the value the constant had when it got its name in [1]"), testing guide (worked before → check, else `<45 112>` = old
  0xA; didn't work before → check, else try other phases eg `<45 22>`), per-board tests, Blade 3 review link [5], RK3576
  note at the end (no board with eMMC). `b4 prep --check` clean, SoB on both patches.
- Armbian `rk3588-0020` = both patches with the final messages (in sync with K36).

## RK16: vendor 6.1 on the Meko (2026-12-08)

- Vendor DT `rk3588-blueberry-edge-v12-maizhuo-linux.dts` (Meko R58X-Pro only; `rk3588-blueberry-edge-v12.dtsi`) runs
  HS400 ES at 200 MHz (cclk 198 MHz; vendor `ios` "actual clock 200" is also just the request). Vendor DLL: TX 9,
  TAP_VALUE_SEL, CMDOUT both edges.
- Stock vendor 6.1.172 (fork 13d072474436): first 4 MiB write → CQE recovery loop, "Failed to halt", I/O errors. So
  vendor HS400 writes on the Meko were always broken (unnoticed: it boots from NVMe).
- RK16 = 2 commits on fork branch `nyanmisaka-rk-6.1-rkr7.2-fixes` (worktree `kernel-rk61-fixes`): driver port of
  K36 2/2 (parse `clk-phase-mmc-hs400`, HS400 overrides drv_data TX/STRBIN taps) + maizhuo DTS `&sdhci <45 22>`.
  Tested via temporary vendor userpatches (removed): TXCLK 0x2B005602, 3×2 GiB + 2 GiB raw writes, 3×4 GiB reads OK,
  0 errors, 191/314 MB/s.
- U-Boot (Armbian mainline v2026.10, `mekotronics-r58x-pro-rk3588_defconfig`): no MMC_HS200/HS400 support → plain HS
  52 MHz, so it works. U-Boot already uses 0x9 for RK3588 (`rockchip_sdhci.c`); no clk-phase support (zynq_sdhci
  parses its own). Skipped (user): small gain, env lives on eMMC boot0/boot1.
- Meko was switched back to edge (P1c3f, `<45 22>`, TX 0x2) after the vendor test; the vendor setup was: fdtfile = maizhuo dtb, overlays line commented; backup
  `armbianEnv.txt.bak-20261208-pre-vendor` = edge setup).

## Rock 5B (2026-12-08)

- Armbian 7.4 had `rk3588-1010-arm64-dts-rock-5b-Slow-down-emmc-to-hs200.patch` (amazingfate, 2023-12): despite the
  name it only added `max-frequency = <150000000>` to `rk3588-rock-5b-5bp-5t.dtsi` (5B/5B+/5T), HS400 ES stayed on.
  Upstream dtsi: HS400 + ES at 200 MHz. Vendor 6.1 `rk3588-rock-5b.dts`: HS400 + ES + HS200 at 200 MHz, tap 9.
- armbian-build `extensions`: commit "rock-5b: eMMC: HS400 at 200 MHz again (drop the 150 MHz cap)" deletes that patch,
  assuming 0x9 works (user). **Untested** (no Rock 5B here); commit asks Armbian testers, fallback clk-phase-mmc-hs400.
- The user sends Blade 3 + Meko + K36 + Rock 5B to Armbian as one PR.
- More boards (user picks, 2026-12-08, all **untested**, one armbian-build commit each): Rock 5 ITX (drop upstream
  150 MHz cap, `board-rock-5-itx-emmc-hs400-200mhz.patch`), Sige7 (`board-armsom-sige7-emmc-hs400es.patch`; Sige7S
  already HS400 ES via coolpi-4b), NanoPi R6S/R6C (`board-nanopi-r6-emmc-hs400es.patch`, shared rk3588s-nanopi.dtsi),
  NanoPi M6 and reComputer RK3588 (Armbian-only DTs, HS200 → HS400 ES; reComputer RK3588 is in production, can't test).
  Patches written on branch `armbian-rk3588-emmc-dts` (debug worktree); Armbian build applies all (board-* before
  rk3588-1220). Not changed (user): Meko siblings r58x-4g / r58-4x4 (HS400 at tap 9, likely broken too), Core3588E,
  NanoPC-T6 150 MHz opt-in overlay.

## eMMC datasheets: Meko vs Blade 3 (2026-12-08)

Question: does anything in the eMMC parts explain why the Meko needs a different HS400 TX phase? **No.**

- From the boards (read-only CID/EXT_CSD): both EXT_CSD_REV 8, DEVICE_TYPE 0x57, STROBE_SUPPORT 1, DRIVER_STRENGTH 0x1f,
  driver type B in use, 187.5 MHz. Only non-timing fields differ (power class, GENERIC_CMD6_TIME, CMDQ depth 16 vs 32).
- Parts (inferred from the CID name and capacity; no public CID→part mapping found):
  - Meko "CJTD4R" = Samsung **KLMCG4JETD-B041** (64 GB, 4 dies; not KLMBG2JETD = 32 GB). Family datasheet Rev 1.1
    (2016): https://e2e.ti.com/cfs-file/__key/communityserver-discussions-components-files/791/Samsung-eMMC_2D00_2611204514.pdf
  - Blade 3 "DA4128" = SanDisk **SDINBDA4-128G** (iNAND 7550). Only a product brief is public (no AC timing):
    https://static.chipdip.ru/lib/695/DOC028695520.pdf ; sibling iNAND 7232 datasheet:
    https://atta.szlcsc.com/upload/public/pdf/source/20210520/C2835347_CCDA7A666AE34FDBFF495A55B3C15234.pdf
- Samsung HS400 input timing = JEDEC: tISUddr/tIHddr 0.4/0.4 ns, slew ≥ 1.125 V/ns, tCKDCD ≤ 0.3 ns, CDEVICE ≤ 6 pF.
  No internal input delay or skew, no recommended host phase, no errata. SanDisk publishes nothing write-side for 7550.
  The 7232 sibling asks the board for ≤ ±1 mm CLK/DAT/CMD/DS length mismatch and 50 Ω traces.
- A few pF of difference would move timing by tens of ps, not ~330 ps (2 taps). Each card can sit anywhere in JEDEC's
  ±1 ns window, so the shift is most likely the card's (undocumented) internal delay plus the board's CLK vs DAT routing.
  The datasheets don't justify a per-chip value. They support "board + eMMC dependent", which is what K36 2/2 says.
- User (2026-12-08): that's the point. Per-board differences (traces) are what the DT knob is for. A per-eMMC-part
  value would be the nightmare Jerome Brunet NAKed for Amlogic. Use this when reviewers ask "why a DT property".

## Armbian PR 11777: iav on STRBIN TAP_VALUE_SEL (2026-12-09)

- iav (https://github.com/armbian/build/pull/11777): "With `clk-phase-mmc-hs400` on RK3576/RK3562, STRBIN is written
  without `DLL_TAP_VALUE_SEL` while TXCLK keeps it. Is that intended?"
- **Correct, and only in the Armbian port** (`k36-armbian-port-v4`, in `rk3588-0020`). The Armbian-only `rk3576-0013`
  (RK3576 calibration) and `rk3576-0014` (RK3562 `emmc_data`) set `TAP_VALUE_SEL | lock*2` on every DLL line. In the
  port, the `strbin_from_phase` branch comes first in the STRBIN if/else and skips them; on TXCLK the phase only changes
  the tap number, so the `TAP_VALUE_SEL` condition still applies.
- Mainline K36 has no `TAP_VALUE_SEL` / `emmc_data` code: not affected.
- Impact: none today (every `clk-phase-mmc-hs400` DT is RK3588, where neither line uses `TAP_VALUE_SEL`). Likely a no-op
  anyway (RK3588 TRM: with SEL=0 the HW uses `(LOCK*2)%256`, the value the driver writes), but RK3576/RK3562 TRMs were not checked.
- Fix if ever wanted: one `tap_value_sel` bool shared by TXCLK and STRBIN, including the phase path.
- **User: won't fix in Armbian.** The series is for upstream; Armbian only carries it for testing.

## Armbian PR 11777 merged, K36 rebased onto mmc/next (2026-12-25)

- [PR 11777](https://github.com/armbian/build/pull/11777) merged by Igor 2026-12-25. His tests (7.4-rc6 + the port, HS400 ES 200 MHz, tap 0x9,
  8 GiB written/read back, 0 errors): Rock 5B x2 (SOD16G, D9D16G), Rock 5T (DV4032), Banana Pi M7 (ARV11X).
  Merged but untested: Rock 5 ITX, Sige7, NanoPi R6S/R6C, NanoPi M6, reComputer RK3588.
- crackerjacques rebases and sends `rk3576-0013` after K36 lands (suggested STRBIN calibration code in the PR);
  retro98boy offered to rework `rk3576-0014` (RK3562) on top and test on a K3B.
- Shawn, K12 thread ([2026-12-08](https://lore.kernel.org/r/c94f689d-64ec-4d01-964d-ec30f883d819@rock-chips.com)): no DT for now, port `struct rk_timing_priv` per SoC. **User: keep the 2 patches**; the
  cover answers him (the R58X-Pro also fails at tap 9 on the vendor kernel).
- Competing fix: Rippanda12 (Indiedroid Nova, Samsung CUTB42/BJTD4R fail at 0xA), [patch](https://github.com/ameriDroid/linux-rockchip/tree/mainline-emmc-hs400): TX 0x9 + `TAP_VALUE_SEL` on all
  lines + CMDOUT both edges, RK3588 only. Not known whether 0x9 alone fixes the Nova. User contacted them 2026-12-25 on
  [ameriDroid/images#9](https://github.com/ameriDroid/images/issues/9).
- K36 rebased onto mmc/next 7cc687aec9c3 (user), patches unchanged, driver compiles with W=1; not board-tested on this base.
  Backup `backup/b4-rk3588-emmc-hs400-txtap-pre-mmc-next-20261225`. Igor's results: cover only, no Tested-by (user).
- Pending in the same function: Li Ruijian's [clock fixes](https://lore.kernel.org/r/20261221064624.129757-1-li.richking@gmail.com) (`actual_clock` becomes 198 MHz).
- Next: Rippanda12's reply; user sends mid-January (v7.6 material).
