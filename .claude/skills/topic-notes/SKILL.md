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
- **Directory or single file:** a directory if the note would pass 150 lines, or if the topic has companion files. Otherwise one file.
- **`STATUS.md`**: the table between the `notes-index` markers is generated. Change the note's header instead.
- **`TODO.md`**: all generated, from `status` and `next`. `set <ID> todo=ready|decide|work|watch` moves a topic to another group.
  - Use `decide` when only the user can take the next step, `watch` when there's nothing for us to do now.
  - Projects without an ID: `<!-- todo: next action -->` under the title. Keep it current by hand, then run `index`.
- **Drafts** (mails, list replies, Tested-by, PR replies): `drafts/`, gitignored, never `notes/`. This repo is public.
- Push state goes nowhere: `scripts/03-verify.sh` knows it.
- **Claude's memory:** nothing about a topic with an ID. Don't create or update topic memories; old ones are frozen until conversion.

## Editing

- Prose: the Edit tool. New file: the Write tool. Header, log and index: the script.
- No `sed` or Python replacements, and no shell heredocs, in notes. This includes one-line fixes, `STATUS.md` rows and conversions.
  - Exceptions: a mechanical rename over many files, and copying old text unchanged into a new file (`sed -n 'A,Bp' old >> new`).
- Read whole lines. Don't cut them with `cut -c`: the end of the line can contradict its start.

## Style

- One fact per bullet, at most 200 characters (URLs don't count). Details go in sub-bullets.
- `next` is one action, at most 120 characters. `status` is only the status word.
- `updated` is the date the state was last checked against reality, not the last edit. `set` writes today.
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

- Every topic with an ID has a converted note (2027-01-01), except UA2, which is described in U3's. What's left are old reports and notes without an ID.
- They have no header. Edit them as they are.
- Don't convert a note unless the user asks.

## Converting a note

1. Read all of it: the old note, its companion files, the `STATUS.md` row, its "Sent series" section, and Claude's memory file for the topic.
   - Find links to it: `grep -rn` for the file name and for the ID, here and in the memory directory.
2. Write the new files by hand. `new` and `log` don't fit here: they use today's date, and `new` refuses an existing slug.
   - `git mv` the old note to its new place, so that its history follows.
   - Main note: header (fields: see `05-notes.py`), then "Resume here", decisions, links. Only what is true now.
   - Log: one heading per date, oldest first, with the real dates. Superseded decisions go here.
     - `## YYYY-MM-DD` in `log.md`; `### YYYY-MM-DD` under `## Log` in a single-file note.
   - `updated`: the date of the last recorded check. Converting is not a check.
   - Rewrite into short bullets. Don't add facts, and mark what you can't confirm as open.
3. Old reports and research: keep the text, don't rewrite it.
   - Whole, unedited files only: add `<!-- notes: old text, kept as is -->` in the first 5 lines. Lint then checks only its links.
     - Fixing its links is fine, and it still counts as unedited.
   - Dense reference cut out of an old note (register tables, quotes): `<!-- notes: excerpt of old text -->` instead.
     - Say below the title what was removed, and give the `git show <commit>:<path>` of the full text.
   - Everything else gets rewritten into bullets, without a marker.
   - Raw logs stay where they are.
4. Run `DRY_RUN=0 scripts/05-notes.py drop <ID>`: it removes the old `STATUS.md` row and "Sent series" section, and updates the index.
5. Fix the links that step 1 found, also in `AGENTS.md`, other topics' notes and logs. Change only the link there. Move facts that only the memory file has into the note.
   - Then delete the memory file and its `MEMORY.md` line. Don't leave a pointer: one memory covers all topics.
   - Delete only this topic's own memory, never a working rule that mentions it.
   - Other memories: replace `[[deleted-name]]` with `topic <ID>`, and change nothing else in them.
6. Check for lost facts: every hash, backup branch, msgid, link, date, board address and user decision from the old text.
   - Compare with a script, not by eye. List for the user what you left out on purpose.
   - Safety rules and warnings (boards, bootloader, power) must all survive. If two notes disagree, keep the stricter one and say so.
   - Check that the worktrees and branches the main note names still exist (`git worktree list`, `git branch --list`).
7. Run `lint`. Commit one topic per commit, and never push.
