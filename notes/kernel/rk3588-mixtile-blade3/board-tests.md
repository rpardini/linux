# K12: boards and test results

## Boards

- blade3c: root@192.168.66.123. NVMe on pcie3x4, eMMC, USB SanDisk on USB-C0.
- blade3a: root@192.168.66.145. Has the mSATA card.
- Both are PCB v1.1.1 (silkscreen). Their microSD cards are wiped (blank).
- Test gear: Apple A2119 adapter, Fresco Logic dock (VID 0x1d5c, PD pass-through).

## Safety

- `extlinux.conf` edits and reboots are OK. Ask before risky USB-C1 power tests.
- **Never swap USB-C1 back to device while DP alt mode is active.**
  - It resets the port, the dock drops VBUS and the board loses power. Happened 2026-11-28; unsynced files were lost.
- **Never write to the eMMC below 8 GiB.** U-Boot is there, and the Blade 3 has no SPI NOR. Wiped once, 2026-12-07.
  - The restored eMMC also has an Armbian `p1` up to ~2.85 GiB. Details: [K36 board tests](../rk3588-emmc-hs400/board-tests.md).

## Results with the series DT (2026-11-28 unless noted)

- Boot: clean dmesg.
  - Only the pm-domain domain-supply noise (as on K11), and sync_state pending on video codecs.
- DRM: card0 with DP-1, DP-2, HDMI-A-1. The old Armbian DT had no display card at all.
- USB-C0 with the A2119:
  - DP alt mode active (vdo 0x1c46), DP-1 1920x1080@60 on VP1, console seen by the user.
  - Both orientations work (tcpm orientation 2 at boot, 1 after the flip).
  - SanDisk on the adapter: 5 Gbps both ways.
- USB-C1 power:
  - Contract 12 V / 1.67 A, stable over 3 reboots, no hard resets (Armbian kernel).
  - The A2119 with the charger through it does **not** power the board. The dock does.
- USB-C1 with the dock:
  - The board comes up as UFP (data role device), so tcpm does no discovery.
  - After `echo host > /sys/class/typec/port0/data_role` (DR_SWAP): DP alt mode, DP-2 on VP2 (iiyama PLX2481H), console seen.
  - Dock hub, SD reader, SanDisk and AX88179 at 5 Gbps. Power held at 12 V.
  - Armbian's udev rule does this swap at boot.
- PD role bits (2026-12-06, blade3c): sysfs shows DRD=1 on C1, DRD=1/DRP=1 on C0.
  - C1 on the dock: 12 V / 1.26 A, our DR_Swap to host accepted.
  - C0 with the A2119: console on the HDMI monitor, USB OK. No tcpm/fusb/typec errors.
- GPU: kmscube (Mesa 25.0.7 Panfrost, Mali-G610) seen on DP-2 and HDMI0.
- HDMI0: hotplug + EDID OK, GPIO4_B1 (frl-enable) drives high (TMDS).
  - While kmscube is master, modes appear only after a probe (`echo detect > status`).
  - Audio: card "RK3588 HDMI0", speaker-test left/right correct.
- eMMC: HS200 8-bit, 187.5 MHz.
- Ethernet: end0 + end1 both link at 2.5G (end1 brought up by hand, not in netplan).
  - iperf3 on end0 through the VM's NAT: 2.14 / 1.41 Gbit/s (limited by the VM).
- NPU: Teflon MobileNet, military uniform 0.87, 12.6 ms.
- Fan: off at 40°C (trip 55°C). Forced states 1/3/5 → pwm 35/100/150, 263/674/938 rpm.
- OLED on i2c5: 0x3c answers.
- mSATA (2026-12-01, blade3a, sata2 overlay): links at 6 Gbps with `vcc3v3_minipcie` boot-on.
- microSD with `broken-cd` (2026-12-02, polling finds insertion and removal within ~1 s):
  - blade3a, SanDisk SP32G: SDR104 148.5 MHz / 1.8 V, 1 GiB direct write 46.6 MB/s, read 62.9 MB/s, compare OK.
  - blade3c, SanDisk SN64G: SDR104, 512 MiB direct write 55.7 MB/s, read 63.0 MB/s, compare OK.

## Not tested

- HDMI-In, and its audio.
- Mini-PCIe card (no AX200 here), U.2 SATA (no baseboard), header PWM, header I2C beyond the OLED.
- USB-C1 flip, a data role swap started by the partner, any swap on USB-C0.
- The final `broken-cd`-only DT: no re-test (user), same behavior as the tested overlay.
