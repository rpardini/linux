# Armbian CI on GitHub Actions: `armsurvivors/armbian-release`
<!-- todo: update the note where the repos moved on -->

How the armsurvivors Armbian CI is built and run, and its image profiles (first one: "Mike-Mekotronics", RK17 + K30).
Written 2026-12-13. It has no topic ID.

## Resume here

State checked on 2027-01-01 (GitHub and the local clones):

- Both profiles are in the deployed workflow (`default`, `mike-mekotronics`).
- The runs of 2027-01-01 succeeded; newest profile release `meko-27.01.01-2269`, newest default release `26.12.27-2254`.
- Later commits changed parts of what is described here: see "Open: outdated against the repos".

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
| apt repo | self-hosted runner `debs-to-repo`, reprepro in `/opt/armbian_repo`, served by an external server |

- apt repo: the workflow's own nginx :8081 step is gone (commented out 2026-12-19).
  - Images get it as `https://apt-test.next.armbian.com` (`custom_apt_repo__use_new_armbian_next_repo` in `common-rpardini.conf`,
    `CUSTOM_REPO_WHEN=image-late`).
- The `userpatches` live inside armbian-build itself (`USERPATCHES_REPOSITORY` is empty in `gha_config.yaml`).
  - So a change to `targets.yaml` takes effect on the next CI run after it's pushed to `armsurvivors/armbian-build` `extensions`.

## Workflows in armbian-release

- `artifact-image-complete-matrix.yml`: the main one. **Generated**, don't hand-edit. Cron 02:00 UTC daily + `workflow_dispatch`.
- `docker-image-simple.yml`: builder images (debian trixie, ubuntu; amd64 + arm64), cron 03:00 UTC. Hand-written.
- `kernel-only-one.yml`: one kernel to OCI (`compile.sh kernel ... UPLOAD_TO_OCI_ONLY=yes`), dispatch. Hand-written.
  - Modernized 2026-12-13: checkout v6 / login v4, builder prefix `armbian-`, optional `variant`, logs always.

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
- **Template gotcha:** because of those delimiters, bash `[[ ... ]]` can't be used in the chunks: use `[ ]` or `case`.
- Chunk file names drive the expansion: `NNN.<type>_<name>.yaml`, type `single` (once), `per-chunk-artifacts` (×5), `per-chunk-images` (×2).

## Run flow (artifact-image-complete-matrix)

1. **matrix_prep** (self-hosted `matrix-prepare`):
   `compile.sh gha-matrix rpardini-generic REVISION=YY.MM.DD-run TARGETS_FILTER_INCLUDE=... MATRIX_ARTIFACT_CHUNKS=5`
   `MATRIX_IMAGE_CHUNKS=2 BETA=<nightly> CHECK_OCI=<checkOci> TARGETS_FILENAME=targets.yaml SKIP_IMAGES=<skipImages>`.
   - Uploads `output/info` (`build-info-json`), `cache/memoize` and `cache/oci/positive` as run artifacts
     (all later jobs reuse them, so they resolve the same versions).
   - If `skipImages == 'no'` it creates the GH Release `YY.MM.DD-run`.
2. **build-artifacts-chunk-1..5**: `compile.sh artifact <vars> rpardini-generic ... UPLOAD_TO_OCI_ONLY=yes`. Only artifacts not already in OCI.
3. **build-images-chunk-1..2** (after all artifacts), then `output/images/*.zst` to the GH Release:
   `compile.sh <vars> rpardini-generic $EXTRA_PARAMS_ALL_BUILDS MEMOIZE_TTL_FORCE=86400 'DONT_BUILD_ARTIFACTS=any'`
   `COMPRESS_OUTPUTIMAGE=zst SHOW_DEBIAN=yes SKIP_CUSTOM_REPO=<input> OUTPUT_IMAGES_ONLY=yes`
4. **publish-debs-to-repo** (self-hosted `debs-to-repo`): only if `targetsFilterInclude == ''`.
   - `debs-to-repo-rolling-reprepro`: downloads from OCI only the debs the repo doesn't have yet, `reprepro includedeb`
     (additive, plus `clearvanished`), export, GPG from secrets `REPO_GPG_PRIVATE_KEY`/`REPO_GPG_PASSPHRASE`, then OCI version tagging.

- Dispatch inputs: `skipImages` (schedule default `yes`), `nightly` → `BETA` (`yes`: `output/debs-beta`), `checkOci`, `skipCustomRepo`,
  `extraParamsAllBuilds`, `targetsFilterInclude`.
- Scheduled runs have no inputs: the `|| 'yes'` defaults apply (no images), and `SKIP_CUSTOM_REPO=` was passed **empty**.
  - Now the image step passes `no` without the input, and nothing when the target sets it.

## Gotchas found while reading

