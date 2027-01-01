---
id: RK15
title: "Vendor 6.1: reComputer RK3576 Dev Kit adc keys"
status: wip
next: "user: open the PR to armbian/linux-rockchip"
todo: ready
updated: 2026-11-23
---

# RK15: reComputer RK3576 Dev Kit adc keys, vendor 6.1

- One commit: "arm64: dts: rockchip: recomputer-rk3576-devkit: fix the adc keys".
  - Recovery key press threshold and the maskrom key: DT fixes V1/V2 from the [K11 board tests](rk3576-recomputer-devkit/board-tests.md).
- Board-tested 2026-11-23 on vendor 6.1.172.
- It sits on top of [RK1](rk61-blade3-fusb302-pd-debug.md)'s DEBUG commit, in the worktree `kernel-rk61-fixes`.
  - [RK16](rk3588-emmc-hs400/rk16.md) and [RK18](rk-vendor-arc-not-earc/README.md) are above it on the same branch.
