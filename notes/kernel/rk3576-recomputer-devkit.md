# K11: Seeed reComputer RK3576 Dev Kit upstream DT

- Branch `b4/rk3576-recomputer-devkit` (b4 prep, cover strategy commit), worktree `kernel-rk3576-recomputer-rk3576-devkit`, base `kernel-mmind/v7.5-armsoc/dts64` (9dc1e2851750e). Created on v7.4-rc4 on 2026-11-23, rebased onto mmind the same day for the `pd_gpu` label. Backup: `backup/b4-recomputer-rk3576-pre-mmind-rebase-20261123`.
- Goes out before K10 (reComputer RK3588).
- Series: 1. `dt-bindings: arm: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`, 2. `arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`. The `seeed` vendor prefix exists already.
- Board: no SoM. Storage is SPI NOR + microSD + NVMe, no eMMC. The vendor tree's `rk3576-recomputer-som*.dtsi` belong to the different "industrial" product. Don't mix them up.
- Schematic (public, Seeed, V1.0, "RK3576_AIOT_REF_SCH", 38 pages, a reference design with options): <https://files.seeedstudio.com/wiki/reComputer_RK/Documents/recomputer_rk3576/RECOMPUTER%20RK3576_V1.0_SCH_2026.pdf>. RAM variants: 4/8/16 GB (user).
- Sources: Armbian `rockchip64-7.4/dt/rk3576-recomputer-devkit.dts` (= old fork branch `mainline/recomputer-rk3576-devkit`), vendor `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3576-recomputer-rk3576-devkit.dts`.

## Resume here

- Series prepared. Board testing started 2026-11-23 (Armbian edge on NVMe): follow "Board test plan" below, check items off.
- Before sending: board tests (below), cover letter (draft in the session scratchpad, to be redone from these notes if lost), user adds SoB, `b4 prep --auto-to-cc`, `b4 send -o`.

## Decisions (user, 2026-11-23)

- File name `rk3576-recomputer-devkit.dts`: precedent drops the SoC when the product name repeats it (firefly,roc-rk3576-pc → rk3576-roc-pc, lckfb,tspi-3m-rk3576 → rk3576-lckfb-tspi-3m). Compatible stays `seeed,recomputer-rk3576-devkit`.
- RGB LED: 3 gpio-leds `led-0/1/2` (color + function; u-boot preboot names unchanged).
- Keep i2c3 (40-pin header; user has an SSD1306 OLED on it), spi3/uart5 (disabled, header/miniPCIe mux).
- ES8311 analog audio stays upstream even if it needs the Armbian SAI fix (`rk3576-0015`); mention in the cover if so.
- DP alt mode upstream if it tests OK.
- `pd_gpu` domain-supply upstream: driver in linux-next (8b2e3ed31c3de, pmdomain), label in mmind (ac5f8e47fcb2e) → series based on mmind dts64.
- RAM in the DTS commit: just "4/8/16 GB RAM" (schematic is ambiguous: cover says LPDDR4X, memory sheet p23 is LPDDR5).
- USB-C CC chip is an Awinic AW35615 (schematic p21; HUSB311 option): keep `fcs,fusb302` as the vendor DT does, brief note in the cover only.
- DT comments: single line, very brief, only when needed.
- Armbian-only: PWM fan (no PWMv4 upstream), NPU (rocket/pmdomain v17), DP audio (dw-dp audio + dtsi dp0-sound).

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

## Board test plan

Setup (user, 2026-11-23): Armbian edge (rockchip64-7.4, `extensions`) on NVMe, mainline u-boot in SPI NOR. Tests run on the **Armbian dtb only** (series part is byte-identical). Both GbE ports on the LAN; iperf3 from this VM. At the desk: Apple A2119 USB-C→HDMI adapter, HDMI monitor with speakers, USB-C stick + RTL8156 2.5G NIC, USB-C cable to a host (device mode), CTIA headset, fan, microSD card, SSD1306 OLED on header i2c3. Vendor (Seeed 6.1) image only as a baseline when something fails.

Check items off as we go (`- [x]`), with a short result after the ID. Series-relevant items decide what goes into the cover's "Tested on the board" sentence; anything that fails gets fixed in the DT or noted in the cover.

