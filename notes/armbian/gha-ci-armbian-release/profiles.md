# Armbian CI: image profiles

## Image profiles (implemented 2026-12-13)

Decisions (user, 2026-12-13):

- One targets file per profile; a `profile` dropdown on `workflow_dispatch`; scheduled runs use the first profile (`default`).
- Only `default` publishes to the apt repo: `repo-reprepro.py` regenerates `conf/distributions` from the run's targets and runs
  `reprepro --delete clearvanished`, so a trixie-only run would **delete** `armbian-bookworm` / `armbian-forky` from the repo.
- `default` keeps `skipImages` (scheduled: skip); other profiles always build images.
- Release tag per profile prefix (`meko-YY.MM.DD-run`), public, **not** marked latest (`make_latest: false`); `default` stays `true`.
- `SKIP_CUSTOM_REPO` input applies only when the target doesn't set it.
- BETA / REVISION unchanged (`BETA=yes` by default; upstream Armbian knob, here it picks `output/debs-beta` vs `output/debs` for the repo).
- `KODI_GBM_RELEASE_TAG` stays `latest`.
- Armbian's same-named packages may replace ours on `apt upgrade` later: accepted (Mike doesn't test upgrades, it all goes upstream).
- More vendor profiles later (Mixtile, Seeed, ...).

Where:

- `userpatches/gha/gha_config.yaml` `profiles:` list (`id`, `targets`, `images: input|yes`, `publish_repo`, `release_prefix`, `release_latest`).
  - The template renders the dropdown options and a `case` in a "Resolve profile" step of `matrix_prep`
    (outputs `targets_filename`, `skip_images`, `publish_repo`, `release_latest`; job outputs `profile`, `publish_repo`, `release_latest`).
- Adding a profile: new `userpatches/targets-<id>.yaml`, new entry in `gha_config.yaml`, re-render, copy into armbian-release.

Profile `mike-mekotronics` (`userpatches/targets-mike-mekotronics.yaml`, release prefix `meko-`), as recorded up to 2026-12-22:

- RK17 Kodi: `rpardini-generic BOARD=mekotronics-r35 BRANCH=vendor RELEASE=trixie ENABLE_EXTENSIONS=kodi-gbm CLOUD_IMAGE=no`
  `SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes`
- RK17 GNOME, since 2026-12-22 (user), next to Kodi: as the K30 line below with `BOARD=mekotronics-r35` and `ROCKCHIP_VAAPI=yes`
- K30, since 2026-12-22 (user): `rpardini-generic BOARD=mekotronics-r58x-pro BRANCH=vendor RELEASE=trixie BUILD_DESKTOP=yes`
  `BUILD_MINIMAL=no DESKTOP_ENVIRONMENT=gnome DESKTOP_TIER=minimal ENABLE_EXTENSIONS=desktop-chrome-chromium,rkdvlploader`
  `CLOUD_IMAGE=no SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes`
  - Chrome with hardware decoding; no edge image, no kiosk image yet.
- `common-rpardini.conf` sets `BUILD_DESKTOP=no` but cmdline params are re-applied after the config.
  - Desktops come via armbian-config/configng at rootfs time.
- `rpardini-generic` stays (VENDOR, OCI path, kernel/firmware forks).
- YAML anchors don't cross files, so the runner block is duplicated from `targets.yaml`.
