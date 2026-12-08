# Git performance in the main trees (TODO, not done)

Found 2026-12-08 in `kernel/`: fetches and rebases are slow. Nothing changed yet (user: later).

## State then

- git 2.47.3 (Debian trixie).
- `.git` 9.3 GiB: 46 packs (7.96 GiB). There's no multi-pack-index and no bitmaps, so every object lookup searches up to 46 pack indexes.
- 834 MiB of leftover `tmp_pack_*` / `tmp_idx_*` / `tmp_rev_*` in `.git/objects/pack/` (interrupted fetches).
- No `git maintenance`. The commit-graph exists but is never refreshed.
- 20 remotes, about 8.8k refs, 27 worktrees.
- linux-next is rebuilt daily, so each fetch downloads new history no matter what.
- An IDE was running `git log --branches --remotes --tags --date-order` over the whole repo at the same time.

## Plan (ask the user first)

1. Make sure no git process is running (`pgrep -a git`), then delete `kernel/.git/objects/pack/tmp_*`.
2. Repack once as a long run:
   `DRY_RUN=0 scripts/40-tmux-run.sh kernel-repack -C /opt/linuxdev/kernel -- git repack -adb --write-midx`
3. `git -C kernel maintenance start` (hourly prefetch, commit-graph, loose-objects, incremental-repack).
4. Config: `fetch.writeCommitGraph=true`, `feature.manyFiles=true` (index v4 + untracked cache, faster `git status` in the worktrees).
5. Optional: a newer git (backports), but only after asking about apt.
6. Check `u-boot/` the same way.
