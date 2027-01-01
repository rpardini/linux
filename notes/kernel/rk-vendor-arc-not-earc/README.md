---
id: RK18
title: HDMI ARC receive on RK3588, vendor 6.1 (legacy ARC, not eARC)
status: sent v1
next: "user: update PR #650 if still needed (it may already have the fixes), then wait for merge"
branch: nyanmisaka-rk-6.1-rkr7.2-fixes
updated: 2026-12-25
---

# RK18: rk-vendor-arc-not-earc

The board is the HDMI source and receives the TV's audio back over legacy ARC. spdifrx offers S24_LE only, the HDPTX sideband
comes up in ARC mode, and the GRF routes ARC to SPDIF_RXn (`rockchip,hdmi-arc`). Example boards: Blade 3 (HDMI0), reComputer RK3588 (HDMI1).

## Resume here

- PR [armbian/linux-rockchip#650](https://github.com/armbian/linux-rockchip/pull/650) (sent 2026-12-16), all 6 commits signed off by the user.
  - EvilOlaf approved 2026-12-25, no comments. CI green, CodeRabbit nothing actionable.
  - Both Copilot findings were fixed and squashed locally on 2026-12-25, not built or tested.
- Next, as recorded 2026-12-25: the user updates the PR.
- Open (seen on GitHub 2027-01-01, not confirmed with the user): the PR looks updated already.
  - Its head `51acbe0efb2cd` has both fixes. The PR is open and unmerged.
  - After that update CodeRabbit raised a debugfs finding; the user replied "Nah, that's just debugfs. Enough."
- Branch `nyanmisaka-rk-6.1-rkr7.2-fixes` (worktree `kernel-rk61-fixes`): the 6 commits at the top, above 4 other local ones.
  - PR branch: `pr/61-rkr72-rk3588-HDMI-ARC-receive-legacy-ARC--some-boards-and-debugfs`.
  - No `topics.tsv` row: the branch is shared (RK1, RK15, RK16 sit below).
  - Recorded base: upstream `rk-6.1-rkr7.2` at "media: v4l2-async: fix type confusion in clr_unready_dev" (rebase of 2026-12-25).
  - Open: on 2027-01-01 the branch sits on a newer base, "arm64: dts: rockchip: fix Orange Pi CM4 suspend and cursor plane".
- Later, maybe: rockchip-linux/kernel (user's call).
- Board-tested 2026-12-16: Blade 3 + TCL TV, reComputer RK3588 HDMI1.

## What the series does

- Commits: spdifrx S24_LE, PHY sideband ARC, glue GRF route, Blade 3 DT, reComputer DT, PHY DEBUG debugfs.
- Opt-in per board in DT: `rockchip,hdmi-arc` on `hdmiN` and `hdptxphyN`, `spdif_rxN`, and a `simple-audio-card` with its own dummy codec.
- The board must AC-couple HDMI pins 14 and 19 to the HDPTX sideband.
- The eARC controller stays idle. The kernel does no CEC: audio flows only after userspace does the ARC handshake.
- Off switch: `/sys/module/rockchipdrm/parameters/hdmi_arc`, applied at the next HDMI enable.
- debugfs `/sys/kernel/debug/dri/0/hdmiN/phy` accepts `arc` and `sboff`.
- ALSA card `rockchip-hdmiN-arc` (id `rockchiphdmiNar`), capture only, S24_LE, 2 ch.
- ARC dies when the HDMI PHY powers off, so Kodi's display sleep / DPMS must be off.

## Decisions (user)

- Vendor 6.1 kernel only for now (2026-12-16). Use the `kernel-rk61-fixes` worktree, not a new one.
- reComputer RK3588: HDMI1 ARC only, no HDMI0.
- Stereo LPCM is enough: no Dolby/DTS, no IEC61937.
- eARC was tried and does not work; it is parked for good. Say so plainly ("Rockchip's half-done stuff").
- PR #650 review round 1: no testing (not even a build), no replies to the Copilot threads, the user updates the PR.

## Boards and safety

- Never `devmem` the HDMI/eARC blocks: two SError panics on 2026-12-16. Use the debugfs files.
  - busybox `devmem` parses addresses as hex: always pass `0x...`.
- reComputer RK3588 (`root@192.168.66.178`): production k8s node. Ask the user before every write or test on it.
  - An earlier note of 2026-12-16 said "never touch it"; later the same day the user allowed tests, each with their OK.
  - The rk3588ng cluster is production: even read-only cluster access needs the user's approval per action.
  - HDMI0 DDC is dead on this unit (no EDID). HDMI1 works.
- blade3a (`root@192.168.66.145`, HDMI0 eARC-wired, TV with ARC and eARC): was the main target.
  - Off-limits for the CEC daemon work since 2026-12-16 (user); it also moved to TV HDMI2.
  - Open: older notes and memory say vendor and mainline kernels can be switched freely on it. Ask before touching it.
- blade3c (`root@192.168.66.123`) is a second Blade 3.
- NanoPC-T6 LTS: wired, but the user's unit is production. Never test on it.
- reComputer RK3576 devkit: the user's own, ARC block on the schematic; it is topic K11.
- With the daemon running, never run `cec-follower` and never broadcast System Audio Mode by hand (endless TV on/off loop).

## Userspace: the `kodi-cec-arc-pulse` daemon

- Spec and state: [`kodi-cec-arc-pulse.md`](../../media/kodi-cec-arc-pulse.md). Code: `kodi-rockchip-deb/kodi-cec-arc-pulse/`.
- Open: the top of that note still says "no code exists yet", while later bullets record phases 1-4 done and a fix.
- The standby-wake fix (kodi-rockchip-deb `35f77cf`, image `trixie-20261216-1607`) was not yet verified on the board.

## Files

- [`log.md`](log.md): history, superseded plans, backup branches.
- [`pr-description.md`](pr-description.md): text written for #650.
- [`bring-up.md`](bring-up.md): board sessions, eARC attempt, TV CEC behaviour, product design (2026-12-16).
- [`research.md`](research.md): TRM registers, schematics per board, vendor and mainline state, lore links (2026-12-15).
- Related: [`rk3588-mixtile-blade3/`](../rk3588-mixtile-blade3/README.md) (K12), worktree `kernel-rk3588-mixtile-blade3`.
- Schematics: `dumps/<board>/schematics/`; Blade 3 is `dumps/mixtile-blade3/Schematic_Blade_3_v1.2.0.pdf`.
