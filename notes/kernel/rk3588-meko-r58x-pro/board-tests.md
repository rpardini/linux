<!-- notes: excerpt of old text -->
# K30: board tests

Cut out of the old K30 note; SD, DP audio, HDMI-In and U-Boot are in their own files. Full text: `git show 1d4dc68:notes/kernel/rk3588-meko-r58x-pro.md`.
As written then: check [README.md](README.md) for what is true now.

## Board tests (user)

First boot on 2026-11-18, Armbian bleedingedge 7.4.0-rc3, board at 192.168.66.175.


| What | Result |
|---|---|
| boot / dmesg clean | 7.4.0-rc3 bleedingedge boots, LCD overlay applied. dmesg is clean except for the pcie2x1l0 pin conflict (fixed, see below) |
| gmac0 / gmac1 (iperf3 both directions) | gmac0 `rgmii-id` **fails** (RX CRC errors, then end0 dead, 2 of 2 boots). gmac0 `rgmii-rxid`+0x44: clean. gmac1 `rgmii-id`: clean. gmac1 rxid+0x42: clean. ~945 Mbit/s each way in the clean cases |
| eMMC (HS200) | OK, HS200 8-bit at 187.5 MHz |
| SD card | **dropped from v1** (see below) |
| NVMe (pcie3x4) | OK (WD SN570) |
| SATA | ahci probes, link down (no disk?) |
| USB2 ports / USB3 host2 port | host2 xhci has SS (5000M); host1 is HS only, as intended. Devices not yet tested |
| Type-C host + device, both orientations, PD | host 5 Gbps OK in normal orientation; reverse works only after a usbdp PHY re-init (driver issue, see below). Port is source-only |
| Type-C DP altmode | dropped from the series (untested) |
| HDMI0 out (+ audio) | HDMI-A-1 connected; HDMI0 sound card present |
| DP out (dp1) | OK: HPD on GPIO3_D5 (dp1m0) follows the plug, EDID read (Dell U3415W), link trains at HBR2 x4 (monitor asks for swing level 3). The 1080p modetest pattern is stable with the monitor on the DP input. It flashed in the monitor's PIP mode, and the Dell drops HPD when DP isn't its active input. AUX timeouts only while HPD is low |
| HDMI-in (v4l2) | video nodes present |
| es8388 headphones | **Jack is on LOUT2/ROUT2, see "Resume here" 2026-12-04.** OK (2026-11-19, final dtb): speaker-test L/R correct and clean. Level is low with old Apple 4-pole in-ears, and only plays when the plug is fully seated (the earlier "silent" runs were most likely plug seating, not a codec latch). In-phase vs out-of-phase L/R only slightly different, so not a clear CTIA/OMTP mismatch |
| es8388 mic | Routing correct: the jack mic is on **LINPUT2** (as in the DT). RINPUT2 is silent. **Capture needs ES8388 reg 0x2B = 0x80 (`slrck`, ADC uses DACLRC)**: without it, SDI0 stays high and every sample is -1 (checked with GPIO1 EXT_PORT sampling: only MCLK/SCLK/LRCK toggle). The upstream es8328 driver never writes 0x2B; the vendor es8323 driver writes 0x80. Driver gap, not DT: keep the DT as it is (user, 2026-11-19); a driver fix can be a separate series. Speech level weak at +12 dB PGA (~-55 dBFS) |
| GPU (Mali-G610) | 2026-11-20: panthor probes; kmscube (Debian, installed with user OK; `sleep N \| kmscube -D /dev/dri/card1`, it quits on stdin EOF) renders via Mesa 25.0.7 Panfrost, GLES 3.1, spinning cube seen by the user on DP-1 and on HDMI-A-1. kmscube has no connector option: force the other one off with `echo off > /sys/class/drm/card1-DP-1/status`, then `detect` |
| RTC hym8563 | OK, rtc0 reads time |
| WiFi BCM43752 / BT | OK after the reset fix (GPIO1_B4): enumerates, scans. BT hci0 OK |
| LEDs, vol keys, recovery key | 3 LEDs, power on. evtest (2026-11-19): volume dial gives clean KEY_VOLUMEUP/DOWN pairs; recovery (button nearest the USB 3.0 Type-A) gives KEY_VENDOR, SARADC ch1 ~4085 idle / 39-44 pressed (~17-19 mV). The other button is the hardware reset (not in DT) |
| RS232 (uart3) / RS485 (uart0) | |
| NPU | 2026-11-20: Mesa Teflon/Rocket MobileNet v1 (`ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker`): first run failed (`vdd_npu_s0: disabling` at ~32 s, then "failed to set domain 'nputop' on" + NPU job timeouts). **Fix: `&pd_npu { domain-supply = <&vdd_npu_s0>; }`**, which the original Armbian DT already had and the 2026-11-18 rework had dropped (14 of 17 upstream RK3588 NPU boards have it; amended into the dts patch, backup `backup/b4-meko-r58x-pro-pre-pd-npu-20261120`, and in Armbian). After: regulator stays on, classification OK (military uniform 0.87, ~12.7 ms/inference) |

