# Armbian: no unprompted external access

Decided 2026-12-23: one setting, Armbian's own scripts only; default stays on, `common-rpardini.conf` turns it off.

- On the device: `EXTERNAL_ACCESS=no` in `/etc/default/armbian-external-access`. No file means yes.
- At build time: extension `no-external-access`. It writes the file into the image (not the BSP: the BSP version doesn't hash the
  setting) and defaults `FIRSTRUN_GEOLOCATION=no`.
- Readers: `20-ip-info` (WAN address), `cron.daily/armbian-featured`, `armbian-firstlogin`, `armbian-firstrun-gui`.
- Network check when off: a default route, nothing sent. A captive portal counts as online.
- `SET_LANG_BASED_ON_LOCATION=y` in a preset still turns the location lookup on.
- Left alone on purpose: NetworkManager's connectivity check (`network-test.debian.org`, every 5 min, desktops), apt timers, fwupd, NTP.

## Resume here (2026-12-23)

- armbian-build `extensions`: the "[NOPR] hack/drop update-motd.d" commit is dropped, 4 new commits on top.
  Backup branch: `extensions-backup-pre-motd-drop-20261223`.
- armbian-external: branch `firstrun-gui-external-access`, on top of `firstrun-gui-slint-1.19` (PR #334), needs the user's SoB.
- Tested: shell scripts with stubbed `curl`/`ip`, config dump, 84/84 wizard tests in a trixie container.
- Not tested: an image build, a real login or first login.
- `e19dea3`: the session handling PR #334 advises a separate follow-up PR, after the armbian/build side is up (user decides).
- Open gap: the wizard runs `armbian-config --api` at startup (kernel list, desktop list). Its `set_runtime_variables` fetches
  `raw.githubusercontent.com/openzfs/.../META` with `wget` when apt knows a `zfs-dkms` candidate. `EXTERNAL_ACCESS` doesn't cover it;
  from reading the code, not measured. Known and accepted: leave configng alone (user, 2026-12-23).
