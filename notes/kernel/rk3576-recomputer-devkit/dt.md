<!-- notes: excerpt of old text -->
# K11: DT details and schematic cross-check (2026-11-23)

Cut from the old note: the other sections. Full text: `git show 4944910:notes/kernel/rk3576-recomputer-devkit.md`.

## Changes vs the Armbian DT

- Fan, its pinctrl, `pwm0_2ch_0` and the package_thermal trips/maps removed (Armbian commit re-adds them).
- DP alt mode: `&dp`, `dp0_in` ← `vp1_out_dp` (endpoint@a), `dp0_out` → usbdp_phy port@2; usbdp_phy `ports` (0 SS out, 1 SS in, 2 DP in, 3 DP/AUX out → connector SBU port@2); usb_drd0 SS goes via the PHY. Labels and structure as RK3576 EVB1 in mmind (55d1d74d62a79, Alexey Charkov).
- DP altmode vdo `0x00001c46` (DFP_D, HBR3, receptacle, pin C/D/E) instead of 0xffffffff, as EVB1 and Sebastian's 178357742edd7. **K30 (Meko) still has 0xffffffff: consider for a v3.**
- `&pd_gpu { domain-supply = <&vdd_gpu_s0>; }`.
- `dr_mode = "otg"` dropped from usb_drd0 (default), as EVB1.
- LED nodes led-0/1/2; SD: `cap-mmc-highspeed` dropped (c7502a4308774); `gpio` (not `gpios`) on all fixed regulators; realtek,clkout-disable after the reset props; blank lines before child nodes; regulator node order per dt-check-style.
- u2phy0_otg has no phy-supply (good: see mmind 1b0bcdaa4de97, CM5-IO VBUS fix).

## Schematic cross-check (2026-11-23)

Full report: session scratchpad `sch/crosscheck.md` (Sonnet subagent; key points verified by hand). Everything else matches (GPIOs, PHY addresses/resets, RK806 rails, PCA9535 map + RGB LED, PCIe, SD, ES8311, header pins).
- Fixed: USB-C source-only 5V/1A (no USB-C power input; SY6280 VBUS switch, ISET 1.0 A, p21); SARADC keys = maskrom ch0 (KEY_SETUP) + recovery ch1 (KEY_VENDOR), 100R to GND, NanoPi M5 style (bc2e69f575631); there is no Volume Up key; saradc vref = vcca1v8_pldo2_s0; EEPROM on vcc_1v8_s3 (p25); comments shortened, spi3/uart5 are on the 40-pin header too (p35/p38, 1.8 V via TXS0108).
- Kept: vcc_2v0_pldo_s3 at 2.0 V (schematic computes 2.09 V; name/common practice); u2phy1_otg phy-supply vcc5v0_usb30_host (powers only the stacked USB3 Type-A; both host rails always-on).
- Not described (possible later): headset hook on SARADC ch3, CAN0/CAN1 on the header, miniPCIe LTE/LoRa control, PCIe0 CLKREQ (GPIO2_B2)/PEWAKE (GPIO0_D2), GMAC PHY interrupts.
- Hardware facts: 2x RTL8211F-CG with own 25 MHz crystals, delay straps off; 2x GL852G USB2 hubs on u2phy1 (reset GPIO0_C3); M.2 M-key x1; ES8311 at 0x18, CTIA jack, no speaker amps; debug UART0 on header pins 8/10.

## Checks (2026-11-23, on mmind dts64)

- CHECK_DTBS W=1: clean. dt_binding_check rockchip.yaml: clean.
- dt-check-style strict: only the documented Rockchip exceptions (pinctrl-names before pinctrl-0, no blank before status, rk806 dcdc→pldo→nldo, VOP2 EP unit addresses, adc-keys linux,code before press-threshold, binding-fixed clock_in_out / simple-audio-card,*).
- `b4 prep --check`: only MAINTAINERS + missing SoB.

