# AIC8800: log

## 2026-12-28

- Tested on the reComputer RK3576 with edge 7.4, vendor 6.1.172 and vendor-next 6.12.81 ([tests.md](tests.md)).
- Seeed's `fcs960k-aic-bluez` dropped.
- PRs opened, to merge in this order: armbian/firmware#170, armbian/drivers#5 (merge commit, no squash), then armbian/build (no draft yet).
  - Pushing to the fork branches `aic8800-sdk-v5` and `aic8800` changed these PRs while they were open.
  - `drivers_network.sh` pinned to the PR's head commit, from armbian/drivers itself.
    - GitHub serves it through `refs/pull/5/head`, so no fork URL was needed. New commits on the PR meant moving the pin.
  - CI of armbian/drivers uses armbian/build `main`: its aic8800 jobs were to fail until the armbian/build PR was merged.
- Other families committed but unbuilt: CI builds them (user).

## 2026-12-29

- Review of armbian/build#12160, iav: <https://github.com/armbian/build/pull/12160#discussion_r5081338150>
  - Attach before the firmware upload. Correct: without btlpm, `aic-bluetooth` only waited for the SDIO device,
    so `hciattach` could run during the upload.
- Fix, a separate commit on `extensions`: "extensions: aic8800-bluetooth: wait for the firmware before the attach".
  - Load btlpm again, and move `rfkill unblock all` from `ExecStartPre` into `aic-bluetooth`, after the card is found.
  - With a late card the driver gives up after 2 s and the rfkill callback still returns 0.
- Tested on the reComputer RK3576, vendor-next 6.12.81, two boots: attach and scan OK.
  - The log shows the unblock waiting for the Wi-Fi driver's upload. The fix is installed on the board.
- Not tested: a late card. A normal boot can't show the race there: the attach runs 15 to 45 s after the upload.
- Sophgo: not touched (user).
- Replied to iav: <https://github.com/armbian/build/pull/12160#discussion_r5084931273>
- Found the SDIO panic on card removal; user: not now (TODO in [README.md](README.md)).

## 2026-12-30

- Merged: armbian/build#12160, armbian/drivers#5, armbian/firmware#170.
