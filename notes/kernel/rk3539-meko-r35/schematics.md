<!-- notes: excerpt of old text -->
# RK17: schematics (Rockchip RK3539 reference design)

Cut unchanged from the old single-file note.

- Removed: everything else (now in [README](README.md), [log](log.md), [factory](factory.md)).
- Full text: `git show 2bd155e:notes/kernel/rk3539-meko-r35.md`

## Schematics (2026-12-11)

`~/linuxdev/dumps/meko-r35/schematics/rk3539_emcp_347_00_v20_20260320.pdf` (from Mike, 33 pages). Read by a Sonnet
subagent, key facts spot-checked against `pdftotext -layout`.

**This is the Rockchip reference design, not an R35 board schematic.**
- Cover: "DEMO Schematics For RK3539", `RK_DEMO_RK3539_LP3M221P132SD414`, project `RK3539_EMCP_LPDDR3_SCH`, V1.0.
- No Meko, R35 or Hugsun string anywhere, and it doesn't say which parts are fitted.
- It matches the box closely anyway (LEDs, HT1628, IR, AV jack, FEPHY, PWM regulators, SWT6621S).
- Title-block sheet numbers don't equal PDF pages. The index's "Page 15 SARADC" is PDF p16. PDF p1 is a stray HDMI sheet.
- The p6 power tree ("RK801-2" PMIC) and the cover's "PMIC RK801-2" are stale. The real power sheet (PDF p22, dated
  2026-03-20) is discrete regulators, no PMIC.

### SARADC (PDF p16): boot-mode strap, not a key ladder

- `SARADC_IN0_BOOT` = boot-order strap. It has a 10K pull-up to VCC_1V8_S3, and the Rdown below selects the level.
- `SARADC_IN1_RECOVER` = RECOVER key (SW1300 to GND through 100R). Pressed it reads about 18 mV, which matches U-Boot's
  < 17 mV recovery check. IN2 and IN3 are not connected.

| Level | Rdown | ADC (13-bit) | Boot order |
|---|---|---|---|
| 1 | 0 | 0 | USB (MaskROM) |
| 2 | 1.2K | 877 | FSPI, USB |
| 3 | 2.7K | 1741 | FSPI, NAND, eMMC, SD0, USB |
| 4 | 5.1K | 2766 | FSPI, NAND, eMMC, SD1, USB |
| 5 | 8.2K | 3690 | NAND, USB |
| 6 | 12K | 4467 | SD0, USB |
| 7 | 20K | 5460 | SD1, USB |
| 8 | 33K | 6286 | eMMC, SD0, USB |
| 9 | 82K | 7300 | eMMC, SD1, USB |
| 10 (default) | NC | 8191 | eMMC, USB |

- **Confirms the factory strap "eMMC, USB"**: level 10, pull-up only. That's why SD boot needs the ROM override (UA4).
- **MaskROM pads** (PDF p30): `TP9202` (on `SARADC_IN0_BOOT`) next to `TP9203` (GND). Shorting them gives level 1.
  `TP9200`/`TP9201` = `RESETn_L`/GND.
- Fitting 33K (level 8, eMMC then SD0) or 12K (level 6, SD0 only) from IN0 to GND would make SD boot a strap
  setting. The reference has no footprint for it, only the test pad.
