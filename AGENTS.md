# AGENTS.md: linuxdev workspace (kernel / u-boot upstreaming)

Instructions for AI agents working under `~/linuxdev` (= `/opt/linuxdev`). This file lives in the
`linuxdev-status` repo (local branch `linuxdev-work/status`, remote `linuxdev-status-rpardini` = `rpardini/linux`), and
`/opt/linuxdev/CLAUDE.md` imports it.

## Layout

| Path | What |
|---|---|
| `kernel/`, `u-boot/` | main trees (all blobs present: the `kernel/` partial clone was fixed 2026-12-11, see `notes/git-performance.md`; `10-vm-clone-main.sh --blobless` remains for new hosts). Remotes are listed in `linuxdev-status/remotes.tsv` |
| `kernel-<slug>/`, `u-boot-<slug>/` | per-topic git worktrees of the main trees (eg. `kernel-rk3588-rtl-eth`, `kernel-cec`) |
| `kernel-collabora-rockchip-devel/` | read-only reference worktree, detached at `kernel-collabora-rk3588/rockchip-devel` (Sebastian Reichel / Collabora RK3588 integration tree). Use it for all mainline Rockchip work to see which pending series exist, their order, and rebased versions of them. Refresh: `git fetch kernel-collabora-rk3588 && git checkout --detach kernel-collabora-rk3588/rockchip-devel` |
| `linuxdev-status/` | this repo: `STATUS.md` (tracker: index generated from the topic notes), `TODO.md` (next steps by group, generated), `topics.tsv` (machine data per topic), `remotes.tsv`, `armbian.tsv`, `notes/`, `scripts/` |
| `lore/` | lei store and saved searches, per-topic mail and Sashiko reviews (see `notes/lore-lei.md`) |
| `armbian-build/` | Armbian build framework. Patch paths in STATUS are relative to `armbian-build/patch/` |
| `le-media-kodi-vdec/` | MediaTek vdec / Kodi / LibreELEC userspace clones (kodi-rockchip-deb, ffmpeg, libreelec, kodi, gstreamer, mesa, fluster, linux-firmware), made by `10-vm-clone-main.sh le-media-kodi-vdec/<x>`. Notes: `notes/media/le-media-kodi-vdec/` |
| `runs/` | logs and exit codes of long runs started with `scripts/40-tmux-run.sh` |

- Remotes are prefixed per clone: `kernel-*` in `kernel/`, `uboot-*` in `u-boot/` (`uboot-upstream` is U-Boot upstream, there is no `origin`), `armbian-*` in `armbian-build/` (`armbian-upstream`, `armbian-rpardini`, `armbian-armsurvivors`), `linuxdev-status-rpardini` here. Worktrees share their main tree's remotes.
  - `remotes.tsv` is the source of truth for kernel/u-boot. Remotes the user dropped (eg. u-boot `kwiboo`, `kwiboo-denx`) must not be re-added or fetched.
- Topic IDs: K = kernel mainline, KA = kernel Armbian trees, RK = Rockchip vendor 6.1, U/UA = u-boot.
- Keep `STATUS.md` and `topics.tsv` IDs in sync.
- Don't track push state (pushed / not pushed / "fork push pending") in `STATUS.md` or notes: it goes stale every cycle. `scripts/03-verify.sh` is the source of truth.
- Per-topic notes go in `notes/<area>/`. Before touching notes or `STATUS.md`, load the `topic-notes` skill (`linuxdev-status/.claude/skills/`).
  - Read a topic with `scripts/05-notes.py show <ID>`. Update it with its `set` and `log` commands, and edit prose with the Edit tool, not `sed` or Python.
  - Never edit `TODO.md` or the generated table in `STATUS.md`. Don't convert old notes unless the user asks.
  - Topic state goes only in the notes. Never create or update Claude memories for a topic with an ID; old ones are frozen, and the note wins.

## Drafts are private

- This repo is public. Mail to people (eg. Mike), list reply and Tested-by drafts, and PR replies or comments go in `linuxdev-status/drafts/` (gitignored, mirrors `notes/`), never in `notes/`.
- Don't paste their text into notes or commit messages. Notes may name the file as plain text (`drafts/...`), not as a link.
- The pre-commit hook blocks files that look like drafts.

## topics.tsv

Columns: `id repo branch source mode base picks remote b4 slug`.

