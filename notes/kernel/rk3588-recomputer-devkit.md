---
id: K10
title: Seeed reComputer RK3588 Dev Kit (binding + board DT)
status: wip
next: make a b4 prep branch
updated: 2026-12-15
---

# K10: Seeed reComputer RK3588 Dev Kit

## Resume here

- Binding plus 15 DT patches, not sent.
- The branch also has K11 and PWMv4/counter build fixups underneath.
- Goes in after [K11](rk3576-recomputer-devkit/README.md), the RK3576 Dev Kit (merged).
- HDMI-In audio: the Armbian 7.4 DT enables `&hdmi_receiver_sound` and `&i2s7_8ch`, untested (2026-12-15).
  - Upstream only after Igor's hdmirx DT 3/4 lands: [K30 HDMI-In audio](rk3588-meko-r58x-pro/hdmirx-audio.md).
- Before sending: check `&sdmmc` against the [cd-gpios rules](rockchip-sdmmc-cd-gpios.md).

## Board safety

- The user's unit (`root@192.168.66.178`) is a production k8s node. Ask before every write or test.
  - Details: [RK18](rk-vendor-arc-not-earc/README.md).

## Links

- Alternative attempts: `v7.2-rc2-add-recomputer-rk3588-devkit-claude`, `v7.2-rc2-add-recomputer-rk3588-devkit-copilot-FAIL`
