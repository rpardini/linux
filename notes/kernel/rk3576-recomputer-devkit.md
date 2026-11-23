# K11: Seeed reComputer RK3576 Dev Kit upstream DT

- Branch `b4/rk3576-recomputer-devkit` (b4 prep, cover strategy commit), worktree `kernel-rk3576-recomputer-rk3576-devkit`, base `kernel-mmind/v7.5-armsoc/dts64` (9dc1e2851750e). Created on v7.4-rc4 on 2026-11-23, rebased onto mmind the same day for the `pd_gpu` label. Backup: `backup/b4-recomputer-rk3576-pre-mmind-rebase-20261123`.
- Goes out before K10 (reComputer RK3588).
- Series: 1. `dt-bindings: arm: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`, 2. `arm64: dts: rockchip: Add Seeed Studio reComputer RK3576 Dev Kit`. The `seeed` vendor prefix exists already.
- Board: no SoM. Storage is SPI NOR + microSD + NVMe, no eMMC. The vendor tree's `rk3576-recomputer-som*.dtsi` belong to the different "industrial" product. Don't mix them up.
- Sources: Armbian `rockchip64-7.4/dt/rk3576-recomputer-devkit.dts` (= old fork branch `mainline/recomputer-rk3576-devkit`), vendor `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2:arch/arm64/boot/dts/rockchip/rk3576-recomputer-rk3576-devkit.dts`.

## Resume here

- Series prepared, not tested on the board yet. User builds Armbian edge in CI from `extensions`, then flashes via UMS from another machine.
- Before sending: board tests (below), fill in the RAM line (`TODO sizes`) in the DTS commit message, cover letter, user adds SoB, `b4 prep --auto-to-cc`, `b4 send -o`.

## Decisions (user, 2026-11-23)

- File name `rk3576-recomputer-devkit.dts`: precedent drops the SoC when the product name repeats it (firefly,roc-rk3576-pc → rk3576-roc-pc, lckfb,tspi-3m-rk3576 → rk3576-lckfb-tspi-3m). Compatible stays `seeed,recomputer-rk3576-devkit`.
- RGB LED: 3 gpio-leds `led-0/1/2` (color + function; u-boot preboot names unchanged).
- Keep i2c3 (40-pin header; user has an SSD1306 OLED on it), spi3/uart5 (disabled, header/miniPCIe mux).
- ES8311 analog audio stays upstream even if it needs the Armbian SAI fix (`rk3576-0015`); mention in the cover if so.
- DP alt mode upstream if it tests OK.
- `pd_gpu` domain-supply upstream: driver in linux-next (8b2e3ed31c3de, pmdomain), label in mmind (ac5f8e47fcb2e) → series based on mmind dts64.
- Armbian-only: PWM fan (no PWMv4 upstream), NPU (rocket/pmdomain v17), DP audio (dw-dp audio + dtsi dp0-sound).

## Changes vs the Armbian DT

- Fan, its pinctrl, `pwm0_2ch_0` and the package_thermal trips/maps removed (Armbian commit re-adds them).
- DP alt mode: `&dp`, `dp0_in` ← `vp1_out_dp` (endpoint@a), `dp0_out` → usbdp_phy port@2; usbdp_phy `ports` (0 SS out, 1 SS in, 2 DP in, 3 DP/AUX out → connector SBU port@2); usb_drd0 SS goes via the PHY. Labels and structure as RK3576 EVB1 in mmind (55d1d74d62a79, Alexey Charkov).
- DP altmode vdo `0x00001c46` (DFP_D, HBR3, receptacle, pin C/D/E) instead of 0xffffffff, as EVB1 and Sebastian's 178357742edd7. **K30 (Meko) still has 0xffffffff: consider for a v3.**
- `&pd_gpu { domain-supply = <&vdd_gpu_s0>; }`.
- `dr_mode = "otg"` dropped from usb_drd0 (default), as EVB1.
- LED nodes led-0/1/2; SD: `cap-mmc-highspeed` dropped (c7502a4308774); `gpio` (not `gpios`) on all fixed regulators; realtek,clkout-disable after the reset props; blank lines before child nodes; regulator node order per dt-check-style.
- u2phy0_otg has no phy-supply (good: see mmind 1b0bcdaa4de97, CM5-IO VBUS fix).

## Checks (2026-11-23, on mmind dts64)

- CHECK_DTBS W=1: clean. dt_binding_check rockchip.yaml: clean.
- dt-check-style strict: only the documented Rockchip exceptions (pinctrl-names before pinctrl-0, no blank before status, rk806 dcdc→pldo→nldo, VOP2 EP unit addresses, adc-keys linux,code before press-threshold, binding-fixed clock_in_out / simple-audio-card,*).
- `b4 prep --check`: only MAINTAINERS + missing SoB.