### Ethernet delay tests (2026-11-18)

- Method: on the board, set `arp_ignore=1`/`arp_announce=2` plus per-source policy routes (both ports are on one subnet, so otherwise all TX goes out through end0). Then a 120 s iperf3 run from this VM per port and direction, followed by pings to the gateway (`-I`, 56/1400 bytes) and `mmc_rx_crc_error`. Script: session scratchpad `ethtest.sh`.
- A, both `rgmii-id`: end0 had 1011 CRC errors during the first run, then 100% loss. The first boot also had 315 CRC errors and lost pings.
- B, both rxid (0x44/0x42): everything clean.
- C, gmac0 rxid 0x44 + gmac1 `rgmii-id`: everything clean. This is what the series uses.
- Precedent for rxid+tx_delay with a comment: YY3588 (66f407e2c3b9), QuartzPro64, OPi 5.
- The board currently boots this dtb. The CI dtb is saved as `/boot/dtb/rockchip/rk3588-mekotronics-r58x-pro.dtb.orig-ci`.

### Type-C tests (2026-11-18)

- A USB-C stick (works on other hosts) and a USB-C 2.5G NIC were used.
- fusb302 (ID 0x91) only saw `cc1=Rd` once, briefly, on the first plug. The flow was SRC_ATTACH_WAIT → Try.SNK → SRC_TRYWAIT_UNATTACHED, then CC went Open. After that it sees nothing on either CC, in either orientation:
  - TOGSS stays 0 (toggle running) and there are no IRQs (pin high).
  - Setting `preferred_role=source` and restarting the port didn't help.
  - Most mainline RK3588 fusb302 boards use `try-power-role = "source"`; this DT and the vendor's use `"sink"`.
- Forcing VBUS on (GPIO4_A7 through devmem) sets fusb302 STATUS0.VBUSOK, so VBUS sensing on this connector is wired. But with usb_role=host, neither the HS nor the SS xHCI port sees a connect (portsc RxDetect). Reverted afterwards.
- The old Armbian DT had no fusb302: vcc5v0_otg always-on, usb_host0_xhci `dr_mode = "host"`, `u2phy0_otg` commented "for fc000000.usb UDC", usbdp_phy0 `dp-lane-mux = <2 3>`.
- Vendor DT: dp0 is `disable`d, so DP alt mode was likely never functional there either.
- **Root cause of no detection:** the source PDO was 5V/3A, so tcpm used Rp-3.0. With Rp-3.0 the fusb302 hardware toggle never reports a sink: TOGSS stays 0, tested by hand over i2c with every POWER setting. With Rp-default or Rp-1.5 it reports SRC on CC2 right away. Manual MDAC sweep: CC lines float at about 0 V and the partner's Rd reads about 1.64 V. Fixed in the series: `power-role = "source"` (the user confirmed the board can't be powered from USB-C), `source-pdos` 5V/1.5A (as on Jaguar), no try-power-role or sink PDOs.
- With that fix: attach, orientation, VBUS and host role all work. A USB-C 2.5G NIC enumerates at 5 Gbps in normal orientation.
- **Reverse orientation:** tcpm reports `reverse` and the usbdp PHY flags "re-init required", but the PHY is only re-initialized from `rk_udphy_power_on()` (dwc3 phy_init). With a dwc3 rebind plus `usb_role=host`, the log shows "reinit PHY ... flipped=yes" and the NIC enumerates at 5 Gbps in reverse. So the wiring is fine in both orientations, and the problem is in the driver: the usbdp/dwc3 path doesn't re-init on orientation change. Under the old Armbian DT (no fusb302) reverse didn't work at all.
- **Decision (user):** drop DP alt mode from the series (untested; the vendor DT has dp0 disabled). dp0, altmodes, SBU dc GPIOs and usbdp_phy0 port@2/@3 are removed, and the full-size DP is now DRM `DP-1`. The reverse-orientation limitation is noted in the cover letter.

### Type-C reverse orientation, root cause (2026-11-19)