- **`SKIP_CUSTOM_REPO` from the workflow overrode the target's** (fixed 2026-12-13 with the profiles).
  - The image step appended `SKIP_CUSTOM_REPO=${{ inputs.skipCustomRepo }}` after the invocation, and later cmdline params win
    (`ARMBIAN_PARSED_CMDLINE_PARAMS[...]=` overwrite in `utils-cli.sh`).
  - A target with `SKIP_CUSTOM_REPO: "yes"` got `no` (dispatch default) or empty (scheduled → conf default `no`).
- `SKIP_ARMBIAN_REPO` must **not** be readonly in `common-rpardini.conf`.
  - `artifact WHAT=rootfs` forced it to `yes`, and a readonly `no` made the rootfs config fail: the plan had no rootfs and the image
    died later with "is in DONT_BUILD_ARTIFACTS" (Mike run 49118345763, 2026-12-13).
  - It was readonly as protection against upstream changing it; dropped 2026-12-13 ("rpardini: conf: SKIP_ARMBIAN_REPO no longer readonly").
- **Desktop rootfs needs the Armbian repo** (armbian-config's desktop lists: armbian-firstrun-gui, armbian-imager, ...).
  - The fork builds every rootfs repo-free: user's revert of upstream "stop forcing SKIP_ARMBIAN_REPO=yes"
    (apt.armbian.com changes under the same cache key and brings stuff CLI builds don't want).
  - Fork rule since 2026-12-13 (`artifact_rootfs_uses_armbian_repo`): only a desktop with an explicit `SKIP_ARMBIAN_REPO=no`
    uses the repo, and its rootfs is named `...-armbianrepo`. Fork-only for now. Changed since, see "Open".
  - With `BETA=yes` the repo is beta.armbian.com (fine for Mike, user).
- Failed artifact configs used to be dropped silently by `mapper-oci-uptodate.py`; now it exits 1 with the failing artifacts and their
  last log lines ("mapper-oci-uptodate: fail when an artifact config fails", armbian/build#11847, merged).
  - Failed *image* configs are still only warnings.
- `CLOUD_IMAGE` is also read-only there, default `yes`; set `CLOUD_IMAGE: "no"` per target.
- `TARGETS_FILTER_INCLUDE` disables the repo publish job (any non-empty value).
- The GH Release tags are per run, so in practice one release per image run.
- `kodi-gbm` (core `extensions/kodi-gbm.sh`) downloads the `kodi-rockchip-deb` `.deb` at image time, `KODI_GBM_RELEASE_TAG` default `latest`:
  an image build isn't reproducible unless pinned.
- **Planned vs built artifact versions must match.** The matrix prepare computes versions with `CONFIG_DEFS_ONLY=yes` (no git info).
  - Anything in a version hash that differs in that mode makes CI rebuild the artifact every run, and `publish debs to repo` 404s on the
    planned version while still reporting success.
  - Seen 2026-12-13 for all bsp-cli (upstream 942db99e8e hashed `BUILD_REPOSITORY_URL`); fixed by
    "bsp-cli: keep BUILD_REPOSITORY_URL out of the version hash" (armbian/build#11848, merged).
  - Check: `./compile.sh artifact-config-dump-json <vars>` vs the version a real `./compile.sh artifact <vars>` logs.
- Kernel/package names are Armbian's (eg. `linux-image-vendor-rk35xx`).
  - An image with `SKIP_ARMBIAN_REPO=no` sees apt.armbian.com packages of the same name; ours win only while our `REVISION`
    (`YY.MM.DD-run`) sorts higher.

## Open: outdated against the repos (seen 2027-01-01, not reworked)

- GH Release: the text had `softprops/action-gh-release@v2` (`make_latest`).
  - Since 2026-12-14 it's `gh` with retries, `userpatches/gha/gh-release.sh`.
- The rootfs naming rule above: `create-cache.sh` now adds `-noarmbianrepo` for `SKIP_ARMBIAN_REPO=yes` (PR armbian/build#11952, open).
- Profile targets: both vendor items now have flashing loaders (`rkdvlploader`, also the Kodi one); the Kodi target sets
  `SKIP_ARMBIAN_CONFIG=no`, and both targets set `INSTALL_CLONE_SUPPORTED=no`.
- `targets.yaml` changed (e.g. no images for the k8s targets): the list in [pipeline.md](pipeline.md) is the one of 2026-12-13.
- `docker-image-simple.yml` builds ubuntu resolute (2026-12-30), not noble; a manifest step is still named `ubuntu-noble`.

## Files

- [profiles.md](profiles.md): image profiles, the user's decisions, what `mike-mekotronics` builds.
- [pipeline.md](pipeline.md): the info pipeline, the `targets.yaml` format, the targets of 2026-12-13.
- [log.md](log.md): history.
