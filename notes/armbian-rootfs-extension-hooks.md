# armbian-build: rootfs extension hooks (design draft, 2026-12-18)

For KA7's `desktop-simple-kde` ([kernel/apple-t2-desktop.md](kernel/apple-t2-desktop.md)), but generic and meant for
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

### Hooks (names are placeholders)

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
  ...). Logic that affects the rootfs lives in their bodies. Bodies of helper functions they call are not hashed: the
  contract says so, and the docs say to move such logic into the hook bodies or into data declared in `rootfs_declare`.
- `rootfs_apt_sources` is idempotent and writes the whole state: it runs twice per cached image (rootfs build once,
  every image). `ROOTFS_HOOK_PHASE=rootfs|image` says which; most implementations ignore it. The image run keeps a cached
  rootfs and a fresh one identical, and checks that the repo still works (with the strict update below).
- Files: deb822 `/etc/apt/sources.list.d/<name>.sources` + `/usr/share/keyrings/<name>.gpg` (Signed-By). They stay in
  the image; nothing in core removes them. `image-late` does not touch them.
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
- File contents: decided (user, 2026-12-18), declared via a helper called in `rootfs_declare`, eg.
  `rootfs_hash_files <path...>` (sha256 of each file's content, plus its path relative to the extension/`SRC`; a
  directory = all files in it, sorted). A declared file that's missing is an error. Typical: key files, package-list
  files, config files copied into the rootfs.

### Repo helper (optional; shape to be decided)

- `rootfs_add_apt_source name=… uris=… suites=… components=… [architectures=…] key-file=<path> | key-url=<url>
  key-fingerprint=<fpr>`, called in `rootfs_declare` (its args are in that body, so hashed) and a core
  `rootfs_apt_sources` implementation writes the files in both phases. The key URL is downloaded in the
  chroot phase only, checked against the fingerprint.
- Hand-written `rootfs_apt_sources` hooks keep working for odd cases.

### Image side (optional, off by default)

- `IMAGE_APT_UPDATE_STRICT=yes` (name TBD): right after `image-early` sources (core + `rootfs_apt_sources`), one
  `apt-get update -o APT::Update::Error-Mode=any`: a dead or unsigned repo fails the build. Settable from cmdline or
  userpatches config, like any variable.
- `IMAGE_APT_UPGRADE=yes` (name TBD): `apt-get full-upgrade` once in the image, with the same sources, before the
  kernel/BSP/board packages are installed. Implies the strict update (or a normal one). Doesn't change the rootfs version.

### Cache name

- Options: (a) automatic: one `-<suffix>` per extension implementing a `rootfs_*` hook, taken from the function name
  after `__` (eg. `rootfs_declare__desktop_simple_kde`), sorted; (b) a helper `rootfs_cache_name_suffix <x>` in
  `rootfs_declare`; (c) `EXTRA_ROOTFS_NAME` by hand, as today. Not decided.

### desktop-simple-kde on top (sketch)

- `rootfs_declare`: package lists (common + small trixie/forky deltas), browser choice variable,
  Chrome repo through the helper when chosen.
- `rootfs_pre_install`: debconf for the display manager. `rootfs_customize`: login manager, Wayland session, defaults.
- No `BUILD_DESKTOP`: it's a CLI build plus the extension, so configng never runs.

## Open questions

1. Hook names; a fourth hook (`rootfs_pre_install`) yes/no.
2. Hook bodies only vs. warning when a hook calls a function defined by an extension (not hashed).
3. Placement and names of the image options; `full-upgrade` vs `upgrade`.
4. Repo helper shape (declarative call vs. plain hook); keys: file and/or URL+fingerprint.
5. Cache name: (a), (b) or (c).
