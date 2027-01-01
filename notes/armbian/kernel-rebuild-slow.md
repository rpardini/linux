# Armbian kernel rebuilds: why a 6.1 vendor rebuild was slow

A 6.1 vendor rebuild took minutes because build state got deleted, not because of mtimes. Fixed in two places. It has no topic ID.

## Resume here

State checked on 2027-01-01 (local clones and remote-tracking branches):

- Both fixes are in.
  - `.gitignore`: on the fork branch `nyanmisaka-rk-6.1-rkr7.2-fixes` and in armbian's `rk-6.1-rkr7.2`
    (".gitignore: use mainline's top-level .gitignore").
  - Harness: `kernel_drivers_rm_sources` is in `armbian-upstream/main`
    ("drivers-harness: drivers remove their sources, not the build products").
- Forced drivers cache misses on 2026-12-14 took 34 to 39 s.
- One thing not fixed: switching between host and Docker on the same cache recompiles rtl8852bs and uwe5622 (see below).
- Open: a plain no-change rebuild compared against the table below (no LD [M] / BTF [M]) is not recorded.

## Rule

- Never stash build products outside the worktree: with Docker, `cache/sources` (worktree) and `cache/git-bare` (its git dir)
  are separate mounts, so `cp -l` gets EXDEV.

## Measured (2026-12-11)

`mekotronics-r35` `BRANCH=vendor` (rk35xx, 6.1.172, fork `nyanmisaka-rk-6.1-rkr7.2-fixes`), logs in `runs/mekotronics-r35-vendor-*.log`.
`kernel-preserve-mtimes` was on and did its job in every run ("restore: 6280 unchanged files got their mtime back; 0 changed, 0 new").

| Run | Drivers patch | CC | LD [M] | BTF [M] | Wall |
|---|---|---|---|---|---|
| fork SHA changed (00:05, 20:17, 19:46, 19:23, 18:36) | cache miss, harness reruns | ~1290 | 2775 (all) | 2303 (all) | ~3.5 min |
| same SHA (19:41) | cache hit | 72 | 2775 (all) | 2303 (all) | 2m16s |

Compare: Blade 3 rockchip64-edge 7.4 with no change is ~35 s (see the kernel-preserve-mtimes memory).

## Cause 1, every build: `git clean` deleted kbuild's `.cmd` files (6.1 .gitignore)

- 6.1's top-level `.gitignore` ignores `*.o.*` (so `.foo.o.cmd`), but not the other dot-files kbuild writes:
  `.foo.ko.cmd`, `.foo.mod.cmd`, `.modules.order.cmd`, `.built-in.a.cmd`, host tools (`scripts/basic/.fixdep.cmd`), generated headers.
  - In the R35 worktree: **6524 untracked `.cmd` files**, among them 2303 `.ko.cmd` + 2303 `.mod.cmd` (= the 2303 `BTF [M]`).
  - `git check-ignore` confirms they're not ignored.
- Mainline's `.gitignore` has a plain `.*` rule (line 13 on torvalds/master, with `!.clang-format` etc. exceptions), so 7.x trees
  aren't affected. That's why mainline rebuilds are fast and 6.1 vendor ones weren't.
- `fetch_from_repo` (`lib/functions/general/git.sh` ~l.460) does `git checkout -f` + `git clean -q -d -f` on **every** build
  ("Does not remove .gitignore'd files"), so all those `.cmd` files went.
- kbuild's `if_changed` treats a missing `.cmd` as "command changed": every module gets relinked (`LD [M]`) and gets BTF again
  (`BTF [M]`, the slow part with `DEBUG_INFO_BTF_MODULES=y`).
  - All host tools (fixdep, kconfig, dtc, genheaders, modpost...) rebuild, so their generated headers change
    (`security/selinux/flask.h`, `av_permissions.h`, `include/generated/vdso-offsets.h`), and their dependents recompile
    (selinux, `signal.o`, vdso...): the ~72 CC of a no-change build.
- The mtime snapshot can't help: it snapshots the untracked `.cmd` files but only restores mtimes of files that exist after patching.

## Cause 2, only when the kernel SHA changes: the driver harness ran in the build worktree

- The drivers patch cache key is `sha1_${KERNEL_GIT_SHA1}_${LINUXFAMILY}_${BRANCH}_...`
  (`lib/functions/compilation/patch/drivers-harness.sh`), so any new fork commit is a cache miss
  ("Creating patches for kernel drivers", the old `sha1_<old>...patch` gets removed).
