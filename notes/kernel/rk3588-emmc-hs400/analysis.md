<!-- notes: excerpt of old text -->
# K36: DLL analysis

Excerpt of the old note: outdated parts removed, one later finding added. Full text: `git show 02ea327:notes/kernel/rk3588-emmc-hs400.md`.
Current state: [README.md](README.md).

## DLL registers in HS400 ES (devmem / dbg print)

| | vendor 6.1 | mainline |
|---|---|---|
| RXCLK 0x804 | 0x8A005400 (ORI_GATE, TAP_VALUE_SEL 0x54) | 0x08000000 |
| TXCLK 0x808 | 0x2B005409 (tap 9) | 0x2900000A (tap 10) |
| STRBIN 0x80c | 0x0B005404 | 0x09000004 |
| CMDOUT 0x810 | 0x5B005408 (BOTH_CLK_EDGE, SRC_CLK_NEG) | 0x39000008 (EN_SRC_CLK_NEG, SRC_CLK_NEG) |
| DLL lock | 0x2A..0x26 | 0x2A..0x2B |

Clock: vendor real 200 MHz, mainline 187.5 MHz (`actual clock`), same 200 MHz request.

Later (2026-12-08): both kernels run `cclk_emmc` at 198 MHz (gpll 1188/6); mainline's "actual clock 187.5" is
sdhci_calc_clk fiction, not a real difference. Vendor/U-Boot/Armbian rk3576-0013 use TX 7, CMDOUT 7 both edges,
STRBIN 5 on RK3576.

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

## RK3588 TRM (`reference-material/Rockchip RK3588 TRM V1.0 Part2.pdf`, PDF page = printed footer page)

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

- Mainline's TX name is wrong: 0xA is 112.5°.
- blade3c TX window 0..9 = 0°..101.25° works, 0xA..0xC = 112.5°..135° fails, so 0x9 is at the edge (one 156 ps step).
- For Heiko: the TRM unit is 1/32 of the card clock cycle (11.25°); a degrees property maps as N = deg/11.25.
- `TAP_VALUE_SEL`: vendor writes 0x54 = 84, the same value the HW computes, so it's a no-op (matches the bisect).
- CMDOUT [30:29] `CMDOEN_SRC_SEL`: vendor 10 = both edges, mainline 01 = falling edge.
- No recommended HS400/HS200 values, no "90 degrees" text, no HS400 max frequency in the TRM.

## U-Boot mainline already uses 0x9 (since 2023)

- `drivers/mmc/rockchip_sdhci.c`: per-SoC `hs400_txclk_tapnum`: **rk3588 0x9** (Jonas, a3cab289f6f, 2023-04, "based
  on the mainline linux and vendor kernel driver"), rk3568 0x8 (Jonas, 5c053f3adc6, 2024-02, "Fix HS400 mode write
  on RK3568": writes errored), rk3576 **0x7** (Heiko, 0384ee988d4, 2025-04, "taken from the vendor-u-boot"),
  rk3528 0x6.
- So Linux is the odd one out on RK3588 (0xA) **and on RK3576** (0xA; U-Boot and vendor use 7, Armbian `rk3576-0013`
  "fix eMMC HS400 timeouts").
- Jonas, 2023-11-23, "eMMC errors on RK3588 (rock5b)" (u-boot list): "rk3568: change txclk tapnum to fix write at hs400
  speed / rk3588: drop hs400 mode to fix write". This is the same write-side symptom in U-Boot.
