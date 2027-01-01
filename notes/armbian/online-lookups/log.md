# Online lookups: log

## 2026-12-23

- Decided: no unprompted online lookups. First form: `EXTERNAL_ACCESS` / extension `no-external-access`.
- User: leave configng alone (see the open point in [README.md](README.md)).

## 2026-12-30

- Reworked into the core variable `IMAGE_ONLINE_LOOKUPS`.
- armbian-build `extensions`: 4 commits at the tip, plus "rpardini: conf: IMAGE_ONLINE_LOOKUPS=no" further down. The old commits are dropped.
  - Backup branch: `extensions-backup-pre-online-lookups-20261230`. The branch was rewritten: pushing it needed force.
- armbian-external: branch `firstrun-gui-online-lookups`, 1 commit on main of that day. Replaces `firstrun-gui-external-access`.
  - PR armbian/external#369 opened (signed off by the user).
  - Slint, `SET_LANG_BASED_ON_LOCATION=n` and Enter key were already merged (#334).
- Tested: core function and scripts with stubbed `curl`/`ip`, config dumps (`yes`, `no`, bad value), 89/89 wizard tests in a trixie container.
- The user tested it on multiple devices.
- VM test done ([vm-test.md](vm-test.md)).
- PRs armbian/build#12214 and armbian/external#369: CodeRabbit's 3 findings fixed.
  - #369 force-pushed (`1364a23`).
  - For #12214 the last two commits on `extensions` were rewritten, for the user to force-push and re-cut the PR.
  - Backup: `extensions-backup-pre-review-fixes-20261230`.

## 2026-12-31

- Merged: armbian/build#12214, armbian/external#369.

## 2027-01-01

- Follow-up PRs opened: armbian/external#378 (drive scan), armbian/configng#1266 (`--api` without menu updates).
- CodeRabbit finding on the drive-scan PR fixed (amended): no "Making Windows smaller" during the retry scan. Pushed to the PR.
- Both follow-ups merged.