- PDF p30 also has a HW_ID table (same ladder, levels 0-9) for `SARADC_IN2`. It isn't connected on this design.
- MaskROM on the R35: the user already knows where the eMMC pads are (Mike's photo), so there's no need to find
  TP9202 on the R35 PCB. The SARADC ch0 short is only a fallback.

### Power (PDF p21-22)

- 5 V adapter in (the net is still called `VCC12V_DC_IN`), then `VCC5V0_SYS_S5`.
- `VDD_LOGIC_S3`: TMI3113B buck on PWM0_CH2_M0, default 0.901 V (range 0.703-1.006 V).
- `VDD_CPU_S0`: MT3153 buck on PWM0_CH3_M1, default 0.953 V (range 0.746-1.201 V). Its EN is `PWR_CTRL2_5V_PWREN`.
  Both regulators match the DTS.
- `VCC_DDR_S3` is **1.25 V** (LPDDR3). The DTS says 1.2 V: cosmetic, the regulator is always on.
- 3.3 V and 1.8 V: TMI3112H buck gives VCC3V3_PMU, which also feeds VCC_3V3 (net-tied). A 1117 LDO from it gives
  VCC1V8_PMU, which also feeds VCC_1V8.
- USB VBUS: two TCS9163 switches, both active high. `USB20_DRD_DRV_H` = GPIO6_A2 and `USB20_HOST_DRV_H` = GPIO6_A3.
  The DTS doesn't describe them, but both ports work.
- SD card power: `SDMMC0_PWREN_L` = **GPIO6_A7** drives the PMOS load switch for `VCC3V3_SD0_S0`. Low = 3.3 V on
  (default), high = off.
- IO domains:
  - PMUIO0 3.3 V, PMUIO1 1.8 V.
  - VCCIO1 (eMMC) 1.8 V, VCCIO2 (SD) 3.3 V fixed, VCCIO3 (SDIO, UART2) 1.8 V.
  - VCCIO5 is unpowered and all of GPIO5 is NC. VCCIO6 3.3 V.

### Peripherals

- **eMCP** Samsung `KMQ7X000SA-B315`: LPDDR3 (2 CS) + eMMC 5.1 8-bit.
  - eMMC VCCQ is 1.8 V (the 3.3 V option R3013 is NC) and the data strobe is wired, so HS200/HS400 at 1.8 V is supported.
  - Pins: eMMC on GPIO1_A0..B3.
- **microSD** (sdmmc0, GPIO2_A0..A5): card detect is `SDMMC0_DET_L` = GPIO2_A6 (the dedicated detn pin).
  - SD2.0 only: 3.3 V fixed, no 1.8 V path, no UHS. No write-protect pin.
  - The SoC's `SDMMC0_PWREN` function pin (GPIO6_A1) is NC; the board uses GPIO6_A7 as a plain GPIO instead.
- **Ethernet**: internal 10/100 FEPHY to RJ45 only. No external PHY, PHY LED pins NC.
- **WiFi/BT** (PDF p27): chip-down `SWT6621S` (40 MHz crystal) and an alternative RTL8822CS/AP6xxx module footprint
  on the same nets. The page doesn't say which one is fitted.

  | Signal | Pin |
  |---|---|
  | SDIO | GPIO3_A0..A5 (1.8 V) |
  | `WIFI_REG_ON_H` (= CHIP_EN) | GPIO0_D0 |
  | `BT_REG_ON_H` | GPIO0_D1 |
  | `WIFI_WAKE_HOST_H` | GPIO0_D2 |
  | `BT_WAKE_HOST_H` | GPIO0_D3 |
  | `HOST_WAKE_BT_H` | GPIO3_C3 |
  | `SDIO_RESET_H` | GPIO3_A6 (RTL option only) |
  | UART2_M0 (BT UART, RTL option) | GPIO3_A7..B2 |
  | SAI0_M0 PCM | GPIO3_B4..B7 |

  - No 32 kHz clock is wired to either WiFi part.
  - On this reference GPIO3_B2 is `UART2_CTSN_M0`, not a Seekwave pin.
- **USB**: two USB2.0 Type-A ports (DRD + host). No hub, no USB3, no Type-C.
  - DRD `VBUSDET` is tied high and `ID` is NC, so host mode for dwc3 is right.
- **HDMI**: HPD GPIO0_A6, CEC GPIO0_A7, DDC GPIO0_B0/B1.
- **Audio**: internal acodec line out into an SGM89000 2 Vrms line driver.
  - `MUTE_CTL_H` = GPIO0_A1. This is the Android DTB's `pa-ctl-gpios`.
  - Output is the 4-pole AV jack (L, R, CVBS). No speaker amp, no headphone detect.
  - S/PDIF optical TX on GPIO6_A0.
- **IR** receiver: GPIO0_A3 (PWM0_CH0_M1).
- **LEDs** (all high = on). Schematic net names and colours differ from the Android DTB labels.
  - `POWER_LED_Y` GPIO0_A5 drives the red LED (DTB `pwr-red`, the only one we see lit).
  - `POWER_LED_R` GPIO0_B2 drives a blue LED (DTB `pwr-green`).
  - `NET_LED_R` GPIO0_B3 drives a blue LED (DTB `net-red`).
  - HT1628 display option on GPIO6_A4/A5/A6 (DIO/CLK/STB), same as the DTB.
- **Debug UART**: UART0_M0 on a 3-pin header (GND, TX GPIO0_C0, RX GPIO0_B7).
- **Other pins**: reset key on `RESETn_L`. `PWR_CTRL0` (GPIO0_A2), `PMIC_INT` (GPIO0_D4) and I2C0_M0 are only used by
  the RK801 PMIC option.
- Not on the board: fan, GPIO header, MIPI/LCD, PCIe.

