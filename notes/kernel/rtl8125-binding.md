---
id: K4b
title: "dt-bindings: net: realtek,rtl8125 (split out of K4)"
status: merged
next: drop the Armbian patch once the tree has it
updated: 2026-12-05
---

# K4b: dt-bindings: net: realtek,rtl8125

Split out of [K4](rk3588-rtl8125-dt.md) v5 1/7: Heiko asked for the binding to go through netdev.

## Resume here

- Jakub Kicinski applied v1 to net-next on 2026-11-11:
  [`711c458f6f34`](https://git.kernel.org/netdev/net-next/c/711c458f6f34).
- Expected in mainline in the 7.5 merge window.
- Carries Rob Herring's Reviewed-by from K4 v5. Sashiko v1: no findings.
- Open: the worktree `kernel-rtl8125-binding`, named by the old note and row, doesn't exist (2027-01-01).

## Branch

- `b4/dt-bindings-net-realtek-rtl8125` (1 patch + cover), base net-next/main (`fa5196392691`).
- change-id `20261108-dt-bindings-net-realtek-rtl8125-991226c1733f`, prefix `net-next`, revision 1.
- Sent tag `sent/20261108-dt-bindings-net-realtek-rtl8125-991226c1733f-v1`.

## Armbian

- `kernel/archive/rockchip64-7.4/rk3588-1219-dt-bindings-net-realtek-rtl8125-v1.patch`.
- `rockchip64-7.3` has the binding inside the hand-made 1220.

## Links

- [v1 thread](https://lore.kernel.org/all/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/)
- Patchwork:
  [netdevbpf](https://patchwork.kernel.org/project/netdevbpf/patch/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/),
  [devicetree](https://patchwork.kernel.org/project/devicetree/patch/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/)
- Sashiko:
  [v1](https://sashiko.dev/#/patchset/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66%40pardini.net)
- Local: `/opt/linuxdev/lore/topics/K4b/`; `scripts/20-lore.sh all K4b`.

## Log

### 2026-11-08

- Prepared. New change-id; To/Cc from `b4 prep --auto-to-cc`. `b4 prep --check` 1/1.
  - Heiko, linux-rockchip and linux-arm-kernel come only from the word "Rockchip" in the cover. Kept on purpose.
    - Added below the cut (single patch); it matches the ARM/Rockchip `K:` keyword.
- The cover opens with what the binding is for, and explains the split and the carried-over Reviewed-by.
- The patch, commit message included, stays exactly as Rob reviewed it in v5 (patch-id `98bfb0401721`).
  - Don't reword it, or the carried-over Reviewed-by is no longer valid.
- checkpatch's `spdxcheck.py` needs `python3-ply` and `python3-git`, both installed.
  - b4 caches check results in `~/.cache/b4/<sha>.checks`: delete stale ones after fixing host deps.

### 2026-11-09

- Cover references renumbered into reading order, then v1 sent to net-next.
  - `20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net`
- netdev expects a list reply to findings from sashiko.dev and netdev-ai.bots.linux.dev (after ~24h).
- Afternoon: no list replies, Sashiko "In Review", patchwork `sashiko-nipa` queued, `contest-hw` pending.
  - All other netdev patchwork checks passed. No netdev-ai review on the list yet.
- Heiner is listed as the binding's maintainer without an explicit ack: if Heiner objects, it's a small edit.

### 2026-11-11

- Applied to net-next by Jakub Kicinski (`711c458f6f34`).
