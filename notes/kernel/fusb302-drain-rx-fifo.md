---
id: K16
title: "fusb302: drain RX FIFO on TX_SUCCESS/GCRCSENT"
status: wip
next: "user decides: drop it in favour of Alexey Charkov's series, or test and review that one"
todo: decide
updated: 2027-01-01
---

# K16: fusb302 drain RX FIFO

- One patch on v7.3, not sent.
- Alexey Charkov posted the same fix later (see the log).
- Armbian: `rockchip64-7.3/912-*`. 7.4 carries Charkov's v1 instead.
- The DEBUG tracing patch is only on [KA3](armbian-tree-rockchip64-7.3-blade3-fusb302.md).
- U-Boot counterpart: [U2](../u-boot/blade3-fusb302-tcpm.md).

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: our patch still applies, but Alexey Charkov posted the same fix
  - v1, 2026-11-02: https://lore.kernel.org/r/20261102-fusb302-drain-rxfifo-v1-1-bd9b232ab345@flipper.net
  - 2/6 of a larger v2, 2026-11-27: https://lore.kernel.org/r/20261127-fusb302-getsourcecap-v2-0-6770eb1e7945@flipper.net
  - Armbian 7.4 carries Charkov's v1 (`rk35xx-1248-*`) instead of ours; 7.3 still has our 912
