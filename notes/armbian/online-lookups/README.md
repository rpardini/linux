# Armbian: no unprompted online lookups in the image
<!-- todo: drop the location preset once a wizard newer than 0.1.39 is released -->

A core variable that stops Armbian's own scripts from asking external servers unasked. It has no topic ID.

## Resume here

State checked on 2027-01-01 (GitHub and the local clones):

- Merged: [armbian/build#12214](https://github.com/armbian/build/pull/12214) (2026-12-31) and
  [armbian/external#369](https://github.com/armbian/external/pull/369) (2026-12-31); PR text: [pr-369.md](pr-369.md).
- Follow-ups, both opened and merged 2027-01-01:
  - drive-scan fix: [armbian/external#378](https://github.com/armbian/external/pull/378) (branch `firstrun-gui-drive-scan-no-freeze`)
  - `--api` without menu updates: [armbian/configng#1266](https://github.com/armbian/configng/pull/1266) (branch `api-skip-menu-updates`)
- `common-rpardini.conf` on `extensions` sets `IMAGE_ONLINE_LOOKUPS=no` ("rpardini: conf: IMAGE_ONLINE_LOOKUPS=no").
- No wizard release after 0.1.39 in armbian/external, so published wizard images still contact `ipinfo.io/ip` for the network check.
- Next: once a wizard with #369 is released, the `SET_LANG_BASED_ON_LOCATION=n` preset can go (below).

## Design (decided 2026-12-23, reworked 2026-12-30)

- A core variable, no extension. Armbian's own scripts only; the default stays on, `common-rpardini.conf` turns it off.
- Was called `EXTERNAL_ACCESS` / extension `no-external-access` before; those names never got merged.
- At build time: `IMAGE_ONLINE_LOOKUPS=yes|no`, default `yes`, anything else is an error. About the image, not the build (`OFFLINE_WORK`).
- On the device: `ONLINE_LOOKUPS=no` in `/etc/default/armbian-online-lookups`. No file means yes.
  - The core writes it into the image only for `no` (not the BSP: the BSP version doesn't hash the setting).
- `no` also presets `SET_LANG_BASED_ON_LOCATION=n` in `/root/.not_logged_in_yet`, unless `firstboot.conf` answers it.
  - Needed because the published wizard (0.1.39) doesn't read the file yet. Can go once the wizard change is released.
- `FIRSTRUN_GEOLOCATION` is dropped.
- Readers: `20-ip-info` (WAN address), `cron.daily/armbian-featured`, `armbian-firstlogin`, `armbian-firstrun-gui`.
- Network check when off: a default route, nothing sent. A captive portal counts as online.
- `SET_LANG_BASED_ON_LOCATION=y` in a preset still turns the location lookup on.
- Left alone on purpose: NetworkManager's connectivity check (`network-test.debian.org`, every 5 min, desktops), apt timers, fwupd, NTP.
- New Armbian scripts that contact a server unasked should honour the setting.

## Open

- The wizard runs `armbian-config --api` at startup (kernel list, desktop list).
  - Its `set_runtime_variables` fetches `raw.githubusercontent.com/openzfs/.../META` with `wget` when apt knows a `zfs-dkms` candidate.
  - The setting doesn't cover it; from reading the code, not measured.
  - Known and accepted: leave configng alone (user, 2026-12-23).
  - configng has changed its ZFS lookup since (`module_zfs` commits upstream): not checked whether this still holds.

## Files

- [vm-test.md](vm-test.md): the VM traffic test of 2026-12-30 and how to run it again.
- [pr-369.md](pr-369.md): the wizard PR text.
- [log.md](log.md): history, branches, backups.
- Wizard background: [first-run wizard](../firstrun-gui/README.md).
