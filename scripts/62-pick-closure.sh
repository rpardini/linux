#!/bin/bash
# Cherry-pick a set of commits (hashes in <setfile>, in upstream order) onto ${BASE:-v2026.10}; on a conflict, add the
# earlier commits of the source range (${FROM}..${TO}) that touch the conflicted files, and restart. Run in a worktree.
# Used for UA4 (Kwiboo rk3538 onto Armbian v2026.10), see notes/u-boot/rk3539-meko-r35-mainline.md.
SET=$1; ORDER=$(mktemp)
git log --reverse --format=%h --abbrev=11 ${FROM:-acc808479730}..${TO:-b08a2bad556} > $ORDER
for round in $(seq 1 30); do
  git cherry-pick --abort >/dev/null 2>&1; git reset -q --hard ${BASE:-v2026.10}
  grep -F -x -f $SET $ORDER > $SET.ordered
  fail=""
  while read c; do
    if ! git cherry-pick -x $c >/dev/null 2>&1; then fail=$c; break; fi
  done < $SET.ordered
  if [ -z "$fail" ]; then echo "DONE round $round: $(wc -l < $SET.ordered) commits"; exit 0; fi
  files=$(git diff --name-only --diff-filter=U)
  [ -z "$files" ] && files=$(git status --short | awk '$1 ~ /U|D|A/ && $1 != "A" {print $2}')
  add=$(git log --reverse --format=%h --abbrev=11 ${FROM:-acc808479730}..$fail~1 -- $files | grep -v -F -x -f $SET)
  echo "round $round: conflict at $fail ($(git log -1 --format=%s $fail)); files: $files; adding: $(echo $add | wc -w)"
  if [ -z "$add" ]; then echo "STUCK (conflict vs upstream next, not kwiboo)"; git diff | head -40; exit 1; fi
  echo "$add" | sed 's/^/   + /;' | while read p h; do echo "   + $h $(git log -1 --format=%s $h)"; done
  echo "$add" >> $SET
done
