---
name: topic-notes
description: How to read and update the topic notes and STATUS.md in linuxdev-status. Use before reading, editing or creating anything under linuxdev-status/notes/ or STATUS.md, or when asked about the state of a topic (K12, U8, RK17, ...).
---

# Topic notes

Run the script from `/opt/linuxdev/linuxdev-status`. It only prints changes unless `DRY_RUN=0`.

| Task | Command |
|---|---|
| Read the current state | `scripts/05-notes.py show K12` |
| Change status or next step | `DRY_RUN=0 scripts/05-notes.py set K12 status="sent v3" next="wait for review"` |
| Record what happened | `DRY_RUN=0 scripts/05-notes.py log K12 "v3 sent" "detail" "another detail"` |
| Start a topic | `DRY_RUN=0 scripts/05-notes.py new K40 kernel/rk3588-foo "RK3588 foo fix" [--dir]` |
| Check | `scripts/05-notes.py lint` |

## Where things go

- **Main note** (`README.md` of a directory topic, or the single file): what is true now. At most 150 lines.
  - Replace old text. Don't put a new dated entry above the old one.
- **Log** (`log.md`, or `## Log` at the end of a single file): what happened, by date. Append only, through `log`.
  - Read it only when the main note doesn't answer the question.
- **Reference files** in the directory: hardware, schematics, test results.
- **`STATUS.md`**: the table between the `notes-index` markers is generated. Change the note's header instead.
- Push state goes nowhere: `scripts/03-verify.sh` knows it.

## Editing

- Prose: the Edit tool (Write for a new file). Header, log and index: the script.
- No `sed` or Python rewrites of notes. Only exception: a mechanical rename over many files.
- Read whole lines. Don't cut them with `cut -c`: the end of the line can contradict its start.

## Style

- One fact per bullet, at most 200 characters (URLs don't count). Details go in sub-bullets.
- `next` is one action, at most 120 characters. `status` is only the status word.
- Dates, backup branches and superseded plans belong in the log.

Bad:

    - **2026-12-08: v2 SENT** by the user, tag `sent/x-v2`; Sashiko pending; v2 vs v1: drops a (Shawn), adds b (Sashiko); backup `backup/y`. Ready.

Good, in the main note:

    - v2 is on the list, no review from Heiko yet.
      - Changes: a dropped (Shawn), b added (Sashiko).

Good, in the log:

    - v2 sent by the user
      - tag: `sent/x-v2`
      - backup: `backup/y`

## Notes that aren't converted yet

- They have no header, and their state is in a hand-written `STATUS.md` row. Edit them as they are.
- Don't convert a note unless the user asks.
