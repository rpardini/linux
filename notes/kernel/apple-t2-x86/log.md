# KA7: log

## 2026-12-17

- Design decided with the user: board `apple-t2-x86`, family `uefi-x86-apple-t2` (sources `uefi-x86`),
  `LINUXFAMILY=x86-t2`, `BRANCH=fedora` only. `uefi-x86` configs are distro-style (edge: 5879 symbols, 4856 =m).
- Implemented on `extensions`: patch dir `uefi-x86-t2-fedora/`, `config/kernel/linux-uefi-x86-t2-fedora.config`.
- First lock: 43 runtime patches kept, 1 refreshed, 0 dropped.
  - i915-0003: 7.3.9 added `QUIRK_ENABLE_DPCD_BACKLIGHT` next to its hunk. KaiT2en applies with
    `patch --fuzz=3`; the sync does the same and writes a refreshed patch.
- Lessons baked into the code:
  - `series.conf` entries must live in subdirs (Armbian also applies loose top-level `*.patch`: applied twice).
  - Module commit bodies must not start a line with "From " (mbox split).
  - KaiT2en runtime patches have no mbox `From ` line / `Date:` (some no `From:`): wrapped as proper mails,
    dated from KaiT2en git, else Armbian's parser makes them `From: None`, date = now (not reproducible).
  - `GIT_ARCHEOLOGY=no` (user's idea): archeology would pull authors from armbian-build history.
  - The extractor accepts only known `build.sh` conditions (`.prepared` = true, stale-tree repair = false).
- Verified: rewrite twice from the lock = byte-identical; `rewrite-kernel-config` OK (4571 lines, T2 =m).
  - Built `linux-image-fedora-x86-t2` 7.3.9 with all 18 kait2en modules (incl. t2-ave/t2-sidecar), D0000.
  - Kernel artifact versions of uefi-x86 edge/current and mekotronics-r58x-pro edge identical with/without.
- Booted on the MBP16,1: see [findings.md](findings.md).

## 2026-12-18

- History rewritten for the PR into 2 commits: family + board (with `README.txt`), and `patches.local`.
  - No sync output: the user won't PR it; upstream runs the README commands after merge.
  - Last sync commit (Docker-verified): `backup/extensions-pre-ka7-readme-20261218`. It was
    `uefi-x86-apple-t2: import KaiT2en 1cda9f9dd576 on Fedora 7.3.9-300`, from `KAIT2EN_BUMP=yes`.
  - Backups: `backup/extensions-pre-ka7-sync-squash-20261218` (original),
    `backup/extensions-pre-ka7-3commits-20261218` (13-commit step).
- PR armbian/build#11955 sent by the user with all 3 commits.
- Board-assets PR [armbian.github.io#616](https://github.com/armbian/armbian.github.io/pull/616)
  (board image from Apple's MBP16 support photo, whitesmoke Apple logo, `board-instructions/apple-t2-x86.md`).
  - Clone `/opt/linuxdev/armbian.github.io`, branch `apple-t2-x86-assets`.
- Sync output is no longer root-owned: `run_after_build__kait2en_reset_owner` (core `reset_uid_owner`) covers the
  patch dir, the kernel `.config` (`rewrite-kernel-config` copies it with `cp -p` as root), the report and the
  fragment.
- The re-synced `.config` differs from the old one only in `CONFIG_LSM` (core's AppArmor commit, 2026-12-15).
- Desktop: Fedora reference collected; implementation plan written.

## 2027-01-01

- Renamed to `apple-x86` (Igor on #11955): same 3 commits, renamed. #616 merged with the old asset names; #649 opened.
- "uefi-x86-6.12 (legacy)" and "uefi-x86-6.18 (oldlts): drop all Apple T2 (linuxt2) patches" committed.
  - Backup `extensions-backup-pre-uefi-t2-drop-20270101`.
  - Trap: `APPLE_BCE` (`default m`) selected `SOUND`/`SND`, so config rewrites had dropped both lines.
    - They're back in the two configs; without them no sound driver at all is built.
  - Kept in 6.18: `INPUT_PROP_PRESSUREPAD`, `test_fortify`. Kept everywhere: mainline Apple driver options.
  - Dropped with the rest (user): i915 "Discard large BIOS framebuffers".
  - Checked: full configs with/without, patches apply, `rewrite-kernel-config` no change. Not compiled (CI).
