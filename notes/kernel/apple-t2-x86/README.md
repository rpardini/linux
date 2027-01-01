---
id: KA7
title: Apple T2 / Intel Macs in Armbian (apple-x86), following KaiT2en-Fedora
status: wip
next: implement the rootfs hooks and desktop-simple-kde, or pick another image for the hardware tests
branch: none
updated: 2027-01-01
---

# KA7: Apple T2 Macs (Intel) in Armbian, following KaiT2en-Fedora

Slug `kaiT2en-armbian`. Work happens directly on armbian-build `extensions` (no topic branch).
Test hardware: the user's MacBookPro16,1.

## Rules from the user

- Generic UEFI stays untouched by T2 work, ALWAYS. Anything from KaiT2en is synced from the lock, never hand-copied.
- Never ship Apple firmware. `armbian-apple-firmware` is always run by hand: no hints, no automation, no download.
- On the Mac: never reboot it (needs the Option key). Its internal disk (macOS, Fedora): read-only mounts at most.
- Ask before builds and before touching the Mac.
- The brcmfmac AWDL Oops is not to be reported for now. `kernel-preserve-mtimes` is to be left alone.
- Writing the SSD: stream over ssh into `dd` on the x13s (`root@192.168.66.19`,
  `/dev/disk/by-id/usb-Realtek_RTL9210_NVME_012345682942-0:0`); no copy, no backup, no verify.
- KaiT2en rejects AI-made PRs/issues: any contact with them is the user's.
- No local builds of the generic uefi-x86 kernels: CI does that.

## Resume here

