<!-- notes: excerpt of old text -->
# KA7: desktop for Apple T2 (and maybe generic): research

Part of KA7 ([README.md](README.md)). Started 2026-12-17. Designed and planned on 2026-12-18, not implemented.
Only this intro was changed. Old text: `git show 6f6d8e6:notes/kernel/apple-t2-desktop.md`.

## Direction (user, 2026-12-17)

- Not configng: a simple extension, working name `desktop-simple-kde`. Generic vs T2-only: undecided (leaning generic,
  T2 bits in the family or a "t2-userspace" piece). Ask again.
- Debian trixie and forky; package list differences kept minimal. Ubuntu maybe later, by someone else.
- Minimal package set preferred. Google Chrome wanted; others may prefer Debian's chromium.
- Wayland only, on trixie and forky (no `kwin-x11`, no X11 session). Fedora 45 KDE is Wayland only too (user, 2026-12-18).
- Login manager: Plasma Login Manager on forky, SDDM on trixie (none in trixie) (user, 2026-12-18).
- `desktop-simple-kde` stays generic; T2 bits (GSK_RENDERER, DSP, Touch Bar, ...) go to the family or a T2 userspace
  piece (user, 2026-12-18).
- Browser: separate extension `desktop-chrome-chromium` (choice variable). All desktop extensions: prefix `desktop-`.
- Same code turns a CLI install into a desktop (users start from CLI images): designed in
  [../armbian-rootfs-extension-hooks.md](../../armbian-rootfs-extension-hooks.md), "Live install".
