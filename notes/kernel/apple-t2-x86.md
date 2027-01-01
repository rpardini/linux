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

## Implementation (2026-12-17, armbian-build `extensions`)

- `config/sources/families/uefi-x86-apple-t2.conf` (all logic), `config/boards/apple-t2-x86.conf` (cmdline),
  generated `patch/kernel/archive/uefi-x86-t2-fedora/` (`kait2en.lock`, `series.conf`, `patches.runtime/<set>/`,
  `patches.modules/`, `patches.armbian/kait2en-glue.patch`, `t2-profile.config`, `kernel-args.conf`, `modprobe.conf`; hand-made: `patches.local/`),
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

## Renamed to `apple-x86` (2027-01-01)

- Igor's request on armbian/build#11955, user agreed: `BOARD=apple-x86 BRANCH=current`, family and `LINUXFAMILY` `apple-x86`,
  patch dir `archive/apple-x86-current`, config `linux-apple-x86-current`. Names below this section are the old ones.
- Same 3 commits on armbian-build `extensions`, renamed; the PR has to be re-cut. Backup: `extensions-backup-pre-pr-fixes-20270101`.
- Pre-T2 Intel Macs: should boot, untested on purpose (user). No nouveau/radeon; `applesmc`, `hid_apple`, `apple_gmux` blacklisted.
- Checked: sync without bump + `rewrite-kernel-config` give the same files as on the branch. No kernel or image built since the rename.
- Without a bump the sync fails once Fedora's `fNN` branch has moved: dist-git refuses to serve the locked commit by sha. Not fixed.
  Workaround: fetch `f45` with `--shallow-since` in `cache/sources/kait2en-fedora-kernel`, check out the commit, sync with `OFFLINE_WORK=yes`;
  then `rewrite-kernel-config` *without* `OFFLINE_WORK` (offline, the kernel tree keeps the patched HEAD and all patches fail).
- Existing installs (the MBP16,1) don't upgrade across the rename: other package names for the kernel and BSP.
- Board file is `apple-x86.wip` (user, 2027-01-01).
- armbian.github.io has the board assets as `apple-t2-x86` (#616, merged), so the asset check on #11955 fails until they're renamed:
  https://github.com/armbian/armbian.github.io/pull/649 (2027-01-01), branch `apple-x86-assets`.
- Draft PR replies: [../armbian/pr-replies-11952-11955.md](../armbian/pr-replies-11952-11955.md).

## Old linuxt2 patches dropped from generic uefi-x86 (2027-01-01)

- Two commits at the tip of armbian-build `extensions`: "uefi-x86-6.12 (legacy)" and "uefi-x86-6.18 (oldlts): drop all Apple T2
  (linuxt2) patches". The user cuts one PR from both. Backup: `extensions-backup-pre-uefi-t2-drop-20270101`.
- Trap: `APPLE_BCE` (`default m`) selected `SOUND`/`SND`, so config rewrites had dropped both lines. They're back in the two configs;
  without them no sound driver at all is built.
- Kept in 6.18: `INPUT_PROP_PRESSUREPAD`, `test_fortify`. Kept everywhere: mainline Apple driver options (older Macs, keyboards, mice).
- Dropped with the rest (user): i915 "Discard large BIOS framebuffers".
- Checked: full configs with/without the patches, patches apply, `rewrite-kernel-config` changes nothing. Not compiled: CI does that
  (user: no local builds of these kernels).

## Resume here (state 2026-12-18)

- History rewritten 2026-12-18 on armbian-build `extensions`: 2 commits for the PR: (1) family + board (sync code
  et al, `README.txt` in the patch dir), (2) `patches.local` patches, all together. NO sync output on the branch: the
  user won't PR it; upstream runs the README commands after merge (one sync commit). Last sync commit (Docker-verified):
  `backup/extensions-pre-ka7-readme-20261218`. Formerly (3) ONE sync commit (`uefi-x86-apple-t2: import KaiT2en 1cda9f9dd576 on Fedora 7.3.9-300`, from `KAIT2EN_BUMP=yes`:
  nothing newer). Keep it that way: hand commits never carry the patch dir (except `patches.local/*.patch`) or the
  kernel `.config`; a new sync = a new sync commit. Old history: `backup/extensions-pre-ka7-sync-squash-20261218` (original), `backup/extensions-pre-ka7-3commits-20261218` (13-commit step).
- armbian/build PR https://github.com/armbian/build/pull/11955 (all 3 commits, user sent 2026-12-18). Its board-assets
  bot needs armbian/armbian.github.io PR https://github.com/armbian/armbian.github.io/pull/616 (board image from Apple's
  MBP16 support photo, whitesmoke Apple logo, `board-instructions/apple-t2-x86.md`); clone `/opt/linuxdev/armbian.github.io`,
  branch `apple-t2-x86-assets`. After #616 merges: re-run the check on #11955.
- Sync output is no longer root-owned: `run_after_build__kait2en_reset_owner` (core `reset_uid_owner`) covers the patch
  dir, the kernel `.config` (rewrite-kernel-config copies it with `cp -p` as root), the report and the fragment.
- The re-synced `.config` differs from the old one only in `CONFIG_LSM` (core's AppArmor commit, 2026-12-15).
- The user's MacBookPro16,1 runs the second image from the USB SSD (WD SN570 in an RTL9210 enclosure), updated since by
  packages: newest kernel and BSP, GRUB script and console-setup by hand. root@192.168.66.12 (DHCP reservation for MAC
  8c:ae:4c:dd:10:78, `apple-t2-x86-2gbit-eth-usb.fritz.box`, since 2026-12-17). The newest image is built, but not booted and not on any disk.
- Works there: normal boot, wired network, Wi-Fi (firmware from macOS; scan only), panel, external monitor over USB-C,
  USB storage, Bluetooth scan, dGPU sleep in the last boot.
- Not tested: joining a Wi-Fi, Bluetooth pairing/audio, speakers/mic, Touch Bar, suspend, BCM4377 Macs, other models.
- **Waiting for the user:**
  - reboot into the newest kernel (normal entry); then check dGPU sleep again, with and without a monitor plugged in
  - send the `Tested-by` for the i915 patch: [`apple-t2-i915-fbdev-tested-by.txt`](apple-t2-i915-fbdev-tested-by.txt)
  - desktop image for the full tests: which desktop (GNOME/KDE suggested), same SSD or another drive?
- Desktop research: [apple-t2-desktop.md](apple-t2-desktop.md); implementation (rootfs hooks + `desktop-simple-kde`): [../armbian-rootfs-desktop-implementation.md](../armbian-rootfs-desktop-implementation.md).
- Later: phase 2 userspace (UCM, t2-services/dsp debs, initramfs keyboard, suspend hook); phase 3 bump workflow; the user
  talks to KaiT2en about a T2 profile fragment file.

### Rules from the user

- Generic UEFI stays untouched by T2 work, ALWAYS. Anything from KaiT2en is synced from the lock, never hand-copied.
- Never ship Apple firmware. `armbian-apple-firmware` is always run by hand: no hints, no automation, no download.
- On the Mac: never reboot it (needs the Option key). Its internal disk (macOS, Fedora): read-only mounts at most.
- The brcmfmac AWDL Oops is not to be reported for now. `kernel-preserve-mtimes` is to be left alone.
- Writing the SSD: stream over ssh into `dd` on the x13s (root@192.168.66.19,
  `/dev/disk/by-id/usb-Realtek_RTL9210_NVME_012345682942-0:0`); no copy, no backup, no verify.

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
