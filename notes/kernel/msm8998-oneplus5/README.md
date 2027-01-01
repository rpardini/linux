---
id: K33
title: OnePlus 5 (cheeseburger, MSM8998) on mainline for Armbian
status: wip
next: send the u_serial gs_close() fix to linux-usb (ask the user first)
updated: 2026-11-22
---

# K33: OnePlus 5 (cheeseburger, MSM8998) on mainline, for Armbian

Goal (user: an armbian/build PR): Armbian `msm8998` family, board `oneplus-cheeseburger.wip`.
Headless first, then panel/GPU/etc. as far as they work.

## Resume here

- The phone runs from flash (2026-11-22): `boot` = v17 boot image, `userdata` = v17 rootfs.
  - Android is no longer bootable from `boot`.
- Works: panel (user-verified), touch, USB gadget net, cloud-init, charger, CPRh cpufreq, normal reboots.
- Modem/WiFi/IPA are off (user: WiFi parked): the WCN3990 firmware crashes the modem.
- To do:
  - Send the u_serial `gs_close()` fix upstream (linux-usb), ask the user first.
  - ath10k MAC (DT `local-mac-address` / board-specific); GPU smoke test (kmscube etc., ask the user to look).
  - Squash fixups (0064/0066 into the CPRh `devm_pm_domain_attach_list` commit, 0067 into the panel commits)
    and regenerate the patch dir.
  - Kernel upgrades via apt should rewrite `boot` (`/etc/kernel/postinst.d/zz-update-abl-kernel`): untested.
- Open: the old row said v7.4-rc3 + 71 commits; the branch and the patch dir have 70 (2027-01-01).
- Open: the old memory said 7 fixups are unsquashed; the note names three (0064, 0066, 0067).
- Open: the extra worktrees `kernel-msm8998-up` and `kernel-msm8998-old` don't exist (2027-01-01).
- Open: the plan file `~/.claude/plans/armbian-build-years-ago-i-peaceful-meadow-of-…md` doesn't exist (2027-01-01).
  - Full name: `armbian-build-years-ago-i-peaceful-meadow-of-fd2dd403-2039-4c84-9836-d3ac202dd5a7.md`.

## Rules

- Phone tests: only with Armbian-built images (repacked local kernels gave untrustworthy results).
- Build kernels on the linuxdev VM, not on the x13s (user, 2026-11-21).
- Never claim the display works from logs: ask the user to look.
- Long-press reset and warm reboot both lose ramoops.
- Never `pkill -f` a pattern that matches the ssh command itself.

## Branch and builds

- Kernel: `mainline/msm8998-oneplus5`, base `v7.4-rc3`, worktree `~/linuxdev/kernel-msm8998` (build dir `.build`).
- Armbian (`extensions`): family `msm8998` (`edge` = `tag:v7.4-rc3`), patches in
  `patch/kernel/archive/msm8998-7.4/`.
  - Commits "rpardini: drop 2023 oneplus5/msm8998 userpatches" (old files shadowed the new family),
    "bsp: usb-gadget-network: optional ACM serial function",
    "msm8998: new family (edge 7.4) and OnePlus 5 (cheeseburger) board, WIP".
- Image: `PREFER_DOCKER=no ./compile.sh rpardini-generic build BOARD=oneplus-cheeseburger BRANCH=edge
  RELEASE=trixie BUILD_MINIMAL=yes EXPERT=yes`.
  - Outputs `*.boot_msm8998-oneplus-cheeseburger.img` (30MB) and `*.rootfs.img` (1.5GB).
  - armbian-firmware is dropped, only the OnePlus firmware repo ships (`qcom/`, `qca/`, `ath10k/`).
  - The firmware fetch runs inside the bsp hook (`fetch_sources_tools` only runs for u-boot artifacts).
  - `zz-update-abl-kernel` is generic (`packages/bsp/qcom-abl/`); kebab/elish still use their own copies.
- 2023 setup (6.1.1), reference only: `armbian-build/userpatches/oneplus5-2023/` (not scanned by the build).

## How the system behaves

- Boots in about 1 min; the root=UUID of the boot image must match the rootfs.
- Network: DHCP client on usb0 (bsp `USB_GADGET_IP=dhcp`, fixed MAC `02:68:a5:29:13:01` from the serial).
- Console: `console=ttyGS0,115200 console=tty1`, tty1 last.
  - With ttyGS0 last, every systemd status line blocked ~15s while nothing read ttyACM0 (11+ min boots).
- Root has no password (cloud-init extension locks it); access by ssh key.
  - For testing, the x13s root key (`/root/.ssh/id_ed25519`, "x13s-op5-test") goes into the rootfs before flashing.
- Serial login: the cloud extension sets `CONSOLE_AUTOLOGIN=no`.
  - rpardini's `more_like_ubuntu_cloud` removed armbian-autologin-agetty while the core override still pointed
    serial-getty@ at it: crash loop.
- The PMIC RTC reads 1970: `CLOUD_INIT_TIMESYNCD=yes` waits for systemd-time-wait-sync (120s timeout).

## Modem / WiFi (parked)

- Board cmdline blacklists `ipa,qcom_q6v5_mss,ath10k_snoc`; rmtfs disabled.
  - To revisit: re-enable all of those plus rmtfs.
- Kept for then:
  - The `rmtfs.service.d` drop-in (`After=qrtr-ns pd-mapper tqftpserv`), which fixed the reboot hang.
  - The IPA DT fix (patch 0068).
  - `oneplus5-firmware.service`: copies `bdwlan*` / `data.msc` from the phone's `modem` partition (vfat, `image/`).
- If the modem is stuck in `crashed`, even `reboot -ff` hangs (buttons needed).
- Symptom: `wlan0` up and the first scan work, then within seconds the modem dies.
  - `dog_hb.c:266: DOG_HB detects starvation of task …`, then `err_qdi.c:450:EX:wlan_process:1:WLAN RT:1072/1075`.
  - With wlan0 down the modem is stable. Firmware WLAN.HL.1.0.c6-00126 (fw_version 0x1007007e).
  - Not fixed by: IPA on, board data, skipping quiet mode + scan chan-stat (patch 0069).
- Next ideas: WCN3990 firmware coredump (`modprobe ath10k_core coredump_mask=7`, devcoredump).
  - ath10k debug_mask 0x100012 to see the last WMI command; try WiFi on the 2023 6.1 kernel.
  - Compare with the TxBF-on-disassoc fix and the SET_KEY wait patch (sdm660 issue #75).

## Files

- [testrig.md](testrig.md): the x13s test rig, phone access, fastboot, crash dumps.
- [porting.md](porting.md): sources, and what was taken, dropped, deferred or ported by hand from the 6.1 stack.
- [panic.png](panic.png): photo of the `gs_close()` reboot panic.
- [log.md](log.md): history.
- Research mboxes: `lore/research/msm8998-cpr3/`.
