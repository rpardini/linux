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

Merged 2026-12-31: armbian/build#12214 and armbian/external#369. Follow-ups, PRs opened 2027-01-01:
- drive-scan fix (armbian-external `firstrun-gui-drive-scan-no-freeze`): https://github.com/armbian/external/pull/378
- `--api` without menu updates (armbian-configng `api-skip-menu-updates`): https://github.com/armbian/configng/pull/1266
- 2027-01-01: CodeRabbit finding on the drive-scan PR fixed locally (amended): no "Making Windows smaller" during the retry scan. In the PR since 2027-01-01.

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
- VM test done 2026-12-30 (uefi-arm64 `cloud` trixie, nested KVM): first boot, first login, second login, daily feed job, all traffic captured.
  - `yes`, wizard 0.1.39: DNS for `ipinfo.io`, `ipwhois.app`, `ipv4`/`ipv6.whatismyip.akamai.com`, `github.armbian.com`; the motd shows the WAN address and a featured tip.
  - `no` with `armbian-firstlogin`, and `no` with the wizard of #369: only NTP (`2.debian.pool.ntp.org`), no TCP connection at all; motd with the LAN address only.
  - Graphical wizard, same result (2026-12-30): `no` with #369 only NTP and no TCP connection, `yes` with 0.1.39 looks up the location.
    On the CLI image with `CMDLINE=armbian.firstrun=graphical prep.sh ...` and `GUI=1 vm.sh ...`, keys and screenshots with `keys.py`; no desktop image or display manager tested.
    One graphical VM at a time: two together slow each other down so much that the wizard seems to hang.
  - The wizard hung on its last page with the images from `extensions`: a local commit had replaced `armbian-install` with the original one,
    without `--api`. Fixed 2026-12-30: the original is now `armbian-install-old`, and `armbian-install` is upstream's. Backup: `extensions-backup-pre-install-old-20261230`.
    The test images predate that, so `prep.sh` puts upstream's `armbian-install` in.
  - Scripts: `scripts/armbian-vm/` (work in `/opt/linuxdev/runs/online-lookups-vm/`). Needs `kvm-arm.vgic_v3_group1_trap=1` on this VM's kernel: without it guests hang, with it 10 of 10 boots were OK.
    Serial console = the tmux window; the cloud kernel has only `hvc0`. Root shell in the guest: `dbg.py <run> <command>`.
- Until the wizard change is released, wizard images still contact `ipinfo.io/ip` for the network check.
- Open gap: the wizard runs `armbian-config --api` at startup (kernel list, desktop list). Its `set_runtime_variables` fetches
  `raw.githubusercontent.com/openzfs/.../META` with `wget` when apt knows a `zfs-dkms` candidate. The setting doesn't cover it;
  from reading the code, not measured. Known and accepted: leave configng alone (user, 2026-12-23).
