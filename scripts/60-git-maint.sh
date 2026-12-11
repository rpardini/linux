#!/usr/bin/env bash
# Git object-store maintenance for the main trees (kernel/, u-boot/); their worktrees share it.
# Why: notes/git-performance.md. Needs git >= 2.54 (scripts/12-git-build.sh -> /usr/local): `git backfill`,
# `repack --path-walk`, and `git maintenance` with the geometric strategy (also used by auto maintenance, so a
# fetch no longer triggers an all-into-one repack).
#
# Usage: [DRY_RUN=0] scripts/60-git-maint.sh <cmd> [repo...]     (repos default: kernel u-boot)
#   status     read-only: packs, promisor packs, garbage, midx/bitmap/commit-graph, loose refs, busy
#   maint      routine, by hand (weekly-ish, after big fetches): drop old tmp_* packs, pin
#              maintenance.strategy=geometric + fetch.writeCommitGraph, `git maintenance run` (geometric repack,
#              commit-graph, pack-refs, reflog-expire, worktree-prune), Bloom filters on the commit-graph
#              (first time: a full rewrite, slow once)
#   full       one big repack: repack --cruft -d -b --write-midx --path-walk, then the Bloom commit-graph.
#              Hours on kernel/; refused while the repo is still a partial clone
#   backfill   one-time (kernel/): `git backfill` per promisor remote, from the mirror the user picked
#              (2026-12-11): GitHub for torvalds and the rpardini forks, Google's mirror for stable and mmind.
#              Then everything else (all refs + reflogs) from all promisor remotes. Resumable
#   unpartial  one-time, after backfill: if nothing is missing (all refs, reflogs, worktree indexes), remove
#              the promisor/partialclonefilter config and the .promisor marks. Then run `full`
#   missing    read-only: count missing objects (slow: walks all refs, reflogs and indexes)
# Long ones go through 40-tmux-run.sh, which drops DRY_RUN: pass it inside, eg.
#   DRY_RUN=0 scripts/40-tmux-run.sh git-maint-kernel -- env DRY_RUN=0 scripts/60-git-maint.sh maint kernel
# Repos where git is busy (gc/repack/fetch/maintenance/backfill running) are skipped.
# Env: BATCH (backfill --min-batch-size, default 50000)
source "$(dirname "$0")/lib.sh"

BATCH="${BATCH:-50000}"
GS=https://kernel.googlesource.com/pub/scm/linux/kernel/git

# backfill passes for kernel/: "<promisor remote> [git -c key=value ...]". Each pass backfills the blobs reachable from
# refs/remotes/<remote>/* with only that remote enabled as promisor. Order matters: later passes skip what's there.
KERNEL_PASSES=(
	"kernel-torvalds"
	"kernel-stable-google"
	"kernel-mmind url.$GS/.insteadOf=https://git.kernel.org/pub/scm/linux/kernel/git/"
	"kernel-rpardini-linux"
	"kernel-rpardini-armbian-linux-rockchip-rk3588"
)

