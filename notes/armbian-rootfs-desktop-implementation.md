# Plan: rootfs extension hooks + desktop-simple-kde + desktop-chrome-chromium (armbian-build)

Implementation plan (agreed 2026-12-18, from the planning session). Design: [armbian-rootfs-extension-hooks.md](armbian-rootfs-extension-hooks.md);
desktop decisions: [kernel/apple-t2-x86/desktop.md](kernel/apple-t2-x86/desktop.md). Status of the steps: "Progress" at the end.

## Context

KA7 (Apple T2) needs a KDE desktop for full hardware tests. The user doesn't want configng (`BUILD_DESKTOP`): it
pulls apt.armbian.com into the rootfs build (`SKIP_ARMBIAN_REPO=no`, `-armbianrepo`, a `git log` hash of a clone).
Instead: generic rootfs hooks in the core, correctly hashed, so extensions can add repos and packages to the cached
rootfs; then simple `desktop-*` extensions on top. The same code must also turn a running CLI install into a desktop
(Armbian users start from CLI images). Design (agreed 2026-12-18): `linuxdev-status/notes/armbian-rootfs-extension-hooks.md`;
desktop decisions: `notes/kernel/apple-t2-x86/desktop.md`. Implementation starts 2026-12-19.

Constraints: configng / `BUILD_DESKTOP` / `custom_apt_repo` untouched and unused by new code; assume
`SKIP_ARMBIAN_REPO=yes` only; existing rootfs versions must not change when no new hook is implemented (upstream-able).

## Where (armbian-build, branch `extensions`)

- Core and extensions in **separate commits** (never mix `lib/` with `extensions/`), core commits upstream-ready.
- New: `lib/functions/rootfs/rootfs-hooks.sh` (all new core functions); regenerate `lib/library-functions.sh` with
  `lib/tools/gen-library.sh`.
- Touched: `lib/functions/main/config-prepare.sh` (call `rootfs_declare` after `extension_finish_config`, before
  aggregation in `start-end.sh`), `lib/functions/rootfs/create-cache.sh` (`calculate_rootfs_cache_id`: `-R` segment +
  auto name; `image-early` call after cache extract, ~line 193), `lib/functions/rootfs/rootfs-create.sh` (hook calls
  around the main install, lines ~205-249), `lib/functions/artifacts/artifact-rootfs.sh` (`artifact_rootfs_config_dump`
  input variable), `lib/functions/main/rootfs-image.sh` + `lib/functions/rootfs/distro-agnostic.sh` (image options).
- New extensions: `extensions/desktop-simple-kde.sh`, `extensions/desktop-chrome-chromium.sh`.

## Step 1: core hooks and hashing

1. `rootfs_declare` hook, called once in config prep (after `extension_finish_config`; aggregation runs later, so
   `add_packages_to_rootfs` works there). Wrapped by `rootfs_hooks_run_declare`: `declare -p` snapshot before/after
   (filter core bookkeeping names: `hook_*`, `EXTENSION*`, `HOOK_*`, `BASH_*`, `FUNCNAME`, `_*` etc.), store the
   created/changed variables' `declare -p` lines (sorted) in `ROOTFS_DECLARED_VARS_DUMP`. Contract: no side effects.
2. Helpers (only valid inside `rootfs_declare`; they store into core globals that are excluded from the diff and hashed
   explicitly):
   - `rootfs_hash_files <path...>` → sha256 + path relative to `SRC`; dir = sorted files; missing = error.
   - `rootfs_hash_functions <fn...>` → `declare -f`; undefined = error.
   - `rootfs_apt_source <name>` (deb822 stanza on stdin) and `rootfs_apt_key <name>` (armored key on stdin, or
     one-shot env `APT_KEY_URL` + `APT_KEY_FINGERPRINT`) → assoc arrays `ROOTFS_APT_SOURCES`, `ROOTFS_APT_KEYS`.
   - `add_packages_to_rootfs_from_source <name> <pkg...>` → `ROOTFS_PACKAGES_FROM_SOURCES`.
3. Hash: in `calculate_rootfs_cache_id`, if any of `rootfs_declare|rootfs_apt_sources|rootfs_pre_install|
   rootfs_customize` has implementations: `-R<6>` = sha256 of `dump_extension_method_sources_functions` (reuse,
   `lib/functions/general/extensions.sh:99`) for the four hooks + `ROOTFS_DECLARED_VARS_DUMP` + helper stores. Else
   nothing appended (existing versions unchanged). Add to `artifact_input_variables` too.
4. Cache name: auto suffix per extension from implementation names (`list_of_called_functions` in the generated
   `dump_custom_sources_extension_hooks_<hook>`, part after `__`), deduplicated, sorted, appended before
   `EXTRA_ROOTFS_NAME`. Opt-out: `ROOTFS_AUTO_NAME=no`, `ROOTFS_AUTO_NAME_SKIP+=(<suffix>)`.