- Known upstream issue. Sebastian Reichel's usbdp series lists it from the start ("Switching the USB-C connector orientation during hotplug breaks USB3 speed, as the PHY is not being re-initialized"); Sashiko flagged our exact case on several versions.
- Merged in 7.4: only the flag (`phy_needs_reinit`, part 2). USB3 re-init happens only via dwc3 `phy_init` (probe/rebind), which matches what we saw.
- Pending fix: usbdp part3 v18 `<20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com>` ("Re-init PHY on mux change") + dwc3 Rockchip glue v19 `<20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com>` (USBDP PHY reset quirk). The re-init goes through the mode-switch path (`typec_set_mode`).
- Sebastian, part3 v18 cover: orientation-switch without mode-switch is a DT bug ("mode-switch should be added"; jaguar is one of the two upstream DTs doing it). **Series now has `mode-switch` on usbdp_phy0** (user, 2026-11-19; backup `backup/b4-meko-r58x-pro-pre-mode-switch-20261119`). CHECK_DTBS clean.
- Vendor kernel 6.1.172 (installed alongside, extlinux menu): reverse orientation enumerates at 5000M on hotplug with no rebind. It re-creates the xHCI on attach (new xhci-hcd instance), i.e. dwc3 re-init → PHY re-init. Wiring is fine both ways.
- Cover: point to the pending fix with lore links, not our own analysis (user).
- Tested with Sebastian's series on the board (2026-11-19/20): hotplug normal/reverse/normal, PHY re-init `flipped=yes/no` each time, SuperSpeed every time; cold boot reverse OK. Tested-by tags to send: [`tested-by-pending.md`](../tested-by-pending.md).

### Vendor kernel audio (2026-11-19)

- Vendor driver sets 0x2B = 0x80 (slrck) itself. Capture works; jack mic on LINPUT2 (left) at the same weak level as mainline+slrck (~-50 dBFS speech, -62 floor). Confirms DT routing.
- Vendor headphone playback does not work at all: the vendor DT's card routing ("Headphone" ← LOUT1) doesn't connect to the es8323 driver's widgets (Headphone "in 0", Left Out 1 "out 0"), so DAPM never powers the DAC.
- Mainline es8328 labels Output 1 as -30 dB/1 dB steps; the register (and vendor es8323) is -45 dB/1.5 dB steps.

### Board boot setup (2026-11-19)

- DP alt mode retest prepared (2026-11-20, user looking for a USB-C→DP cable): worktree branch `test/meko-dp-altmode-20261120` = series + the dropped altmode blocks (dp0/VP1, connector altmodes + SBU port@2, usbdp_phy0 SBU dc GPIOs + port@2/@3; sdmmc stays out). CHECK_DTBS clean. On the board as extlinux entry `mainline-altmode` (`rk3588-mekotronics-r58x-pro-altmode-test.dtb`, built with `DTC_FLAGS=-@` so the LCD overlay applies). Needs dw-dp v12 OOB HPD (in the Armbian kernel).
- Worktree dtbs built without `DTC_FLAGS=-@` have no `__symbols__`; the LCD overlay then can't apply.
- DP alt mode test (2026-11-20), USB-C→DP cable to the Dell's full-size DP input:
  - Mainline (`mainline-altmode`): Discover Identity/SVIDs (0xff01)/Modes (VDO 0x405) → Enter Mode → DP Status → DP Configure OK; PHY "reinit ... USB3=off and DP=on (4 lanes)", `flipped=no` and (after flipping the USB-C end) `flipped=yes`; partner `configuration: sink`, pin assignment C. OOB HPD reaches dw-dp ("Force HPD connected=no" on unplug). But the adapter never sends an Attention with HPD: `hpd=0`, DP connectors disconnected, monitor "no DP cable".
  - Vendor kernel with dp0 enabled (`vendor-dp0` extlinux entry, fdtput copy of the vendor dtb: dp0 + VP1 endpoint + route-dp0 okay): same VDM sequence, same missing HPD.
  - **The cable is dead**: it doesn't work on another host either (user). Board side looks fine both ways; inconclusive for a picture. DP alt mode stays out of v1 unless a working cable turns up; test setup (branch `test/meko-dp-altmode-20261120`, extlinux `mainline-altmode`/`vendor-dp0`) is kept for that.
