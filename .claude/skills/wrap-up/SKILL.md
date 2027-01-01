---
name: wrap-up
description: Record this session's work in the topic notes and commit them locally.
argument-hint: "[ID...]"
disable-model-invocation: true
---

Record this session in the topic notes. Topics: `$ARGUMENTS`; if empty, the ones this session worked on.

1. Load the `topic-notes` skill and follow its rules.
2. For each topic:
   - Append what happened with `log`: results, decisions and who made them, backup branches. Only what was verified; say what wasn't tested.
   - Rewrite the main note where it is no longer true. Replace, don't stack.
   - Update `status` and `next` with `set`.
   - Not converted yet: update the old note and its `STATUS.md` row as they are.
3. Run `scripts/05-notes.py lint` and fix the problems in the notes you touched.
4. Commit in `linuxdev-status`, only the files you changed. Other sessions edit this repo too: check `git status` first.
   - Message: short subject, terse bullets, `Assisted-by: Claude:<model-id>`. Never push.
5. Tell the user what was recorded, and what is left uncommitted in the topic's worktree.
