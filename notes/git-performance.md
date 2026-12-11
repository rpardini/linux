# Git performance in the main trees

Scripts:
- `scripts/12-git-build.sh <tag>`: upstream git from source into `/usr/local` (v2.56.1 since 2026-12-11; Debian trixie
  has 2.47.3, forky 2.53, sid 2.55). `/usr/local/bin` wins in PATH and in sudo's secure_path. No man pages.
- `scripts/60-git-maint.sh status|maint|full|backfill|unpartial|missing [repo...]` (needs git >= 2.54; dry-run by
  default; long runs through `40-tmux-run.sh` with `env DRY_RUN=0` inside, since 40-tmux-run drops DRY_RUN).
  Run `maint` by hand, weekly-ish and after big fetches (user, 2026-12-11: manual; auto maintenance stays on).

## Why it was slow (found 2026-12-11)

- `kernel/` was still a **blob:none partial clone**: `kernel-torvalds`, `kernel-stable-google`, `kernel-mmind` and
  both `kernel-rpardini-*` remotes kept `promisor=true` + `partialclonefilter=blob:none`. Every fetch from them
  brought history without blobs.
- `log -p`, diff, blame, rebase then **lazy-fetched blobs over the network, 1-2 per round trip**. Each fetch leaves
  a tiny promisor pack: 79 of them on 2026-12-11 alone. A cold `git log -p -- Makefile` took 8.6 s (0.04 s warm).
- More than 50 packs (`gc.autoPackLimit`) makes git start **`gc --auto`: a full repack of 13 GiB / 28M objects**
  (100% CPU, ~9 GB RSS), which also evicts the page cache, so everything else runs cold. Then more lazy fetches,
  more packs, more gc.
- No multi-pack-index, no bitmaps, commit-graph without changed-path (Bloom) filters.
- 834 MiB of `tmp_pack_*` leftovers from 2026-11-30 (killed fetch/gc).
- `u-boot/`: not partial; but no commit-graph, 1656 loose ref files, 73 MiB `tmp_pack_*` from 2026-11-09.
- git 2.47.3 (trixie): its auto gc does all-into-one repacks. git >= 2.54 auto maintenance uses the geometric strategy
  (merges small packs, leaves the big one alone), and has `git backfill` and `repack --path-walk`.
- 2026-12-11 count: 3.1M missing objects in kernel/ (all refs + reflogs + indexes).
- Also seen 2026-12-08: an IDE running `git log --branches --remotes --tags --date-order` over the whole repo.

## One-time fix for kernel/

1. `backfill kernel` (tmux): `git backfill --glob=refs/remotes/<remote>/*` once per promisor remote, with the other
   promisor remotes switched off (`-c remote.<x>.promisor=false`), so each remote's blobs come from the mirror the
   user picked: GitHub for torvalds and the rpardini forks, Google's mirror (kernel.googlesource.com) for stable and
   mmind (`url.insteadOf`). Then `backfill --all --reflog` with all of them. Auto gc/maintenance off meanwhile.
   - Careful: with no matching ref, `git backfill` falls back to HEAD (the script checks).
   - GitHub torvalds and googlesource both serve blobs by OID (tested 2026-12-11; GitHub torvalds even served a
     stable-only blob, fork network).
2. `missing kernel`, then `unpartial kernel`: refuses if anything is still missing; else unsets the promisor config
   and drops the `.promisor` marks.
3. `full kernel` (tmux, ~10 min with `--path-walk`): `repack --cruft -d -b --write-midx --path-walk` + commit-graph with Bloom filters.

After that `10-vm-clone-main.sh --blobless` is only for bootstrapping new hosts.

## Routine (`maint`)

Drops old `tmp_*` packs (>1 day, only when no git is busy in that repo), pins `maintenance.strategy=geometric` and
`fetch.writeCommitGraph=true`, `git maintenance run` (geometric repack, commit-graph, pack-refs, reflog-expire,
worktree-prune), then `commit-graph write --reachable --changed-paths --split` (first time `--split=replace`, slow once).

## Done 2026-12-11 (01:27-02:04, one tmux run `git-fix-all`)

- u-boot `maint`: 1 pack (561 MiB), midx, Bloom commit-graph, refs packed.
- kernel backfill: ~22 min. The rpardini-armbian-rk3588 pass failed ("not our ref", a blob GitHub didn't serve from
  that fork); the final `--all --reflog` pass got the rest. `missing` = 0, `unpartial` ok, fsck clean.
- kernel `full` with `--path-walk`: ~10 min. 13.4 GiB / 77 packs -> 6.1 GiB / 2 packs (+ midx, bitmap, Bloom).
- Cold cache after: `log -50 -p -- Makefile` 0.46 s (was 8.6 s), path log 0.19 s; `blame MAINTAINERS` 21 s.
- kernel also got `maintenance.strategy=geometric`, `fetch.writeCommitGraph=true` (by hand; `maint` sets them too).
