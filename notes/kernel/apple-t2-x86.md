# KA7: Apple T2 Macs (Intel) in Armbian, following KaiT2en-Fedora

Slug `kaiT2en-armbian`. Work happens directly on armbian-build `extensions` (no topic branch).
Reference clones: `~/linuxdev/kaiT2en-armbian/{KaiT2en-Fedora,KaiT2en-Arch,KaiT2en-NixOS,kait2en.github.io}`
(remote `kait2en-upstream`, in `remotes.tsv`). Test HW: user's MacBookPro16,1 (Wi-Fi works without extra firmware).

## Upstreams and how they move (researched 2026-12-16/17)

- **KaiT2en-Fedora**: stock Fedora kernel + DKMS modules (`modules/`) + "runtime" patch sets
  (`patches/runtime/<set>/series`: wireless, i915, gpu-runtime-pm, thunderbolt) rebuilt as single `.ko`s.
  - Follows Fedora's kernel: rebased onto 7.3 on 2026-11-10, the day Fedora pushed 7.3.3 to stable.
  - `.y` handling (`scripts/fedora/lib.sh` `apply_patch_if_needed`): `patch --forward --fuzz=3`, else reverse dry-run
    = "already present" (skipped). Patches that land in stable are dropped from `series` by hand
    (eg. `6f00c13` "in the kernel since 7.2.10"). No per-version variants.
  - Kernel config: none on the DKMS path. The optional `apps/t2-kernel-builder/engine/build.sh --t2-config`
    profile on top of `kernel-x86_64-fedora.config` (SRPM) = the T2 fragment we extract.
  - README rejects AI-made PRs/issues; TRADEMARK.md: no "KAIT2EN" name/logo for forks without permission.
- **KaiT2en-Arch**: PKGBUILDs build from `git+…KaiT2en-Fedora.git` HEAD; CI cron 2x/day rebuilds on pkgver change.
  Runtime sets applied to the kernel.org vanilla tarball (so vanilla `tag:v7.3.N` is enough; Fedora's
  `patch-7.3-redhat.patch` not needed).
- **KaiT2en-NixOS**: git fork; weekly bot merge into `sync/upstream` + AI skill `skills/sync-upstream/SKILL.md`;
  kernel = nixpkgs series matching Fedora stable + `hid.h` SPI hunk + `VIDEO_VIM2M=m`.
- **Fedora**: dist-git `https://src.fedoraproject.org/rpms/kernel.git`, branch per release, one commit per build
  (subject `kernel-7.3.9-300`), contains `kernel.spec` + `kernel-x86_64-fedora.config`.
  - F44 and F45 ship the same kernel version simultaneously; x86_64 fedora config byte-identical (2026-12-16).
  - The newest branch carries `-0.rcN` kernels while branching.
  - Full single-branch fetch of `f45`: 43 MB / 13 s (6977 commits); depth 1: 1.6 MB. KaiT2en-Fedora: 30 MB.
- 7.3 will be LTS: Greg https://lore.kernel.org/r/2026110456-greeter-reconvene-ad9e@gregkh ; Darrick
  https://lore.kernel.org/r/179158948318.3720929.17786050362980005785.stgit@frogsfrogsfrogs ;
  kernel.org releases.json still says `stable` (2026-12-16).
- `uefi-x86` config: full distro-style (edge: 5879 symbols, 4856 =m), originally Ubuntu-derived (2021, Ubuntu gcc,
  AppArmor default).

## Decisions (user, 2026-12-17)

- Board `apple-t2-x86`, family `uefi-x86-apple-t2` (sources `uefi-x86`), own `LINUXFAMILY=x86-t2`,
  **`BRANCH=fedora` only**. All code in family code (no extension), bash + jq, no Python.
- No copied-by-hand patches: everything generated from a **lock** (in the patch dir, so it is hashed):
  Fedora dist-git branch + sha + NVR → `KERNELBRANCH=tag:vX.Y.Z` (vanilla), and `KAIT2EN_SHA`.
- Dist-git branch rule: newest `fNN` whose head is a final kernel (no `0.rc`). No Bodhi, git only
  (testing builds may be taken a few days early; fine).