### Boot and basics
- [ ] **T-BOOT1** Boots edge from NVMe via SPI u-boot; record kernel version, board IP(s), RAM size/type from the DDR blob banner on UART.
- [ ] **T-BOOT2** `dmesg --level=err,warn` clean of DT-related errors (missing supplies, probe deferrals that never resolve, pinctrl conflicts); `cat /sys/kernel/debug/devices_deferred` empty.
- [ ] **T-BOOT3** `/proc/device-tree/model` and `compatible` are the series values; Armbian dtb in use (`/boot/dtb/rockchip/rk3576-recomputer-devkit.dtb`).
- [ ] **T-PMIC1** RK806 rails match the DT (`/sys/kernel/debug/regulator/regulator_summary`): cpu/npu/gpu/logic ranges, vccio_sd_s0 3.3 V → 1.8 V on UHS cards.
- [ ] **T-PMIC2** `reboot` comes back cleanly; `poweroff` powers the board off (RK806 system-power-controller), power button/DC re-power boots again.
- [ ] **T-CPU1** cpufreq scales on both clusters (`cpupower frequency-info`, a short stress), no regulator errors.

### Storage
- [ ] **T-NVME1** NVMe on pcie0: link speed/width (`lspci -vv`: 5 GT/s x1), `fio`/`dd` read ~400 MB/s, no AER errors.
- [ ] **T-SD1** microSD: card detect on hot-insert/remove (GPIO0_A7 via sdmmc_det), mounts, UHS mode (SDR104 if the card supports it; `cat /sys/kernel/debug/mmc0/ios`), read throughput.
- [ ] **T-SPI1** SPI NOR on sfc0: `/dev/mtd0` present with the right size/JEDEC ID; `fw_printenv` reads the u-boot env at 0xc00000.
- [ ] **T-SPI2** `fw_setenv` a test var, reboot, read it in u-boot (UART) and back in Linux; remove it.

### Ethernet
- [ ] **T-ETH1** gmac0 (end0, RTL8211F addr 1) and gmac1 (end1, addr 0) link at 1000/full; MACs stable across reboots.
- [ ] **T-ETH2** `rgmii-id` on both: 120 s iperf3 each direction per port (arp_ignore/announce + per-source routes as on the Meko), ~940 Mbit/s, zero `mmc_rx_crc_error`/rx errors in `ethtool -S`. If gmac0 fails like on the Meko, try rgmii-rxid + tx_delay.
- [ ] **T-ETH3** Link down/up (cable pull) recovers on both ports; reboot 3x, both ports come up every time (PHY reset timing).

### USB host
- [ ] **T-USB1** `lsusb -t`: drd1 xHCI has a SuperSpeed root hub; the two GL852G hubs enumerate (hub reset hog GPIO0_C3).
- [ ] **T-USB2** USB 3 stick in the stacked Type-A USB3 port enumerates at 5000M, throughput OK.
- [ ] **T-USB3** A device in each USB 2.0 Type-A port (via the hubs) enumerates at 480M.
- [ ] **T-USB4** VBUS: unbind/rebind or `regulator_summary` shows vcc5v0_host / vcc5v0_usb30_host on (PCA9535 pins 2/1).

### USB-C (AW35615 driven as fusb302, source only)
- [ ] **T-TC1** fusb302 driver probes the AW35615 (device ID read, no I2C errors); `/sys/class/typec/port0` exists, power role source.
- [ ] **T-TC2** Sink detection with the 5V/1A PDO (Rp-1.5/default; Meko failed with Rp-3.0): plugging the USB-C stick gives attach, VBUS on (GPIO2_B6, SY6280), orientation reported.
- [ ] **T-TC3** USB 3 in normal orientation: stick / RTL8156 at 5000M, throughput OK.
- [ ] **T-TC4** USB 3 in reverse orientation, and hot flips normal↔reverse: PHY re-init (`flipped=yes/no`), 5000M every time (needs dwc3 glue + usbdp part3, in Armbian).
- [ ] **T-TC5** Cold boot with the device already plugged, both orientations.
- [ ] **T-TC6** Device mode: USB-C cable to a host, data role swaps to device, a gadget (e.g. `g_ether` / configfs NCM) enumerates on the host. If it doesn't, note it (soft vbusvalid was dropped).
- [ ] **T-TC7** dmesg: note "PD retry failed" or other tcpm noise (known on fusb302 boards).

