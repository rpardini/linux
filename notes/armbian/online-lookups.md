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
- Next: VM test, with KVM (user, 2026-12-30: emulation is too slow; get KVM working).
  - Nested virtualization is on and `/dev/kvm` works, but guests hang: they boot to udev, then vCPUs stall in `cpu_do_idle`
    (`rcu_sched detected expedited stalls`), also with 1 vCPU. `kernel-irqchip=off` hangs in the firmware. Emulated, the same image boots.
    Matches the reported macOS bug. Workaround asked from the `lima-vms` session: `kvm-arm.vgic_v3_group1_trap=1` on this VM's
    kernel command line, and a reboot. The 7.4 kernel here has the parameter.
  - After the reboot: `cat /proc/cmdline`; `sudo dmesg | grep -i 'sysreg trapping'`; `stat -c %G /dev/kvm` must say `kvm`
    (it was `clock` after an apt install, until `systemctl restart systemd-udevd`).
  - Images are in `/opt/linuxdev/runs/online-lookups-vm/{yes,no}/image.img` (uefi-arm64 `cloud` trixie, kernel from the cache), wizard of #369 in `deb369/`.
  - Scripts there, copies in `scripts/armbian-vm/`. Run `prep.sh` again for each: `vm-yes yes keep`, `vm-no-firstlogin no none`, `vm-no-wizard no 369`.
    Then in tmux: `NICE=0 DRY_RUN=0 scripts/40-tmux-run.sh <run> -- env ACCEL=kvm <dir>/vm.sh <run>`. `seen.sh <run>` lists what it contacted.
  - The user watches the serial console in the tmux window. The cloud kernel has only `hvc0`, no `ttyAMA0`; `prep.sh` sets `console=hvc0`.
  - Drive the login with `tmux send-keys`: first login, second login, `/etc/cron.daily/armbian-featured`; then compare `yes` with `no`.
- Until the wizard change is released, wizard images still contact `ipinfo.io/ip` for the network check.
- Open gap: the wizard runs `armbian-config --api` at startup (kernel list, desktop list). Its `set_runtime_variables` fetches
  `raw.githubusercontent.com/openzfs/.../META` with `wget` when apt knows a `zfs-dkms` candidate. The setting doesn't cover it;
  from reading the code, not measured. Known and accepted: leave configng alone (user, 2026-12-23).
