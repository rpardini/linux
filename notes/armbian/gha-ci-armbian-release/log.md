# Armbian CI: log

## 2026-12-13

- Note written; image profiles implemented the same day.
- The deployed workflow equalled a fresh render except one comment line in the `env:` block
  (template said `OCI_PATH`, deployed said `OCI_TARGET_BASE`). Harmless.
- The GH Release was then created by `softprops/action-gh-release@v2` (replaced the outdated marvinpinto action);
  uploads passed `make_latest` too.
  - The old action deleted and recreated the release with the same tag.
- `kernel-only-one.yml` modernized: the stale builder prefix `armbian-next-` became `armbian-`.
- Checked locally: `./compile.sh targets-composed rpardini-generic PREFER_DOCKER=no TARGETS_FILENAME=targets-mike-mekotronics.yaml`
  → 2 invocations as listed then.
- Upstream PRs by the user: the `mapper-oci-uptodate` failure and the bsp-cli version hash.

## 2026-12-22

- Profile `mike-mekotronics`: GNOME + Chrome images (user). The K30 line before that, superseded:
  - `rpardini-generic BOARD=mekotronics-r58x-pro BRANCH=edge RELEASE=trixie BUILD_DESKTOP=yes BUILD_MINIMAL=no`
    `DESKTOP_ENVIRONMENT=kde-plasma DESKTOP_TIER=mid CLOUD_IMAGE=no SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes`
