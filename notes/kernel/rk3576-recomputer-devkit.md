# K11: Seeed reComputer RK3576 Dev Kit upstream DT

- Branch `b4/rk3576-recomputer-devkit` (b4 prep, cover strategy commit), worktree `kernel-rk3576-recomputer-rk3576-devkit`, base linux-next next-20261130 since 2026-12-01 (was `kernel-mmind/v7.5-armsoc/dts64` 9dc1e2851750e). Created on v7.4-rc4 on 2026-11-23, rebased onto mmind the same day for the `pd_gpu` label. Backup: `backup/b4-recomputer-rk3576-pre-mmind-rebase-20261123`.
- Goes out before K10 (reComputer RK3588).
- Series: 1. `dt-bindings: arm: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`, 2. `arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`. The `seeed` vendor prefix exists already.
- Board: no SoM. Storage is SPI NOR + microSD + NVMe, no eMMC. The vendor tree's `rk3576-recomputer-som*.dtsi` belong to the different "industrial" product. Don't mix them up.
- Schematic (public, Seeed, V1.0, "RK3576_AIOT_REF_SCH", 38 pages, a reference design with options): <https://files.seeedstudio.com/wiki/reComputer_RK/Documents/recomputer_rk3576/RECOMPUTER%20RK3576_V1.0_SCH_2026.pdf>. RAM variants: 4/8/16 GB (user).
- Sources: Armbian `rockchip64-7.4/dt/rk3576-recomputer-devkit.dts` (= old fork branch `mainline/recomputer-rk3576-devkit`), vendor `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3576-recomputer-rk3576-devkit.dts`.

## Resume here

- **Sent v3 2026-12-05** by the user: `<20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net>`, tag `sent/20261123-rk3576-recomputer-devkit-656fcfcb1051-v3` (v2 was 2026-12-04). Sashiko v3: no findings. No human review on v2/v3 yet (checked 2026-12-05). Next: wait for review; `scripts/20-lore.sh all K11`.
- **v1 review, 2026-12-01:** Shawn Lin (Rockchip) on 2/2, `<8e4cd322-a3f3-40ac-8c4e-3531f0851251@rock-chips.com>`, quoting `&sdmmc`: "Please change to use cd-gpios method for hot-plug support." Sashiko v1: no findings. Background (see "cd-gpios" below): on RK3576 the dw_mmc runtime-suspends and PD_SDGMAC powers off, so the controller's own card detect (`sdmmc0_det` function) can't see insertions; Shawn's Jan 2026 series fixed EVB1 + NanoPi R76S that way. Our DT already has the GPIO `vmmc-supply` (vcc3v3_sd_s0 on GPIO0_B6), so only `cd-gpios = <&gpio0 RK_PA7 GPIO_ACTIVE_LOW>` is missing. v2 to-do, pending user decisions.
- **v2 prepared 2026-12-01 (local, not sent):** user chose Shawn's EVB1 style: `cd-gpios = <&gpio0 RK_PA7 GPIO_ACTIVE_LOW>` added to `&sdmmc`, `sdmmc0_det` stays in pinctrl-0. Amended into 2/2 (SoB kept); cover "Changes in v2": cd-gpios (Shawn Lin). Backup `backup/b4-recomputer-rk3576-pre-v2-cd-gpios-20261201`. Checks: CHECK_DTBS W=1 clean, dt-check-style strict same findings as v1, `b4 prep --check` only MAINTAINERS. Not done: auto-to-cc refresh (unchanged recipients), `b4 send -o`, hot-plug test.
- Armbian: the "DT from the upstream submission" commit is already in armbian-upstream/main (can't be rewritten), so a new commit on `extensions` (local): "rockchip64-7.4: recomputer-rk3576-devkit: sdmmc card detect via cd-gpios" with the lore links (v1, Shawn's review, his RK3576 series). The pending "add the v1 lore link to the Armbian DT commit" is moot for the same reason; the new commit carries it. Hot-plug tested 2026-12-04 (see T-SD1).
- **2026-12-04: cd-gpios hot-plug test passed** on the Armbian edge build (dtb `&sdmmc` identical to v2). Remove/insert detected every time via the GPIO IRQ with the controller runtime-suspended; a known-good card comes up at SDR104 every time. The 64 GB card's init failure is the card (see T-SD1), so F5 is closed. Next: v2 to the user for sending (the user replied to Shawn 2026-12-04: <https://lore.kernel.org/all/fc865afc-8813-4127-a512-7f20d1b7ca23@pardini.net/>).

- **2026-12-04: v2 pre-send checks clean:** CHECK_DTBS W=1 (forced rebuild) + dt_binding_check rockchip.yaml clean; dt-check-style strict identical to v1; &label order C-sorted; `b4 prep --check` only MAINTAINERS; no new v1 mail/tags, Sashiko clean. `--auto-to-cc` added nothing new but appended a duplicate To/Cc block after the changelog (our trailers sit above the SoB): removed via `--edit-cover`, cover text identical to before (backup `backup/b4-recomputer-rk3576-pre-v2-autocc-20261204`). `b4 send -o` OK (3 messages). Open: Cc Shawn Lin on v2?
- **v2 sent by the user 2026-12-04** (`20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net`). No human replies yet (same day). Sashiko v2: 1/2 clean; 2/2 four findings, all on code already in v1 (v1 run was clean, so model variance):
  - A (Low) `&tsadc { status = "okay"; }` redundant: correct, rk3576.dtsi tsadc has no `status = "disabled"`. **Dropped.**
  - B (Low) node name `es8311-sound` → generic `sound`: precedent both ways (Sige5/dshanpi `es8388-sound`; EVB1/nanopi-m5/rg-vita-pro `sound`). **Renamed** to `es8311_sound: sound` (label kept), moved after the last regulator (root node sort).
  - C (Med) `source-pdos` without `PDO_FIXED_DATA_SWAP` while `data-role = "dual"`: correct; EVB1 and Sige5 (same FUSB302 + DP alt mode vdo) set it. **Added** (`PDO_FIXED_USB_COMM | PDO_FIXED_DATA_SWAP`). Board test with the Intel Mac: the Mac now sends DR_Swap (see T-TC6), device mode still fails in tcpm.
  - D (Med) `system-clock-frequency` + `mclk-fs = 256` locks the card to 48 kHz (`simple-card-utils.c` constrains rate to sysclk/mclk_fs): correct, confirmed on the board (`hw:` 44.1k/96k → got 48000). Every other RK3576 simple-audio-card board upstream has the same pattern. Sashiko's reasoning was partly wrong (the `*_MCLKOUT*` gates have no `CLK_SET_RATE_PARENT`), but the SAI sets `mclk_sai1_8ch` itself and the pin clock follows. **Dropped** `system-clock-frequency` (codec subnode) and `assigned-clocks`/`assigned-clock-rates` (es8311). Tested OK, see T-AUD1.
