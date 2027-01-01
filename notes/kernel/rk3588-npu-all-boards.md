---
id: K21
title: "rk3588: enable the NPU on all remaining boards"
status: wip
next: rebase and keep only the 11 boards that mainline doesn't enable yet
updated: 2027-01-01
---

# K21: RK3588 NPU on all remaining boards

- Not sent. Follows [K1](rk3588-npu-enablements.md), which merged some of the boards.
- Alternative attempts: `v7.1-rc4-add-rk3588-npu-all`, `v7.1-rc4-add-rk3588-npu-all-sonnet`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: 16 of 18 patches still apply
  - enabled by others since: EVB1, ROCK 5 ITX, ODROID-M2; NanoPi R6 lost always-on (`92507cbe7581c`)
  - left: Cool Pi CM5 and 4B, EVB2, RK3588S EVB1, FET3588-C, Core-3588J, iCore-3588Q, Station M3, ROCK 5A and 5C, Orange Pi CM5