5. Chroot hooks in `create_new_rootfs_cache_via_debootstrap` with `apt_cache_mount`/`apt_cache_umount`
   (`lib/functions/logging/runners.sh:155`) and `ROOTFS_HOOK_PHASE=rootfs`:
   - after `add_apt_sources`: core writer for `ROOTFS_APT_SOURCES` + `call_extension_method rootfs_apt_sources`
   - before the main install: `rootfs_pre_install`
   - after the main install (and configng's desktop block): install `ROOTFS_PACKAGES_FROM_SOURCES`, then
     `rootfs_customize`.
6. `image-early` (after cache extract): same sources writer + `rootfs_apt_sources` with `ROOTFS_HOOK_PHASE=image`.

## Step 2: target functions, live script

1. `rootfs_run_in_target <fn...>`: build one script = `ROOTFS_DECLARED_VARS_DUMP` + `declare -f` of the functions
   (must be declared via `rootfs_hash_functions`, else error) + calls; run via `chroot_sdcard bash <script>`.
2. Core sources/keys writer is itself a target function (`rootfs_target_write_apt_sources`): deb822 into
   `/etc/apt/sources.list.d/<name>.sources`, key inline in `Signed-By` (armored, indented, blank lines as ` .`), or
   download + `gpg --show-keys` fingerprint check (needs `gpg` + `curl`/`wget` in target; error if absent).
3. Live script: for each extension with target functions, write `output/desktop/<ext>-<RELEASE>-<ARCH>.sh`
   (self-contained: vars + functions + `ROOTFS_HOOK_PHASE=live` + `apt-get update` + sources + install package arrays
   + the extension's live entry function). Root check, `set -euo pipefail`. No package, no removal.

## Step 3: image options

- `IMAGE_APT_UPDATE_STRICT=yes`: after `image-early` sources, `apt-get update -o APT::Update::Error-Mode=any`; fail.
- `IMAGE_APT_UPGRADE=yes`: `apt-get full-upgrade` right after that (before kernel/BSP install), with apt cache mounted.
- Both default off; not in the rootfs version.

## Step 4: extensions

- `extensions/desktop-simple-kde.sh`:
  - `rootfs_declare`: arrays `DSK_PACKAGES` (agreed first set: plasma-desktop, plasma-workspace, kwin-wayland, plasma-nm,
    plasma-pa, powerdevil, kscreen, bluedevil, xdg-desktop-portal-kde, konsole, dolphin, kate, ark, spectacle,
    gwenview, okular, pipewire-pulse, wireplumber, fonts, network-manager) + per release: forky
    `plasma-login-manager`, trixie `sddm`; `add_packages_to_rootfs "${DSK_PACKAGES[@]}"`; error on other releases
    (Ubuntu later, not us). `rootfs_hash_functions` of its target functions.
  - target functions (heredoc configs): Wayland-only (no kwin-x11/xsessions installed by choice of packages; make sure
    `--no-install-recommends` doesn't pull X11 sessions or check after), DM enable (`display-manager.service`),
    `graphical.target` default, sddm Wayland greeter config on trixie (`[General] DisplayServer=wayland`), PLM on forky.
  - `rootfs_customize` → `rootfs_run_in_target` of those.
- `extensions/desktop-chrome-chromium.sh`: `DESKTOP_BROWSER=chromium|google-chrome` (default chromium); chromium =
  `add_packages_to_rootfs chromium`; google-chrome = `rootfs_apt_source` + `rootfs_apt_key` + from-source package,
  plus stop Chrome's own `google-chrome.list` (`/etc/default/google-chrome` `repo_add_once="false"` before install, in
  `rootfs_pre_install` target function); amd64 only (error otherwise).
- Docs: `@description` header line in each extension (used by `gen-extensions-list.py`).

## Verification

- Unchanged versions: `./compile.sh config-dump-json` (or rootfs artifact version via `compile.sh rootfs` dry info) for
  `BOARD=apple-t2-x86` and a non-x86 board, without the extensions, before/after the core commits: identical rootfs
  version + cache name.
- Hash behaviour (each changes `-R`, none changes other segments): edit a hook body; `DESKTOP_BROWSER=google-chrome` on
  cmdline; change a file declared with `rootfs_hash_files`; change a declared helper function. Unrelated variable on
  cmdline: no change.
- Builds (through `DRY_RUN=0 scripts/40-tmux-run.sh`, window `apple-t2-x86-fedora`; `PREFER_DOCKER=no ./compile.sh
  rpardini-generic build BOARD=apple-t2-x86 BRANCH=fedora RELEASE=trixie ENABLE_EXTENSIONS=desktop-simple-kde,desktop-chrome-chromium`):
  1. trixie + chromium: fresh rootfs; 2. same again: cache hit, `image-early` sources rerun, `IMAGE_APT_UPDATE_STRICT=yes`
  passes; 3. forky + google-chrome: repo + inline key in image `/etc/apt/sources.list.d/google-chrome.sources`, no
  `google-chrome.list`, `apt-get update` clean in the image chroot; 4. `IMAGE_APT_UPGRADE=yes` once.
- Live script: run `output/desktop/desktop-simple-kde-trixie-amd64.sh` on the Mac's current CLI install over ssh
  (ask first; it changes the SSD's system) → SDDM Wayland login, Plasma session; compare package set with a fresh image.
- Desktop on the Mac (needs the user at the screen): login, Wayland session, Wi-Fi via plasma-nm, sound devices visible,
  dGPU stays suspended at idle (`/sys/bus/pci/devices/0000:03:00.0/power/runtime_status`).
- `bash -n` + `lib/tools/shellfmt.sh` on touched files; `gen-library.sh` diff only adds the new file.
- After: notes `Resume here` in `apple-t2-x86/README.md` / `apple-t2-x86/desktop.md`, commit linuxdev-status.

## Progress

- 2026-12-18: plan copied here; open points asked before writing code.