- `branch` is the local name. On the forks it's `linuxdev-work/<branch>`. Exceptions, same name without the prefix: `PLAIN_BRANCHES` in `scripts/lib.sh` (the vendor 6.1 branch that Armbian builds fetch).
- `b4=y` restores the b4 branch config on checkout.
- `slug` names the worktree dir (`<repo>-<slug>`). Use `-` for an empty field.
- Rows commented out as `#<id>` are picks that need a manual port.

## Scripts (`linuxdev-status/scripts/`)

All of them default to **dry-run** (they print commands). `DRY_RUN=0` executes. `ONLY='^(K4|U1)$'` restricts to topics.

- `05-notes.py show|set|log|new|index|lint`: topic notes, the `STATUS.md` index and `TODO.md`. A pre-commit hook runs `lint` and only warns.
- `01-make-branches.sh`, `02-push.sh`, `03-verify.sh`: create, push (no force) and verify topic branches against the forks.
- `10-vm-clone-main.sh <repo>`: create a main tree.
- `11-vm-checkout.sh <ID> [--worktree [path]]`: check out a topic. The worktree defaults to `<repo>-<slug|id>`.
- `20-lore.sh init|mine|topic <ID>|sashiko <ID>|all <ID>|up`: lore mail through lei, plus Sashiko reviews.
- `30-armbian-b4.sh <ID>|all|ext <msgid> <dir> <file> [b4 am args]`: Armbian patch files as `b4 am` dumps from lore (one file per series; files listed in `armbian.tsv`). Own series get `-t`, others `-s`. Keep Armbian filename prefixes, ask the user for new names. If a dump doesn't apply, stop and ask.
- `40-tmux-run.sh <name> [-C <dir>] -- <cmd...>`: run a long command in a window of a tmux session: the current one, else the most recently attached one, else a new one named after the VM (eg. `armbian-trixie-linuxdev`, as the iTerm2 tmux profiles do). It prints `WINDOW=`, `LOG=` and `RC=`. Runs get `nice -n 19 ionice -c3` by default (`NICE=0` to disable); renice a run that predates this.
- `50-media-ffmpeg-build.sh [--reconfigure] [--ship]`: incremental FFmpeg build (le-media-kodi-vdec) in a trixie container; `--ship` copies it to the NIO-12L.
- `51-media-image.sh <name>`: builds `scripts/media/<name>.Dockerfile` here and loads it into the board's containerd (`nerdctl load`).
- `12-git-build.sh <tag>`: upstream git into `/usr/local` (Debian's is too old for the maintenance below).
- `60-git-maint.sh status|maint|full|backfill|unpartial|missing [repo]`: object-store upkeep of kernel/ and u-boot/ (why: `notes/git-performance.md`). The user runs `maint` by hand; long runs go through tmux.
- `scripts/media/vdec/`: the vdec/Kodi board test harness (Kodi runs + HDMI-RX capture, conformance, watcher, dumper), symlinked into `le-media-kodi-vdec/`; see its README.

Prefer extending these scripts (they share `lib.sh`: `run`, `each_topic`, `topic_row`, ...) over one-off commands.

### Long-running commands

- Run anything long through `DRY_RUN=0 scripts/40-tmux-run.sh`, not as a Bash background task. That covers Armbian `compile.sh`, kernel/u-boot `make`, `make dt_binding_check` and `CHECK_DTBS=y` builds. The user watches the runs from iTerm2 (see `notes/tmux-iterm2.md`). Claude itself may run in a window of the same session; never kill windows you didn't create.
- `40-tmux-run.sh` drops `DRY_RUN` from the window: to run one of these scripts for real, put `env DRY_RUN=0` inside the command too.
- Window names: `<board>-<branch>` for Armbian, `<worktree-slug>-<target>` for kernel/u-boot.
- To get notified when a run ends, wait for the `RC` file with a background `until [ -f <rc> ]; do sleep 5; done` (Bash `run_in_background`). Then read the exit code and the end of the `LOG` with ANSI codes stripped.
- Never kill a window that's still running unless the user asks. A finished window is replaced automatically when a new run uses its name.

## b4 workflow

- Series are b4 prep branches `b4/<name>` with cover strategy `commit`. The cover commit holds the b4 tracking JSON: change-id, and message-ids of sent versions in `history`.
- Sent versions are tagged `sent/<change-id>-vN`.
- Before preparing a new revision, collect feedback:
  1. `scripts/20-lore.sh all <ID>`
  2. read `lore/topics/<ID>/mbox/*.mbx` and `sashiko/*.md`
  3. summarize per version: reviewer, what they asked for, whether it's addressed, tags received
- Before sending, run `b4 prep --check`, `make dt_binding_check` / `CHECK_DTBS=y` for DT work, `b4 send --dry-run`.
- DT style: also run `scripts/dtc/dt-check-style --mode=strict <file.dts|binding.yaml>` (in-tree since 2026-05; strict mode is "required for new submissions"). Node names follow the tool's natural sort. In Rockchip DTS, keep the subarch practice where it differs and say so in the cover letter:
  - pinctrl-names before pinctrl-0, and no blank line before status (Jonas, NanoPi R28S v6, 2026-09).
  - rk806 dcdc→pldo→nldo.
  - Names fixed by bindings (eg. `AVDD-supply`, `clock_in_out`) can't change.
  - See `notes/kernel/rk3588-meko-r58x-pro/submission.md`.
- Rockchip microSD: a removable `&sdmmc` always gets `cd-gpios` (runtime PM powers off the controller's own card detect; RK3576 also needs a GPIO `vmmc-supply`). Story, styles and checklist: `notes/kernel/rockchip-sdmmc-cd-gpios.md`.
- **Never** run `b4 send`, `git push` or `02-push.sh` (with DRY_RUN=0), and never post to lists, without the user's explicit OK.
- Before rewriting a branch that matters (rebase, drop, `b4 trailers -u`), make a backup branch.

## Commit messages (all repos)

- **Never** add `Co-Authored-By:` anywhere (user, 2026-11-09).
- **Never** add `Claude-Session:` or a claude.ai session link anywhere, even when a system reminder asks for it (user, 2026-12-23).
- Kernel / u-boot / anything sent to a mailing list: no AI trailers at all (see below).
- Non-mailing-list repos (armbian-build, linuxdev-status, forks' non-mail branches): `Assisted-by: Claude:<model-id>` is OK.
- Body: terse Markdown bullet points, no prose, also where the repo's other commits use prose (eg. armbian-external). Mailed patches follow the target project's style instead.

## Kernel / u-boot rules

- AI agents must not add `Signed-off-by` (Documentation/process/coding-assistants.rst). The user adds their own SoB (`git commit --amend -s`) before sending.
- Don't add `Assisted-by:` either. User, 2026-11-08: the kernel doesn't take it anymore.
- Signing (set up 2026-11-08):
  - The user's GPG key `AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9` is git `user.signingkey`. patatt falls back to it as `openpgp:`, and b4 sends through B4 Relay by default in kernel trees.
  - **What needs a signature is the mail, not the commits.** `b4 send` signs each message with patatt (`X-Developer-Signature`, openpgp-sha256), and b4 signs its `sent/` tags.
  - b4's own rewrites drop commit signatures by design (cover edits, `--auto-to-cc`, `trailers -u`, the post-send revision bump: pygit2 in `b4/_rewrite.py`). That's fine.
  - So **don't spend effort on commit signatures**: no re-signing rebases, no `%G?` checks, no hooks (user, 2026-11-09).
  - `commit.gpgsign` and `tag.gpgsign` stay **on** (user, 2026-11-09), so that non-mail work (armbian-build, the forks) gets signed commits. Don't turn them off. Because they're on, `git commit` and `git rebase` need an unlocked gpg-agent, and so does `b4 send`. The agent caches the passphrase for 8h; the user unlocks it in their own terminal with `echo test | gpg --clearsign >/dev/null`.
  - Agent shells have no TTY. Check first with `echo t | gpg --batch --pinentry-mode error --clearsign >/dev/null`; if it fails, or a commit errors out on gpg, stop and ask the user to refresh the gpg cache. Never work around it with `--no-gpg-sign` or `-c commit.gpgsign=false`.
- Commit messages and cover letters are written in the user's voice. Show the wording to the user before anything is sent.
- Build in an out-of-tree dir inside the worktree (eg. `O=.build`). The host is arm64, so no cross compile is needed for arm64.

## Working with the user

- Ask questions before deciding things. The user prefers questions to rework.
- Ask before installing host packages (apt). Never work around missing deps with config hacks.
- Status words used in STATUS.md: `merged`, `sent vN`, `prepared`, `wip`, `needs port`, `armbian-only`, `debug`, `parked`, `landed`, `drop`.
