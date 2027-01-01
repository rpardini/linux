<!-- notes: excerpt of old text -->
# K11: Armbian commits (history as of 2026-11-23)

Cut from the old note: the other sections. Full text: `git show 4944910:notes/kernel/rk3576-recomputer-devkit.md`.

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
