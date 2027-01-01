# armbian-build: rootfs extension hooks (design draft, 2026-12-18)

For KA7's `desktop-simple-kde` ([kernel/apple-t2-x86/desktop.md](kernel/apple-t2-x86/desktop.md)), but generic and meant for
upstream. Nothing implemented. Open questions at the end.

## Constraints (user, 2026-12-18)

- configng and `BUILD_DESKTOP` keep working, untouched. `custom_apt_repo` untouched and not used by the new code (it
  stays for the user's apt-test.next.armbian.com; nothing may rely on what that repo has).
- Assume `SKIP_ARMBIAN_REPO=yes` becomes the only option: new hooks never need apt.armbian.com.
- A repo added during the rootfs build must be in the image too, also when the rootfs comes from cache.
- Hash function bodies only (as `custom_apt_repo` today), plus hooks that set the variables the others use.
- Optional, off by default: strict apt update in the image; apt upgrade in the image.
- Possibly upstream.

## Today (for reference)

- Rootfs version: `AGGREGATED_ROOTFS_HASH` (package lists, incl. `add_packages_to_rootfs`) `-H` (body of
  `custom_apt_repo` hooks + `DEST_LANG`) `-B` (`create-cache.sh` + `rootfs-create.sh`), `-C` configng for desktops;
  cache name `cli|<de>-desktop[-tier]` + `EXTRA_ROOTFS_NAME` (set by hand by extensions) + `-armbianrepo`.
- No hook between the main package install and the tarball; only `custom_apt_repo` (`when=root`) runs in the build.
- The tarball keeps `/etc/apt/sources.list.d` and the keyrings. `image-early` rewrites only `debian.sources` /
  `armbian.sources` and calls `custom_apt_repo` again. The image's only `apt-get update` is late, errors not fatal.
- Images never `apt upgrade`: they ship the cached rootfs (up to a month old: `YYYYMM` in the version).

## Proposal

### Hooks

| Hook | When | Chroot | Runs on cache hit | Purpose |
|---|---|---|---|---|
| `rootfs_declare` | config time, while computing the rootfs version (also `CONFIG_DEFS_ONLY`, json-info) | no | yes | the common variable-setting hook: sets the variables the other hooks use |
| `rootfs_apt_sources` | after `add_apt_sources`, before the build's `apt update`; again at `image-early` after the cache is extracted | yes | yes (image run) | write the extension's `.sources` + keyring |
| `rootfs_pre_install` | before the main package install | yes | no | debconf preseed, diverts, files packages need at install time |
| `rootfs_customize` | after the main install (and after configng's desktop install), before `apt clean` and the tarball | yes | no | anything: packages from the extension's repos, files, units, users' skel, debconf |

Contract, by hook:

- `rootfs_declare`: no side effects. Only `declare -g` of variables and `add_packages_to_rootfs` / `remove_packages`.
  No network, no chroot, no files written. It runs on every build, cache hit or not.
- The other three read only what `rootfs_declare` set (plus core variables already in the version: `RELEASE`, `ARCH`,
  ...). Logic that affects the rootfs lives in their bodies. Functions they call are hashed only when declared with
  `rootfs_hash_functions` (below).
- `rootfs_apt_sources` is idempotent and writes the whole state: it runs twice per cached image (rootfs build once,
  every image). `ROOTFS_HOOK_PHASE=rootfs|image` says which; most implementations ignore it. The image run keeps a cached
  rootfs and a fresh one identical, and checks that the repo still works (with the strict update below).
- Files: deb822 `/etc/apt/sources.list.d/<name>.sources` (key inline in `Signed-By`, or `/usr/share/keyrings/<name>.gpg`).
  They stay in the image; nothing in core removes them. `image-late` does not touch them.
- The Armbian repo may or may not be enabled during these hooks (`SKIP_ARMBIAN_REPO`, configng desktops): never needed.
- The local apt cache is mounted during the chroot hooks, as in `customize_image`.

### Hashing

- User, 2026-12-18: hash the hooks, no `kernel_config_modifying_hashes`-style recording by extensions.
- New version segment `-R<hash>`: sha256 of the bodies of all `rootfs_declare`, `rootfs_apt_sources`,
  `rootfs_pre_install`, `rootfs_customize` implementations (as `dump_extension_method_sources_functions` does for
  `custom_apt_repo`).
- Only present when at least one of those hooks is implemented: every existing rootfs keeps its version (no global
  rebuild upstream). Also in `artifact_input_variables` (config dump shows it).
- Values from outside the bodies (a `${X:-default}` set on the cmdline or in userpatches): decided (user, 2026-12-18),
  automatic. The core diffs `declare -p` before/after calling `rootfs_declare` (all implementations, in order) and
  hashes every variable it created or changed (scalars, arrays, assoc; sorted `declare -p` lines). No extension calls.
  Variables the core itself changes while calling hooks (bookkeeping) are excluded by name.
- Prefer heredocs to files (user, 2026-12-18): data inline in hook bodies (package lists, deb822 stanzas, armored
  keys, config snippets) is hashed for free. Files only where a heredoc makes no sense (binary, big).
- Helpers, called in `rootfs_declare`; each one only stores into core globals, so the `declare -p` diff hashes what
  they store, no separate mechanism:
  - `rootfs_hash_files <path...>`: stores sha256 + path relative to `SRC` (a directory = its files, sorted). A missing
    file is an error.
  - `rootfs_hash_functions <fn...>`: stores `declare -f` of functions the hooks call (extension helpers).
    Undefined function = error.

### Repo helper (decided, user 2026-12-18)

User, 2026-12-18: a helper, but no long positional lists. Proposal: the stanza is deb822 itself (apt's own format, no
parameters to invent), the key is a second helper with two forms. Both called in `rootfs_declare`; they store into
core assoc arrays (hashed by the diff); a core `rootfs_apt_sources` implementation writes the files in both phases.

```bash
# extensions/desktop-chrome-chromium.sh (browser = its own extension, user 2026-12-18)
function rootfs_declare__desktop_chrome_chromium() {
	declare -g DESKTOP_BROWSER="${DESKTOP_BROWSER:-chromium}" # chromium | google-chrome
	if [[ "${DESKTOP_BROWSER}" == "chromium" ]]; then
		add_packages_to_rootfs chromium
		return 0
	fi
	rootfs_apt_source google-chrome <<- SOURCES   # unquoted: ${ARCH} etc. expand; Signed-By added by core
		Types: deb
		URIs: https://dl.google.com/linux/chrome/deb/
		Suites: stable
		Components: main
		Architectures: ${ARCH}
	SOURCES

	# key, form 1: armored key inline (hashed as part of this body), goes into Signed-By inline
	rootfs_apt_key google-chrome <<- 'KEY'
		-----BEGIN PGP PUBLIC KEY BLOCK-----
		...
	KEY
	# key, form 2: downloaded in the chroot phase, checked against the fingerprint(s); one-shot env vars
	# APT_KEY_URL=https://dl.google.com/linux/linux_signing_key.pub APT_KEY_FINGERPRINT=EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796 \
	#	rootfs_apt_key google-chrome

	add_packages_to_rootfs_from_source google-chrome google-chrome-stable # installed after the source exists (rootfs_customize stage)
}
```

- `rootfs_apt_source <name>` reads the stanza from stdin; `Signed-By` is added by the core from `rootfs_apt_key <name>`
  (inline armored key: apt >= 2.3.10, so trixie/forky/bookworm/jammy+). A stanza with its own `Signed-By` is kept as is.
- Packages from such a source can't go into `AGGREGATED_PACKAGES_ROOTFS` (installed before the hook writes the source).
  So a second list, eg. `add_packages_to_rootfs_from_source <name> <pkg...>`, installed by the core right after the
  main install, in the `rootfs_customize` stage; hashed by the diff like the rest.
- Alternative considered: one-shot env vars for everything (`APT_URIS=… APT_SUITES=… rootfs_apt_source name`). Kept only
  for the key download (two values), since deb822 already names every field.
- Hand-written `rootfs_apt_sources` hooks keep working for odd cases.
- Chrome caveat for later: its package adds its own `/etc/apt/sources.list.d/google-chrome.list` (cron/postinst)
  unless told not to; two entries with different `Signed-By` break apt. The extension has to handle that.

### Live install: the same code turns a CLI install into a desktop (user, 2026-12-18: "very much worth designing for")

Armbian users usually start from a CLI image and add a desktop later. Today that is configng's job. Goal: one source of
truth, run at build time in the chroot and later on a running system, with the same result.

- **Target functions.** The work that changes the system is written as functions that run *inside* the target: plain
  paths (`/etc/...`), plain `apt-get`, `systemctl enable`. No `${SDCARD}`, no `chroot_sdcard`, no core helpers. They read
  only variables set in `rootfs_declare` (package arrays, choices) and `ROOTFS_HOOK_PHASE` (`rootfs|image|live`).
- **Core runner.** `rootfs_run_in_target <fn...>` (called from the chroot hooks) builds one script: `declare -p` of the
  variables `rootfs_declare` set (the same set the auto-hash already collects) + `declare -f` of the functions + the
  calls, and runs it with `chroot_sdcard`. The functions are declared with `rootfs_hash_functions`, so they're hashed.
- **Shipping for live** (user, 2026-12-18: keep it simple): the build also writes the generated script to
  `output/` (eg. `output/desktop/<extension>-<release>-<arch>.sh`, self-contained). The user copies it to a CLI install
  and runs it as root. No package, no artifact type, no removal for now. Packaging can come later.
- **Package lists.** The desktop's package arrays are declared in `rootfs_declare`. At build time they also go into
  `add_packages_to_rootfs` (one apt run, cached); live, the target function installs the same arrays.
- **Repos.** The core's writer for `rootfs_apt_source` / `rootfs_apt_key` is itself a target function, so a live
  install writes the same `.sources` files (and downloads/checks keys the same way).
- **Phase differences** stay small and explicit (`ROOTFS_HOOK_PHASE == live`): start the display manager at the end,
  `apt-get update` first, maybe ask before replacing a running getty/console setup. Build phases never start services.

### Image side (optional, off by default)

- `IMAGE_APT_UPDATE_STRICT=yes` (name OK'd): right after `image-early` sources (core + `rootfs_apt_sources`), one
  `apt-get update -o APT::Update::Error-Mode=any`: a dead or unsigned repo fails the build. Settable from cmdline or
  userpatches config, like any variable.
- `IMAGE_APT_UPGRADE=yes` (name OK'd): `apt-get full-upgrade` once in the image, with the same sources, before the
  kernel/BSP/board packages are installed. Implies the strict update (or a normal one). Doesn't change the rootfs version.

### Cache name

- Decided (user, 2026-12-18): automatic, one `-<suffix>` per extension implementing a `rootfs_*` hook, from the function
  name after `__` (eg. `rootfs_declare__desktop_simple_kde` → `-desktop_simple_kde`, deduplicated, sorted), with an
  opt-out; `EXTRA_ROOTFS_NAME` by hand keeps working (appended as today).
- Opt-out (OK'd): `ROOTFS_AUTO_NAME=no` (global, eg. userpatches) and per extension
  `ROOTFS_AUTO_NAME_SKIP+=(desktop_simple_kde)` set in its `rootfs_declare`; then it can set `EXTRA_ROOTFS_NAME`.

### desktop-simple-kde on top (sketch)

- `rootfs_declare`: package lists (common + small trixie/forky deltas). No browser: that's its own extension
  `desktop-chrome-chromium` (one extension, choice variable). All desktop extensions share the `desktop-` prefix
  (user, 2026-12-18).
- `rootfs_pre_install`: debconf for the display manager. `rootfs_customize`: login manager, Wayland session, defaults.
- No `BUILD_DESKTOP`: it's a CLI build plus the extension, so configng never runs.

## Decided so far (user, 2026-12-18)

- Hook names as in the table, incl. `rootfs_pre_install`. Image option names; `full-upgrade`, early.
- Hash hook bodies + auto `declare -p` diff of `rootfs_declare`; files and functions via helpers; heredocs over files.
- Cache name automatic with opt-out; `EXTRA_ROOTFS_NAME` keeps working.

- Repo helper: deb822 heredoc `rootfs_apt_source` + `rootfs_apt_key` (inline or URL+fingerprint env vars);
  `add_packages_to_rootfs_from_source`. Opt-out `ROOTFS_AUTO_NAME=no` / `ROOTFS_AUTO_NAME_SKIP`.
- Extensions: `desktop-simple-kde`, `desktop-chrome-chromium` (prefix `desktop-` for all desktop ones).

## Open questions

- None for the core design (2026-12-18). Desktop questions: [kernel/apple-t2-x86/desktop.md](kernel/apple-t2-x86/desktop.md).
- Implementation plan and progress: [armbian-rootfs-desktop-implementation.md](armbian-rootfs-desktop-implementation.md).
