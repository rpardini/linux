# Armbian CI: info pipeline and targets format (2026-12-13)

## The info pipeline (`lib/functions/cli/cli-jsoninfo.sh`, `lib/tools/info/`)

`gha-matrix` runs every stage, each writing to `output/info/`:

1. `userspace-inventory.py` → `all_userspace_inventory.json` (releases, desktops; fetches armbian/configng).
2. `board-inventory.py` → `all_boards_all_branches.json`.
3. `targets-compositor.py` (inventories + `userpatches/$TARGETS_FILENAME`) → `all-targets.json`: one invocation per item × expansion.
   - Injects `BETA`, `REVISION` (and `KERNEL_CVE_PATCHES` if set) into every invocation.
   - Applies top-level `exclude:` rules, then `TARGETS_FILTER_INCLUDE`.
   - The filter matches only `BOARD_TOP_LEVEL_VARS` from the board inventory, eg. `BOARD:x`, `BOARD_SLASH_BRANCH:x/y`;
     **not** invocation vars like `ENABLE_EXTENSIONS`.
4. `info-gatherer-image.py` → `image-info.json` (runs `compile.sh config-dump-json` per invocation).
5. `artifact-reducer.py` → `artifacts-reduced.json` (+ `kernels.ndjson`, `uboots.ndjson`, duplicate LINUXCONFIG check).
6. `info-gatherer-artifact.py` → `artifacts-info.json`; `mapper-oci-uptodate.py` (`CHECK_OCI`) → `artifacts-info-uptodate.json`.
7. `outdated-artifact-image-reducer.py` → `outdated-artifacts-images.json`.
8. `output-debs-to-repo-json.py` → `debs-to-repo-info.json`.
9. `output-gha-matrix.py artifacts|images` → `gha-all-*-matrix.json` and the `*-chunk-json-N` / `-not-empty-N` / `-size-N` job outputs.
   - Runner per job from the target's `pipeline.gha.runners`; byte limit for GHA job outputs (1 MB UTF-16).
   - Self-hosted → `fdepth 0`, GH-hosted → `fdepth 1`.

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

## Targets in `targets.yaml` (2026-12-13)

- `some-userspace-rpardini`: rootfs/base-files/desktop artifacts, bookworm/trixie/forky, arm64+amd64, no images.
- `u-boot-only-for-some-boards`: uboot only; includes `mekotronics-r35 vendor`.
- `cloud-rescues`: uefi-arm64 edge.
- `k8s-cloud-edge-k8s-rawimg-required`: cm3588-nas, mekotronics-r58x-pro edge, radxa-nio-12l, mixtile-blade3, aml-c400-plus,
  recomputer-rk3588-devkit vendor.
- `cloud-metadatas`: x13s, uefi x86/arm64.
- Disabled: `k8s-cloud-edge-k8s-rawimg-extra` and `all-uboots-...`.
