<!-- notes: excerpt of old text -->
# KA7: findings on the MacBookPro16,1

Cut out of the old KA7 note; only the "Findings" section is here (boot, EFI, Wi-Fi/Bluetooth, graphics, image).
Full text: `git show e43d74a:notes/kernel/apple-t2-x86.md`.
As written then: check [README.md](README.md) for what is true now (board, family and branch have since been renamed).

## Findings

### Boot

- First boots on the MacBookPro16,1 (2026-12-17) looked like an `amdgpu` hang; the SSD's journal says otherwise:
  `amdgpu` and `i915` initialize fine, the kernel lives on until power-off. Two other bugs:
  - Fedora's `CONFIG_MODPROBE_PATH="/usr/bin/modprobe"` (merged sbin) does not exist on Debian: no module loading on
    demand, so no `vfat`, `/boot/efi` fails, emergency mode (root is locked: no shell). Fixed in the Armbian fragment.
  - No Apple Wi-Fi firmware (`brcm/brcmfmac4364b3-pcie.bin`, not in linux-firmware): KaiT2en's AWDL patch cancels works
    that were never initialized, Oops with RTNL held, networking dead. Fixed by `patches.local/0002` (ours). The WARNING just before it: `patches.local/0001`, Vitor Soares
    https://lore.kernel.org/r/20261020203916.381637-2-ivitro@gmail.com (in the 7.3 stable-rc of 2026-12-16).
  - AWDL v4 on the list has the same bug, not reported by anybody (checked 2026-12-17); Arend acked 3/6 on 2026-12-16:
    https://lore.kernel.org/r/20261208122902.176043-1-dev@deq.rocks . Reporting it to KaiT2en / the list is the user's.
  - Seen in the code, not tested: `awdl->detached` is never cleared, so AWDL may stay dead after a bus reset.
  - Both fixes confirmed on the Mac: firmware request fails with -2, then no WARNING and no Oops.
- `patches.local/` (new): own fixes on top of KaiT2en's runtime sets; the sync keeps them and drops them from
  `series.conf` once the kernel or KaiT2en has them.
- GRUB (board file): menu always shown, 15 s. Ctrl-X/F10 don't reach GRUB on these Macs, so: `c`,
  `set extra="foo=1 bar"`, Enter, Esc, pick an entry. Debug entries: verbose; no amdgpu (`modprobe.blacklist=`, so
  `modprobe amdgpu` by hand works); USB serial console; both. They give a root shell without password.
  - No serial gadget: the Mac has 3 xHCI hosts and no device controller. Serial = USB adapter on the Mac
    (FTDI/CP210x/CH341/PL2303, built in), `ttyUSB0` 115200 8N1.
- GRUB debug entries: {verbose, no amdgpu, no Wi-Fi, both} x {screen, USB serial}. Their script is written into the image
  by the board config, it is in no package: copy `/etc/grub.d/11_armbian-apple-t2-debug` by hand to update an install.
- Tested in QEMU (OVMF, USB disk, emulated FTDI): menu, `extra`, serial root shell.
- `softdep amdgpu pre: t2gmux` (2026-12-17, committed, installed on the Mac): extracted by the sync to `modprobe.conf`,
  shipped in the kernel package. The order was right in all boots before it too (~6 s apart).
- A sync resets the kernel tree, so the next build recompiles all patched files (~5 min); later ones are fast.

### EFI boot control (researched 2026-12-17, nothing written yet)

- Firmware honours UEFI `BootOrder`: the Mac boots Fedora by default through it (`0001` KaiT2en GPU, `0000` Fedora shim);
  no macOS `efi-boot-device` (Startup Disk) var set, which would override it. `Boot0082` = macOS `boot.efi`.
- `BootNext` works (tested 2026-12-18: Armbian → `BootNext=0001` → Fedora; Fedora reboot → `BootOrder` → Armbian `0002`).
  KaiT2en's `boot-macos` (`scripts/fedora/kait2en-multicall`) uses it too.
- Linux can write vars (efivarfs rw, efibootmgr installed), even with "EFI v1.10 runtime services only".
- No Armbian entry: Armbian boots by the Option picker (`StartupManagerDevice` = USB SSD `HD(2,GPT,25c31440-…)`,
  `\EFI\BOOT\BOOTX64.EFI`, the only file on its ESP).
- `t2-gpu-preboot.efi` (entry `0001`): if `gpu-power-prefs` doesn't match `boot-gpu-cf9aa22b-…` (hybrid), rewrites
  it and warm-resets once; then chainloads the hard-coded `\EFI\fedora\shimx64.efi`. macOS resets the boot GPU on
  every boot. Relevant later for hybrid graphics on Armbian.
