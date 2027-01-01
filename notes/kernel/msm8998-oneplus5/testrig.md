# K33: x13s test rig

## Phone

- OnePlus 5, serial `c212167d`: unlocked, non-A/B, boot 64MB, userdata about 53GB.
- Attached to the x13s, `root@192.168.66.19`. USB in Android was flaky through the hub; fastboot/crashdump are fine.
- Flashed: `boot` = `/root/op5/a74-v17.img`; `userdata` = v17 rootfs (UUID 83496560…, x13s test key added).
- Access: `ssh root@fe80::68:a5ff:fe29:1301%br0` from the x13s, or its LAN DHCP address (was 192.168.66.224).
  - Host side of the gadget net: `enx0268a5291302`, bridged into the LAN (`br0`).
  - `br0` is temporary (`/run/systemd/network/05-op5-*`, `06-op5-br0.network`): recreate after an x13s reboot,
    or make it persistent (ask the user).

## Tools (x13s `/root/op5/`)

- Installed: adb, fastboot, mkbootimg, qdl 2.8 (trixie-backports).
- `boot.img` / `rootfs.img` (Armbian build), `unpacked/` (kernel + ramdisk from boot.img).
- `ser.py "<cmd>" <secs>`: send a command to ttyACM0 and print the output (run `dmesg -n 1` first).
- `to-fastboot.sh`: phone in an Armbian initramfs → fastboot without buttons.
  - Pushes `www/rbl` (static `reboot(RESTART2, "bootloader")`) over the gadget net and runs it.
  - Host 10.42.42.1 on the iface with USB VID 1d6b, phone 10.42.42.2.
    The x13s LAN adapter is also cdc_ncm: don't match by driver.
- From the full system: `ssh root@<phone> systemctl reboot -ff --reboot-argument=bootloader`
  (`-ff` avoids the modem shutdown hang; needed while the modem runs).
- `try.sh <name> "<extra cmdline>"` (env `KERNEL=`, `RAMDISK_OFFSET=`): repack + `fastboot boot`.
  - Watches 180s for the gadget (cdc_acm/ncm) or crashdump (05c6:900e).
  - On crashdump: `qdl ramdump` (KMSG, PMSG, DDRCS0_0 2GB, …) into `/root/op5/ramdump/<name>-<time>/`.
- Kernels (Image.gz+dtb): `dbg-kernel` (patched, +simpledrm/pstore), `fix-kernel` (dbg + SMMU fix),
  `up-kernel` (plain v7.4-rc3), `old-kernel` / `old2-kernel` (2023 6.1; old2 = RPM builtin + simpledrm).
- Images: `reader-6.1.img` (2023 6.1 + PSTORE), `a74-v11.img` + `rootfs-v11.img` (7.4).

## Crash recovery and dumps

- Crashdump/EDL loop: unplug USB, hold Power 30–40s, Vol Up + Power, replug.
- The XBL's `KMSG.txt` (0xac17e00c, downstream ramoops layout) is garbage for us.
  - The real log is in `DDRCS0_0.BIN` (phys 0x40000000+): `dd skip=0x6C000000` (ramoops at 0xac000000),
    then `strings`, from `Linux version 7.4`.
- Dump in ONE qdl run: any `qdl ramdump` session ends with a reset (one dump was lost that way).
- pstore/ramoops at 0xac000000 doesn't survive Vol Up+Power or a warm `reboot bootloader`
  (the bootloader wipes or reuses it). The kernel has PSTORE on anyway.
