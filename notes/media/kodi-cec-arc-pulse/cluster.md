# Deployment on cluster rk3588ng

From the `kubernetes-clusters-remote` session, 2026-12-16, answered from repo files only. Nothing here was re-checked since.

**rk3588ng is production: even read-only cluster access needs the user's own approval, per action. Deploying is the user's call.**

## The repo

- `kohntarkosz-clusters` (`~/projects/oldskool/kohntarkosz-clusters` on the user's machine).
- Deployed by kohntarkosz-v2 (the user's Java deployer: FreeMarker → helm). No Argo/Flux for this app.
- Cluster def `kohntarkosz.rk3588ng.yaml`, phase `kodi-rockchip` (around line 772):
  `kodi-rockchip/skeleton-secret.yaml.ftl` + `{ helm: kodi-rockchip, chart: app-template }` (bjw-s app-template, one release).
- Values `kodi-rockchip/kodi-rockchip-helm-values.yaml.ftl`; `configMaps.pulse-config` inline.
  - ALSA device_id from `KODI_ROCKCHIP_ALSA_DEVICE_ID` ("CODEC"); other `KODI_ROCKCHIP_*` vars around cluster yaml line 325.
- Ignore `gitops/repos/std/charts/bootstrap-helm-external/apps/kodi-rockchip.yaml` (old ArgoCD era, cm3588 selectors).
- Tests in `066.tests/rk3588ng/kodi_*.groovy`; validate offline with `./run.sh test`.

## Workloads and conventions

- pulse and avahi are DaemonSets; kodi and sendspin are Deployments (Recreate, own RWO Longhorn PVCs).
  - `STORAGE_CONSUMER_REPLICAS_KODI` was "0" on purpose, so kodi/sendspin were stopped.
  - The daemon owns no PVC → DaemonSet, like pulse.
- `nodeSelector` from `KODI_ROCKCHIP_NODE_SELECTOR` = `{ "topology.kubernetes.io/zone": "rek3588" }`; no tolerations.
  All pods share the node (host `/run`).
- hostNetwork everywhere, `dnsPolicy: ClusterFirstWithHostNet`.
  - Taken: 8080, 9090, 9777/udp (Kodi), 10443/10080 (k8s API proxy), 4713 (pulse TCP). Pick another if the daemon ever listens.
  - The daemon uses `127.0.0.1:9090` and must retry. `kodi-rockchip-lb-bgp` (Cilium) is for LAN remotes only.
- All containers privileged; hostPath `/dev` and `/run` as rw globalMounts.
  - Wait for pulse with an initContainer: `until [ -S /run/pulse/native ]; do sleep 1; done`.
- `PULSE_SERVER=unix:/run/pulse/native`; ARC card `rockchiphdmi1ar`, `/dev/cec1`, sink `alsa_output.my-usb-soundcard.analog-stereo`.
- Conventions (the repo's `AGENTS.md`):
  - label `app.kubernetes.io/app: <name>`; `env TZ: "${DEFAULT_TIMEZONE}"`;
  - `resources.requests.memory` with a basis comment;
  - images: a `versions:` entry plus `varsFromVersions`, never hardcoded tags (`./run.sh check-update` / `upgrade rk3588ng`,
    user reviews the yaml diff), so CI must publish `trixie-YYYYMMDD-HHMM` tags; public ghcr, no imagePullSecrets;
  - node settings are `KODI_ROCKCHIP_*` vars (with `@ftlvariable` headers) and an enable gate;
  - FreeMarker: no dollar-brace in shell inside values, use `$VAR`; config changes restart pods via a hash annotation.

## Disabling Kodi's CEC (user's decision: option B)

- A step in the kodi pod turns Kodi's own CEC off or on from a toggle in the main cluster YAML,
  `KODI_ROCKCHIP_KODI_CEC_ENABLED` (default off when the daemon is enabled), on every pod start, so existing installs get it.
- The daemon can't do it: Kodi's data is the RWO PVC `kodi-rockchip` at `/root/.kodi` (15Gi).
- The userdata skeleton (`kodi-rockchip/skeleton/`, Secret `kodi-skeleton`) is no use: it is only seeded when
  `userdata/` doesn't exist, unless `KODI_ROCKCHIP_SKELETON_OVERWRITE=true`, which makes Jellyfin rescan everything.

## What was implemented

- Files: `kohntarkosz.rk3588ng.yaml`, the helm values template (controller `cec-arc-pulse`, kodi initContainer
  `set-kodi-cec`), `066.tests/rk3588ng/kodi_cec_arc_pulse.groovy`.
- Vars:
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_ENABLED: true` (gate)
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_HDMI_PORT: "1"` → `KCAP_HDMI_PORT`
  - `KODI_ROCKCHIP_CEC_ARC_PULSE_STANDBY_MIN: "5"` → `KCAP_STANDBY_AFTER_SCREENSAVER_MIN`
  - `KODI_ROCKCHIP_KODI_CEC_ENABLED: "false"` (`"true"`/`"false"`/`""`; empty = no init container)
    - Set explicitly, not derived from the gate (repo rule: no defaults hidden in templates).
  - `KCAP_STANDBY_ONLY_IF_ACTIVE_SOURCE` hardcoded "true"; other `KCAP_*` at image defaults.
- DaemonSet `kodi-cec-arc-pulse`: privileged, hostNetwork, pinned like pulse, no args, 64Mi (a guess, not measured),
  env TZ + 3 `KCAP_*`, wait-for-pulse, `/dev` + `/run`. No PVC, Service or ports.
- `set-kodi-cec`: kodi image, **dependsOn seed-skeleton** (else it creates `userdata/` on a fresh PVC and seeding is skipped).
  - Seds `enabled` in every `cec_*.xml` (inserts it if missing; `0,/re/` needs GNU sed), creates `cec__dev_cecN.xml` for each
    `/dev/cec[0-9]*` without a file. Idempotent. Pod annotation `kohntarkosz/kodi-cec-enabled` restarts kodi on a toggle.
- Commits in the cluster repo: `e7cef08` (added, switched off), `7b2290f` (on for rk3588ng), `1a94e81` (image `-1607`).
- `./run.sh test rk3588ng`: the same 3 stale tests fail before and after (`frigate.groovy`, `kodi_placement.groovy`,
  `kodi_skeleton.groovy`: they expect kodi on nanopct6lts and frigate on rek3588). Left for the user.
- Expected on the first deploy: new DaemonSet; kodi restarts once, CEC off in `cec__dev_cec0.xml`, `cec1` file created.