## Board tests (todo)

| What | Result |
|---|---|
| boot / dmesg clean | |
| gmac0 / gmac1 `rgmii-id` (iperf3 both ways, CRC counters; on the Meko gmac0 rgmii-id failed) | |
| SPI NOR (mtd0, fw_printenv) / microSD / NVMe | |
| USB 3.0 host (drd1), USB 2.0 hub ports (hub reset is a gpio-hog; find the hub chip with lsusb, maybe describe it as onboard USB device) | |
| USB-C: host/device, both orientations, PD. Dual role + try-sink + 5V/3A source PDO as vendor: on the Meko, fusb302 with Rp-3.0 never detected sinks. Fall back to source-only 5V/1.5A (EVB1: source, 2A) if detection fails | |
| USB-C DP alt mode (Apple A2119 USB-C→HDMI), both orientations, USB 3 on the adapter | |
| DP audio (Armbian) | |
| HDMI out + audio | |
| ES8311 headphone + mic; with/without SAI fix | |
| adc-keys: press-threshold 1.75 V vs keyup 1.8 V is suspicious; measure SARADC ch1 pressed/idle, fix threshold (others use ~17 mV) | |
| RTC pcf8563, EEPROM, PCA9535, LEDs | |
| GPU (Panfrost, pd_gpu domain-supply holds vdd_gpu_s0) | |
| NPU (Armbian): Mesa Teflon docker as on the Meko | |
| fan (Armbian) | |
| i2c3 SSD1306 on the header | |

## Armbian (armbian-build `extensions`, 2026-11-23, on top of b53cfb2a7)

1. `rockchip64-7.4: recomputer-rk3576-devkit: DT rework for upstream submission`: DT byte-identical to the series. Keep in sync on every revision.
2. `... PWM fan (Armbian-only)`
3. `rockchip64-7.4: USB-C fusb302/tcpm/typec fixes`: rk35xx-1248..1254; drops the old `912-usb-typec-tcpm-fusb302-drain-rx-fifo-on-tx_success-gcrcsent.patch` (user's own, same problem, conflicts with Charkov's 1248)
4. `rockchip64-7.4: realtek PHY reset after clock enable, re-init after reset`: rk35xx-1255
5. `rockchip64-7.4: rk3576 clk platform device, vop2 clock rate check`: rk35xx-1257, rk3576-0020

Dropped (user, 2026-11-23):
- rk35xx-1256 inno-usb2 soft vbusvalid (lore v5 2025 and the Collabora copy): conflicts with megi's `rk3399-usbc-phy-phy-rockchip-inno-usb2-Decrease-delay-between-po.patch` on the initial otg_sm_work delay (500 ms vs 0). Its author called it "abandoned, maybe unnecessary" on v5 (couldn't reproduce the Type-C enumeration problem on Sige5/RK3588). Megi's patch (rk3399 TCPM charger detection) stays. Revisit only if USB-C device mode fails on this board.
- rk35xx-1258 rockchip-dfi v4 + Collabora DFI clk/dts: conflicts with Armbian's rk3562-0021 DFI and rk3328 dmc patches, and needs 09d77df766c9f (linux-next). Revisit when upstream.
6. `... DP audio over S/PDIF on USB-C DP alt mode`: rk3576-0021 (dtsi dp0-sound, Collabora) + board dp0_sound/spdif_tx3
7. `... NPU (Armbian-only)`: pd_npu domain-supply, rknn cores + IOMMUs

- Lore sources: b4 dumps via `30-armbian-b4.sh ext`. Collabora-only (not on lore): typec mux switch array (c28c98098a709), tcpm SNK_WAIT vbus_never_low (12415b27f849b), realtek reset/re-init (f8b1e58affab2, 2fa49d2edb13f), vop2 clock-rate check (5db9201af4548), rk3576 dp0-sound (665d5e9f9d8ab). Appended as `git format-patch --zero-commit`.
- Backups: `backup/extensions-pre-recomputer-rk3576-dt-update-20261123` (before rewriting the DT commit), `backup/extensions-pre-recomputer-rk3576-drops-20261123` (before dropping 912/1256/1258).
- Local check: `compile.sh rpardini-generic kernel BOARD=recomputer-rk3576-devkit BRANCH=edge`. The first run failed on 1248 (vs 912), 1256 (vs megi's rk3399 patch) and 1258 (vs rk3562 DFI); all three resolved as above.
- u-boot `v2026.07/dt_upstream_rockchip/rk3576-recomputer-devkit.dts` not synced (its dts/upstream may lack the dp0/usbdp labels).
