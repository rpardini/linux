# Armbian: no unprompted online lookups in the image

Decided 2026-12-23, reworked 2026-12-30: a core variable, no extension. Armbian's own scripts only; the default stays on,
`common-rpardini.conf` turns it off. Was called `EXTERNAL_ACCESS` / extension `no-external-access` before; those names never got merged.

- At build time: `IMAGE_ONLINE_LOOKUPS=yes|no`, default `yes`, anything else is an error. About the image, not the build (`OFFLINE_WORK`).
- On the device: `ONLINE_LOOKUPS=no` in `/etc/default/armbian-online-lookups`. No file means yes. The core writes it into the image only
  for `no` (not the BSP: the BSP version doesn't hash the setting).
- `no` also presets `SET_LANG_BASED_ON_LOCATION=n` in `/root/.not_logged_in_yet`, unless `firstboot.conf` answers it. Needed because
  the published wizard (0.1.39) doesn't read the file yet. Can go once the wizard change is released.
- `FIRSTRUN_GEOLOCATION` is dropped.
- Readers: `20-ip-info` (WAN address), `cron.daily/armbian-featured`, `armbian-firstlogin`, `armbian-firstrun-gui`.
- Network check when off: a default route, nothing sent. A captive portal counts as online.
- `SET_LANG_BASED_ON_LOCATION=y` in a preset still turns the location lookup on.
- Left alone on purpose: NetworkManager's connectivity check (`network-test.debian.org`, every 5 min, desktops), apt timers, fwupd, NTP.

## Resume here (2026-12-30)

- armbian-build `extensions`: 4 commits at the tip, plus "rpardini: conf: IMAGE_ONLINE_LOOKUPS=no" further down. The old commits are dropped.
  Backup branch: `extensions-backup-pre-online-lookups-20261230`. The branch is rewritten: pushing it needs force.
- armbian-external: branch `firstrun-gui-online-lookups`, 1 commit on main of 2026-12-30. Replaces `firstrun-gui-external-access`.
  PR armbian/external#369, opened 2026-12-30 (signed off by the user). Slint, `SET_LANG_BASED_ON_LOCATION=n` and Enter key are merged (#334).
- Tested: core function and scripts with stubbed `curl`/`ip`, config dumps (`yes`, `no`, bad value), 89/89 wizard tests in a trixie container.
- The user tested it on multiple devices (2026-12-30).
- PRs: armbian/build#12214 and armbian/external#369. CodeRabbit's 3 findings are fixed: #369 is force-pushed (`1364a23`); for #12214 the last
  two commits on `extensions` are rewritten, and the user force-pushes and re-cuts the PR.
  Backup: `extensions-backup-pre-review-fixes-20261230`.
- Next: VM test. The user had the `lima-vms` session switch this Lima VM to nested virtualization and shut it down (2026-12-30); M4 Pro, macOS 26.7.5.
  After the reboot check `ls -l /dev/kvm` and `sudo dmesg | grep -iE 'kvm|EL2'`. If test VMs hang or fail: a reported macOS bug with
  kernels newer than 6.17, workaround kernel parameter `kvm-arm.vgic_v3_group1_trap=1` here (https://forum.proxmox.com/posts/876927/, untested).
  Run `-accel kvm -cpu host -M virt`, no savevm/loadvm, fresh qcow2 overlay per run, user networking + `filter-dump` for the pcap.
  Fallback: qemu with hvf on the Mac.
  Then, with the user's OK: apt `qemu-system-arm` + `qemu-efi-aarch64`. Proposed: uefi-arm64 trixie CLI images without cloud-init,
  `no` with firstlogin, `no` with the text wizard from #369, `yes` to compare; capture traffic outside the VM over first boot, two logins, the daily feed job.
- Until the wizard change is released, wizard images still contact `ipinfo.io/ip` for the network check.
- Open gap: the wizard runs `armbian-config --api` at startup (kernel list, desktop list). Its `set_runtime_variables` fetches
  `raw.githubusercontent.com/openzfs/.../META` with `wget` when apt knows a `zfs-dkms` candidate. The setting doesn't cover it;
  from reading the code, not measured. Known and accepted: leave configng alone (user, 2026-12-23).
