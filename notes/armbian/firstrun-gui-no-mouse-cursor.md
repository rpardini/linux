# armbian-firstrun-gui: no mouse cursor (diagnosis, 2026-12-23)

Diagnosis only (user): no code changed. Clone: `/opt/linuxdev/armbian-external` (remote `armbian-external-rpardini`).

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
- Slint needs Rust >= 1.88 since 1.14; the package is held at 1.85 (trixie), so no plain upgrade.

## Fix options

- Best: backport #14197 to 1.13.1 as a `debian/*.patch`.
  - Two crates: the KMS backend (already patched there) and `i-slint-core` (the software renderer lives in it in 1.13; needs a hook after the window contents). `debian/rules` and `[patch.crates-io]` need the second crate.
  - The callback already marks the cursor area dirty; check for trails with double buffering and rotation.
  - Every mouse move then redraws a frame: check the lag on slow boards (see the libinput message).
- Later: Slint with the cursor plane, when the Rust floor allows it.

## Text for Igor

> The graphical first-run wizard shows no mouse cursor. The mouse works (hover, clicks), only the pointer is invisible.
> Seen on a Mekotronics R35 (RK3539, vendor 6.1), but it isn't board-specific: the software renderer of Slint's LinuxKMS
> backend 1.13.1 ignores the draw-cursor callback (`_draw_mouse_cursor_callback` in `renderer/sw.rs`).
> Fixed upstream in https://github.com/slint-ui/slint/commit/7577a165d1 (#14197), first in Slint 1.19.0. That needs a newer
> Rust than trixie's 1.85, so it needs a backport to 1.13.1: the KMS backend plus a small hook in i-slint-core.