### Display
- [ ] **T-HDMI1** HDMI-A-1 connected, EDID read, console + `modetest` 1080p60 stable (user confirms picture); 4K if the monitor supports it.
- [ ] **T-HDMI2** HDMI hotplug (unplug/replug) restores the picture.
- [ ] **T-HDMI3** HDMI audio (sai6 / hdmi_sound): `speaker-test` on the HDMI card, user hears L/R.
- [ ] **T-DP1** DP alt mode, Apple A2119 → HDMI monitor: Enter Mode, pin assignment, HPD, DP-1 connected, link trained, 1080p60 `modetest` stable (user confirms).
- [ ] **T-DP2** DP alt mode in the other orientation, and hot flips: retrain on its own, picture back.
- [ ] **T-DP3** DP alt mode with a USB 3 stick on the adapter's USB-A: 5000M (pin assignment D) together with the picture.
- [ ] **T-DP4** Cold boot with the adapter plugged: picture comes up (boot-time HPD needs the drm/connector OOB cache patch, in Armbian).
- [ ] **T-DP5** HDMI and DP alt mode at the same time (VP0 + VP1), both outputs with a picture.
- [ ] **T-DPA1** (Armbian-only) DP audio over S/PDIF on the alt mode output: `speaker-test` on the DP0 card, user hears L/R; check the spdif3 frac mux isn't left on the gated divider (clk POST_RATE_CHANGE fix).

### Analog audio (ES8311)
- [ ] **T-AUD1** Card "reComputer ES8311" probes; codec on i2c4 0x18, MCLK 12.288 MHz from SAI1.
- [ ] **T-AUD2** Headphone playback L/R correct and clean (`speaker-test -c2 -t wav`), headphone switch GPIO2_A6 follows DAPM.
- [ ] **T-AUD3** Jack detect (GPIO2_B7): plug/unplug shows as a jack event (`evtest` / `amixer` Headphone Jack control).
- [ ] **T-AUD4** Headset mic capture (MIC1, CTIA): `arecord` gives non-silent samples at a sane level.
- [ ] **T-AUD5** If any of AUD2/AUD4 fail: retest knowing Armbian carries the SAI "32-bit slots in provider mode" fix; note what the series depends on.

### Keys, LEDs, misc I2C
- [ ] **T-KEY1** `evtest`: recovery button → KEY_VENDOR (saradc ch1 ~18 mV pressed), maskrom button → KEY_SETUP (ch0); no spurious events at idle.
- [ ] **T-LED1** RGB LED: `/sys/class/leds/{red,green,blue}:*` names, each colour turns on/off; blue heartbeat default.
- [ ] **T-RTC1** pcf8563 rtc0: `hwclock -r/-w`, time survives a power cycle (with backup battery, if fitted); alarm IRQ (GPIO0_A5) via `rtcwake -m no -s 10`.
- [ ] **T-EEP1** 24c256 at 0x57 (1.8 V): readable via `/sys/bus/nvmem/devices/*/nvmem`; note contents (MAC/serial?). Don't write.
- [ ] **T-EXP1** PCA9535 at 0x21: `gpioinfo` shows the line names; LTE_RESET/LoRa lines untouched.
- [ ] **T-HDR1** i2c3 on the header: `i2cdetect -y 3` finds the SSD1306 (0x3c); drive it (ssd130x DRM driver or userspace) if easy.
- [ ] **T-HDR2** (optional) uart5 / spi3 on the header: not wired; just confirm they stay disabled and don't conflict.

### GPU / NPU / fan / thermal
- [ ] **T-GPU1** Panfrost probes (Mali-G52), `pd_gpu` holds vdd_gpu_s0 (`regulator_summary`), kmscube renders on HDMI (user confirms), GPU devfreq scales.
- [ ] **T-NPU1** (Armbian-only) rocket probes both cores, `/dev/accel/accel0`; `pd_npu` holds vdd_npu_s0.
- [ ] **T-NPU2** (Armbian-only) Mesa Teflon docker (as on the Meko) MobileNet v1 classification works, record ms/inference. Check first that the image's Mesa supports RK3576.
- [ ] **T-FAN1** (Armbian-only) pwm-fan: off at idle, steps up with the package_thermal trips under load (stress), tach RPM plausible (pulses-per-revolution 4?).
- [ ] **T-THM1** tsadc: all thermal zones read sane values; no critical trips under a 10 min stress with the fan.