- `kernel_drivers_prepare_harness` then works in the **same** worktree: `git reset --hard`, `git clean -fd`, and each driver in
  `drivers_network.sh` did `rm -rf drivers/net/wireless/<driver>` + `cp -R` of the sources.
  - The `rm -rf` took the ignored `*.o` with it, so every injected driver recompiled from scratch: ~900 CC (rtl8812au 146,
    rtl8189es 136, rtl8811cu 131, rtl8192eu 129, rtl88x2bu 128, realtek/rtl8852bs 119, uwe5622 58...).
- The sources themselves come back with old mtimes (identical bytes, restored by kernel-preserve-mtimes), so this is purely lost objects.

## Not a cause

- `KBUILD_BUILD_TIMESTAMP` is the base commit's date (`kernel-make.sh`), so it changes with the SHA, but it only feeds
  `include/generated/compile.h` → `init/version.o`.
- No `include/config/*` symbol stamp changed (only `auto.conf` was rewritten), so no CONFIG-driven recompiles.
- The patcher (`prepare_clean_git_tree_for_patching`) only resets (`head.reset(index, working_tree)`), no clean.
- The fetch itself is small (a few seconds with `KERNEL_GIT_CACHE_TTL=1`).

## Fixes

1. **Fork .gitignore**: mainline's top-level `.gitignore` as is. Its `.*` rule ignores the kbuild dot-files, so `git clean -d -f` keeps them.
   - The 6.1-only `*.lds` pattern is still covered by per-directory .gitignore files (checked on the R35 build tree).
   - Armbian fetches the fork from GitHub, so local fork commits only count once pushed.
2. **Driver harness keeps objects in the build tree**: `kernel_drivers_rm_sources <dir>` in `drivers-harness.sh` replaces every
   `rm -rf drivers/net/wireless/<x>` in `drivers_network.sh`.
   - It deletes tracked + untracked files (`git ls-files --cached --others --exclude-standard`), keeps the git-ignored ones,
     drops empty dirs. No stash.
3. SWT6621S: its `swt6621s_wifi/version.h` was generated at build time by `genver.pl`, not ignored, so the harness's `git clean -fd`
   deleted it and `skw_core/skw_dentry/skw_vendor.o` rebuilt. Now a committed header (drivers repo), `genver.pl` gone.

Not fixed: switching host <-> Docker on the same cache recompiles rtl8852bs (~372 CC) and uwe5622 (34 CC).

- Their Makefiles bake absolute include paths into the command line, and the tree is `/armbian/cache/...` in Docker
  vs `/opt/linuxdev/armbian-build/cache/...` on the host.
  - rtl8852bs: the "ANDROID COMMON KERNEL" block turns every `-I` into `$(cd ... && pwd)`.
  - uwe5622: top Makefile `UNISOCWCN_DIR := $(shell cd $(src)/unisocwcn/ && /bin/pwd)`.

## Log

### 2026-12-11

- Measured and diagnosed. Expected after the fixes: no-change 6.1 rebuild ~35 s, fork push = changed files + dependents + vmlinux relink/BTF.
- Fix 1 committed on the fork branch.
- First try of fix 2 (hardlinked ignored files into the worktree's git dir, restored them afterwards) failed under Docker (EXDEV).
- Planned check, next R35 vendor build:
  - First build after the .gitignore commit: new fork SHA, so a drivers cache miss; the harness runs (fix 2). Expect no ~900 driver CC
    (no log line of its own; count `CC [M]  drivers/net/wireless/`). The `.cmd` files deleted earlier are gone, so this one still
    relinks all modules + BTF once.
  - Second build, no change: fix 1; expect ~35 s, near-zero CC, no LD [M] / BTF [M] for all modules.

### 2026-12-14

- The hardlink try dropped from history (backup branch `extensions-backup-20261214-drivers-harness`).
- `kernel_drivers_rm_sources` on `extensions`, placed before "drivers_network: add Seekwave SWT6621S", which uses it too.
- Tested under Docker (`PREFER_DOCKER=yes ... kernel BOARD=mekotronics-r35 BRANCH=vendor`), forced drivers cache miss
  (`KERNEL_DRIVERS_SKIP=<dummy>` changes the key, `ARTIFACT_IGNORE_CACHE=yes`): harness ran, whole kernel step 39 s, 3 CC.
  - Before (host, `rm -rf`): ~1260 CC.
- The 3 CC left were SWT6621S: fixed in rpardini/armbian-drivers `swt6621s`
  ("swt6621s: wifi: static version.h instead of generating it at build time", SKW_VERSION `-armbian-drivers` suffix).
  - The bump is folded into armbian-build "drivers_network: add Seekwave SWT6621S". Needed the drivers branch pushed before building.
- Retest after the push (forced drivers misses): Docker after Docker 0 CC / 0 LD [M] (34 s); host after host 0 CC (39 s).
  - The first run after the bump recompiled the 3 swt6621s objects once (header content changed).