usage() { sed -n '6,24p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }

need_git() {
	local v
	v="$(git --version | awk '{print $3}')"
	[[ "$(printf '2.54.0\n%s\n' "$v" | sort -V | head -1)" == 2.54.0 ]] ||
		die "git $v ($(command -v git)) is too old: need >= 2.54 (scripts/12-git-build.sh)"
}

gitdir() { git -C "$(repo_dir "$1")" rev-parse --path-format=absolute --git-common-dir; }

# busy <repo>: true if a gc/repack/fetch/maintenance/backfill runs in the repo or one of its worktrees.
busy() {
	local gd pid cwd pgd
	gd="$(gitdir "$1")"
	if [[ -f "$gd/gc.pid" ]]; then
		pid="$(awk '{print $1; exit}' "$gd/gc.pid")"
		[[ -n "$pid" ]] && kill -0 "$pid" 2> /dev/null && grep -q 'gc' "/proc/$pid/cmdline" 2> /dev/null && return 0
	fi
	[[ -f "$gd/objects/maintenance.lock" ]] && return 0
	for pid in $(pgrep -f '(^|/)git(-core/git)? .*(gc|repack|pack-objects|index-pack|fetch|maintenance|multi-pack-index|commit-graph|backfill)'); do
		[[ "$pid" == "$$" ]] && continue
		cwd="$(readlink "/proc/$pid/cwd" 2> /dev/null)" || continue
		pgd="$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2> /dev/null)" || continue
		[[ "$pgd" == "$gd" ]] && return 0
	done
	return 1
}

promisors() { git -C "$(repo_dir "$1")" config --get-regexp '^remote\..*\.promisor$' 2> /dev/null | awk '$2 == "true" {sub(/^remote\./, "", $1); sub(/\.promisor$/, "", $1); print $1}'; }
is_partial() { [[ -n "$(promisors "$1")" || -n "$(git -C "$(repo_dir "$1")" config --get extensions.partialclone)" ]]; }

graph_has_bloom() {
	local gd="$1" f
	f="$gd/objects/info/commit-graph"
	if [[ ! -f "$f" && -f "$gd/objects/info/commit-graphs/commit-graph-chain" ]]; then
		f="$gd/objects/info/commit-graphs/graph-$(head -1 "$gd/objects/info/commit-graphs/commit-graph-chain").graph"
	fi
	[[ -f "$f" ]] && head -c 256 "$f" | grep -qa BIDX
}

cmd_status() {
	local r="$1" gd d dir
	dir="$(repo_dir "$r")"
	gd="$(gitdir "$r")"
	d="$gd/objects/pack"
	echo "== $r ($gd)"
	git -C "$dir" count-objects -vH 2> /dev/null | grep -E '^(count|packs|size-pack|garbage|size-garbage):' | paste -sd' '
	printf '   promisor packs: %s  midx: %s  bitmaps: %s  commit-graph: %s  bloom: %s  strategy: %s\n' \
		"$(find "$d" -maxdepth 1 -name '*.promisor' | wc -l)" \
		"$([[ -f $d/multi-pack-index ]] && echo y || echo n)" \
		"$(find "$d" -maxdepth 1 -name '*.bitmap' | wc -l)" \
		"$([[ -f $gd/objects/info/commit-graph ]] && echo file || { [[ -f $gd/objects/info/commit-graphs/commit-graph-chain ]] && echo "chain($(wc -l < "$gd/objects/info/commit-graphs/commit-graph-chain"))" || echo none; })" \
		"$(graph_has_bloom "$gd" && echo y || echo n)" \
		"$(git -C "$dir" config --get maintenance.strategy || echo default)"
	printf '   loose refs: %s  refs: %s  worktrees: %s  partial clone: %s  busy: %s\n' \
		"$(find "$gd/refs" -type f | wc -l)" "$(git -C "$dir" for-each-ref | wc -l)" \
		"$(git -C "$dir" worktree list | wc -l)" \
		"$(is_partial "$r" && echo "YES ($(promisors "$r" | paste -sd' '))" || echo no)" "$(busy "$r" && echo YES || echo no)"
}

clean_tmp() {
	local gd
	gd="$(gitdir "$1")"
	# leftovers of interrupted fetches/repacks; only old ones, and only when nothing runs (checked by the caller)
	find "$gd/objects/pack" -maxdepth 1 \( -name 'tmp_*' -o -name '.tmp-*' \) -mmin +1440 -print | while read -r f; do run rm -f -- "$f"; done
}

bloom_graph() {
	local r="$1"
	if graph_has_bloom "$(gitdir "$r")"; then
		run git -C "$(repo_dir "$r")" commit-graph write --reachable --changed-paths --split
	else
		info "$r: no Bloom filters yet: full commit-graph rewrite (slow once)"
		run git -C "$(repo_dir "$r")" commit-graph write --reachable --changed-paths --split=replace
	fi
}

cmd_maint() {
	local r="$1" dir
	dir="$(repo_dir "$r")"
	clean_tmp "$r"
	run git -C "$dir" config maintenance.strategy geometric
	run git -C "$dir" config fetch.writeCommitGraph true
	run git -C "$dir" maintenance run
	bloom_graph "$r"
}

cmd_full() {
	local r="$1"
	if is_partial "$r"; then
		err "$r is still a partial clone: run backfill + unpartial first"
		return 1
	fi
	clean_tmp "$r"
	run git -C "$(repo_dir "$r")" repack --cruft --cruft-expiration=2.weeks.ago -d -b --write-midx --path-walk
	bloom_graph "$r"
}

cmd_backfill() {
	local r="$1" dir p remote cfg n o
	dir="$(repo_dir "$r")"
	[[ "$r" == kernel ]] || { info "$r: backfill only knows kernel/'s mirrors; skipped"; return 0; }
	is_partial "$r" || { ok "$r is not a partial clone"; return 0; }
	# no auto maintenance in between batches; it would run against a half-filled store
	local base=(git -C "$dir" -c gc.auto=0 -c maintenance.auto=false -c fetch.writeCommitGraph=false)
	for p in "${KERNEL_PASSES[@]}"; do
		read -r remote cfg <<< "$p"
		n=$(git -C "$dir" for-each-ref --count=1 "refs/remotes/$remote/" | wc -l)
		# with no matching ref, backfill would fall back to HEAD
		((n)) || { warn "pass $remote: no refs/remotes/$remote/*: skipped"; continue; }
		local args=("${base[@]}")
		for o in $(promisors "$r"); do [[ "$o" == "$remote" ]] || args+=(-c "remote.$o.promisor=false"); done
		[[ "$(git -C "$dir" config --type=bool --get "remote.$remote.promisor")" == true ]] || args+=(-c "remote.$remote.promisor=true")
		[[ -n "$cfg" ]] && args+=(-c "$cfg")
		info "pass $remote ($(git -C "$dir" ${cfg:+-c "$cfg"} ls-remote --get-url "$remote"))"
		run "${args[@]}" backfill --min-batch-size="$BATCH" --glob="refs/remotes/$remote/*"
	done
	info "final pass: all refs + reflogs, all promisor remotes"
	run "${base[@]}" backfill --min-batch-size="$BATCH" --all --reflog
	[[ "$DRY_RUN" == 0 ]] && ok "$r: done; check with: $0 missing $r, then DRY_RUN=0 $0 unpartial $r"
	return 0
}

# missing_ids <repo> <out>: missing objects reachable from all refs, reflogs and worktree indexes
missing_ids() {
	GIT_NO_LAZY_FETCH=1 git -C "$(repo_dir "$1")" rev-list --objects --missing=print --all --reflog --indexed-objects |
		sed -n 's/^?//p' > "$2"
}

cmd_missing() {
	local gd
	gd="$(gitdir "$1")"
	missing_ids "$1" "$gd/missing.ids"
	echo "$1: $(wc -l < "$gd/missing.ids") missing objects ($gd/missing.ids)"
}

cmd_unpartial() {
	local r="$1" dir gd n k
	dir="$(repo_dir "$r")"
	gd="$(gitdir "$r")"
	is_partial "$r" || { ok "$r is not a partial clone"; return 0; }
	info "$r: checking for missing objects (all refs, reflogs, worktree indexes)"
	missing_ids "$r" "$gd/missing.ids"
	n=$(wc -l < "$gd/missing.ids")
	if ((n)); then
		err "$r: $n objects still missing ($gd/missing.ids): backfill first"
		return 1
	fi
	rm -f "$gd/missing.ids"
	for k in $(git -C "$dir" config --name-only --get-regexp '^remote\..*\.(promisor|partialclonefilter)$'); do
		run git -C "$dir" config --unset-all "$k"
	done
	git -C "$dir" config --get extensions.partialclone > /dev/null && run git -C "$dir" config --unset extensions.partialclone
	find "$gd/objects/pack" -maxdepth 1 -name '*.promisor' -print | while read -r f; do run rm -f -- "$f"; done
	ok "$r: no longer a partial clone; next (hours): DRY_RUN=0 scripts/40-tmux-run.sh git-full-$r -- env DRY_RUN=0 $0 full $r"
}

cmd="${1:-}"
[[ -n "$cmd" ]] || usage
shift
repos=("$@")
((${#repos[@]})) || repos=(kernel u-boot)
need_git
case "$cmd" in
	status | missing) ;;
	maint | full | backfill | unpartial) dry_run_banner ;;
	*) usage ;;
esac

rc=0
for r in "${repos[@]}"; do
	[[ -d "$(repo_dir "$r")" ]] || { err "no repo $r"; rc=1; continue; }
	if [[ "$cmd" != status ]] && busy "$r"; then
		warn "$r: git is busy (gc/repack/fetch/maintenance running): skipped"
		rc=1
		continue
	fi
	"cmd_$cmd" "$r" || rc=1
done
exit "$rc"
