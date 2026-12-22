# Armbian CI on GitHub Actions: `armsurvivors/armbian-release`

How the armsurvivors Armbian CI is built and run, and the plan for image profiles (first one: "Mike-Mekotronics", RK17 + K30).
Written 2026-12-13.

## Repos and where things live

| What | Where |
|---|---|
| CI repo (workflows only, no build code) | `armsurvivors/armbian-release` (public), clone `~/linuxdev/armbian-release` (remote `armbian-release-armsurvivors`, branch `main`) |
| Build framework the CI checks out | `armsurvivors/armbian-build`, branch `extensions` (= `~/linuxdev/armbian-build`, remote `armbian-armsurvivors`) |
| Workflow templates | `armbian-build/userpatches/gha/chunks/*.yaml` + `userpatches/gha/gha_config.yaml` |
| What to build | `armbian-build/userpatches/targets.yaml` |
| Build config used everywhere | `userpatches/config-rpardini-generic.conf` → `common-rpardini.conf` |
| Artifacts (kernel/u-boot/rootfs/firmware... debs) | OCI, `ghcr.io/armsurvivors/armbian-release/...` (`OCI_PATH` in `config-rpardini-generic.conf`) |
| Builder Docker images | `ghcr.io/armsurvivors/armbian-release:armbian-<os>-<release>-latest` (from `docker-image-simple.yml`) |
| Images | GitHub Releases on `armbian-release`, tag `YY.MM.DD-<run_number>`, `*.img.zst` |
| apt repo | self-hosted runner `debs-to-repo`, reprepro in `/opt/armbian_repo`, served by an external server (the workflow's own nginx :8081 step is commented out since 2026-12-19). Images get it as `https://apt-test.next.armbian.com` (`custom_apt_repo__use_new_armbian_next_repo` in `common-rpardini.conf`, `CUSTOM_REPO_WHEN=image-late`) |

The `userpatches` live inside armbian-build itself (`USERPATCHES_REPOSITORY` is empty in `gha_config.yaml`), so a change to
`targets.yaml` takes effect on the next CI run after it's pushed to `armsurvivors/armbian-build` `extensions`.

## Workflows in armbian-release

- `artifact-image-complete-matrix.yml`: the main one. **Generated**, don't hand-edit (see below). Cron 02:00 UTC daily + `workflow_dispatch`.
- `docker-image-simple.yml`: builder images (debian trixie, ubuntu noble; amd64 + arm64), cron 03:00 UTC. Hand-written.
- `kernel-only-one.yml`: one kernel to OCI (`compile.sh kernel ... UPLOAD_TO_OCI_ONLY=yes`), dispatch. Hand-written, old action versions.

### Regenerating the main workflow

```bash
cd ~/linuxdev/armbian-build
./compile.sh gha-template MATRIX_ARTIFACT_CHUNKS=5 MATRIX_IMAGE_CHUNKS=2   # -> output/info/artifact-image-complete-matrix.yml
# or, without Docker/sudo (same Python the CLI calls):
python3 -I lib/tools/info/output-gha-workflow-template.py out.yml userpatches/gha/gha_config.yaml userpatches/gha/chunks 5 2
cp out.yml ~/linuxdev/armbian-release/.github/workflows/artifact-image-complete-matrix.yml
```

- `output-gha-workflow-template.py`: Jinja with `[[ ]]` / `[% %]` delimiters (so `${{ }}` passes through untouched),
  context = `gha_config.yaml` + chunk counts.
- Chunk file names drive the expansion: `NNN.<type>_<name>.yaml`, type `single` (once), `per-chunk-artifacts` (×5), `per-chunk-images` (×2).
- State 2026-12-13: the deployed file equals a fresh render except one comment line in the `env:` block (template says `OCI_PATH`, deployed says `OCI_TARGET_BASE`). Harmless.

## Run flow (artifact-image-complete-matrix)

1. **matrix_prep** (self-hosted `matrix-prepare`): `compile.sh gha-matrix rpardini-generic REVISION=YY.MM.DD-run TARGETS_FILTER_INCLUDE=... MATRIX_ARTIFACT_CHUNKS=5 MATRIX_IMAGE_CHUNKS=2 BETA=<nightly> CHECK_OCI=<checkOci> TARGETS_FILENAME=targets.yaml SKIP_IMAGES=<skipImages>`.
   Uploads `output/info` (`build-info-json`), `cache/memoize` and `cache/oci/positive` as run artifacts (all later jobs reuse them, so they resolve the same versions).
   If `skipImages == 'no'` it (re)creates the GH Release `YY.MM.DD-run` (marvinpinto action).
2. **build-artifacts-chunk-1..5**: `compile.sh artifact <vars> rpardini-generic ... UPLOAD_TO_OCI_ONLY=yes`. Only artifacts not already in OCI.
3. **build-images-chunk-1..2** (after all artifacts): `compile.sh <vars> rpardini-generic $EXTRA_PARAMS_ALL_BUILDS MEMOIZE_TTL_FORCE=86400 'DONT_BUILD_ARTIFACTS=any' COMPRESS_OUTPUTIMAGE=zst SHOW_DEBIAN=yes SKIP_CUSTOM_REPO=<input> OUTPUT_IMAGES_ONLY=yes`, then `output/images/*.zst` to the GH Release.
4. **publish-debs-to-repo** (self-hosted `debs-to-repo`): only if `targetsFilterInclude == ''`. `debs-to-repo-rolling-reprepro`: downloads from OCI only the debs the repo doesn't have yet, `reprepro includedeb` (additive, plus `clearvanished`), export, GPG from secrets `REPO_GPG_PRIVATE_KEY`/`REPO_GPG_PASSPHRASE`, then OCI version tagging.

Dispatch inputs: `skipImages` (schedule default `yes`), `nightly` → `BETA` (`yes`: `output/debs-beta`), `checkOci`, `skipCustomRepo`, `extraParamsAllBuilds`, `targetsFilterInclude`.
Scheduled runs have no inputs: the `|| 'yes'` defaults apply (no images), and `SKIP_CUSTOM_REPO=` is passed **empty**.

## The info pipeline (`lib/functions/cli/cli-jsoninfo.sh`, `lib/tools/info/`)

`gha-matrix` runs every stage, each writing to `output/info/`:

1. `userspace-inventory.py` → `all_userspace_inventory.json` (releases, desktops; fetches armbian/configng).
2. `board-inventory.py` → `all_boards_all_branches.json`.
3. `targets-compositor.py` (inventories + `userpatches/$TARGETS_FILENAME`) → `all-targets.json`: one invocation per item × expansion.
   Injects `BETA`, `REVISION` (and `KERNEL_CVE_PATCHES` if set) into every invocation; applies top-level `exclude:` rules, then `TARGETS_FILTER_INCLUDE`
   (matches only `BOARD_TOP_LEVEL_VARS` from the board inventory, eg. `BOARD:x`, `BOARD_SLASH_BRANCH:x/y`; **not** invocation vars like `ENABLE_EXTENSIONS`).
4. `info-gatherer-image.py` → `image-info.json` (runs `compile.sh config-dump-json` per invocation).
5. `artifact-reducer.py` → `artifacts-reduced.json` (+ `kernels.ndjson`, `uboots.ndjson`, duplicate LINUXCONFIG check).
6. `info-gatherer-artifact.py` → `artifacts-info.json`; `mapper-oci-uptodate.py` (`CHECK_OCI`) → `artifacts-info-uptodate.json`.
7. `outdated-artifact-image-reducer.py` → `outdated-artifacts-images.json`.
8. `output-debs-to-repo-json.py` → `debs-to-repo-info.json`.
9. `output-gha-matrix.py artifacts|images` → `gha-all-*-matrix.json` and the `*-chunk-json-N` / `-not-empty-N` / `-size-N` job outputs.
   Runner per job from the target's `pipeline.gha.runners`; byte limit for GHA job outputs (1 MB UTF-16); self-hosted → `fdepth 0`, GH-hosted → `fdepth 1`.

Other entry points: `inventory`, `targets-composed`, `targets`, `inventory-artifacts`, `debs-to-repo-json` (stop at that stage).

## targets.yaml format

```yaml
common-gha-configs:          # free-form, for YAML anchors only
  rpardini-gha: &rpardini-gha
    runners:
      default: ubuntu-24.04-arm
      by-name: { kernel: [self-hosted, Linux, armbian, artifact-kernel] }
      by-name-and-arch: { rootfs-amd64: ubuntu-latest, image-amd64: ubuntu-latest, rootfs-arm64: [self-hosted, ..., rootfs-arm64] }
      by-name-and-arch-overflow-max:   # first `max` jobs on runs-on, rest on runs-on-over-max (counted across the whole run)
        image-arm64: { max: 5, runs-on: [self-hosted, ..., image-arm64], runs-on-over-max: ubuntu-24.04-arm }
targets:
  <name>:
    enabled: yes|no
    configs: [ rpardini-generic ]          # config-<x>.conf, appended to the invocation
    pipeline:
      gha: *rpardini-gha
      build-image: no                       # artifacts only
      only-artifacts: [ uboot ]             # restrict artifacts
    vars: { ... }                           # common vars, required
    expand: { <name>: { RELEASE: trixie } } # cross product with items
    items: [ { BOARD: x, BRANCH: y, ENABLE_EXTENSIONS: ... } ]   # item vars win over vars/expand
    items-from-inventory: { userspace: {...} | all | not-eos | not-eos-with-video | <support-level> }
exclude: [ { BOARD: ..., RELEASE: [..] } ]  # optional, top level
```

Current targets (2026-12-13): `some-userspace-rpardini` (rootfs/base-files/desktop artifacts, bookworm/trixie/forky, arm64+amd64, no images),
`u-boot-only-for-some-boards` (uboot only; includes `mekotronics-r35 vendor`), `cloud-rescues` (uefi-arm64 edge), `k8s-cloud-edge-k8s-rawimg-required`
(cm3588-nas, mekotronics-r58x-pro edge, radxa-nio-12l, mixtile-blade3, aml-c400-plus, recomputer-rk3588-devkit vendor), `cloud-metadatas` (x13s, uefi x86/arm64);
`k8s-cloud-edge-k8s-rawimg-extra` and `all-uboots-...` disabled.

## Gotchas found while reading

- **`SKIP_CUSTOM_REPO` from the workflow overrode the target's** (fixed 2026-12-13, see profiles). The image step appends `SKIP_CUSTOM_REPO=${{ inputs.skipCustomRepo }}` after
  the invocation, and later cmdline params win (`ARMBIAN_PARSED_CMDLINE_PARAMS[...]=` overwrite in `utils-cli.sh`). A target with
  `SKIP_CUSTOM_REPO: "yes"` gets `no` (dispatch default) or empty (scheduled → conf default `no`).
- `SKIP_ARMBIAN_REPO` must **not** be readonly in `common-rpardini.conf`: `artifact WHAT=rootfs` forces it to `yes`, and a readonly `no` made the
  rootfs config fail, so the plan had no rootfs and the image died later with "is in DONT_BUILD_ARTIFACTS" (Mike run 49118345763, 2026-12-13).
  It was readonly as protection against upstream changing it; dropped 2026-12-13 ("rpardini: conf: SKIP_ARMBIAN_REPO no longer readonly").
- **Desktop rootfs needs the Armbian repo** (armbian-config's desktop lists: armbian-firstrun-gui, armbian-imager, ...), but the fork builds every
  rootfs repo-free (user's revert of upstream "stop forcing SKIP_ARMBIAN_REPO=yes": apt.armbian.com changes under the same cache key and brings
  stuff CLI builds don't want). Fork rule since 2026-12-13 (`artifact_rootfs_uses_armbian_repo`): only a desktop with an explicit `SKIP_ARMBIAN_REPO=no`
  uses the repo, and its rootfs is named `...-armbianrepo`. Fork-only for now. With `BETA=yes` the repo is beta.armbian.com (fine for Mike, user).
- Failed artifact configs used to be dropped silently by `mapper-oci-uptodate.py`; now it exits 1 with the failing artifacts and their last
  log lines ("mapper-oci-uptodate: fail when an artifact config fails", on `extensions`, upstream PR by the user). Failed *image* configs are still only warnings.
- `CLOUD_IMAGE` is also read-only there, default `yes`; set `CLOUD_IMAGE: "no"` per target.
- `TARGETS_FILTER_INCLUDE` disables the repo publish job (any non-empty value).
- The GH Release action deletes and recreates the release with the same tag; tags are per run, so in practice one release per image run.
- `kodi-gbm` (core `extensions/kodi-gbm.sh`) downloads the `kodi-rockchip-deb` `.deb` at image time, `KODI_GBM_RELEASE_TAG` default `latest`: an image build isn't reproducible unless pinned.
- **Planned vs built artifact versions must match.** The matrix prepare computes versions with `CONFIG_DEFS_ONLY=yes` (no git info); anything
  in a version hash that differs in that mode makes CI rebuild the artifact every run, and `publish debs to repo` 404s on the planned version
  while still reporting success. Seen 2026-12-13 for all bsp-cli (upstream 942db99e8e hashed `BUILD_REPOSITORY_URL`); fixed on `extensions`
  by "bsp-cli: keep BUILD_REPOSITORY_URL out of the version hash" (upstream PR by the user). Check: `./compile.sh artifact-config-dump-json <vars>`
  vs the version a real `./compile.sh artifact <vars>` logs.
- Kernel/package names are Armbian's (eg. `linux-image-vendor-rk35xx`). An image with `SKIP_ARMBIAN_REPO=no` sees apt.armbian.com packages of the same name; ours win only while our `REVISION` (`YY.MM.DD-run`) sorts higher.

## Image profiles (implemented 2026-12-13)

Decisions (user, 2026-12-13):
- One targets file per profile; a `profile` dropdown on `workflow_dispatch`; scheduled runs use the first profile (`default`).
- Only `default` publishes to the apt repo: `repo-reprepro.py` regenerates `conf/distributions` from the run's targets and runs
  `reprepro --delete clearvanished`, so a trixie-only run would **delete** `armbian-bookworm` / `armbian-forky` from the repo.
- `default` keeps `skipImages` (scheduled: skip); other profiles always build images.
- Release tag per profile prefix (`meko-YY.MM.DD-run`), public, **not** marked latest (`make_latest: false`); `default` stays `true`.
- `SKIP_CUSTOM_REPO` input applies only when the target doesn't set it.
- BETA / REVISION unchanged (`BETA=yes` by default; upstream Armbian knob, here it picks `output/debs-beta` vs `output/debs` for the repo).
- `KODI_GBM_RELEASE_TAG` stays `latest`. Armbian's same-named packages may replace ours on `apt upgrade` later: accepted (Mike doesn't test upgrades, it all goes upstream).
- More vendor profiles later (Mixtile, Seeed, ...).

Where:
- `userpatches/gha/gha_config.yaml` `profiles:` list (`id`, `targets`, `images: input|yes`, `publish_repo`, `release_prefix`, `release_latest`).
  The template renders the dropdown options and a `case` in a "Resolve profile" step of `matrix_prep` (outputs `targets_filename`, `skip_images`,
  `publish_repo`, `release_latest`; job outputs `profile`, `publish_repo`, `release_latest`).
- The GH Release is now created by `softprops/action-gh-release@v2` (replaces the outdated marvinpinto action); uploads pass `make_latest` too.
- **Template gotcha:** the Jinja delimiters are `[[ ]]`, so bash `[[ ... ]]` can't be used in the chunks: use `[ ]` or `case`.

Profile `mike-mekotronics` (`userpatches/targets-mike-mekotronics.yaml`, release prefix `meko-`):
- RK17: `rpardini-generic BOARD=mekotronics-r35 BRANCH=vendor RELEASE=trixie ENABLE_EXTENSIONS=kodi-gbm CLOUD_IMAGE=no SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes`
- RK17 GNOME, since 2026-12-22 (user), next to Kodi: as the K30 line below with `BOARD=mekotronics-r35` and `ROCKCHIP_VAAPI=yes`
- K30, since 2026-12-22 (user): `rpardini-generic BOARD=mekotronics-r58x-pro BRANCH=vendor RELEASE=trixie BUILD_DESKTOP=yes BUILD_MINIMAL=no DESKTOP_ENVIRONMENT=gnome DESKTOP_TIER=minimal ENABLE_EXTENSIONS=desktop-chrome-chromium,rkdvlploader CLOUD_IMAGE=no SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes` (Chrome with hardware decoding; no edge image, no kiosk image yet). Before:
- K30: `rpardini-generic BOARD=mekotronics-r58x-pro BRANCH=edge RELEASE=trixie BUILD_DESKTOP=yes BUILD_MINIMAL=no DESKTOP_ENVIRONMENT=kde-plasma DESKTOP_TIER=mid CLOUD_IMAGE=no SKIP_ARMBIAN_REPO=no SKIP_CUSTOM_REPO=yes`
  (desktop via armbian-config/configng at rootfs time; `common-rpardini.conf` sets `BUILD_DESKTOP=no` but cmdline params are re-applied after the config).
- `rpardini-generic` stays (VENDOR, OCI path, kernel/firmware forks); YAML anchors don't cross files, so the runner block is duplicated from `targets.yaml`.
- Checked locally: `./compile.sh targets-composed rpardini-generic PREFER_DOCKER=no TARGETS_FILENAME=targets-mike-mekotronics.yaml` → 2 invocations as above.

Adding a profile: new `userpatches/targets-<id>.yaml`, new entry in `gha_config.yaml`, re-render (above), copy into armbian-release.

`kernel-only-one.yml` modernized 2026-12-13: checkout v6 / login v4, builder prefix `armbian-` (was stale `armbian-next-`), optional `variant`, logs always.