### Vendor baseline (only when needed)
- [ ] **T-VEN1** For any failing item, compare on the Seeed vendor 6.1 image (same board): AW35615 behaviour, audio levels, Ethernet delays, DP alt mode.

### Wrap-up
- [ ] **T-END1** Fold results into the DTS if anything changed (Armbian DT commit + series amend), rerun CHECK_DTBS / dt-check-style / `b4 prep --check`.
- [ ] **T-END2** Fill the cover's "Tested on the board" sentence and the DP alt mode paragraph from the checked items; links [1]–[3] for Sebastian's series.

## Armbian (armbian-build `extensions`, 2026-11-23, on top of b53cfb2a7)

History reworked 2026-11-23 (user: patches first, then the submission DT, then Armbian-only DT additions; no back-and-forth). Every commit bullet carries its lore link (or Collabora commit URL).

1. `rockchip64-7.4: USB-C fusb302/tcpm/typec fixes`: rk35xx-1248..1254; drops the old `912-usb-typec-tcpm-fusb302-drain-rx-fifo-on-tx_success-gcrcsent.patch` (user's own, same problem, conflicts with Charkov's 1248)
2. `rockchip64-7.4: realtek PHY reset after clock enable, re-init after reset`: rk35xx-1255
3. `rockchip64-7.4: rk3576 clk platform device, vop2 clock rate check`: rk35xx-1257, rk3576-0020
4. `rockchip64-7.4: rk3576: DP sound card in rk3576.dtsi`: rk3576-0021 (Collabora)
5. `rockchip64-7.4: recomputer-rk3576-devkit: DT from the upstream submission`: byte-identical to the series. Keep in sync on every revision; add the lore link once sent.
6. `... PWM fan (Armbian-only)`
7. `... DP audio over S/PDIF on USB-C DP alt mode (Armbian-only)`: dp0_sound + spdif_tx3
8. `... NPU (Armbian-only)`: pd_npu domain-supply, rknn cores + IOMMUs

Dropped (user, 2026-11-23):
- rk35xx-1256 inno-usb2 soft vbusvalid (lore v5 2025 and the Collabora copy): conflicts with megi's `rk3399-usbc-phy-phy-rockchip-inno-usb2-Decrease-delay-between-po.patch` on the initial otg_sm_work delay (500 ms vs 0). Its author called it "abandoned, maybe unnecessary" on v5 (couldn't reproduce the Type-C enumeration problem on Sige5/RK3588). Megi's patch (rk3399 TCPM charger detection) stays. Revisit only if USB-C device mode fails on this board.
- rk35xx-1258 rockchip-dfi v4 + Collabora DFI clk/dts: conflicts with Armbian's rk3562-0021 DFI and rk3328 dmc patches, and needs 09d77df766c9f (linux-next). Revisit when upstream.

- Lore sources: b4 dumps via `30-armbian-b4.sh ext`. Collabora-only (not on lore): typec mux switch array (c28c98098a709), tcpm SNK_WAIT vbus_never_low (12415b27f849b), realtek reset/re-init (f8b1e58affab2, 2fa49d2edb13f), vop2 clock-rate check (5db9201af4548), rk3576 dp0-sound (665d5e9f9d8ab). Appended as `git format-patch --zero-commit`.
- Backup of the old history (same final tree): `backup/extensions-pre-recomputer-rk3576-history-rework-20261123`; older intermediate backups `backup/extensions-*-recomputer-rk3576-*-20261123`.
- Local check: `compile.sh rpardini-generic kernel BOARD=recomputer-rk3576-devkit BRANCH=edge`: 400/400 patches applied, DTB builds (same final tree as the reworked history). The first run had failed on 1248 (vs 912), 1256 (vs megi's rk3399 patch) and 1258 (vs rk3562 DFI); all three resolved as above.
- u-boot `v2026.07/dt_upstream_rockchip/rk3576-recomputer-devkit.dts` not synced (its dts/upstream may lack the dp0/usbdp labels).