- Fedora install (read-only look): Fedora 45 KDE, `plasmalogin`, sshd enabled, user `rpardini` (wheel) has our ed25519
  key; root locked; sudo needs a password (no NOPASSWD). Kernels 7.2.11 + 7.3.8 (fc45), KaiT2en in `/etc/kait2en`.

### Wi-Fi and Bluetooth

- `armbian-apple-firmware` (2026-12-17; family code, shipped in the BSP, always run by hand, no hints, no download):
  - The macOS System volume (macOS 11+) is sealed, not encrypted; only Data is. So no password, FileVault or not.
  - APFS driver: KaiT2en's `third-party/linux-apfs-rw`, imported by the sync like its modules (same lock).
  - Board from ACPI (`module-instance`, `bali` on the MBP16,1), all its antenna/module variants, the driver picks;
    unknown board: all boards of the chip. BCM4377 Bluetooth as KaiT2en does, untested (no such Mac).
  - Into `/lib/firmware/updates/brcm`. Tested on the Mac without a reboot (new `apfs.ko` + tool from `/run`): macOS
    26.7.3, Wi-Fi up as `wlp5s0`, scan finds networks; files identical to what KaiT2en installed in the Fedora there.
  - The x13s has a backup of a KaiT2en boot partition with this Mac's Wi-Fi firmware, for comparing:
    `/root/sda2-BOOT-fedora-kde-live-45-backup-20261217.img`, `EFI/BOOT/kait2en/kait2en-wifi-initramfs.img`.
- Bluetooth on the MBP16,1 (BCM4364B3 on UART, `hci_uart_bcm`): no firmware needed, it runs its built-in one.
  - Do NOT load macOS's `BCM4364B3-MiniDriver-uart.hex` / `-Updater.hex` as `.hcd`: one user report of an unusable
    adapter (https://github.com/omacom/omarchy/issues/10119); they look like a flash updater (our guess).
  - `failed to write update baudrate (-16)` is harmless here: the link already runs at 3 Mbaud. As Marcel Holtmann
    guessed in 2022 (https://lkml.iu.edu/hypermail/linux/kernel/2201.1/03489.html), ACPI has the speed and the chip
    starts with it: `BLTH` `_DSM` `"baud"` = 0x2DC6C0 = 3000000 -> `init_speed`. Without a reset GPIO `hci_bcm` sets
    `oper_speed = init_speed` and asks the chip for the speed it already has; the chip refuses; the driver goes on.
    The `115200` in `_CRS` (`UartSerialBusV2`) is for other OSes. Measured: UART clock 48 MHz (16 x 3 M), and a
    255-byte HCI reply takes 0.76 ms longer than a 10-byte one (115200 would be 21 ms).
  - bluez installed on the Mac: LE scan finds 9 devices. Pairing and audio not tested (no device at hand).
  - KaiT2en's wireless 0002 (ACL priority, audio) and 0012 (LE reconnect) are already in our kernel.

### Graphics and console

- Panel on i915 `eDP-1` 3072x1920, amdgpu "Using Apple GMUX for runtime pm".
- Text console larger than the panel (2026-12-17): i915 re-uses Apple's 3584x2240 framebuffer, the panel is 3072x1920.
  Fixed by `patches.local/0003` (https://lore.kernel.org/r/e1823bda-ff83-4e9e-8e81-b2d0ea5c05ac@gmail.com, no human review
  yet), tested on the Mac.
- Console font: `FONT_TER16x32` built in, the kernel picks by resolution (192x60 on the panel, 8x16 at 1080p);
  console-setup's `FONTFACE`/`FONTSIZE` empty. `scripts/config` upper-cases symbols: `--keep-case` for this one. 
- External monitor (Apple USB-C Digital AV adapter): on the AMD GPU (`DP-5`), test pattern fine (modetest). Plugged in at
  boot, the firmware makes the AMD GPU the boot GPU and the console is on the monitor; without it, on the panel.
- dGPU runtime suspend: slept within the first minute in the last boot, never in the first 2+ min of the earlier ones the
  same day. Cause unknown.
- Two `Fence fallback timer expired on ring sdma0` at each amdgpu probe (~1 s), harmless so far.

### Image

- Firmware trim: T2 family only, from the image only (an upgrade restores it); 6.6 -> 4.4 GB; no `firmware-sof-signed`.
  Kept: what fits a Mac Pro's PCIe slots, except Intel Wi-Fi. The user's own `cleanup-space-final-image` also drops
  mellanox and netronome, on all boards.
- `bluez` is in; no PipeWire on the CLI image. No UCM profile for the T2 audio yet.
