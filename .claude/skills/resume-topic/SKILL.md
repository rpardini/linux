---
name: resume-topic
description: Show where a topic stands and what is next.
argument-hint: <ID>
disable-model-invocation: true
---

Resume topic `$ARGUMENTS`. Read-only until the user says what to do.

1. In `/opt/linuxdev/linuxdev-status`, run `scripts/05-notes.py show <ID>`.
   - "no converted note": read its `STATUS.md` row and the "Resume here" section of the linked note.
   - No ID given: show the generated table in `STATUS.md` and ask which one.
2. Compare with reality: branch and uncommitted changes in the topic's worktree, and `git log -3` there.
   - If the note says it was sent or is in review, say how old the last mail check is. Offer to fetch; don't fetch.
3. Tell the user, in a few lines: the state, the open questions, the next step, and anything that doesn't match the note.
4. Stop and wait.
