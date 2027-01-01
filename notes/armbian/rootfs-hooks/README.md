# armbian-build: rootfs extension hooks and desktop extensions
<!-- todo: implement the hooks, then desktop-simple-kde (for KA7) -->

Generic rootfs hooks in the core, hashed correctly, so extensions can add repos and packages to the cached rootfs; then simple
`desktop-*` extensions on top. The first user is topic [KA7](../../kernel/apple-t2-x86/README.md) (`desktop-simple-kde`).
This work itself has no topic ID. Meant to be upstream-able.

## Resume here

State checked in `armbian-build`, all branches, on 2027-01-01:

- **The hooks are not implemented.** No `lib/functions/rootfs/rootfs-hooks.sh`, no `rootfs_declare`, no `desktop-simple-kde.sh`.
  - So the design's "nothing implemented" holds: the plan's "Progress" section only records that the plan was copied in.
- Of the plan's step 4, `extensions/desktop-chrome-chromium.sh` exists (2026-12-22), but not as planned:
  - it uses image hooks, not rootfs hooks, and also enables `rockchip-vaapi`;
  - `DESKTOP_BROWSER` defaults to `google-chrome` (plan: chromium), and it takes arm64 and amd64 (plan: Chrome amd64 only).
- Next: implement the [plan](plan.md) (planned start 2026-12-19).
- Open: the plan's "open points asked before writing code" are not recorded, nor their answers.

## Open: outdated against the repos (seen 2027-01-01, not reworked)

- The plan verifies with `BOARD=apple-t2-x86 BRANCH=fedora`; since 2027-01-01 it's `BOARD=apple-x86 BRANCH=current` (KA7).
- The design's "Today" and the plan's "Context" name the `-armbianrepo` rootfs suffix.
  - `create-cache.sh` on `extensions` now adds `-noarmbianrepo` for `SKIP_ARMBIAN_REPO=yes` (armbian/build#11952, open).
- The line numbers in the plan are those of 2026-12-18.

## Constraints and decisions (user, 2026-12-18)

- configng, `BUILD_DESKTOP` and `custom_apt_repo` stay untouched and unused by the new code.
- Assume `SKIP_ARMBIAN_REPO=yes` only: the new hooks never need apt.armbian.com.
- Existing rootfs versions must not change when no new hook is implemented.
- Core and extensions in separate commits (never mix `lib/` with `extensions/`).
- Designed in: the same code turns a running CLI install into a desktop.
- The full list of decided points is in [design.md](design.md#decided-so-far-user-2026-12-18).

## Files

- [design.md](design.md): constraints, hooks, hashing, repo helper, live install, cache name.
- [plan.md](plan.md): implementation steps, verification, progress.
- [Desktop research](../../kernel/apple-t2-x86/desktop.md): the desktop decisions, part of KA7.
- [log.md](log.md): history.