- `rewrite-kernel-patches` (`REWRITE_PATCHES=yes`) always re-imports from the lock, through Armbian's rewrite
  (normalized, no context noise). `KAIT2EN_BUMP=yes` moves the lock first. Patches already in the `.y`
  (reverse-apply) are dropped and recorded.
- Config = Fedora `kernel-x86_64-fedora.config` + T2 fragment (**extractor** over `build.sh` `--t2-config` now;
  collaborate upstream on a fragment file later) + Armbian fragment (**inline** `opts_*` in family code, but also
  written to `output/…config` as a reusable fragment). The sync just replaces `.config` (no new core hook).
  Check `T2_REQUIRED_MODULES` survive as `=m`.
- `EXTRAWIFI=no` for the family (uefi-x86 has the generic harness Realtek drivers; can turn back on later).
- Daily bump job (same code path) opens PRs; the user will run it on self-hosted runners.
  Talking to KaiT2en (org repo, fragment file) is the user's job.

## Implementation (2026-12-17, armbian-build `extensions`, uncommitted until the user OKs)

- `config/sources/families/uefi-x86-apple-t2.conf` (all logic), `config/boards/apple-t2-x86.conf` (cmdline),
  generated `patch/kernel/archive/uefi-x86-t2-fedora/` (`kait2en.lock`, `series.conf`, `patches.runtime/<set>/`,
  `patches.modules/`, `patches.armbian/kait2en-glue.patch`, `t2-profile.config`, `kernel-args.conf`),
  `config/kernel/linux-uefi-x86-t2-fedora.config`.
- First lock: Fedora f45 `7.3.9-300` (dist-git `1d0e057d3a1d`) → `tag:v7.3.9`; KaiT2en `1cda9f9dd576` (2026-12-14).
  43 runtime patches kept, 1 refreshed (i915-0003: 7.3.9 added `QUIRK_ENABLE_DPCD_BACKLIGHT` next to its hunk;
  KaiT2en applies with `patch --fuzz=3`, the sync does the same and writes a refreshed patch), 0 dropped.