- **DP alt mode test 2 (2026-11-20): works.** Apple USB-C Digital AV Multiport Adapter (05ac:1463 billboard, 05ac:1017/1018 hubs; HDMI only plugged in, no power in, nothing on USB-A) → small HDMI monitor (EDID "RTK 32V3H-H6A", native 1080p60, preferred DTD 720p).
  - Branch `test/meko-dp-altmode-v2-20261120` = local v2 (Sashiko fixes) + the altmode commit picked from `test/meko-dp-altmode-20261120` (clean pick). CHECK_DTBS: only the `pcie@fe150000` / `pcie-ep@fe150000` unique_unit_address warning from `rk3588-extra.dtsi`. Installed on the board as `rk3588-mekotronics-r58x-pro-altmode-test.dtb` in the bleedingedge dtb dir (v1-based one kept as `.v1-20261120`); kernel 7.4.0-rc3-bleedingedge.
  - Partner modes: DP (SVID ff01, VDO 0xc05: pin assignments C, D) + two Apple SVID 05ac modes. Adapter picks **pin assignment D** (2 DP lanes + USB3); orientation reverse. `hpd=1`.
  - DPCD: rev 1.4, max HBR3, 2 lanes; DP branch OUI 00-10-fa "cHDMIb" (Apple DP→HDMI). With dp0 enabled, the Type-C output is DRM `DP-1` (fde50000, VP1) and the full-size DP becomes `DP-2`.
  - fbcon came up at 720p; `modetest -M rockchip -s 87@84:1920x1080-60`: stable 1080p60, perfect picture (user). The adapter's USB3.1 hub enumerates at 5 Gbps in reverse orientation after the mode change (usbdp part3 re-init path).
  - **Boot-time HPD race:** the adapter's DP Status/Attention with HPD arrives at ~3.2 s, before dw-dp (module) binds at ~5.0 s; typec_displayport logs "no extcon found for current port, not notifying hpd change" and nothing re-checks HPD later, so DP-1 stays disconnected after a cold boot. Workaround: `echo 0 > /sys/class/typec/port0-partner/port0-partner.0/active; echo 1 > .../active` (or replug). Driver issue (dw-dp OOB HPD / typec_displayport), not DT.
    - Correction (later the same day): "no extcon found" is harmless noise. Once dw-dp is bound, OOB HPD works: after a hot replug/flip, dw-dp retrains on its own (`0x100 <- 1e 82`, HBR3 x2) and the picture comes back. Only the very first HPD at boot (before dw-dp binds) is lost.
  - **USB-A on the adapter** (SanDisk Extreme Pro, 0781:5588):
    - First plug (reverse orientation): enumerated at 5 Gbps, one SS reset + READ I/O error, dropped after ~17 s; adapter SS hub "set hub depth failed", xHCI port power cycle, stick fell back to 480M. The picture glitched and then went "no signal" with DRM still reporting DP-1 connected/enabled; no Type-C/PD or PHY events logged (drm debug was off). Picture came back after re-entering the alt mode (`active` 0/1). Not reproduced afterwards.
    - USB2 fallback: 800 MiB at 37.6 MB/s, clean.
    - After an adapter replug, reverse: 1.6 GiB at 203 MB/s at 5 Gbps, no errors, picture clean (user).
  - **Orientation change** (hot flip reverse → normal, adapter with HDMI + stick): `orientation normal`, DP alt mode re-entered (pin D, hpd=1), dw-dp retrained automatically, picture back without intervention (user); stick at 5 Gbps, 1.6 GiB at 220 MB/s, picture clean. A few "PD retry failed" during SRC_STARTUP (known, harmless).
  - Hot flip back normal → reverse: same result (auto retrain, picture back, stick 221 MB/s at 5 Gbps), and 1080p60 modetest stable in reverse (user). User then OK'd folding DP alt mode into v2.

- `/boot/extlinux/extlinux.conf`: `edge` (default since 2026-11-20; Armbian edge 7.4 + its dtb + LCD overlay), `mainline` (bleedingedge 7.4 + series dtb + LCD overlay) and `vendor` (6.1.172 vendor-rk35xx, `rk3588-blueberry-edge-v12-maizhuo-linux.dtb`). boot.scr stays as fallback; `/boot/Image`, `dtb`, `uInitrd` symlinks point at 7.4 edge.
- Armbian rockchip64-7.4 USB-C/DP stack (committed, rewritten): rk35xx-1240 dwc3 glue v19, 1241 usbdp part3 v18, 1242 fusb302 probe cleanup v1, 1243 inno-usb2 clock fix v5 (applied upstream), 1244 drm/bridge include removal (941e3acfb358, prereq for 1245), 1245 dw-dp improvements v12, 1246 drm/connector OOB hotplug cache, 1247 clk POST_RATE_CHANGE fix.
- Reference tree: worktree `kernel-collabora-rockchip-devel` (detached `kernel-collabora-rk3588/rockchip-devel`, same base as the series).

