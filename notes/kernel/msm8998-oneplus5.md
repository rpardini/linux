# K33: OnePlus 5 (cheeseburger, MSM8998) on mainline, for Armbian

- Branch `mainline/msm8998-oneplus5`, base `v7.4-rc3`, worktree `~/linuxdev/kernel-msm8998` (build dir `.build`).
- Goal: Armbian `msm8998` family (`edge` = `tag:v7.4-rc3`), board `oneplus-cheeseburger.wip`, patches in
  `armbian-build/patch/kernel/archive/msm8998-7.4/`. Headless first, then panel/GPU/etc. as far as they work.
- Plan: `~/.claude/plans/armbian-build-years-ago-i-peaceful-meadow-of-fd2dd403-2039-4c84-9836-d3ac202dd5a7.md`.
- 2023 attempt (dead at v6.1.1): `armbian-build/userpatches/` (`oneplus5.wip`, `msm8998.conf`, `fastboot_image.sh`,
  `initramfs_usb_gadget/`, `kernel/msm8998-edge/`, `oneplus5.README.md`), kernel branch
  `kernel-rpardini-linux/armbian-next-msm8998-6.1-20231025`.

## Sources (remotes, all fetch=n in remotes.tsv)

| Remote / series | What we take |
|---|---|
| `kernel-msm8998-mainline` `qcom-msm8998-6.1.y` | the OnePlus 5 stack (Jami Kettunen et al.); forward-port source |
| `kernel-msm8998-mainline` `qcom-msm8998-6.18.y` | Nubia-only, nothing for OnePlus |
| `kernel-sdm660-mainline` `qcom-sdm660-7.2.y` | 7.2-rebased SMMU (TTBR1 skip, mss identity), WLED irq fix, DSI reset, Yassine's `pmi8998_fg` + fixes |
| `kernel-somainline` `topic/cpr3hh` (2024-07) | CPR3+ (= Konrad's v15 `20240708-topic-cpr3h-v15`) + qcom-hw CPRh/OSM + msm8998 SAW/cpufreq DT |
| lore `20261019-msm8998-icc-v1-0-c2da3934b6c8@oss.qualcomm.com` | Dmitry's icc-rpm based MSM8998 interconnect (8 patches), replaces the 2020 driver |

Research mboxes: `lore/research/msm8998-cpr3/`.

## Triage of the 6.1 stack

- Already upstream: SMB2 charger (now `qcom_smbx`), RRADC, RMI4 F1A, AW9523 binding, sagit DT, cpufreq-dt blocklist,
  `qcom,freq-domain` binding, mmcc enabled by default.
- Dropped:
  - pm8998 VADC channels (buggy: both REF_GND)
  - a5xx "TTBR1 extravaganza" (sdm660 runs a5xx with the TTBR1 skip only)
  - a540 MODULE_FIRMWARE (msm has none upstream; Armbian initramfs hook adds fw)
  - ath10k fake-MSA hack → DT `qcom,no-msa-ready-indicator` on the OP5 wifi node
  - WIP reserved-mem renames, defconfigs, -O3/A73/initcall tweaks, Nubia/Fxtec/Sony DTs
- Deferred:
  - SMMU bypass/secure context banks (2-5, LPASS IOMMU = audio)
  - SPMI haptics: upstream `qcom,spmi-haptics.yaml` is now PMIH0108; ours would need renaming
  - audio (wcd9335/lpass/TFA9890; was disabled on OP5 in 2023 anyway)
- Ported by hand:
  - gcc critical flags (MISC part upstream)
  - panels → `devm_drm_panel_alloc()` / `drm_of_get_panel_orientation()`
  - DT dsi labels → `mdss_dsi0*`, pinctrl `-state` names
  - simple-battery moved out of reserved-memory
  - fg node `battery@4000`
  - CPR common move onto upstream `drivers/pmdomain/qcom/cpr.c`
  - qcom-cpufreq-hw: 3-way replay of upstream 6.10→7.4 delta onto the CPRh version (+ Shikra LUT mask)
  - `devm_pm_opp_attach_genpd` → `devm_pm_domain_attach_list()`

## Build state (2026-11-21)

- 62 commits. `make O=.build Image modules dtbs` clean (no warnings) with the trimmed config.
- Trimmed config seeded from `userpatches/config/kernel/linux-msm8998-edge.config` (ARCH_QCOM only, ~1640 syms) + CPR3,
  qcom-hw cpufreq, SPM, icc msm8998 (y), RPM/SMD bits built in, panels/fg/IPA (m). Copy at the Armbian config.
- `CHECK_DTBS` on cheeseburger: only undocumented-binding warnings (8998 cpufreq-hw, OSM OPP props, F1A `syna,codes`,
  panel `port`/`rotation`). Expected for Armbian-only.
- Cosmetic leftovers: panel Kconfig order/blank line (S6E3FA5/FC1), OnePlus dtsi node order.

## Armbian (extensions branch, 2026-11-21)

- Commits: "rpardini: drop 2023 oneplus5/msm8998 userpatches" (old files shadowed the new family), "bsp: usb-gadget-network:
  optional ACM serial function", "msm8998: new family (edge 7.4) and OnePlus 5 (cheeseburger) board, WIP".
- Image builds: `compile.sh build BOARD=oneplus-cheeseburger BRANCH=edge RELEASE=trixie BUILD_MINIMAL=yes EXPERT=yes`.
  Outputs `*.boot_msm8998-oneplus-cheeseburger.img` (30MB), `*.rootfs.img` (1.5GB; armbian-firmware dropped, only the
  OnePlus firmware repo is shipped: qcom/, qca/, ath10k/).
- Firmware fetch runs inside the bsp hook (`fetch_sources_tools` only runs for u-boot artifacts).
- `zz-update-abl-kernel` is generic (`packages/bsp/qcom-abl/`); kebab/elish still use their own copies.

## Phone testing (2026-11-21, x13s root@192.168.66.19, phone serial c212167d)

- Setup on x13s: adb, fastboot, mkbootimg, qdl 2.8 (trixie-backports) installed. Work dir `/root/op5/`:
  - `boot.img`/`rootfs.img` (Armbian build), `unpacked/` (kernel+ramdisk from boot.img)
  - `try.sh <name> "<extra cmdline>"` (env `KERNEL=`, `RAMDISK_OFFSET=`): repack + `fastboot boot`, watches 180s for
    gadget (cdc_acm/ncm) or crashdump (05c6:900e); on crashdump auto `qdl ramdump` (KMSG, PMSG, DDRCS0_0 2GB, ...) into
    `/root/op5/ramdump/<name>-<time>/`.
  - kernels: `dbg-kernel` (patched, +simpledrm/pstore), `fix-kernel` (dbg + SMMU fix), `up-kernel` (plain v7.4-rc3),
    `old-kernel`/`old2-kernel` (2023 6.1 branch; old2 = RPM builtin + simpledrm). All are Image.gz+dtb.
- Phone: unlocked, non-A/B, boot 64MB, userdata ~53GB. Nothing flashed yet (only `fastboot boot`).
- USB in Android was flaky through the hub; fastboot/crashdump enumerate fine.
- Recovery from crashdump/EDL loop: unplug USB, hold Power 30-40s, Vol Up + Power, replug.
- Crash dumps: OnePlus XBL exposes KMSG.txt at 0xac17e00c (downstream ramoops layout) = garbage for us; the real log is
  in DDRCS0_0.BIN (phys 0x40000000+): `dd skip=0x6C000000` (ramoops at 0xac000000) + `strings`, from `Linux version 7.4`.
  Only dump in ONE qdl run: any qdl ramdump session ends with a reset (lost one dump that way).

### Findings

1. All 7.4 kernels (patched, upstream) crashed into crashdump ~25s after `fastboot boot`, screen stayed on logo.
   Cause (from RAM dump): MMSS SMMU probe puts MDSS into a translated domain while MDP still scans out the splash
   (`arm-smmu cd00000.iommu: Unhandled context fault ... iova=0x9d638b00` inside cont_splash 0x9d400000) → firmware reset.
   Fix committed on K33: "iommu/arm-smmu-qcom: Use identity domain for MSM8998 MDSS" (+`qcom,msm8998-mdss` in
   qcom_smmu_client_of_match). NOT yet in armbian patch dir / not rebuilt via Armbian.
2. With the fix (`fix-kernel`): no crash (no white LED), but screen goes black and no USB gadget within 180s.
   Tried `pd_ignore_unused`, and `modprobe.blacklist=msm,panel_samsung_s6e3fa5`: still black, no gadget.
3. Forced panic (`rdinit=/nonexistent rootdelay=20 panic=1 qcom_scm.download_mode=1`) rebooted to Android, not
   crashdump: SCM download mode doesn't stick. Long-press Power on a hung kernel also went to Android.
4. Ramdisk at 64MB (`RAMDISK_OFFSET=0x04000000`) didn't change the crash (before the fix). Image sizes: 6.1 13.8MiB,
   7.4 17.9MiB, Armbian 7.4 27MiB (arm64 header image_size) — not proven relevant.
5. 2023 6.1 kernel with the 7.4 initramfs: ABL stayed in fastboot (never left), or "powered by android" hang — not a valid
   baseline (modules mismatch; RPM bits are modules there).
- Caveat: test kernels are local builds (`kernel-msm8998/.build`, LOCALVERSION=-edge-msm8998, config = trimmed +
  DRM=y/DRM_SIMPLEDRM/PSTORE) booted with the Armbian initramfs: module vermagic/CRCs may not match → initramfs modules
  (rmi, i2c-qup, msm, gadget-related?) may fail to load. Gadget needs dwc3/qusb2/configfs (builtin) + regulators.

## 7.4 boots to initramfs (2026-11-21, evening)

- What was wrong before: test kernels were local builds repacked with the initramfs of another build (findings 2-5
  above are not trustworthy); the board cmdline had lost the 2023 `modprobe.blacklist=ipa`; the Armbian image was
  never booted with the SMMU fix.
- 2023 setup (6.1.1) kept as reference in armbian-build `userpatches/oneplus5-2023/` (not scanned by the build).
  Its dmesg: msm DRM + panel, touch, battery, CPR3, gadget all OK.
- Armbian 7.4 image (`PREFER_DOCKER=no ./compile.sh rpardini-generic build BOARD=oneplus-cheeseburger BRANCH=edge
  RELEASE=trixie`) with SMMU fix + IPA blacklisted: initramfs shell over ttyACM0 in ~17s; touch, bq27xxx, UDC OK.
- Panel: was dark (`s6e3fa5: Failed to exit sleep mode: -22`; `msmdrmfb` existed anyway). Fix: `prepare_prev_first`
  in s6e3fa5/s6e3fc1 (patch 0067). Now boot text on the panel, upright (user-verified). Verify display by asking.
- cpufreq (CPRh/OSM) fixed on 7.4 (K33 commits, armbian patches 0064-0066):
  - genpd core links a single-domain consumer's required-opps after `->attach_dev()`; CPR3 fills the shared CPU OPP
    table in attach_dev → `dev_pm_opp_set_config()` WARN/-EBUSY. New `GENPD_FLAG_NO_REQUIRED_OPP_DEV`, set by CPR3
    on CPRh; cpufreq-hw drops `PD_FLAG_REQUIRED_OPP`, reads OPPs via the genpd vdev, returns 0 (not the domain count).
  - Result: policy0 300-1900.8 MHz, policy4 up to 2361.6 MHz, schedutil; raid6 7033 MB/s (6.1: 6596).
- pstore/ramoops at 0xac000000 does NOT survive: neither Vol Up+Power nor a warm `reboot bootloader` (the
  bootloader wipes/reuses it). Kernel has PSTORE on anyway.
- Charger (`qcom-smbx`) defers in the initramfs on the `usbin_v` IIO channel: RRADC is =m and not in the initramfs
  (MODULES=most skips iio); expected to resolve on the rootfs.

## Full system from userdata (2026-11-21, late)

- `rootfs.img` flashed to `userdata`, `fastboot boot` of the matching boot image (root=UUID must match the rootfs).
  Boots in ~1 min; cloud-init (rpardini-generic) fetches the recipe and runs clean.
- Network: phone is a DHCP client on usb0 (bsp `USB_GADGET_IP=dhcp`, fixed MAC 02:68:a5:29:13:01 from the serial;
  host side `enx0268a5291302`), bridged into the LAN on the x13s (`br0`, temporary networkd files in
  `/run/systemd/network/05-op5-*`, `06-op5-br0.network`; gone after an x13s reboot). Phone got 192.168.66.2xx.
- Console: `console=ttyGS0,115200 console=tty1` (tty1 last = /dev/console). With ttyGS0 last, every systemd status line
  blocked ~15s whenever nothing on the host read ttyACM0 (11+ min boots, slow shutdowns).
- Serial login: rpardini's `more_like_ubuntu_cloud` removed armbian-autologin-agetty while the core CONSOLE_AUTOLOGIN
  override pointed serial-getty@ at it → crash loop. Extension now sets `CONSOLE_AUTOLOGIN=no`.
- Root has no password (cloud-init extension locks it); access is by ssh key. For testing, the x13s root key
  (`/root/.ssh/id_ed25519`, "x13s-op5-test") gets added to the rootfs image before flashing.
- initrd cache: the usb-gadget hook inputs weren't in Armbian's initrd cache key → stale initramfs; fixed in
  `lib/functions/image/initrd.sh`.
- Clock: PMIC RTC reads 1970 → cloud-init's https:// fetch failed ("certificate is not yet valid"). New
  `CLOUD_INIT_TIMESYNCD=yes` (rpardini cloud-init extension) waits for systemd-time-wait-sync (120s timeout).
- Modem: reboot hangs in the normal shutdown path with the modem up (`4080000.remoteproc: timeout waiting for
  shutdown`, likely when rmtfs/qrtr/pd-mapper stop). `systemctl reboot -ff` (no service stop) reboots fine.
  Workaround: `modprobe.blacklist=ipa,qcom_q6v5_mss` (also kills WiFi: WLFW runs on the modem).
- dmesg leftovers: ath10k "invalid MAC address; choosing random", regulatory.db signature, no autofs4, GPU devfreq
  "couldn't update frequency transition information"; interconnect sync_state pending on IPA (blacklisted).

### Test rig (x13s `/root/op5/`)

- `ser.py "<cmd>" <secs>`: send a command to ttyACM0 and print the output (run `dmesg -n 1` first).
- `to-fastboot.sh`: phone in an Armbian initramfs → fastboot without buttons: pushes `www/rbl` (static
  `reboot(RESTART2, "bootloader")`) over the gadget net (host 10.42.42.1 on the iface with USB VID 1d6b, phone
  10.42.42.2; the x13s LAN adapter is also cdc_ncm, don't match by driver) and runs it.
- `reader-6.1.img` (2023 6.1 + PSTORE), `a74-v11.img` + `rootfs-v11.img` (current 7.4).
- Phone reboots to fastboot from the full system: `ssh root@<phone> systemctl reboot -ff --reboot-argument=bootloader`
  (`-ff` avoids the modem shutdown hang; needed while the modem runs).

## Modem / WiFi (2026-11-22)

- Reboot hang fixed: rmtfs runs with `-s` (stops the modem on exit); at shutdown qrtr-ns/pd-mapper/tqftpserv could stop
  first → modem never acks the stop. Board drop-in `rmtfs.service.d`: `After=qrtr-ns pd-mapper tqftpserv`. Normal
  reboots then work with the modem running. Exception: if the modem is stuck in `crashed`, even `reboot -ff` hangs
  (buttons needed).
- IPA: DT used one-cell interconnect specifiers on a two-cell provider → third cell parsed as phandle (cpu@1),
  fw_devlink deferred IPA forever. Fixed (patch 0068); IPA now probes and handshakes with the modem.
- WLAN board data (`bdwlan*`, `data.msc`) wasn't in Jami's firmware repo; it is on the phone's `modem` partition
  (vfat, `image/`). `oneplus5-firmware.service` copies it on boot when missing.
- WiFi still broken: `wlan0` up + first scan works (10-15 BSS), then within seconds the modem dies with
  `dog_hb.c:266: DOG_HB detects starvation of task …`, recovery → `err_qdi.c:450:EX:wlan_process:1:WLAN RT:1072/1075`,
  often ending with the modem stuck in `crashed`. With wlan0 down the modem is stable. Not fixed by: IPA on, board data,
  skipping quiet mode + scan chan-stat (patch 0069, from sdm660-mainline PR #188 / 2026 HL3.2 series). Firmware:
  WLAN.HL.1.0.c6-00126 (fw_version 0x1007007e).
- Next ideas: ath10k WCN3990 firmware coredump (`modprobe ath10k_core coredump_mask=7`, devcoredump), ath10k debug_mask
  0x100012 to see the last WMI command before the crash, check WiFi on the 2023 6.1 kernel (README said "not really
  stable"), compare with the TxBF-on-disassoc fix and SET_KEY wait patch (sdm660 issue #75).

## Modem/WiFi off; reboot panic fixed (2026-11-22)

- User decision: WiFi parked. Board cmdline blacklists `ipa,qcom_q6v5_mss,ath10k_snoc`; rmtfs disabled. The rmtfs
  ordering drop-in, IPA DT fix and modem-partition firmware copy stay in place for when WiFi is revisited.
- Reboot panic (photo `notes/kernel/msm8998/panic.png`): NULL deref in `gs_close()` (`u_serial`) via
  tty_open → tty_release, PID 1 (systemd reopening /dev/ttyGS0 after usbgadget-rndis tore down the ACM function).
  gs_open() returns -ENODEV without driver_data; the tty core still calls ->close(). Fix (K33 + patch 0070): return
  early when no port. Upstreamable. After it: normal reboots work (2/2, fastboot in 9s).

## Flashed (2026-11-22)

- Phone runs from flash: `boot` = v17 boot image (`/root/op5/a74-v17.img`), `userdata` = v17 rootfs (UUID 83496560…,
  x13s test key added to root's authorized_keys before flashing). Android is no longer bootable from `boot`.
- Kernel upgrades via apt should rewrite `boot` (`/etc/kernel/postinst.d/zz-update-abl-kernel`): untested.
- Access: `ssh root@fe80::68:a5ff:fe29:1301%br0` from the x13s, or its LAN DHCP address (was 192.168.66.224).
  The x13s `br0` bridge is temporary (`/run/systemd/network/05-op5-*`, `06-op5-br0.network`); recreate after an x13s
  reboot, or make it persistent (ask the user).

## Resume here

- Send the u_serial gs_close() fix upstream (linux-usb), ask the user first.
- WiFi (parked): see "Modem / WiFi" next ideas; re-enable ipa/qcom_q6v5_mss/ath10k_snoc + rmtfs.
- ath10k MAC (DT `local-mac-address` / board-specific), GPU smoke test (kmscube etc., ask the user to look).
- Squash K33 fixups (0064/0066 into the CPRh devm_pm_domain_attach_list commit, 0067 into the panel commits) and
  regenerate the patch dir.
- Worktrees: `kernel-msm8998` (K33), `kernel-msm8998-up` (detached v7.4-rc3), `kernel-msm8998-old` (2023 6.1 branch;
  `.config` has RPM builtin + simpledrm). The two extra worktrees can be removed when done.
