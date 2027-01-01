<!-- notes: excerpt of old text -->
# K36: research (2026-12-07 / 08)

Excerpt of the old note: outdated parts removed. Full text: `git show 02ea327:notes/kernel/rk3588-emmc-hs400.md`.
Current state: [README.md](README.md).

## K12 v1 3/4 thread (lore, `20-lore.sh all K12`), as of 2026-12-07

- User replied to Shawn (16:42): found the 0xA → 0x9 vendor change, asked whether to send a separate mmc series (0x9
  default + DT override), Cc Sebastian.
- Heiko (17:01): the hard part is not bleeding controller internals into DT. Like the gmac `tx_delay`/`rx_delay`
  values (which get flak), a "tap" is a delay element number with no unit. A DT value needs a unit the driver converts;
  "random settings of 0xa or 0x9 in the DT won't fly".
- Heiko (17:24, after reading the code): 0xa is `DLL_TXCLK_TAPNUM_90_DEGREES`, so the unit may be degrees, "though
  finding the degree -> register value might get interesting - i.e. what number of degrees is each value-step".

## Other lore reports (lei results in `lore/research/hs400-*.mbx`, `emmc-rk3588-crc.mbx`)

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

## Mainline RK3588 boards without HS400 (torvalds master 693c2e04e3f1)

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

## Armbian (rockchip64-7.4), as of 2026-12-07, before PR 11777

- Removes speed: `rk3588-1010-arm64-dts-rock-5b-Slow-down-emmc-to-hs200.patch` (150 MHz on Rock 5B/5B+/5T, 2023-12).
- Armbian-only DTs at HS200: `rk3588-mekotronics-r58x-pro` (K30, ours; Armbian said HS400 "causes immediate
  trouble"), `rk3588-mixtile-core3588e` (evtest-hash), `rk3588-recomputer-devkit` (ours), `rk3588s-nanopi-m6`.
- HS400 at 200 MHz: blade3 (now, with K36), blueberry ×2, cyber-aib, easepi-r2, hinlink-h88k, youyeetoo-r1.
- Adds speed: blade3 (our K36 Armbian commits) only.

## Rock 5B (2026-12-08)

- Armbian 7.4 had `rk3588-1010-arm64-dts-rock-5b-Slow-down-emmc-to-hs200.patch` (amazingfate, 2023-12): despite the
  name it only added `max-frequency = <150000000>` to `rk3588-rock-5b-5bp-5t.dtsi` (5B/5B+/5T), HS400 ES stayed on.
  Upstream dtsi: HS400 + ES at 200 MHz. Vendor 6.1 `rk3588-rock-5b.dts`: HS400 + ES + HS200 at 200 MHz, tap 9.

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
