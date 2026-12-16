# KA7: Apple T2 Macs (Intel) in Armbian, following KaiT2en-Fedora

Slug `kaiT2en-armbian`. Work happens directly on armbian-build `extensions` (no topic branch).
Reference clones: `~/linuxdev/kaiT2en-armbian/{KaiT2en-Fedora,KaiT2en-Arch,KaiT2en-NixOS,kait2en.github.io}`
(remote `kait2en-upstream`, in `remotes.tsv`). Test HW: user's MacBookPro16,1 (Wi-Fi works without extra firmware).

## Upstreams and how they move (researched 2026-12-16/17)

- **KaiT2en-Fedora**: stock Fedora kernel + DKMS modules (`modules/`) + "runtime" patch sets
  (`patches/runtime/<set>/series`: wireless, i915, gpu-runtime-pm, thunderbolt) rebuilt as single `.ko`s.
  - Follows Fedora's kernel: rebased onto 7.3 on 2026-11-10, the day Fedora pushed 7.3.3 to stable.
  - `.y` handling (`scripts/fedora/lib.sh` `apply_patch_if_needed`): `patch --forward --fuzz=3`, else reverse dry-run
    = "already present" (skipped). Patches that land in stable are dropped from `series` by hand
    (eg. `6f00c13` "in the kernel since 7.2.10"). No per-version variants.
  - Kernel config: none on the DKMS path. The optional `apps/t2-kernel-builder/engine/build.sh --t2-config`
    profile on top of `kernel-x86_64-fedora.config` (SRPM) = the T2 fragment we extract.
  - README rejects AI-made PRs/issues; TRADEMARK.md: no "KAIT2EN" name/logo for forks without permission.
- **KaiT2en-Arch**: PKGBUILDs build from `git+…KaiT2en-Fedora.git` HEAD; CI cron 2x/day rebuilds on pkgver change.
  Runtime sets applied to the kernel.org vanilla tarball (so vanilla `tag:v7.3.N` is enough; Fedora's
  `patch-7.3-redhat.patch` not needed).
- **KaiT2en-NixOS**: git fork; weekly bot merge into `sync/upstream` + AI skill `skills/sync-upstream/SKILL.md`;
  kernel = nixpkgs series matching Fedora stable + `hid.h` SPI hunk + `VIDEO_VIM2M=m`.
- **Fedora**: dist-git `https://src.fedoraproject.org/rpms/kernel.git`, branch per release, one commit per build
  (subject `kernel-7.3.9-300`), contains `kernel.spec` + `kernel-x86_64-fedora.config`.
  - F44 and F45 ship the same kernel version simultaneously; x86_64 fedora config byte-identical (2026-12-16).
  - The newest branch carries `-0.rcN` kernels while branching.
  - Full single-branch fetch of `f45`: 43 MB / 13 s (6977 commits); depth 1: 1.6 MB. KaiT2en-Fedora: 30 MB.
- 7.3 will be LTS: Greg https://lore.kernel.org/r/2026110456-greeter-reconvene-ad9e@gregkh ; Darrick
  https://lore.kernel.org/r/179158948318.3720929.17786050362980005785.stgit@frogsfrogsfrogs ;
  kernel.org releases.json still says `stable` (2026-12-16).
- `uefi-x86` config: full distro-style (edge: 5879 symbols, 4856 =m), originally Ubuntu-derived (2021, Ubuntu gcc,
  AppArmor default).

## Decisions (user, 2026-12-17)

- Board `apple-t2-x86`, family `uefi-x86-apple-t2` (sources `uefi-x86`), own `LINUXFAMILY=x86-t2`,
  **`BRANCH=fedora` only**. All code in family code (no extension), bash + jq, no Python.
- No copied-by-hand patches: everything generated from a **lock** (in the patch dir, so it is hashed):
  Fedora dist-git branch + sha + NVR → `KERNELBRANCH=tag:vX.Y.Z` (vanilla), and `KAIT2EN_SHA`.
- Dist-git branch rule: newest `fNN` whose head is a final kernel (no `0.rc`). No Bodhi, git only
  (testing builds may be taken a few days early; fine).
- `rewrite-kernel-patches` (`REWRITE_PATCHES=yes`) always re-imports from the lock, through Armbian's rewrite
  (normalized, no context noise). `KAIT2EN_BUMP=yes` moves the lock first. Patches already in the `.y`
  (reverse-apply) are dropped and recorded.
- Config = Fedora `kernel-x86_64-fedora.config` + T2 fragment (**extractor** over `build.sh` `--t2-config` now;
  collaborate upstream on a fragment file later) + Armbian fragment (**inline** `opts_*` in family code, but also
  written to `output/…config` as a reusable fragment). The sync just replaces `.config` (no new core hook).
  Check `T2_REQUIRED_MODULES` survive as `=m`.
- `EXTRAWIFI=no` for the family (uefi-x86 has the generic harness Realtek drivers; can turn back on later).
- Daily bump job (same code path) opens PRs; the user will run it on self-hosted runners.
  Talking to KaiT2en (org repo, fragment file) is the user's job.

## Resume here

- Implementation not started yet.