- **v3 prepared locally 2026-12-04** (hold until v2 gets human review or about a week has passed; user decision): A–D squashed into 2/2 (SoB kept), binding unchanged. Backup `backup/b4-recomputer-rk3576-pre-v3-20261204`. CHECK_DTBS W=1 clean, dt-check-style strict counts identical to v2, `b4 prep --check` only MAINTAINERS. `git rebase --autosquash` doesn't work on this branch (the b4 cover commit has the same subject as 2/2, so fixups land on the cover): squash with a hand-written todo. To do:
  - Done 2026-12-04: "Changes in v3" written into the cover (user OK'd the wording and the "(Sashiko)" credits; backup `backup/b4-recomputer-rk3576-pre-v3-cover-20261204`). b4 `--edit-cover` takes `GIT_EDITOR`, not `EDITOR`.
  - Done 2026-12-04: Armbian DT synced to v3 (new commit on `extensions`, "rockchip64-7.4: recomputer-rk3576-devkit: sync the DT with upstream v3 review fixes"); the series part matches v3, the Armbian-only additions are unchanged. Built and installed on the board 2026-12-04 (see Board state).
  - Before sending v3: refresh `--auto-to-cc`, recheck lore and Sashiko, `b4 send -o`.
- **Board state (2026-12-04, end of day):** `default edge` with a kernel built with the Charkov v2 fusb302 port (the commit was dropped from armbian-build; patches in `fusb302-charkov-v2-port/`), headers installed (aic8800 dkms OK), boot 21 s. extlinux also has a `pd2test` label (`/boot/rk3576-recomputer-devkit-pd2test.dtb`, edge dtb + `pd-revision` 2.0; backup `/boot/extlinux/extlinux.conf.bak-pre-pd2test-20261204`). NCM gadget bound until reboot. See [`fusb302-mac-device-mode.md`](fusb302-mac-device-mode.md).
- **Boot hang fixed 2026-12-04:** boot took 1min 35s. `/etc/netplan/wifi.yaml` → `netplan-wpa-wlan0.service` Requires `sys-subsystem-net-devices-wlan0.device`. With no aic8800 module for the running kernel (rc4 → rc5 earlier that day; dkms "added" only, only rc4 headers present), systemd waits the 90 s device timeout, and `network.target` (and docker, cloud-init final, multi-user) waits with it. It looked like cloud-init hanging. Fix: install the matching `linux-headers-edge-rockchip64` deb (dkms autoinstall). Now 21 s, wlan0 on 5 GHz, hci0 up. **On every kernel version change on this board, install the matching headers deb too.**

## cd-gpios

Moved to [`rockchip-sdmmc-cd-gpios.md`](rockchip-sdmmc-cd-gpios.md) (the whole story, lore links, both styles, checklist).

## DT fixes to do (from board tests)

Apply to the series DTS (amend) and the Armbian DT commit, then rerun the checks (T-END1). The board currently boots a dtb patched with fdtput for the first two (`/boot/dtb/rockchip/rk3576-recomputer-devkit.dtb`, original saved as `.orig-ci`).

- [x] **F1** `es8311-sound` `simple-audio-card,hp-det-gpios`: `GPIO_ACTIVE_LOW` → `GPIO_ACTIVE_HIGH`. GPIO2_B7 reads high with a plug in, low when empty (pull-up). The vendor DT also uses ACTIVE_HIGH. With LOW, the jack reads inverted, so DAPM turns off the headphone switch (GPIO2_A6) while a headset is in: silence (T-AUD2/3).
- [x] **F2** `adc-keys-0` `keyup-threshold-microvolt`: 1800000 → 728000. SARADC_VIN0_BOOT idles at ~726 mV, because the boot strap is config 5 (10K up / 6.8K down = 1.8 V·6.8/16.8 = 728.6 mV, raw ~1653). adc-keys picks the closest level, so with keyup at 1.8 V the maskrom key reads permanently pressed and sends no events. Pressed: raw ~40 (~18 mV). ch1 (recovery) idles at ~1.79 V, so it's fine as is. Precedent check for a non-1.8 V keyup on rk35xx boards is still to do.
- [ ] **F3** (maybe) the headphone `audio-amplifier` has no `VCC-supply` ("supply VCC not found, using dummy regulator"). Check the schematic for the amplifier/switch supply; optional in the binding.
- [ ] **F4** (to try) DP modes whose pixel clock GPLL can't divide exactly come out wrong on VP1: 2560x1440@60 needs 241.5 MHz, gets 237.6 (GPLL 1188/5), and the Dell loses sync. Try on the board: `&vop { assigned-clocks = <&cru DCLK_VP1_SRC>; assigned-clock-parents = <&cru PLL_VPLL>; }` (or similar) and see whether VPLL gets retuned per mode; check what the vendor kernel/other RK3576 boards do, and whether HDMI on VP0 (HDMI PHY PLL) is unaffected. If it needs a clk driver change instead, it's a kernel note, not a DT fix.
- [x] **F5** (closed 2026-12-04: not needed, keep 200 MHz; the failures were the 64 GB card, a known-good card runs SDR104 at 198 MHz cleanly, see T-SD1) `&sdmmc` `max-frequency`: 200 MHz → 100 MHz as in the vendor DT, if SDR104 at 198 MHz proves unreliable on this board (T-SD1: one read failure after first insert, init retries). Needs more evidence: repeat inserts / cold boot with the card at 200 vs 100 MHz (fdtput).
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

### Vendor DT (Seeed rk-6.1, `rk3576-recomputer-rk3576-devkit.dts`) fixes to do

From the same board tests. For the Armbian vendor kernel (RK topics); not started.

- [x] **V1** `adc-keys`: one key `volumeup-key`, KEY_VOLUMEUP, `press-threshold-microvolt = <1750000>` on saradc ch1. The recovery button pulls ch1 from ~1.79 V **down to ~18 mV**, so 1.75 V is next to the keyup level (1.8 V) and the press is unreliable at best. Should be press ~0 V (and arguably KEY_VENDOR / label "recovery", as in the mainline DT).
- [x] **V2** No maskrom key: saradc ch0 (SARADC_VIN0_BOOT) idles at ~728 mV (boot strap config 5) and drops to ~18 mV when pressed. A second adc-keys with `keyup-threshold-microvolt = <728000>` would add it (same as F2).
- jack detect is already right in the vendor DT (`hp-det-gpio` ACTIVE_HIGH); the mainline DT has it wrong (F1).
- Done 2026-11-23 (RK15): commit "arm64: dts: rockchip: recomputer-rk3576-devkit: fix the adc keys" on the user's fork branch `nyanmisaka-rk-6.1-rkr7.2-fixes` (rebased onto upstream rk-6.1-rkr7.2 first, user pushed; RK1 DEBUG commit kept below it; backup `backup/nyanmisaka-rk61-fixes-pre-rebase-20261123`). User's choices: 6.1 only, keep KEY_VOLUMEUP. Recovery press threshold 1750000 → 0 (#483 had moved it from 1750 µV, which was nearly right); new `adc-keys-maskrom` (ch0, KEY_SETUP, keyup 728000). Not touched: the same #483 value in `rk3588-recomputer-rk3588-devkit.dts`.
- Tested 2026-11-23 on Armbian vendor 6.1.172 (built with `compile.sh rpardini-generic kernel BOARD=recomputer-rk3576-devkit BRANCH=vendor`; userpatches redirect rk-6.1-rkr7.2 to the fork branch): recovery → KEY_VOLUMEUP press/release, maskrom → KEY_SETUP press/release, headset unplug/replug → SW_HEADPHONE_INSERT + SW_MICROPHONE_INSERT 0/1 (jack polarity correct). Idle ADC same as mainline (ch0 ~1654, ch1 ~4084). Vendor dmesg noise (not ours): fiq_debugger "could not install nmi irq handler", dw-pcie 2a200000 "Failed to initialize host", usb2phy IRQ index 0.

## Board test plan

Setup (user, 2026-11-23): Armbian edge (rockchip64-7.4, `extensions`) on NVMe, mainline u-boot in SPI NOR. Tests run on the **Armbian dtb only** (series part is byte-identical). Both GbE ports on the LAN; iperf3 from this VM. At the desk: Apple A2119 USB-C→HDMI adapter, HDMI monitor with speakers, USB-C stick + RTL8156 2.5G NIC, USB-C cable to a host (device mode), CTIA headset, fan, microSD card, SSD1306 OLED on header i2c3. Vendor (Seeed 6.1) image only as a baseline when something fails.

Check items off as we go (`- [x]`), with a short result after the ID. Series-relevant items decide what goes into the cover's "Tested on the board" sentence; anything that fails gets fixed in the DT or noted in the cover.

### Boot and basics
- [x] **T-BOOT1** Boots edge from NVMe via SPI u-boot; record kernel version, board IP(s), RAM size/type from the DDR blob banner on UART.
  - 2026-11-23: 7.4.0-rc4-edge #10 from NVMe via SPI u-boot 2026.07; end0 .176 / end1 .177; DDR blob v1.12: **LPDDR5 2736 MHz, 8 GB** (2ch x 4096 MB, 2 CS). u-boot: `pca953x gpio@21: Error reading output register` (u-boot DT, not Linux), no saved env yet (bad CRC → defaults).
- [x] **T-BOOT2** `dmesg --level=err,warn` clean of DT-related errors (missing supplies, probe deferrals that never resolve, pinctrl conflicts); `cat /sys/kernel/debug/devices_deferred` empty.
  - 2026-11-23: devices_deferred empty, no failed units. Noise only: pm-domain `Failed to create device link (0x180) with supplier 1-0023` for domain@0/@4 (sync-state-only link to the RK806, harmless); dwmac `Can not read property: tx_delay/rx_delay` (expected with rgmii-id); `simple-amplifier ... supply VCC not found` (F3); `HDMI Sink doesn't support RGB` (from the empty EDID, see T-HDMI1).
- [x] **T-BOOT3** `/proc/device-tree/model` and `compatible` are the series values; Armbian dtb in use (`/boot/dtb/rockchip/rk3576-recomputer-devkit.dtb`).
  - 2026-11-23: model/compatible = series values; `fdtfile=rockchip/rk3576-recomputer-devkit.dtb`.
- [x] **T-PMIC1** RK806 rails match the DT (`/sys/kernel/debug/regulator/regulator_summary`): cpu/npu/gpu/logic ranges, vccio_sd_s0 3.3 V → 1.8 V on UHS cards.
  - 2026-11-23: All rails as in the DT; vdd_gpu_s0 and vdd_npu_s0 list the power-controller domain as consumer (pd_gpu/pd_npu domain-supply); vcc5v0_usb30_host/vcc5v0_host on via PCA9535 lines 1/2. vccio_sd 1.8 V switch pending T-SD1.
- [x] **T-PMIC2** `reboot` comes back cleanly; `poweroff` powers the board off (RK806 system-power-controller), power button/DC re-power boots again.
  - 2026-11-23: `systemctl reboot` x3 clean. `systemctl poweroff`: board fully off (user: LEDs dark, fan stopped), powered on again by the user after ~30 s, booted normally.
- [x] **T-CPU1** cpufreq scales on both clusters (`cpupower frequency-info`, a short stress), no regulator errors.
  - 2026-11-23: policy0 408–2016 MHz, policy4 408–2208 MHz; 3 min stress-ng --cpu 8 at max clocks, no throttling, no regulator errors, back to 408 MHz at idle.

### Storage
- [x] **T-NVME1** NVMe on pcie0: link speed/width (`lspci -vv`: 5 GT/s x1), `fio`/`dd` read ~400 MB/s, no AER errors.
  - 2026-11-23: Kingston NV2 1 TB, link 5 GT/s x1 (device downgraded from 16 GT/s x4, as expected), `dd` O_DIRECT read 347 MB/s, no AER errors.
- [x] **T-SD1** microSD: card detect on hot-insert/remove (GPIO0_A7 via sdmmc_det), mounts, UHS mode (SDR104 if the card supports it; `cat /sys/kernel/debug/mmc0/ios`), read throughput.
  - 2026-11-23: 64 GB SDXC ("SD64G", Radxa E24C Armbian rootfs, read-only checks only). Hot-insert detected; **flaky**: first insert reached UHS-I SDR104 (198 MHz, tuned phase 251, 1.8 V), then the first read failed (`Card stuck being busy`, HW reset -110, recovery failed, I/O errors), leaving the card at 400 kHz/3.3 V. Remove detected (`card aaaa removed`). Reinsert: init errors -123, -110, busy, then SDR104 OK; O_DIRECT reads 85.7 / 57.8 / 84.6 MB/s over 2.8 GB with no errors. Vendor DT caps `max-frequency = <100000000>` (ours 200 MHz like rock-4d/sige5/evb1) → candidate F5. Retest after the cold boot with the card in.
  - 2026-11-23: cold boot (poweroff/on) with the card in: SDR104 198 MHz at 1.56 s, no errors. Still unchecked: the first-insert failure hasn't repeated; decide on F5 with more inserts.
  - 2026-12-04, v2 DT (`cd-gpios = <&gpio0 RK_PA7 GPIO_ACTIVE_LOW>`, `sdmmc0_det` mux kept), Armbian edge 7.4-rc5 build: "Got CD GPIO", gpio0-7 claimed as IRQ. After ~46 min idle (controller runtime-suspended): remove 64 GB → `card aaaa removed`; reinsert 64 GB → detected, but init failed at 400 kHz (-110, `Card stuck being busy`, retries down to ~94 kHz): the same card-specific failure as 11-23, before any UHS switch. Known-good 32 GB SanDisk SDHC "SP32G" → detected, SDR104 198 MHz 1.8 V first try (phase 93), O_DIRECT reads 86.4 / 85.3 / 40.4 MB/s (1 GiB each, different offsets), no errors. Remove → detected; reinsert after ~4 min suspended → SDR104 again, 87.5 MB/s, no errors. Pass; F5 closed.
- [x] **T-SPI1** SPI NOR on sfc0: `/dev/mtd0` present with the right size/JEDEC ID; `fw_printenv` reads the u-boot env at 0xc00000.
  - 2026-11-23: `/dev/mtd0` "spi5.0" 16 MiB, 4 KiB erase, JEDEC 5e5018 (spi-nor-generic via SFDP; u-boot: zb25lq128). `/etc/fw_env.config` `/dev/mtd0 0xc00000 0x20000` matches the board's u-boot CONFIG_ENV_OFFSET/SIZE. No env saved yet: fw_printenv "Cannot read environment" (u-boot also says bad CRC).
- [x] **T-SPI2** `fw_setenv` a test var, reboot, read it in u-boot (UART) and back in Linux; remove it.
  - 2026-11-23: User ran `saveenv` in u-boot (UART) after the power cycle; then `fw_printenv` reads the env (29 vars, `bootcmd=bootflow scan -lb`). `fw_setenv extraboardargs spienvtest=1` → reboot → `spienvtest=1` in /proc/cmdline (boot.cmd appends `${extraboardargs}`) → `fw_setenv extraboardargs` removed it (29 vars again).
  - 2026-11-23: Deferred until the user is at the UART: with no saved env and no default-env file, `fw_setenv` would write an env holding only the test var; u-boot would then load it instead of its built-in defaults (no bootcmd). Plan: in u-boot `saveenv` first (writes the defaults), then `fw_setenv extraboardargs spienvtest=1` from Linux (boot.cmd appends `${extraboardargs}` to bootargs, nothing else sets it), reboot, check /proc/cmdline, then `fw_setenv extraboardargs`.

### Ethernet
- [x] **T-ETH1** gmac0 (end0, RTL8211F addr 1) and gmac1 (end1, addr 0) link at 1000/full; MACs stable across reboots.
  - 2026-11-23: Both 1000/full; MACs 66:48:47:3e:83:52/53 (u-boot), same after reboot.
- [x] **T-ETH2** `rgmii-id` on both: 120 s iperf3 each direction per port (arp_ignore/announce + per-source routes as on the Meko), ~940 Mbit/s, zero `mmc_rx_crc_error`/rx errors in `ethtool -S`. If gmac0 fails like on the Meko, try rgmii-rxid + tx_delay.
  - 2026-11-23: Both `rgmii-id`, 120 s iperf3 per port and direction: end0 926 (to board) / 903 (from board) Mbit/s, end1 939 / 938 Mbit/s; mmc_rx_crc_error 0 on both; 1400-byte pings 0% loss. No delay tuning needed (unlike the Meko).
- [x] **T-ETH3** Link down/up (cable pull) recovers on both ports; reboot 3x, both ports come up every time (PHY reset timing).
  - 2026-11-23: 4 boots (3 reboots + 1 cold), both ports at 1000 each time, same MACs. Cable pulls: end0 down/up (7 s) and end1 down/up (9 s), both back at 1 Gbps/Full, CRC errors 0.

### USB host
- [x] **T-USB1** `lsusb -t`: drd1 xHCI has a SuperSpeed root hub; the two GL852G hubs enumerate (hub reset hog GPIO0_C3).
  - 2026-11-23: drd1 xHCI: USB2 root → GL850G (05e3:0610) → second GL850G on port 4; SuperSpeed root hub with 1 port.
- [x] **T-USB2** USB 3 stick in the stacked Type-A USB3 port enumerates at 5000M, throughput OK.
  - 2026-11-23: SanDisk Extreme Pro (BOT, not UAS) on the USB3 Type-A port at 5000M, `dd` O_DIRECT read 153 MB/s (stick-limited in BOT mode, plausibly).
- [x] **T-USB3** A device in each USB 2.0 Type-A port (via the hubs) enumerates at 480M.
  - 2026-11-23: All USB 2.0 Type-A ports filled (user): MacroSilicon capture (hub 1 port 2), MFH201 stick (hub 2 port 3), SanDisk Extreme Pro (hub 2 port 4), all 480M behind the GL850G pair; O_DIRECT reads 29.9 MB/s (SanDisk) and 17.5 MB/s (MFH201). No errors.
- [x] **T-USB4** VBUS: unbind/rebind or `regulator_summary` shows vcc5v0_host / vcc5v0_usb30_host on (PCA9535 pins 2/1).
  - 2026-11-23: PCA9535 line 1 `USB_USB30_PWREN_H` → vcc5v0-usb30-host, line 2 `USB_HOST_PWREN_H` → vcc5v0-host, both output/on.

### USB-C (AW35615 driven as fusb302, source only)
- [x] **T-TC1** fusb302 driver probes the AW35615 (device ID read, no I2C errors); `/sys/class/typec/port0` exists, power role source.
  - 2026-11-23: fusb302 driver reads device ID 0x91 from the AW35615, no I2C errors; port0 power_role [source], port_type [source]. `tcpm: Unable to find pd-revision property` (info).
- [x] **T-TC2** Sink detection with the 5V/1A PDO (Rp-1.5/default; Meko failed with Rp-3.0): plugging the USB-C stick gives attach, VBUS on (GPIO2_B6, SY6280), orientation reported.
  - 2026-11-23: RTL8156 direct: attach, source caps sent (no PD sink, repeats until SRC_READY), VBUS on, data role host, orientation reported (normal/reverse).
- [x] **T-TC3** USB 3 in normal orientation: stick / RTL8156 at 5000M, throughput OK.
  - 2026-11-23: Normal orientation: RTL8156 at 5000M, 2.5G link, iperf3 30 s: 2034 Mbit/s to the board, 1367 Mbit/s from the board (per-source route + arp_ignore/announce on the board, removed after).
- [x] **T-TC4** USB 3 in reverse orientation, and hot flips normal↔reverse: PHY re-init (`flipped=yes/no`), 5000M every time (needs dwc3 glue + usbdp part3, in Armbian).
  - 2026-11-23: Hot flip to reverse: 5000M, 2.5G, iperf3 15 s 2024 / 1376 Mbit/s. Hot flip back to normal: 5000M, 2.5G link (no iperf, server already stopped). No xHCI/PHY errors.
- [x] **T-TC5** Cold boot with the device already plugged, both orientations.
  - 2026-11-23: Reboot (warm, `systemctl reboot`) with the RTL8156 plugged in normal orientation: attach, 5000M, 2.5G link after boot; devices_deferred empty. Reverse-orientation boot skipped (user).
- [ ] **T-TC6** Device mode: USB-C cable to a host, data role swaps to device, a gadget (e.g. `g_ether` / configfs NCM) enumerates on the host. If it doesn't, note it (soft vbusvalid was dropped).
  - 2026-11-23: **Not testable here** (user has only a USB-A host). Port is source-only (`power-role = "source"`, `data-role = "dual"`; port_type [source], data_role [host] device; dwc3 drd0 OTG with role switch, no UDC registered in host role). An A-to-C cable presents Rp (source) on CC, so a source-only port never attaches. Device mode needs a dual-role USB-C host (laptop/Mac) and a PD DR_SWAP (`echo device > /sys/class/typec/port0/data_role`). Prepared: `/root/gadget-ncm.sh` on the board (configfs CDC-NCM, usb0 10.66.0.1/24; script in the session scratchpad). Cover: don't claim device mode.
  - 2026-11-23, Intel Mac (USB-C to USB-C): **no device mode in Linux; tcpm interop issue, not DT.** Contract made (Mac requests 5 V/1 A of the 1 A PDO, PD rev3), then within ~80 ms the Mac sends Get_Source_Cap_Extended (hdr 0x491) while the board, as source, runs its own Discover Identity (TX 0x19af, Rp set to SinkTxNG). tcpm ends the AMS without answering, the Mac retries twice and sends Soft_Reset (0x8d); later hard resets, and the loop repeats with VBUS cycling. The Mac never sends DR_Swap. Board Not_Supported (0xbb0) only goes out after the soft reset. Log: `/root/tcpm-mac.log` on the board. UDC `23000000.usb` exists while dwc3 is in OTG/host role (configfs gadget bound), so device mode would only need the role swap. User: stop here, don't chase it (a PD 2.0 `pd-revision` diagnostic was offered, not done).
  - 2026-12-04, Intel Mac again, with `PDO_FIXED_DATA_SWAP` (test dtb, Sashiko v2 item C): **the Mac now sends DR_Swap; device mode still fails in tcpm/fusb302.** Contract (5 V/1 A), then about 35 ms later the Mac sends DR_Swap (0x289), interrupting our Discover Identity. The board Accepts (0x7a3) and switches to usb-role device. The Mac's next message still carries Port Data Role = UFP: cycle 1 a second DR_Swap (0x489) 30 ms after the Accept, cycle 2 a Soft_Reset (0x8d) 20 ms after. tcpm logs "Data role mismatch, initiating error recovery" → PORT_RESET. After 2 cycles the port wedged in SRC_ATTACH_WAIT (no partner, Mac shows nothing). The Mac acts as if it never got our Accept (suspects: FUSB302 auto-GoodCRC / message ID around the swap; tcpm treats a role mismatch, even on Soft_Reset, as fatal). The flag is right for the DT (without it the Mac never tries a swap); the rest is tcpm, not DT. User: stop here (repeatability not checked). Log: `/root/tcpm-mac-datasw.log` on the board (capture script `/root/tcpm-capture.sh`). Cover: still don't claim device mode.
  - 2026-12-04, Intel Mac, PD 2.0 test dtb + the Charkov v2 fusb302 series (ported) + NCM gadget: **device mode worked once** (high-speed NCM, iperf3 336/357 Mbit/s), not reliable (false detach after DR_Swap unless a gadget is bound, data-role mismatch on Soft_Reset, port wedges, one Mac port stopped PD). Full story, logs and the Armbian port: [`fusb302-mac-device-mode.md`](fusb302-mac-device-mode.md). Cover: still don't claim device mode.
  - User, 2026-11-23: **u-boot UMS works** over USB-C with a USB-C to USB-A cable to the ThinkPad X13s (how Armbian gets deployed to NVMe). u-boot has no TCPM, so the dwc3 gadget plus the host's VBUS is enough there. In Linux, source-only TCPM never attaches to an A host (Rp on CC).
- [x] **T-TC7** dmesg: note "PD retry failed" or other tcpm noise (known on fusb302 boards).
  - 2026-11-23: `fusb302: IRQ: PD retry failed` bursts after attaching a non-PD sink (RTL8156), as on the Meko; harmless. `tcpm: Unable to find pd-revision property` at probe (info).

### Display
- [x] **T-HDMI1** HDMI-A-1 connected, EDID read, console + `modetest` 1080p60 stable (user confirms picture); 4K if the monitor supports it.
  - 2026-11-23: **EDID read fails** with the small TV on the HDMI port: DDC (dw-hdmi-qp internal I2C, i2c-11) ACKs 0x50, every read gives `i2c read error` / `failed to get edid`, so the modes fall back to 1024x768 (user sees a login prompt). The same TV's EDID reads fine through the A2119 (DP AUX). Next: another monitor/cable on HDMI; vendor image baseline; vendor sets `ddc-i2c-scl-high/low-time-ns` 4812/5000 (mainline hardcodes I2CM_FM_SCL_CONFIG0 0x085c085c).
  - 2026-11-23, Dell U3415W on the HDMI port: **EDID reads** (256 B), so the board's DDC path is fine and the failure is specific to the small TV's DDC (it works through the A2119, whose own DDC master is in between). 3440x1440@50 (dclk_vp0 exactly 265.25 MHz, VP0) stable (user). The sysfs `modes` list was stale until a probe (`echo detect`); userspace probes anyway (modetest -c), so possibly benign.
  - 2026-11-23, vendor baseline (6.1.172, RK15 build): the small TV on the HDMI port **also fails EDID on the vendor kernel** (`dw_hdmi_qp-rockchip 27da0000.hdmi: ddc read failed offset:0x10/0x20/0x30`, `failed to get edid`), despite its ~100 kHz DDC timing (ddc-i2c-scl-high/low-time-ns). Picture via fallback modes (user). So it's this TV's DDC with the board's DDC level shifter, not the mainline driver; nothing to fix in the DT. The Dell works on both: vendor reads its EDID (256 B, DELL U3415W), picture at 1920x1080p60 YUV444 limited (vendor mode policy; mainline ran 3440x1440).
- [x] **T-HDMI2** HDMI hotplug (unplug/replug) restores the picture.
  - 2026-11-23: Dell: HDMI cable out ~3 s and back in at the board, the running 3440x1440 modetest picture came back by itself (user); no errors.
- [x] **T-HDMI3** HDMI audio (sai6 / hdmi_sound): `speaker-test` on the HDMI card, user hears L/R.
  - 2026-11-23: ELD from the Dell (monitor_name DELL U3415W); `speaker-test -D plughw:HDMI` heard L/R correct on the Dell (user).
- [x] **T-DP1** DP alt mode, Apple A2119 → HDMI monitor: Enter Mode, pin assignment, HPD, DP-1 connected, link trained, 1080p60 `modetest` stable (user confirms).
  - 2026-11-23: A2119 → small TV (RTK '32V3H-H6A', 720p native): reverse orientation, Enter Mode OK, Apple USB3 hub at 5000M, DP-1 connected, EDID read (256 B), modetest 1280x720@60 stable (user). **Issue (kernel, not DT):** the first probe after attach kept the no-EDID fallback modes (1024x768...), so fbcon ran in a mode the TV doesn't list ("picture comes and goes"); `echo detect > .../card0-DP-1/status` re-probed and got the EDID modes. `typec_displayport: no extcon found for current port, not notifying hpd change`.
  - 2026-11-23, Dell U3415W on the A2119: EDID read, link trained HBR3 x2 (DPCD 0x100=0x1e, 0x101=0x82, lane status 0x77), **1920x1080@60 stable** (user). 3440x1440 (@50 265.25 MHz and @30 157.75 MHz) is filtered: DP0 is on VP1, which has max_output 2560x1600 on RK3576 (EVB1 and the vendor DT also use VP1, so this is a SoC limit). **2560x1440@60 unstable/no signal** (user): dclk_vp1 = 237.6 MHz instead of 241.5 (GPLL 1188 / 5; VP1 dclk can only divide GPLL, VPLL unused at 594 MHz) → F4. Also again: after swapping the TV for the Dell, DP-1 kept the TV's mode list until `echo detect > .../card0-DP-1/status` (stale probe, kernel).
- [x] **T-DP2** DP alt mode in the other orientation, and hot flips: retrain on its own, picture back.
  - 2026-11-23: A2119 + small TV: reverse → normal (picture back, EDID modes, Apple USB3 hub at 5000M) → hot flip to reverse (~1 s unplugged; picture back, 5000M), no errors. Unplugged/replugged several times in between (user).
- [x] **T-DP3** DP alt mode with a USB 3 stick on the adapter's USB-A: 5000M (pin assignment D) together with the picture.
  - 2026-11-23: SanDisk Extreme Pro on the A2119's USB-A, TV picture on: enumerates behind the Apple hub at 5000M, O_DIRECT read 174 MB/s, picture stays (user).
- [ ] **T-DP4** Cold boot with the adapter plugged: picture comes up (boot-time HPD needs the drm/connector OOB cache patch, in Armbian).
- [x] **T-DP5** HDMI and DP alt mode at the same time (VP0 + VP1), both outputs with a picture.
  - 2026-11-23: Dell on HDMI (VP0) + small TV via the A2119 in reverse orientation (VP1) at the same time: `modetest -s 76@71:2560x1440 -s 74@72:1280x720` (one shared 3840-wide fb; 3440+1280 exceeds the 4096 fb width), dclk_vp0 241.5 MHz exact, dclk_vp1 74.25 MHz; both pictures stable (user; TV shows its slice of the shared pattern, as expected). No errors.
- [x] **T-DPA1** (Armbian-only) DP audio over S/PDIF on the alt mode output: `speaker-test` on the DP0 card, user hears L/R; check the spdif3 frac mux isn't left on the gated divider (clk POST_RATE_CHANGE fix).
  - 2026-11-23: speaker-test on the DP0 card (spdif_tx3) through the A2119 → TV speakers: user heard L/R correct.

### Analog audio (ES8311)
- [x] **T-AUD1** Card "reComputer ES8311" probes; codec on i2c4 0x18, MCLK 12.288 MHz from SAI1.
  - 2026-11-23: Cards DP0, RK3576 HDMI, reComputer ES8311 (SAI1); headphone switch and jack GPIOs claimed.
  - 2026-12-04, dynamic MCLK (v3, Sashiko v2 item D; no `system-clock-frequency`, no `assigned-clock-rates`): `aplay -D hw:ES8311` opens at the exact rate every time; the clock framework re-parents `mclk_sai1_8ch_src`: 22050 → 5.6448 MHz and 44100 → 11.2896 MHz (from `clk_audio_frac_0`, 45.1584 MHz), 48000 → 12.288 MHz and 96000 → 24.576 MHz (from `clk_audio_frac_1`). With the old DT, `hw:` only gave 48000. User listened to a 440 Hz sine on `hw:` at 48k/44.1k/96k: clear, same pitch.
- [x] **T-AUD2** Headphone playback L/R correct and clean (`speaker-test -c2 -t wav`), headphone switch GPIO2_A6 follows DAPM.
  - 2026-11-23: After F1: clean (user). ES8311 is a mono DAC: `Mono DAC Source Mux` Left/Right selects the channel on both ears (verified). Defaults are silent: DAC volume 0% and Output Mode Lineout; set `DAC` 75% and `Output Mode` Headphones (UCM/userspace, not DT).
  - Mono is the hardware (user surprised, 2026-12-04: `speaker-test -c 2 -t wav` gives only "Front Left" on 3- and 4-pole headphones). The ES8311 has one ADC and one DAC; `Mono DAC Source Mux` picks the left or right I2S slot (it doesn't mix), and the single `OUT` feeds both headphone amp inputs (DT routing `Headphone Amp INL/INR` ← `OUT`; the schematic and vendor DT match). So the right channel is dropped. For music, Armbian/userspace should downmix (L+R)/2 (ALSA `route` plugin or PipeWire/UCM). Not a DT matter.
- [x] **T-AUD3** Jack detect (GPIO2_B7): plug/unplug shows as a jack event (`evtest` / `amixer` Headphone Jack control).
  - 2026-11-23: **FAIL → F1**: jack reads inverted (GPIO2_B7 high = plugged, DT says ACTIVE_LOW), so DAPM switches the headphone amp off with a headset in. With the fdtput-patched dtb: jack "on" with the headset in, switch GPIO2_A6 high, playback audible. Retest with F1 applied (patched dtb): `SW_HEADPHONE_INSERT` 0 on unplug, 1 on replug.
- [ ] **T-AUD4** Headset mic capture (MIC1, CTIA): `arecord` gives non-silent samples at a sane level.
  - 2026-11-23: Path works but needs userspace setup: with defaults (ADC HPF off, ADC Scale +24 dB) capture is a constant 0x7fff (DC offset saturates). With `ADC HPF Capture Switch` on, `ADC Scale` 0 dB, `PGA` 18 dB: idle ~-87 dBFS, speech only ~-70 dBFS (peaks ~300–3000). **Mic level is low**: check mic bias / headset pinout in the schematic or on the vendor image (T-VEN1).
- [ ] **T-AUD5** If any of AUD2/AUD4 fail: retest knowing Armbian carries the SAI "32-bit slots in provider mode" fix; note what the series depends on.

### Keys, LEDs, misc I2C
- [x] **T-KEY1** `evtest`: recovery button → KEY_VENDOR (saradc ch1 ~18 mV pressed), maskrom button → KEY_SETUP (ch0); no spurious events at idle.
  - 2026-11-23: Recovery: KEY_VENDOR events on adc-keys-1 (ch1 idle raw ~4084, pressed ~40). **Maskrom: no events → F2** (ch0 idles at ~726 mV from the boot strap; pressed raw ~40). Retest with F2 applied (keyup 728000, patched dtb): maskrom gives KEY_SETUP press/release.
- [x] **T-LED1** RGB LED: `/sys/class/leds/{red,green,blue}:*` names, each colour turns on/off; blue heartbeat default.
  - 2026-11-23: `red:indicator`, `green:indicator`, `blue:heartbeat` (PCA9535 lines 8/10/9); red and green each lit alone (user); blue heartbeat at boot.
- [x] **T-RTC1** pcf8563 rtc0: `hwclock -r/-w`, time survives a power cycle (with backup battery, if fitted); alarm IRQ (GPIO0_A5) via `rtcwake -m no -s 10`.
  - 2026-11-23: rtc-pcf8563 4-0051 → rtc0, `hwclock -w/-r` OK, alarm IRQ (GPIO0_A5) fires (count 0→1, AF cleared; minute-resolution alarm). Kept time across a poweroff (~1.5 min off): system clock set from rtc0 at boot, matches NTP.
- [x] **T-EEP1** 24c256 at 0x57 (1.8 V): readable via `/sys/bus/nvmem/devices/*/nvmem`; note contents (MAC/serial?). Don't write.
  - 2026-11-23: nvmem `4-00572` readable: ASCII `rk35xx00A0SN261800054` then 0xff (serial/board ID, no MAC). Not written.
- [x] **T-EXP1** PCA9535 at 0x21: `gpioinfo` shows the line names; LTE_RESET/LoRa lines untouched.
  - 2026-11-23: gpiochip5 `4-0021`, 16 lines named (MIPI_DPHY_CSI0_IO1, USB_*_PWREN_H, BRD_ID_WP, LTE_RESET, LoRaWan_SX1262_CS, USER_LED_R/B/G); LTE/LoRa lines inputs, untouched.
- [x] **T-HDR1** i2c3 on the header: `i2cdetect -y 3` finds the SSD1306 (0x3c); drive it (ssd130x DRM driver or userspace) if easy.
  - 2026-11-23: `i2cdetect -y -r 3` finds the SSD1306 at 0x3c. Driven from userspace (i2ctransfer: init sequence + a 16x8-pixel checkerboard), no I2C errors. User: checkerboard shown.
  - 2026-11-23: `i2cdetect -y -r 3` finds the SSD1306 at 0x3c. Driving it still to do.
- [x] **T-HDR2** (optional) uart5 / spi3 on the header: not wired; just confirm they stay disabled and don't conflict.
  - 2026-11-23: uart5 (serial@2ad80000) and spi3 (spi@2ad20000) disabled, no spidev; i2c3 okay.

### GPU / NPU / fan / thermal
- [x] **T-GPU1** Panfrost probes (Mali-G52), `pd_gpu` holds vdd_gpu_s0 (`regulator_summary`), kmscube renders on HDMI (user confirms), GPU devfreq scales.
  - 2026-11-23: Panfrost probes (Mali-G52 r1, id 0x7402, 3 shader cores), Mesa 25.0.7 GLES 3.1. GPU domain on during rendering; vdd_gpu_s0 712 mV, held by the domain (pd_gpu domain-supply) and the GPU. Devfreq 200 → 900 MHz under glmark2 (off-screen), back to 200 at idle; no errors. glmark2 terrain 10 FPS, refract 2 FPS, jellyfish 99 FPS (refract looks slow; userspace/driver, not DT). kmscube running on DP-1 via the A2119: user: spinning cube, smooth.
- [x] **T-NPU1** (Armbian-only) rocket probes both cores, `/dev/accel/accel0`; `pd_npu` holds vdd_npu_s0.
  - 2026-11-23: rocket bound to 27700000.npu and 27708000.npu, `/dev/accel/accel0`; npu domains runtime-off at idle. pd_npu domain-supply in regulator_summary. Load test pending (T-NPU2).
  - 2026-11-23: confirmed under load by T-NPU2 (both cores, IOMMUs, domains; no errors).
- [x] **T-NPU2** (Armbian-only) Mesa Teflon docker (as on the Meko) MobileNet v1 classification works, record ms/inference. Check first that the image's Mesa supports RK3576.
  - 2026-11-23: **Blocked on userspace.** `ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker:latest` has Mesa 26.2.0-devel (aee10432272, 2026-05-13) with no RK3576 support (no DRM_ROCKET_GET_PARAM, no 3576 in the rocket driver), so it builds RK3588 jobs: `rocket 27700000.npu: NPU job timed out`, `rk_iommu 27702000.iommu: Enable stall request timed out` / `Error during raw reset`, scores all 0. Needs the Mesa side of the RK3576 rocket v17 series (Jiaxing Hu). The kernel side (binding, both cores, IOMMUs, domains) probes.
  - 2026-11-23: asked the `mesa-teflon-etnaviv-rocket-docker` session (Remote Control) for RK3576 support. Its plan: a separate `:rk3576` tag built from the author's dev tree github.com/gahingwoo/mesa-rk3576 (branch rk3576, 1f0de937, Mesa 25.3-based), plus a patch: v17 UAPI header, and `rkt_detect_soc()` tries DRM_IOCTL_ROCKET_GET_PARAM HW_VERSION first, then sysfs. `:latest` stays RK3588. Not mesa!43804 (gahingwoo:rk3576-main): it declines depthwise/pointwise/image-input convs, so MobileNet would run on CPU. Launcher prints the Mesa commit; `ROCKET_SOC=rk3576|rk3588` forces the SoC. Waiting for the tag/commit (push needs that session's user OK); then run `docker run -i --rm --privileged ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker:rk3576`.
  - 2026-11-23: **PASS** with `ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker:rk3576` (sha256:0c0c9636100344dd59338d49b58890a9da12e9b9e97a9fb21bb3fa4b757ba17b; Mesa gahingwoo/mesa-rk3576 1f0de937 + GET_PARAM patch, image repo commit 54b1ee2) on edge 7.4.0-rc4: `rocket: SoC RK3576 (detected via GET_PARAM ioctl)`. All 28 convs (15 CONV + 13 DWCONV) delegated to the NPU (AVGPOOL/RESHAPE/SOFTMAX not). MobileNet v1: 0.870588 military uniform, 5.18 ms/inference (RK3588 Meko: ~12.7 ms on :latest). No rocket/iommu messages in dmesg. Results sent back to that session.
- [x] **T-FAN1** (Armbian-only) pwm-fan: off at idle, steps up with the package_thermal trips under load (stress), tach RPM plausible (pulses-per-revolution 4?).
  - 2026-11-23: pwm-fan: idle pwm 32 (~670 rpm, trip0 35 °C already crossed at 36 °C idle, so never fully off), at 45 °C pwm 48 (~1120 rpm), back down after the load. Tach plausible.
- [x] **T-THM1** tsadc: all thermal zones read sane values; no critical trips under a 10 min stress with the fan.
  - 2026-11-23: 6 zones sane (36–38 °C idle); 3 min stress-ng (user: 3 min only): max 50 °C big / 49 little / 45 package, no throttling.

### Vendor baseline (only when needed)
- [x] **T-VEN1** For any failing item, compare on the Seeed vendor 6.1 image (same board): AW35615 behaviour, audio levels, Ethernet delays, DP alt mode.
  - 2026-11-23: vendor 6.1.172 (Armbian, RK15) booted via extlinux: adc keys + jack OK (see Vendor DT section); small TV EDID fails there too (T-HDMI1). Mic level and DP alt mode not compared.

### Wrap-up
- [x] **T-END1** Fold results into the DTS if anything changed (Armbian DT commit + series amend), rerun CHECK_DTBS / dt-check-style / `b4 prep --check`.
  - 2026-11-23: F1 (hp-det ACTIVE_HIGH) + F2 (adc-keys-0 keyup 728000) amended into the series DTS commit (backup `backup/b4-recomputer-rk3576-pre-board-fixes-20261123`) and folded into the Armbian "DT from the upstream submission" commit with two new bullets (backup `backup/extensions-pre-recomputer-rk3576-board-fixes-20261123`); byte-identical again. CHECK_DTBS W=1 and dt_binding_check clean; dt-check-style strict report identical to before (documented exceptions only); 728000 has precedent (non-1.8 V keyup on 9 Rockchip boards). `b4 prep --check`: MAINTAINERS warning + missing SoB (user adds).
- [x] **T-END2** Fill the cover's "Tested on the board" sentence and the DP alt mode paragraph from the checked items; links [1]–[3] for Sebastian's series.
  - 2026-11-23: Cover filled: DP alt mode paragraph (A2119, both orientations, hot flips, USB 3.0 on the adapter, together with HDMI; needs [1]–[3]), tested list (NVMe via SPI U-Boot, both GbE, HDMI + audio, USB 3.0/2.0 Type-A, Type-C USB 3.0 both orientations, DP alt mode, microSD, headphones + jack detect, RTC, EEPROM, keys, LEDs, GPU, header I2C); not claimed: device mode, mic, NPU. Links [1] dwc3 glue v19, [2] usbdp part3 v18, [3] dw-dp v12 (cover msgids verified on lore), [4] schematic.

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
9. `... AIC8800 SDIO Wi-Fi and UART Bluetooth (Armbian-only)` (2026-11-23): Fn-Link FCS960K (AIC8800D80) on `&sdio` (sdmmc1 M0, SDR104, vqmmc vcc_1v8_s3 = module VCCIO_WL, vmmc vcc_3v3_s3), mmc-pwrseq-simple (WL_REG_ON GPIO1_C6 active low, 200 ms, 32k LPO from the PCF8563 clkout: R72 fitted, SoC CLK1_32K_OUT R71 DNP), `pcf8563:` label on the RTC; same reference design as ArmSoM Sige5. Bluetooth: `&uart4` M1 with RTS/CTS (H4 at 1500000, attached from userspace, as H96 MAX M9 with the same pins). WIFI_PWREN_L (GPIO0_D1) not described (Q18 DNP, R249 0R); Wi-Fi host wake (GPIO0_B0) and BT GPIOs not described.
10. `recomputer-rk3576-devkit: AIC8800 SDIO Wi-Fi and Bluetooth on edge too`: board conf enables `radxa-aic8800` for non-vendor too (stale "no aic8800 for > v7.0" TODO dropped), plus the vendor-include AIC8800 tweaks for non-vendor (bluez/rfkill/bluez-tools, fdrv options, btlpm modules-load, `aic-bluetooth` on ttyS4 + service), behind SEEED_AIC_BLUEZ_ENABLE. Backups: `backup/extensions-pre-recomputer-rk3576-bt-20261123`.
- Wi-Fi test (2026-11-23, edge): SDIO card c8a1:0082/0182 at UHS SDR104 198 MHz 1.8 V (tuned phase 258); radxa aic8800-sdio-dkms 5.0+git20260123.5f7be68d-11 builds on 7.4.0-rc4 (installed by hand with dkms + local headers), firmware uploads, wlan0 scans 13 BSS on 2.4 + 5 GHz; user configured netplan Wi-Fi, associates on 5 GHz. Bluetooth (same day): `hciattach -s 1500000 /dev/ttyS4 any 1500000 flow nosleep` → hci0 (BD E4:85:FB:DE:59:37, 41 cmds, 0 errors), bluetoothctl power on + 15 s scan finds 18 devices; with aic-bluetooth.service + modules-load installed by hand on the board, hci0 comes up at boot. Not tested: throughput, BT pairing/audio, suspend.
- **Series nits fixed 2026-11-23 (user: fix now):** `&uart5` moved after `&uart0` (was between `&tsadc` and `&u2phy0`; all 50 top-level `&label`s now sorted), `&uart0` now pinctrl-names before pinctrl-0 like the rest. Amended into the series DTS commit (SoB kept; backup `backup/b4-recomputer-rk3576-pre-uart-order-20261123`); CHECK_DTBS W=1 + dt_binding_check clean, dt-check-style +1 property-order (the documented names-first exception), `b4 prep --check` only MAINTAINERS. Armbian submission DT commit re-synced (byte-identical), later commits replayed (Wi-Fi/BT commit conflict resolved); backup `backup/extensions-pre-recomputer-rk3576-uart-order-20261123`. Compiled DT unchanged (decompiled dtb identical). dt-check-style doesn't check top-level `&label` order: check it by hand.

Dropped (user, 2026-11-23):
- rk35xx-1256 inno-usb2 soft vbusvalid (lore v5 2025 and the Collabora copy): conflicts with megi's `rk3399-usbc-phy-phy-rockchip-inno-usb2-Decrease-delay-between-po.patch` on the initial otg_sm_work delay (500 ms vs 0). Its author called it "abandoned, maybe unnecessary" on v5 (couldn't reproduce the Type-C enumeration problem on Sige5/RK3588). Megi's patch (rk3399 TCPM charger detection) stays. Revisit only if USB-C device mode fails on this board.
- rk35xx-1258 rockchip-dfi v4 + Collabora DFI clk/dts: conflicts with Armbian's rk3562-0021 DFI and rk3328 dmc patches, and needs 09d77df766c9f (linux-next). Revisit when upstream.

- Lore sources: b4 dumps via `30-armbian-b4.sh ext`. Collabora-only (not on lore): typec mux switch array (c28c98098a709), tcpm SNK_WAIT vbus_never_low (12415b27f849b), realtek reset/re-init (f8b1e58affab2, 2fa49d2edb13f), vop2 clock-rate check (5db9201af4548), rk3576 dp0-sound (665d5e9f9d8ab). Appended as `git format-patch --zero-commit`.
- Backup of the old history (same final tree): `backup/extensions-pre-recomputer-rk3576-history-rework-20261123`; older intermediate backups `backup/extensions-*-recomputer-rk3576-*-20261123`.
- Local check: `compile.sh rpardini-generic kernel BOARD=recomputer-rk3576-devkit BRANCH=edge`: 400/400 patches applied, DTB builds (same final tree as the reworked history). The first run had failed on 1248 (vs 912), 1256 (vs megi's rk3399 patch) and 1258 (vs rk3562 DFI); all three resolved as above.
- u-boot `v2026.07/dt_upstream_rockchip/rk3576-recomputer-devkit.dts` not synced (its dts/upstream may lack the dp0/usbdp labels).
