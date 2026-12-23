# armbian-firstrun-gui: mouse cursor, geolocation, Enter key

## Resume here (2026-12-23)

- `/opt/linuxdev/armbian-external` (remote `armbian-external-rpardini`), branch `firstrun-gui-slint-1.19`, 3 signed-off commits:
  Slint 1.19; no location lookup with `SET_LANG_BASED_ON_LOCATION=n`; Enter goes to the next account field.
- armbian-build `extensions`, 2 commits: "armbian-firstlogin: no location lookup ...", "armbian-firstrun-gui: FIRSTRUN_GEOLOCATION=no ...".
  `FIRSTRUN_GEOLOCATION=no` needs a package with the external change in the Armbian repository; 0.1.38 ignores it.
- Tested: arm64 packages of the Slint commit for trixie, forky, noble, resolute; all three commits on trixie; 82/82 tests.
  R35: cursor and Enter key OK (user, dry run).
- Not tested: `FIRSTRUN_GEOLOCATION=no` in an image, text wizard with ratatui 0.30, rotated touch, amd64/riscv64.
- PR: [armbian/external#334](https://github.com/armbian/external/pull/334), opened 2026-12-23; text: [firstrun-gui-pr-description.md](firstrun-gui-pr-description.md). Follow CI (riscv64) and review. CodeRabbit round 1 fixed 2026-12-23 (rust-1.97 path, README); amd64 + arm64 CI was green before that push.
- No version bump or changelog entry: Igor does those in a release commit. Stable needs a newer version.
- Slint 1.19 turns the console keyboard off (K_OFF) and the wizard's `process::exit` skips the restore. Measured on the R35:
  still off after a stop, back on when getty starts. So OK in the service flow.
- `build/armbian-desktopswitch-gui` still uses Slint 1.13 (winit backend, not affected).

# Diagnosis

## Cause

- Slint bug, not the R35 or the vendor kernel. Every board that runs the graphical wizard on KMS should be affected.
- The wizard uses Slint 1.13.1, LinuxKMS backend, software renderer only (`renderer-software` in `Cargo.toml`).
- `renderer/sw.rs` in `i-slint-backend-linuxkms` 1.13.1 gets `_draw_mouse_cursor_callback` and never calls it. The Skia and FemtoVG renderers do.
- Input is separate (libinput, `calloop_backend/input.rs`), so hover and clicks work with an invisible pointer.

## Seen on the R35 (6.1.172-vendor-rk35xx, image 26.12.22-2245, package 0.1.38+armbian1.4~trixie)

- Journal of the first boot: `Using Software renderer`, `Rendering at 1920x1080`; binary has i-slint-core 1.13.1.
- Mouse is there (USB dongle, `mouse0 event5`); hover and clicks work (user).
- Also logged: libinput "event processing lagging behind by 28-53ms, your system is too slow".
- Not tested: a build with the fix.

## Upstream

- Fixed by [slint 7577a165d1 (#14197)](https://github.com/slint-ui/slint/commit/7577a165d1), 2026-10-18, first released in 1.19.0.
- [2b0195289c](https://github.com/slint-ui/slint/commit/2b0195289c), 2026-12-08, not in 1.19.1: uses the hardware cursor plane with software rendering too.
- Slint 1.19 needs Rust 1.95 (1.13.1: 1.85). Every release of the package has that, see below.

## Fix options

Software renderer stays (user, 2026-12-23).

### Best: Slint 1.19 with a newer Rust (explored 2026-12-23)

| Release | Rust >= 1.95 |
|---|---|
| trixie | `rustc-web`/`cargo-web` 1.96.0, in trixie main (arm64, amd64, riscv64) |
| noble, resolute | `rustc-1.97`/`cargo-1.97`, -updates/universe |
| forky, sid | `rustc` 1.99.1 |

- Same pattern as `build/whisrs` and `build/nala`: alternatives in Build-Depends, newest `/usr/lib/rust-1.*/bin` first in PATH.
- trixie-backports has 1.99.1 (riscv64 1.98.1), but the build container doesn't enable it. Not needed. Nor is rustup.
- Trial on a scratch copy, debian:trixie arm64 + rustc-web: release build OK, 81/81 tests pass, no source change.
  `Cargo.toml` only: slint and slint-build ~1.19, ratatui 0.29 -> 0.30 (unicode-width conflict), rust-version 1.95.
- `slint-linuxkms-row-pitch.patch`: drop, it's in 1.19.
- `slint-linuxkms-rotate-input.patch`: still needed, doesn't apply, port it (touch code changed).
- Slint 1.19 has its own signal handlers on the console, but leaves an existing one alone: the wizard's SIGTERM handler
  keeps protecting a running copy (from the source).
- Also needs `libfontconfig-dev` at build time.
- Not tested: the UI on a screen, the cursor, mouse lag, the text wizard with ratatui 0.30, the other releases.

### Fallback: backport #14197 to 1.13.1

- Two crates to patch: the KMS backend (already patched there) and `i-slint-core` (has the software renderer in 1.13).

## Text for Igor

> The graphical first-run wizard shows no mouse cursor. The mouse works (hover, clicks), only the pointer is invisible.
> Seen on a Mekotronics R35 (RK3539, vendor 6.1), but it isn't board-specific: the software renderer of Slint's LinuxKMS
> backend 1.13.1 ignores the draw-cursor callback (`_draw_mouse_cursor_callback` in `renderer/sw.rs`).
> Fixed upstream in https://github.com/slint-ui/slint/commit/7577a165d1 (#14197), first in Slint 1.19.0. That needs Rust 1.95:
> trixie has it as rustc-web 1.96, noble and resolute as rustc-1.97 (same pattern as whisrs and nala). A trial build with
> Slint 1.19.1 and ratatui 0.30 works on trixie. The row-pitch patch can go; the rotate-input patch needs a port.
