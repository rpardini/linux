# KA7: desktop for Apple T2 (and maybe generic): research

Part of KA7 ([apple-t2-x86.md](apple-t2-x86.md)). Started 2026-12-17. Nothing designed yet: questions open.

## Direction (user, 2026-12-17)

- Not configng: a simple extension, working name `desktop-simple-kde`. Generic vs T2-only: undecided (leaning generic,
  T2 bits in the family or a "t2-userspace" piece). Ask again.
- Debian trixie and forky; package list differences kept minimal. Ubuntu maybe later, by someone else.
- Minimal package set preferred. Google Chrome wanted; others may prefer Debian's chromium.
- Wayland only preferred (to confirm after looking at Fedora).
- Maybe no re-flash: the same code could "transform" an existing CLI install into a desktop. Ask again.

## Rootfs cache for an extension's packages (armbian-build)

- `add_packages_to_rootfs` (`lib/functions/configuration/package-lists.sh`) appends to `EXTRA_PACKAGES_ROOTFS`; aggregation
  puts them into `AGGREGATED_PACKAGES_ROOTFS`, installed in the rootfs build (`rootfs-create.sh`), so they are cached.
- The extension also sets `EXTRA_ROOTFS_NAME="${EXTRA_ROOTFS_NAME}-<name>"` (appended to `cache_type`, so its own rootfs
  file); the package list goes into the artifact hash (`EXTRA_PKG_ADD_REMOVE_HASH`) anyway.
- Users: userpatches `more_like_ubuntu_cloud.sh` (`-mluc`), `cloud-init/cloud-init.sh` (`-cloud`),
  `build-machine-image.sh` (`-buildmachine`). `remove_packages` and `EXTRA_BSP_NAME` exist too.
- `BUILD_DESKTOP=yes` goes through configng (`config-desktop.sh`, `armbian-config --api module_desktops install`); an
  extension on a CLI build avoids it entirely.
- Open: packages from third-party repos (Google Chrome) can't be in the rootfs list unless the repo is added before
  the rootfs install; else `add_packages_to_image` or a hook.

## Debian KDE versions (2026-12-17)

| Package | trixie | trixie-backports | forky |
|---|---|---|---|
| plasma-desktop / plasma-workspace / kwin-wayland | 6.3.6 | none | 6.7.4 |
| kwin-x11 | 6.3.6 | none | 6.7.4 |
| plasma-login-manager | none | none | 6.7.4 |
| sddm | 0.21.0+git20250502 | none | 0.21.0+git20260819 |

- So: trixie can only use SDDM; forky has both SDDM and Plasma Login Manager. No Plasma in trixie-backports.
- Fedora 45 KDE (the KaiT2en install on the Mac): `plasmalogin.service` as display manager.

## Reference install: Fedora 45 KDE + KaiT2en on the MBP16,1 internal NVMe

- Reached by EFI `BootNext` from Armbian (see the EFI boot section in apple-t2-x86.md); ssh `rpardini@`, our key.
- `/etc/sudoers.d/90-rpardini-nopasswd` added from Armbian on 2026-12-17 (user's request; SELinux label `etc_t` set by
  hand, enforcing there).
- Mac boot entry `Boot0002` "Armbian USB SSD" (`\EFI\BOOT\BOOTX64.EFI` on the SSD's ESP) created 2026-12-17;
  `BootOrder` = `0002,0001,0000`, so without `BootNext` the Mac boots Armbian when the SSD is plugged in, else Fedora.
- To collect there: packages (`rpm -qa`, KaiT2en's), Plasma/login manager setup, PipeWire/UCM + T2 audio, Touch Bar,
  hybrid GPU app, systemd units, udev rules, modprobe/initramfs, cmdline (`module_blacklist=` of the upstream Apple
  drivers).

## GPU notes

- KaiT2en hybrid mode: iGPU drives the panel, AMD dGPU via PRIME offload on demand (`DRI_PRIME=1` /
  `switcherooctl launch`), runtime PM to D3cold. `t2-gpu-preboot.efi` keeps the boot GPU on the iGPU (macOS resets it
  every boot).
- External USB-C displays are on the AMD GPU on the MBP16,1 (`DP-5` on amdgpu): using one wakes the dGPU.
