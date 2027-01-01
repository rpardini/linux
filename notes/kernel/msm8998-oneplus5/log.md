# K33: log

## 2026-11-21

- 62 commits; `make O=.build Image modules dtbs` clean with the trimmed config.
  - Config seeded from `userpatches/config/kernel/linux-msm8998-edge.config` (ARCH_QCOM only, ~1640 syms).
  - Plus CPR3, qcom-hw cpufreq, SPM, icc msm8998 (y), RPM/SMD bits built in, panels/fg/IPA (m).
- `CHECK_DTBS` on cheeseburger: only undocumented-binding warnings, expected for Armbian-only.
  - 8998 cpufreq-hw, OSM OPP properties, F1A `syna,codes`, panel `port`/`rotation`.
- Cosmetic leftovers: panel Kconfig order/blank line (S6E3FA5/FC1), OnePlus dtsi node order.
- First phone tests (`fastboot boot` only, nothing flashed):
  - All 7.4 kernels, upstream too, went to crashdump ~25s after boot, screen on the logo.
  - Cause (RAM dump): the MMSS SMMU probe puts MDSS in a translated domain while MDP still scans the splash.
    - `arm-smmu cd00000.iommu: Unhandled context fault … iova=0x9d638b00` inside cont_splash 0x9d400000.
  - Fix: "iommu/arm-smmu-qcom: Use identity domain for MSM8998 MDSS"
    (+ `qcom,msm8998-mdss` in `qcom_smmu_client_of_match`).
  - With the fix: no crash, but black screen and no gadget within 180s.
    - Also with `pd_ignore_unused` and `modprobe.blacklist=msm,panel_samsung_s6e3fa5`.
  - A forced panic (`rdinit=/nonexistent rootdelay=20 panic=1 qcom_scm.download_mode=1`) rebooted to Android:
    SCM download mode doesn't stick. Long-press Power on a hung kernel also went to Android.
  - Ramdisk at 64MB (`RAMDISK_OFFSET=0x04000000`) didn't change the crash (before the fix).
    - Image sizes 6.1 13.8MiB, 7.4 17.9MiB, Armbian 7.4 27MiB (arm64 header `image_size`): not proven relevant.
  - 2023 6.1 kernel with the 7.4 initramfs: ABL stayed in fastboot, or "powered by android" hang.
    - Not a valid baseline (module mismatch; RPM bits are modules there).
- Evening: those results (except the SMMU crash) are not trustworthy.
  - The test kernels were local builds (`-edge-msm8998`, trimmed config + DRM, simpledrm, pstore) with another
    build's initramfs: modules probably didn't load.
  - The board cmdline had also lost the 2023 `modprobe.blacklist=ipa`.
- Armbian image with the SMMU fix and IPA blacklisted: initramfs shell over ttyACM0 in ~17s.
  - Touch, bq27xxx and UDC OK. 2023's dmesg had msm DRM + panel, touch, battery, CPR3 and gadget all OK.
  - Panel dark (`s6e3fa5: Failed to exit sleep mode: -22`, though `msmdrmfb` existed).
    - Fixed by `prepare_prev_first` in s6e3fa5/s6e3fc1 (patch 0067). Boot text upright, user-verified.
  - Charger (`qcom-smbx`) defers in the initramfs on the `usbin_v` IIO channel (RRADC =m, not in the initramfs).
- cpufreq (CPRh/OSM) fixed on 7.4 (armbian patches 0064–0066):
  - genpd links a single-domain consumer's required-opps after `->attach_dev()`, but CPR3 fills the shared CPU
    OPP table in it: `dev_pm_opp_set_config()` WARN/-EBUSY.
  - New `GENPD_FLAG_NO_REQUIRED_OPP_DEV` (set by CPR3 on CPRh); cpufreq-hw drops `PD_FLAG_REQUIRED_OPP`,
    reads OPPs via the genpd vdev and returns 0, not the domain count.
  - policy0 300–1900.8 MHz, policy4 up to 2361.6 MHz, schedutil; raid6 7033 MB/s (6.1: 6596).
- Late: `rootfs.img` flashed to `userdata`, full system up; the phone got 192.168.66.2xx.
  - Initrd cache key didn't include the usb-gadget hook inputs (stale initramfs): fixed in
    `lib/functions/image/initrd.sh`.
  - With the modem up, normal shutdown hung (`4080000.remoteproc: timeout waiting for shutdown`).
  - dmesg leftovers: ath10k "invalid MAC address; choosing random", regulatory.db signature, no autofs4,
    GPU devfreq "couldn't update frequency transition information", interconnect sync_state pending on IPA.

## 2026-11-22

- Reboot hang fixed: rmtfs runs with `-s` (stops the modem on exit); qrtr-ns/pd-mapper/tqftpserv could stop
  first, so the modem never acked. Board drop-in orders rmtfs after them.
- IPA: one-cell interconnect specifiers on a two-cell provider, so the third cell was parsed as a phandle
  (cpu@1) and fw_devlink deferred IPA forever. Patch 0068; IPA then probed and handshook with the modem.
- WLAN board data wasn't in Jami's firmware repo: copied from the `modem` partition on boot.
- WiFi still broken; patch 0069 (from sdm660-mainline PR #188 / 2026 HL3.2 series) didn't help.
- User: WiFi parked; `ipa,qcom_q6v5_mss,ath10k_snoc` blacklisted, rmtfs disabled.
- Reboot panic fixed: NULL deref in `gs_close()` (`u_serial`), PID 1 reopening `/dev/ttyGS0` after
  usbgadget-rndis tore down the ACM function.
  - `gs_open()` returns -ENODEV without `driver_data`, the tty core still calls `->close()`.
  - Fix (kernel + patch 0070): return early when no port. Upstreamable. Reboots then OK (2/2, fastboot in 9s).
- Flashed `boot` (v17) and `userdata` (v17 rootfs).
