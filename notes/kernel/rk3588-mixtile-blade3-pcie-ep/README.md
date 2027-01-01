---
id: K34
title: PCIe endpoint / vNTB fixes from the Blade 3 board-to-board U.2 link
status: parked
next: restart only if Koichiro Den's eDMA-backed ntb_transport becomes available
updated: 2026-11-30
---

# K34: PCIe endpoint / vNTB on Mixtile Blade 3, board to board (K12 follow-up)

Goal: link two Blade 3 (blade3a + blade3c) over the U.2 breakout boards + SFF-8643 cables, x4 split into 2x x2,
one side in PCIe endpoint mode. First Armbian-only (overlay + kernel config), later maybe an upstream `.dtso`
(K12 v2 or follow-up; **not** in K12 v1). Board note: [Blade 3](../rk3588-mixtile-blade3/README.md).

## Safety

- **The RC CPU must never touch EP BAR2 (read or write) by hand.** Every RC-side probe cost a power-cycle.
  - Never mmap/read EP BARs from the RC with python.
  - The later root cause: 128-bit Device stores into the RC's low 32-bit window abort (SError), not BAR2 itself.
    32/64-bit stores worked. The stricter rule above is kept.
- Never unload the RC's `ntb_netdev`/`ntb_transport` under a live EP netdev on a kernel without Koichiro's
  fixes v4: the EP oopses (tx_timer use-after-free). Reboot both instead.
- Both boards boot a hand-written `/boot/extlinux/extlinux.conf` that pins the kernel version:
  fix it after every `dpkg -i`.

## Resume here

- **Parked 2026-11-29 (user):** 3.5 Gbit/s doesn't beat 2x RTL8125 (5 Gbit/s bonded).
- The user replied to Koichiro Den by hand on 2026-11-30.
  - The old drafts (`drafts/kernel/rk3588-mixtile-blade3-pcie-ep/k34-koichiro-mail-drafts.md`) are superseded and may differ from what was sent.
- Best measured: about 3.5 Gbit/s each way (16 MB MW, WC, 64-bit pref MW, embedded doorbell, A76 IRQs).
  - RC→EP 3.56, EP→RC 3.07, bidir 2.12+2.03, -P4 3.28; ping RTT 0.38–0.60 ms.
- Remote DMA via vNTB v10 and ntb_transport fixes v4 were tested on the pair.
- Open: the worktree `kernel-pcie-ep-ntb`, named by the old row, doesn't exist (2027-01-01).

### Upper limit (per direction; the link is full duplex)

- Gen3 x2: raw 15.75 Gbit/s, about 13 after TLP overhead.
- eDMA measured about 10 (pci-epf-test 1.2–1.3 GB/s, 1 MB, 1 channel, its own timing).
- CPU copy, 1 core, WC: about 3.5, today's single-flow limit. CPU reads across the link: about 0.06 (push only).
- Multi-QP over the 4 A76: about 5–7 aggregate (single flow still 3.5); modest effort; not measured.
- eDMA-backed transport (Den's out-of-tree "direct TX" on v10): about 8–10 single flow; large effort / his.
- Unsplit x4 (EP `pcie3x4_ep` ↔ peer `pcie3x4` RC): about 15–20 with eDMA.
  - Needs a custom U.2-to-U.2 crossover cable (the breakouts force x2+x2).

## Findings to split into b4 branches

- `pci-epf-vntb` `mw_get_align` says 4K; DWC BAR-match needs BAR-size alignment (commit on the K34 branch).
  - Koichiro's v10 06/10 touches the same function: rebase on it.
- `ntb_transport` MW buffer: virt/dma misaligned on over-allocation (commit on the K34 branch).
- `ntb_netdev` tx_timer / link-cleanup UAF: covered by Koichiro's ntb_transport fixes v4 (tested); no own patch.
- arm64 defconfig: `DW_EDMA=m` is unreachable from built-in `PCIE_DW`.
- `ntb_hw_epf` RK3588 BAR map: not needed with vNTB as `1912:0030`; at most a proper Rockchip ID.
  - The embedded doorbell needs DB=BAR4.
- RK3588 low 32-bit PCIe window drops WC/burst writes: vNTB MW BARs should be 64-bit prefetchable.
  - Then WC works (about 700 Mbit/s each way, before the later fixes).
  - Open: no report found that names this limitation. Earlier EP→RC failure (RC `use_wc=0`) not explained.
- `ntb_transport` calls `dma_async_issue_pending()` with nothing queued: WARN on pl330.
- vNTB falls back to doorbell polling silently.

## State left behind (2026-11-30)

- Branch `mainline/pcie-ep-ntb-fixes`: linux-next 20261127 + the 2 commits `0fa6c26dfca78`, `16e8f8f7b5e1b`.
- Test branch `test/vntb-remote-dma-v10-on-7.4`: v7.4-rc4 + v10 + ours + fixes v4.
- Boards: blade3a `root@192.168.66.145` (eMMC, EP: its J2 holds the cable), blade3c `root@192.168.66.123`
  (sata2, RC on J3). Swap the cable to swap roles.
  - Armbian edge 7.4.0-rc4 test kernel (v10, fixes v4, our 2 fixes, `mw_64pref` debug).
  - extlinux labels `u2ep` (default: sata2 + `/boot/overlay-local/mixtile-blade3-u2-pcie-ep.dtbo`) and `plain`.
    - `prompt 0`, no menu (user: never wait in U-Boot). Removing the file falls back to boot.scr.
  - Reboot on panic: `/etc/sysctl.d/90-panic-reboot.conf`, extlinux `panic=5 oops=panic`.
  - `blade3-vntb-net.service` enabled on both (auto roles).
- armbian-build `extensions`: edge config EP/NTB modules, `DW_EDMA=y`, `PCI_ENDPOINT_MSI_DOORBELL=y`,
  overlay `mixtile-blade3-u2-pcie-ep.dtso` (name `u2-pcie-ep`).
  - Userpatches extension `mixtile-blade3-vntb-net` (script + unit; not yet tested in an image build).
  - Kernel userpatches, 4 commits: "vNTB Remote DMA v10", "ntb_transport fixes v4" (`b4 am -s` dumps),
    "vNTB / ntb_transport memory window alignment fixes" (`zzz-local-k34-*`, names kept by the user),
    "DEBUG pci-epf-vntb mw_64pref param".

## Bring-up (fresh boots only; re-binding vNTB on a running EP fails)

- By hand, EP first: `modprobe pci-epf-vntb mw_64pref=1`, then
  `VID=0x1912 DID=0x0030 DB_BAR=4 MW1=0x1000000 sh /root/net-up.sh ep`; RC: `sh /root/net-up.sh rc`.
- IRQs off the A55: EP `dw-edma-core` IRQs (303/304/301/302) → CPU4; RC `0001:11:00.0` MSI-X IRQs → CPU4.
  - `iperf3` pinned to CPU5 (`taskset -c 5`).

## Decisions (user)

- Scope: pci-epf-test, then vNTB networking (no nvmet this round). Config in edge only.
- Overlay name `u2-pcie-ep`. Use extlinux on the boards.

## Files

- [debug.md](debug.md): the 2026-11-29 debug rounds, root cause, results and the upstream (lore) landscape.
- [hardware.md](hardware.md): schematics, breakout wiring, clocks, layouts, overlay sketch, software.
- `drafts/kernel/rk3588-mixtile-blade3-pcie-ep/k34-koichiro-mail-drafts.md`: superseded mail drafts.
- [log.md](log.md): history.