- Lessons baked into the code:
  - series.conf entries must live in subdirs (Armbian also applies loose top-level `*.patch` → applied twice).
  - Module commit bodies must not start a line with "From " (mbox split).
  - KaiT2en runtime patches have no mbox `From ` line / `Date:` (some no `From:`): wrapped as proper mails, dated
    from KaiT2en git, else Armbian's parser makes them `From: None`, date = now (not reproducible).
  - `GIT_ARCHEOLOGY=no` in the family (user's idea): archeology would pull authors from armbian-build history.
  - Extractor accepts only known `build.sh` conditions (`.prepared` = true, stale-tree repair = false).
- Verified: rewrite twice from the lock = byte-identical; `rewrite-kernel-config` OK (4571 lines, T2 symbols =m);
  kernel built (`linux-image-fedora-x86-t2` 7.3.9, all 18 kait2en modules incl. t2-ave/t2-sidecar, D0000);
  kernel artifact versions of uefi-x86 edge/current and mekotronics-r58x-pro edge identical with/without the change.

## Resume here

- Committed on armbian-build `extensions` 2026-12-17: `uefi-x86-apple-t2: Apple T2 Macs, kernel following
  KaiT2en-Fedora and Fedora` + `uefi-x86-apple-t2: import KaiT2en 1cda9f9dd576 on Fedora 7.3.9-300`.
- Image built 2026-12-17 (`./compile.sh rpardini-generic build BOARD=apple-t2-x86 BRANCH=fedora RELEASE=trixie`,
  4.5 min): KaiT2en args verified in `/etc/default/grub.d/98-armbian.cfg` + `grub.cfg`, kait2en modules in rootfs.
- Written 2026-12-17 to the WD SN570 1TB in the RTL9210 USB enclosure, via the x13s (root@192.168.66.19,
  `/dev/disk/by-id/usb-Realtek_RTL9210_NVME_012345682942-0:0`), sha256 verified (`6f6287e3…`). It held a
  Fedora-KDE-Live-45 installer before; its 30 MB BOOT partition is saved on the x13s as
  `/root/sda2-BOOT-fedora-kde-live-45-backup-20261217.img` (may hold the KaiT2en-collected Apple Wi-Fi firmware).
  - x13s gotchas: the enclosure hangs off a USB 2.0 hub (480M, usb-storage): ~35 MiB/s, use a USB 3 port.
    `lan` (bridge, .19) and Wi-Fi (.144) share the /24: ARP flux sent inbound traffic over Wi-Fi; fixed for the
    session with `arp_ignore=1`/`arp_announce=2` + a gratuitous ARP from `lan` (python raw socket, no arping);
    not persistent.
- First boots on the MacBookPro16,1 (2026-12-17) looked like an `amdgpu` hang; the SSD's journal says otherwise:
  `amdgpu` and `i915` initialize fine, the kernel lives on until power-off. Two other bugs:
  - Fedora's `CONFIG_MODPROBE_PATH="/usr/bin/modprobe"` (merged sbin) does not exist on Debian: no module loading on
    demand, so no `vfat`, `/boot/efi` fails, emergency mode (root is locked: no shell). Fixed in the Armbian fragment.
  - No Apple Wi-Fi firmware (`brcm/brcmfmac4364b3-pcie.bin`, not in linux-firmware): KaiT2en's AWDL patch cancels works
    that were never initialized, Oops with RTNL held, networking dead. Fixed by `patches.local/0002` (ours, untested on
    the Mac). The WARNING just before it: `patches.local/0001`, Vitor Soares
    https://lore.kernel.org/r/20261020203916.381637-2-ivitro@gmail.com (in the 7.3 stable-rc of 2026-12-16).
  - AWDL v4 on the list has the same bug, not reported by anybody (checked 2026-12-17); Arend acked 3/6 on 2026-12-16:
    https://lore.kernel.org/r/20261208122902.176043-1-dev@deq.rocks . Reporting it to KaiT2en / the list is the user's.
  - Seen in the code, not tested: `awdl->detached` is never cleared, so AWDL may stay dead after a bus reset.
- `patches.local/` (new): own fixes on top of KaiT2en's runtime sets; the sync keeps them and drops them from
  `series.conf` once the kernel or KaiT2en has them.
- GRUB (board file): menu always shown, 15 s. Ctrl-X/F10 don't reach GRUB on these Macs, so: `c`,
  `set extra="foo=1 bar"`, Enter, Esc, pick an entry. Debug entries: verbose; no amdgpu (`modprobe.blacklist=`, so
  `modprobe amdgpu` by hand works); USB serial console; both. They give a root shell without password.
  - No serial gadget: the Mac has 3 xHCI hosts and no device controller. Serial = USB adapter on the Mac
    (FTDI/CP210x/CH341/PL2303, built in), `ttyUSB0` 115200 8N1.
  - The x13s has the KaiT2en boot partition backup with this Mac's Wi-Fi firmware
    (`EFI/BOOT/kait2en/kait2en-wifi-initramfs.img`). Never ship it; the plan is to take it from the macOS partition.
- Image tested in QEMU (OVMF, USB disk, emulated FTDI): menu, `extra`, serial root shell, `/boot/efi`, no failed units.
  Written to the SSD 2026-12-17 (streamed over ssh to the x13s, not verified on purpose).
- Committed on armbian-build `extensions` 2026-12-17, 5 commits (`uefi-x86-apple-t2: patches.local: …` to
  `apple-t2-x86: GRUB: …`).
- BOOTED on the MacBookPro16,1 2026-12-17 (`debug: verbose` entry, wired USB Ethernet, DHCP; checked over ssh, read-only):
  - `patches.local/0001`+`0002` confirmed: firmware request fails with -2, then no WARNING and no Oops.
  - `modprobe` fix confirmed (`/boot/efi` mounted). No failed units but cloud-init (the user's c-i server was down, 502).
  - Panel on i915 `eDP-1` 3072x1920; amdgpu up, "Using Apple GMUX for runtime pm". T2 bridge, keyboard, trackpad,
    Touch Bar, camera, battery, backlights and the audio card all have their drivers. Not tested by hand yet.
  - Open: dGPU never runtime-suspended in the first 2+ min (`0000:03:00.0` `auto`, its parents `0000:00:01.0`, `01:00.0`,
    `02:00.0` are `on`), cause unknown; two `Fence fallback timer expired on ring sdma0` at each amdgpu probe (~1 s);
    Bluetooth works without its patch file (`brcm/BCM.hcd`); no UCM profile for the T2 audio.
  - Internal NVMe: macOS (APFS) plus a Fedora (btrfs). Don't touch.
- Normal GRUB entry boots too; no failed units once the c-i server was back. CLI image, looks good (user).
- `armbian-apple-firmware` (2026-12-17; family code, shipped in the BSP, always run by hand, no hints, no download):
  - The macOS System volume (macOS 11+) is sealed, not encrypted; only Data is. So no password, FileVault or not.
  - APFS driver: KaiT2en's `third-party/linux-apfs-rw`, imported by the sync like its modules (same lock).
  - Board from ACPI (`module-instance`, `bali` on the MBP16,1), all its antenna/module variants, the driver picks;
    unknown board: all boards of the chip. BCM4377 Bluetooth as KaiT2en does, untested (no such Mac).
  - Into `/lib/firmware/updates/brcm`. Tested on the Mac without a reboot (new `apfs.ko` + tool from `/run`): macOS
    26.7.3, Wi-Fi up as `wlp5s0`, scan finds networks; files identical to what KaiT2en installed in the Fedora there.
- GRUB debug entries are now 8: {verbose, no amdgpu, no Wi-Fi, both} x {screen, USB serial}.
- Committed on `extensions` 2026-12-17 (3 commits: APFS sync, the tool, no Wi-Fi entries). Installed on the running
  Mac as packages + the new `/etc/grub.d/11_armbian-apple-t2-debug` (not packaged: board config writes it into the
  image only), waiting for the user's reboot. No new image on the SSD.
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
- Firmware trim (2026-12-17, committed): T2 family only, image only; 6.6 -> 4.4 GB; no `firmware-sof-signed`. Generic
  UEFI must ALWAYS stay untouched by T2 work (user).
- Text console larger than the panel (2026-12-17): i915 re-uses Apple's 3584x2240 framebuffer, the panel is 3072x1920.
  Fixed by `patches.local/0003` (https://lore.kernel.org/r/e1823bda-ff83-4e9e-8e81-b2d0ea5c05ac@gmail.com, no human
  review yet), tested on the Mac, committed. `Tested-by` draft, the user sends:
  [`apple-t2-i915-fbdev-tested-by.txt`](apple-t2-i915-fbdev-tested-by.txt)
- Console font: `FONT_TER16x32` built in, the kernel picks by resolution (192x60 on the panel, 8x16 at 1080p);
  console-setup's `FONTFACE`/`FONTSIZE` empty. `scripts/config` upper-cases symbols: `--keep-case` for this one. Committed.
- External monitor (Apple USB-C Digital AV adapter): on the AMD GPU (`DP-5`), test pattern fine (modetest). Plugged in at
  boot, the firmware makes the AMD GPU the boot GPU and the console is on the monitor; without it, on the panel.
- dGPU runtime suspend works in the last boot (asleep within the first minute); it did not in the earlier ones the same
  day. Why is unknown: check again, also after unplugging a monitor.
- Decided 2026-12-17: bluez in the image (committed); no PipeWire on the CLI image, the user builds a desktop image
  later for full tests (Bluetooth audio, sound, touch bar); the false baudrate error stays as it is.
- NEXT: the user reboots the Mac (normal entry); then check that Wi-Fi comes up by itself. After that, wait for the user.
- The user reboots the Mac (Option key needed), never us. Read-only mounts of its internal disk are OK.
- `softdep amdgpu pre: t2gmux` (2026-12-17, committed, installed on the Mac): extracted by the sync to `modprobe.conf`,
  shipped in the kernel package. The order was right in all boots before it too (~6 s apart).
- A sync resets the kernel tree, so the next build recompiles all patched files (~5 min); later ones are fast. The user
  wants `kernel-preserve-mtimes` left alone.
- The user doesn't want to report the brcmfmac AWDL Oops for now, and no push yet.
- Later: phase 2 userspace (UCM, t2-services/dsp debs, initramfs keyboard, suspend hook); phase 3 bump workflow;
  user talks to KaiT2en about a T2 profile fragment file.