- Package set, first cut (user OK'd, tune later): `plasma-desktop`, `plasma-workspace`, `kwin-wayland`, `plasma-nm`,
  `plasma-pa`, `powerdevil`, `kscreen`, `bluedevil`, `xdg-desktop-portal-kde`; `konsole`, `dolphin`, `kate`, `ark`,
  `spectacle`, `gwenview`, `okular`; PipeWire (`pipewire-pulse`, `wireplumber`), fonts, NetworkManager. No PIM/akonadi,
  no LibreOffice.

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

Core hooks design for this: [../armbian-rootfs-extension-hooks.md](../../armbian-rootfs-extension-hooks.md).
Implementation plan: [../armbian-rootfs-desktop-implementation.md](../../armbian-rootfs-desktop-implementation.md).

## Reference install: Fedora 45 KDE + KaiT2en on the MBP16,1 internal NVMe

- Reached by EFI `BootNext` from Armbian (see the EFI boot section in apple-t2-x86.md); ssh `rpardini@`, our key.
  First boot there 2026-12-18 via `BootNext=0001` (preboot → shim): **worked**, `BootCurrent` 0001, `BootOrder` kept.
  Wired DHCP gave .227 first, then the reservation .12 at the first renewal; Wi-Fi `PrincessBubblegum` also up (.242).
- `/etc/sudoers.d/90-rpardini-nopasswd` added from Armbian on 2026-12-17 (user's request; SELinux label `etc_t` set by
  hand, enforcing there).
- Mac boot entry `Boot0002` "Armbian USB SSD" (`\EFI\BOOT\BOOTX64.EFI` on the SSD's ESP) created 2026-12-17;
  `BootOrder` = `0002,0001,0000`, so without `BootNext` the Mac boots Armbian when the SSD is plugged in, else Fedora.
- Collected (2026-12-18), raw files: `~/linuxdev/kaiT2en-armbian/fedora-reference-20261218/` (script
  `collect-fedora.sh` there). Was to collect: packages (`rpm -qa`, KaiT2en's), Plasma/login manager setup, PipeWire/UCM + T2 audio, Touch Bar,
  hybrid GPU app, systemd units, udev rules, modprobe/initramfs, cmdline (`module_blacklist=` of the upstream Apple
  drivers).

## GPU notes

- KaiT2en hybrid mode: iGPU drives the panel, AMD dGPU via PRIME offload on demand (`DRI_PRIME=1` /
  `switcherooctl launch`), runtime PM to D3cold. `t2-gpu-preboot.efi` keeps the boot GPU on the iGPU (macOS resets it
  every boot).
- External USB-C displays are on the AMD GPU on the MBP16,1 (`DP-5` on amdgpu): using one wakes the dGPU.

## What Fedora + KaiT2en runs (collected 2026-12-18; KaiT2en installed 2026-12-13, kernel 7.3.8-300.fc45)

### Desktop stack

- Fedora 45 KDE Edition (kiwi image, 2026-10-28) + full `dnf upgrade`: Plasma/KWin **6.8.4**, Mesa 26.2.8, PipeWire
  1.6.12, WirePlumber 0.5.19. dnf groups: kde-desktop, kde-apps, kde-media, kde-pim, libreoffice, desktop-accessibility.
- Login: Plasma Login Manager (`plasmalogin.service` = display-manager), stock empty `plasmalogin.conf`.
- **Wayland only**: `/usr/share/xsessions` empty, only `wayland-sessions/plasma.desktop`; no `kwin-x11`.
- Power: `tuned` + `tuned-ppd` (instead of power-profiles-daemon), `thermald`, `intel-lpmd`; `mem_sleep` = deep.
  `switcheroo-control` running. Others: bolt, iio-sensor-proxy, fprintd, ModemManager, cups, avahi, abrt, firewalld.
- User session units: plasma-* (kwin_wayland, plasmashell, powerdevil, portal-kde, polkit-agent), pipewire(+pulse),
  wireplumber, kdeconnect, baloo, akonadi, discover notifier, xwaylandvideobridge, `kait2en-touchbar.service`.
- Flatpak: only Fedora runtimes + Xonotic (user's). User extras via dnf: docker (moby), ghostty, btop, build deps.

### GPU

- Hybrid mode works: i915 drives `eDP-1`; amdgpu (Navi 14) `runtime_status=suspended`, **D3cold**; switcherooctl lists
  both (`DRI_PRIME=pci-0000_03_00_0` for the dGPU). `gpu-power-prefs` = 01 (set by preboot).
- `/etc/environment.d/90-kait2en-gsk-renderer.conf`: `GSK_RENDERER=ngl` (GTK's Vulkan renderer opens all render nodes
  and wakes the dGPU).
- Touch Bar is a third DRM card: `t2bdrm` (`card2-USB-1`, group `kait2en-touchbar`).

### KaiT2en kernel side (on Fedora)

- DKMS: apple-t2-bridge, hid_t2magicmouse, linux-apfs-rw, t2bdrm, t2gmux, t2mfi_fastcharge, t2_precision_trackpad,
  t2sbs, t2smc, t2smp, t2touchbar, t2_trackpad_actuator. Loaded from `extra/`: those + t2-ave, t2-sidecar,
  snd-apple-t2, t2hid, apple-t2-vhci-hcd. Runtime sets in `updates/kait2en-*` (amdgpu, i915, brcmfmac, hci_uart,
  btbcm, thunderbolt, drm_display_helper).
- `/etc/modprobe.d/kait2en-silent-blacklist.conf` (`install X /bin/true`) + `module_blacklist=` on the cmdline: upstream
  acpi_tad, applesmc, macsmc, hid_apple, hid_appletb_bl/kbd, hid_magicmouse, appletbdrm, apple_bce,
  apple_mfi_fastcharge, apple_gmux, sbs.
- dracut: `90-kait2en-input.conf` `force_drivers+=" apple-t2-bridge apple-t2-vhci-hcd t2hid t2smc t2sbs "` (keyboard in
  initramfs); `t2-acpi-fix.conf` ACPI table override `/usr/local/lib/firmware/acpi/161CpuSSDT.aml` (from
  `install-acpi-fixes.sh` / `acpi-autofix.py`).
- cmdline also: `amdgpu.aspm=1 i915.enable_guc=2 intel_iommu=on iommu=pt pm_async=off pcie_aspm=force
  pcie_aspm.policy=powersave pci=noaer mem_sleep_default=deep initcall_blacklist=cmos_init,magicmouse_driver_init`.
- `/etc/kernel/install.d/*kait2en*` hooks rebuild the runtime modules per kernel (Fedora-only concern; ours are built in).

### Audio

- Card `t2-16_1` "Apple T2 Audio" (KaiT2en `snd-apple-t2`, not apple-bce aaudio): Speaker, Digital Mic, Codec
  Output/Input (headphones), Bridge Loopback. UCM in `/usr/share/alsa/ucm2/conf.d/AppleT2x{2,4,6}` + `AppleT2/` (not
  owned by any rpm: `install-alsa-ucm.sh`).
- DSP: `/etc/pipewire/pipewire.conf.d/51-t2-dsp.conf` filter-chains "t2-161-speakers" / "t2-161-mic" (default sink and
  source): LSP `autogain_stereo` + `bankstown` virtual bass + biquads (Asahi-style). rpms `lsp-plugins-lv2`,
  `lv2-bankstown` (`install-dsp.sh`). Speakers/mic not listened to yet.
- Also: FaceTime HD camera (v4l2 + libcamera), "Apple T2 HEVC Encoder" and "SideCar AVE" v4l2 nodes.

### KaiT2en userspace (all under `/usr/local`, `/etc/kait2en`, unpackaged)

- Installer steps (`scripts/fedora/install.sh`): dependencies, kernel-args, dkms-modules, kernel-source, macos-mount,
  gpu-runtime-pm, thunderbolt, wireless, alsa-ucm, dsp, acpi-fixes, plymouth-theme, gdm-branding, suspend-service,
  rtc-sync, apps, touchid, vornehm (user theme).
- System units: t2-fancontrol, t2-smc-gaugingd, t2-force-click, t2-kbd-backlight, t2-zonepowerd, t2-drop,
  t2-quickshare-hotspot, kait2en-touchbar-attach / -session@, kait2en-macos-mount, kait2en-suspend,
  t2-services-suspend, kait2en-rtc-sync, kait2en-t2-remote, kait2en-t2-touchid (+ fprintd drop-in).
- User units: kait2en-touchbar(-panel), t2-airshare, t2-sidecar(-sunshine).
- Config: `/etc/kait2en/{touchbar.toml,kbd-backlight.toml,t2-touchid.conf}` (Touch ID against macOS-enrolled fingers),
  `/etc/t2-fancontrol/config.txt`, NM `10-t2-services.conf` + `90-t2-drop-awdl.conf`, udev `90-kait2en-macos.rules`,
  `99-zz-kait2en-touchbar.rules`, `90-t2-services-ncm.rules`, polkit `50-kait2en-touchbar.rules`.
- GTK (Python) apps: hybrid-gpu-control, fan-control, smc-control, power-tune, power-explorer, zone-power,
  force-click, dfr-creator, kernel-builder, airshare, debug, kait2en-update. Python bits in
  `/usr/local/lib/python3.15/site-packages`.