- [armbian/build#11955](https://github.com/armbian/build/pull/11955) is open, retitled "apple-x86: …".
- Its asset check fails until [armbian.github.io#649](https://github.com/armbian/armbian.github.io/pull/649)
  (rename to `apple-x86`, branch `apple-x86-assets`) is merged; then re-run it.
- The generic uefi-x86 T2 patch drop is a separate PR, cut by the user (2 commits at the tip of `extensions`).
- Waiting for the user:
  - Reboot into the newest kernel, then check dGPU sleep again, with and without a monitor.
  - Send the `Tested-by` for the i915 patch: draft (`drafts/kernel/apple-t2-x86/i915-fbdev-tested-by.txt`).
  - Desktop image for the full tests: same SSD or another drive?
- **Desktop: designed and planned (2026-12-18), not implemented.** KDE Plasma, Wayland only (user).
  - Missing in `armbian-build`, on all branches (2027-01-01): `rootfs-hooks.sh` and `desktop-simple-kde`.
  - Only `desktop-chrome-chromium` exists (2026-12-22). It uses image hooks, not the planned rootfs hooks.
  - Start from the [implementation plan](../../armbian/rootfs-hooks/plan.md).
- Open: the notes want 2 commits and no sync output on the PR; #11955 has 3, one the "import KaiT2en" sync.
- Open: the notes say the PR "has to be re-cut" after the rename; GitHub already shows the new title (2027-01-01).
- Open: `remotes.tsv` still names `BOARD=mac-x86-t2`.
- Open: not checked on lore whether the i915 `Tested-by` was sent.

## Now (since the rename of 2027-01-01)

- `BOARD=apple-x86` (`apple-x86.wip`), `BRANCH=current`, family and `LINUXFAMILY` `apple-x86`.
  - Asked by Igor on #11955, user agreed. `current` moves with Fedora.
- Files: `config/sources/families/apple-x86.conf` (all logic), the board file (cmdline),
  `patch/kernel/archive/apple-x86-current/`, `config/kernel/linux-apple-x86-current.config`.
  - Generated: `kait2en.lock`, `series.conf`, `patches.runtime/<set>/`, `patches.modules/`,
    `patches.armbian/kait2en-glue.patch`, `t2-profile.config`, `kernel-args.conf`, `modprobe.conf`.
  - Hand-made: `patches.local/` (own fixes; the sync drops them from `series.conf` once upstream has them).
  - Commands: `README.txt` in the patch dir.
- Lock: Fedora f45 `7.3.9-300` (dist-git `1d0e057d3a1d`) → `tag:v7.3.9`; KaiT2en `1cda9f9dd576` (2026-12-14).
- Pre-T2 Intel Macs: should boot, untested on purpose (user). No nouveau/radeon.
  - `applesmc`, `hid_apple`, `apple_gmux` blacklisted.
- Checked: sync without bump + `rewrite-kernel-config` give the branch's files. No build since the rename.
- Existing installs (the MBP16,1) don't upgrade across the rename: other kernel and BSP package names.
- Backup: `extensions-backup-pre-pr-fixes-20270101`.

### Known problem: sync after Fedora's branch moved

- Without a bump the sync fails once `fNN` has moved: dist-git refuses to serve the locked commit by sha. Not fixed.
- Workaround: fetch `f45` with `--shallow-since` in `cache/sources/kait2en-fedora-kernel`, check out the commit,
  sync with `OFFLINE_WORK=yes`.
  - Then `rewrite-kernel-config` *without* `OFFLINE_WORK` (offline, the tree keeps the patched HEAD, patches fail).

## Decisions (user)

- Everything generated from a **lock** in the patch dir (so it is hashed): dist-git branch + sha + NVR →
  `KERNELBRANCH=tag:vX.Y.Z` (vanilla) and `KAIT2EN_SHA`. Armbian builds on schedule, so both are pinned.
- Dist-git branch: newest `fNN` whose head is a final kernel (no `0.rc`). No Bodhi, git only.
- All code in family code (no extension), bash + jq, no Python. Own `LINUXFAMILY`, so other families never rebuild.
- `rewrite-kernel-patches` (`REWRITE_PATCHES=yes`) re-imports from the lock through Armbian's rewrite.
  - `KAIT2EN_BUMP=yes` moves the lock first. Patches already in the `.y` are dropped and recorded.
- Config = Fedora `kernel-x86_64-fedora.config` + T2 fragment + Armbian fragment; the sync replaces `.config`.
  - T2 fragment: extracted from `apps/t2-kernel-builder/engine/build.sh --t2-config` (a fragment file upstream later).
  - Armbian fragment: inline `opts_*` in family code, also written to `output/`.
  - Check that `T2_REQUIRED_MODULES` survive as `=m`.
- `EXTRAWIFI=no` for the family.
- Daily bump job (same code path) opens PRs, on the user's self-hosted runners.
- Talking to KaiT2en (org repo, fragment file) is the user's job.
- The board file stays family-based; EvilOlaf's question on #11955 was answered that way.
- History: hand commits never carry sync output (patch dir except `patches.local/*.patch`, kernel `.config`).
  - All generated files go in ONE sync commit; a new sync = a new sync commit.

## The Mac

- MacBookPro16,1, `root@192.168.66.12` (DHCP reservation for MAC `8c:ae:4c:dd:10:78`,
  `apple-t2-x86-2gbit-eth-usb.fritz.box`).
- Runs Armbian from a USB SSD (WD SN570 in an RTL9210 enclosure): second image, since updated by packages.
  - Newest kernel and BSP, GRUB script and console-setup by hand.
  - The newest image is built, not booted and not on any disk (state 2026-12-18).
- Works: normal boot, wired network, Wi-Fi (firmware from macOS; scan only), panel, external monitor over USB-C,
  USB storage, Bluetooth scan, dGPU sleep in the last boot.
- Not tested: joining a Wi-Fi, Bluetooth pairing/audio, speakers/mic, Touch Bar, suspend, BCM4377 Macs,
  other models.

## Later

- Phase 2 userspace (UCM, t2-services/dsp debs, initramfs keyboard, suspend hook); phase 3 bump workflow.
- The user talks to KaiT2en about a T2 profile fragment file.

## Files

- [findings.md](findings.md): boot bugs and GRUB debug entries, EFI boot control, Wi-Fi/Bluetooth, graphics, image.
- [upstreams.md](upstreams.md): how KaiT2en-Fedora/Arch/NixOS and Fedora dist-git move.
- [desktop.md](desktop.md): desktop research and the Fedora + KaiT2en reference install.
  - [Implementation plan](../../armbian/rootfs-hooks/plan.md),
    [hooks design](../../armbian/rootfs-hooks/design.md).
- PR replies (`drafts/armbian/pr-replies-11952-11955.md`).
- [log.md](log.md): history, backups.
- Reference clones: `~/linuxdev/kaiT2en-armbian/{KaiT2en-Fedora,KaiT2en-Arch,KaiT2en-NixOS,kait2en.github.io}`
  (remote `kait2en-upstream`, in `remotes.tsv`).
