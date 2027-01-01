# K12 follow-up: Mixtile Blade 3 U.2 PCIe endpoint (board to board)

Goal: link two Blade 3 (blade3a + blade3c) over the U.2 breakout boards + SFF-8643 cables, x4 split into 2x x2, one side in PCIe endpoint mode. First Armbian-only (overlay + kernel config), later possibly an upstream `.dtso` (K12 v2 or follow-up; **not** in K12 v1). Main board note: [`rk3588-mixtile-blade3/`](rk3588-mixtile-blade3/README.md).

## Resume here

- **PARKED 2026-11-29 (user):** 3.5 Gbit/s doesn't beat 2x RTL8125 (5 Gbit/s bonded). Restart only if Koichiro's eDMA-backed ntb_transport becomes available (the user replied to Koichiro by hand on 2026-11-30; the old drafts are in [`k34-koichiro-mail-drafts.md`](k34-koichiro-mail-drafts.md)).
- **Upper-limit estimate (per direction, link is full duplex):** Gen3 x2 raw 15.75 Gbit/s, ~13 after TLP overhead; eDMA measured ~10 (pci-epf-test 1.2–1.3 GB/s, 1 MB, 1 channel); CPU copy (1 core, WC) ~3.5 = today's single-flow limit; CPU reads across the link ~0.06 (push-only designs).
  - Today: ntb_transport, 1 QP, CPU copy: 3.0–3.5 Gbit/s.
  - Multi-QP over the 4 A76: ~5–7 Gbit/s aggregate (single flow still ~3.5); modest effort; ~ties bonded 2.5G.
  - eDMA-backed transport (Den's out-of-tree "direct TX" on top of v10): ~8–10 Gbit/s single flow; large effort / depends on him.
  - Unsplit x4 (EP pcie3x4_ep x4 ↔ peer pcie3x4 RC x4): ~15–20 Gbit/s with eDMA; needs a custom U.2-to-U.2 crossover cable (breakouts force x2+x2).
  - Caveats: eDMA figure from pci-epf-test's own timing; multi-QP scaling not measured.
- State left behind: boards on the test kernel (local userpatches: v10, fixes v4, our 2 fixes, mw_64pref debug), extlinux `u2ep` + panic auto-reboot, `blade3-vntb-net.service` enabled on both (auto roles). armbian-build `extensions` commits: edge config EP/NTB modules + DW_EDMA=y, `u2-pcie-ep` overlay, PCI_ENDPOINT_MSI_DOORBELL=y, userpatches extension `mixtile-blade3-vntb-net`, and (2026-11-30) the kernel userpatches as 4 commits: "vNTB Remote DMA v10", "ntb_transport fixes v4" (both regenerated as `b4 am -s` dumps; same code as tested), "vNTB / ntb_transport memory window alignment fixes" (the `zzz-local-k34-*` files; the user kept those names), "DEBUG pci-epf-vntb mw_64pref param".

- 2026-11-29 (session 2): boards wired (one cable, A↔B). blade3a = root@192.168.66.145 (eMMC), blade3c = root@192.168.66.123 (sata2); both Armbian edge 7.4.0-rc4, same freedom (debs, reboots).
- **Both boot via hand-written `/boot/extlinux/extlinux.conf`** (user: use extlinux; boot.scr is the fallback if the file is removed). Labels `u2ep` (default: sata2 + `/boot/overlay-local/mixtile-blade3-u2-pcie-ep.dtbo`) and `plain`. Kernel version is pinned: fix it after every `dpkg -i`.
- User decisions: scope = pci-epf-test, then vNTB networking (no nvmet this round); config in **edge only**; overlay name `u2-pcie-ep`.
- armbian-build `extensions`: `overlay/mixtile-blade3-u2-pcie-ep.dtso` (+ Makefile), edge config `PCI_EPF_TEST PCI_EPF_VNTB PCI_ENDPOINT_TEST NTB NTB_EPF NTB_PERF NTB_TOOL NTB_TRANSPORT NTB_NETDEV` =m. Kernel build in tmux window `mixtile-blade3-edge`.
- DT verified on the old kernel with the overlay: `a40000000.pcie-ep` EPC present, `pcie3x2` (bus 0001:10) probes, "Device not found" (no EPF yet). dt-check-style strict: only the Rockchip pinctrl-names/status-blank-line practice.
- **Results 2026-11-29 evening:**
  - Cable A↔B: **blade3a = EP** (its J2 holds the cable), blade3c = RC (J3). Swap the cable to swap roles.
  - Link **Gen3 x2** (8 GT/s) under SRNS, no max-link-speed fallback needed.
  - pci-epf-test + kselftest (static binary built from the K12 worktree): BARs (BAR4 reserved), MSI, MSI-X, memcpy R/W/copy OK. DMA R/W OK **only with `CONFIG_DW_EDMA=y`** (=m is unreachable from built-in PCIE_DW → epf-test fell back to pl330 and failed); now edge config. eDMA ~1.2-1.3 GB/s, CPU MMIO read 7 MB/s. Expected fails: DMA COPY (eDMA has no memcpy), LEGACY_IRQ (no INTx raise), DOORBELL (no ITS doorbell in 7.4).
  - **vNTB:** `ntb_hw_epf` has no RK3588 map; the existing ones use BAR4 (reserved on RK3588). Local **hack** userpatch `userpatches/kernel/archive/rockchip64-7.4/zzz-local-hack-ntb-hw-epf-rk3588-map-on-mx8-id.patch` points 1957:0809 at map CONFIG/SPAD=0 DB=1 MW1=2 MW2=3 MW3=5 (user: quick hack first, Armbian patch then upstream later; real ID TBD).
  - 4 MB MW fails on the EP: `vntb_epf_mw_get_align()` hardcodes addr_align SZ_4K, but DWC BAR-match iATU needs addr aligned to size (CMA gives ≤1 MB) → "Failed to program IB window". Upstream bug candidate. 1 MB MW (`MW1=0x100000`, script default) gets QP Link Up.
  - Re-binding vNTB on a running EP fails ("Doorbell BAR set failed"): reboot the EP between runs.
  - systemd-networkd (netplan catch-all) strips manual IPs on eth0: use runtime `/run/systemd/network/05-ntb-netdev.network` (Driver=ntb_netdev, static 10.99.0.1 EP / .2 RC).
  - **Open: EP→RC works, RC→EP doesn't** (RC tx 10, EP rx 0, EP rx handler runs = doorbell BAR1 OK). A CPU *read* of BAR2 from the RC (`resource2` mmap) → **SError panic on blade3c** (abort from the link). **Never mmap/read EP BARs from the RC with python again.** EP side looked sane: BAR0/1/2 regs f1300000/f1400000/f1500000, MEM+BME on, REBAR all 1 MB, IB2 BAR-match enabled → 0xd9100000 (CMA RAM). Suspects: vNTB in-place set_bar update path (`dw_pcie_ep_set_bar` dynamic change: struct updated in place, size check moot), or the target isn't the transport buffer. Next: compare IB target before/after link-up, log addr/size in vntb_epf_mw_set_trans, try ntb_tool/ntb_perf.
- **Debug round 2 (kprobes via tracefs, `scratchpad ep-kprobes.sh`-style, no rebuild):** vNTB binds BAR2 with phys=0 placeholder, then on link-up `vntb_epf_mw_set_trans(idx 0, 0xd9100000, 1 MB)` → `dw_pcie_ep_set_bar` dynamic path → IB2 BAR-match → 0xd9100000, ret 0. RC: BAR2 f1500000 in bridge window f1300000-f17fffff, EP BAR2 reg f1500000, no AER/DevSta errors. So the EP config looks right, yet RC→EP data doesn't land. Still open.
  - `/dev/mem` reads of RAM on the EP are blocked (STRICT_DEVMEM); only MMIO (DBI, iATU at 0xa40300000) works. Next tool: **ntb_tool** (EP `peer0/mw_trans0` + read `peer0/mw0`; RC only *writes* `peer_mw0`, never reads).
  - **2nd panic (blade3a EP, 2026-11-29):** `rmmod ntb_netdev ntb_transport` on the RC first → EP "qp 0: Link Cleanup" → `ntb_transport_link_cleanup()` frees MWs (`ntb_free_mw`) but `ntb_netdev_tx_timer` keeps running and `ntb_transport_tx_free_entry()` derefs `qp->remote_rx_info` (in the freed rx MW) → paging fault in softirq. **Generic upstream UAF** (not RK-specific), unfixed in linux-next; candidate report/patch (stop tx_timer on link down, or guard tx_free_entry). Teardown rule: never unload the RC transport under a live EP netdev; reboot both instead.
- **Debug round 3 (ntb_tool, 2026-11-29):** EP ntb_tool MW0 = DMA 0xd9100000 (1 MB, align 4K), IB2 → there, buffer pre-filled "EPEP…". RC `ntb_hw_epf` has no `peer_mw_set_trans` (ntb_tool can't map the peer MW on the host). A **write-only** python mmap of RC `resource2` → **3rd panic, SError on blade3c** (code be000411); the EP buffer stayed "EPEP…". IB0/1/2 regs identical in form (ctrl2 c00802xx, limit 0000fff0, target), BAR regs match the RC's. BAR0/BAR1 work from the RC (ctrl reads, doorbells); only BAR2 (the one retargeted after enumeration) fails. Odd: ntb_transport's WC writes to BAR2 didn't SError (they just vanished), python's Device-nGnRnE writes did.
  - **Rule: the RC CPU must never touch EP BAR2 (read or write) by hand.** Every RC-side probe so far cost a power-cycle.
  - Ideas for next time (crash-safe first): debug kernel with prints in the `dw_pcie_ep_set_bar` dynamic path + Rockchip EP link-down/hot-reset handler (check the EP doesn't see a link-down/hot-reset and re-init BARs); EP-side LTSSM/link state check after the RC write; try `mw1_bar=3` or `5`; test pci-epf-test with a dynamic BAR-match retarget; compare with Rock 5B vNTB reports on lore.
- **ROOT CAUSE FOUND (2026-11-29, round 4): write-combining.** On RK3588, CPU writes to the PCIe outbound window through an `ioremap_wc` (Normal-NC) mapping are **silently dropped**; 128-bit Device-memory stores (memcpy / python slice assignment on `resourceN`) **abort → SError panic**. 32/64-bit stores work (`bar-store32.py`/`bar-store64.py`, BAR0 and BAR2, landed in the EP's ntb_tool MW0). All three of my manual "BAR2 panics" were 128-bit stores, not BAR2 itself; the EP's BAR2 retarget was fine all along.
  - ntb_transport maps the peer MW with `ioremap_wc` → RC→EP data vanished (and EP→RC bulk too: the EP's outbound vNTB window is WC as well; small pings got through).
  - Local debug userpatch `zzz-local-debug-ntb-transport-use-wc-param.patch` adds `ntb_transport use_wc=` (default Y). **With `use_wc=0` on both sides vNTB works**: ping OK (RTT 5–23 ms, EP doorbell polling), iperf3 RC→EP 616 Mbit/s, EP→RC 566 Mbit/s, bidir 766 + 35 Mbit/s (RC→EP starves, retransmits). MTU 65510, CPU memcpy, no DMA.
  - Bring-up (fresh boots only): EP `sh /root/net-up.sh ep use_wc=0`, then RC `sh /root/net-up.sh rc use_wc=0`; `iperf3 -s -D` (no `-B`: address arrives late). Scripts in the session scratchpad and in `/root` on both boards.
  - Boards: auto-reboot on panic (`/etc/sysctl.d/90-panic-reboot.conf` kernel.panic=5 + panic_on_oops, extlinux `panic=5 oops=panic`), extlinux `prompt 0`, no menu, default `u2ep` (user: never wait in U-Boot).
  - Next: is the WC drop a documented RK3588 limitation (vendor kernel? other WC users on RK3588 PCIe: GPUs, NVMe CMB)? Upstream fix options: ntb_transport/ntb_perf/ntb_tool fallback to `ioremap` (param or per-NTB-device flag), or a platform/arch-level answer. Then: `use_dma=1` (eDMA) for throughput; ntb_hw_epf proper RK3588 ID.
- **use_dma=1 (2026-11-29):** unusable. RC got pl330 memcpy channels: 2 MB "sent", 0 received, then blade3c panicked (pl330 bursts into the low PCIe window, same limitation as below). EP: "Unable to allocate TX/RX DMA channel" (ntb_transport's DMA filter finds nothing for the vNTB virtual device). pl330 also WARNs (pl330.c `WARN_ON(list_empty(submitted_list))`) because ntb_transport's RX tasklet calls `dma_async_issue_pending()` with nothing queued — minor upstream candidate. ntb_transport can't use the DW eDMA (slave-only).
- **WC refined (2026-11-29): it's the RC's LOW 32-bit outbound window.** Debug userpatch `zzz-local-debug-vntb-mw-64pref-param.patch` (`pci_epf_vntb mw_64pref=1`) makes the MW BAR 64-bit prefetchable → RC places BAR2 at 0x940000000 (high window, prefetchable bridge window). Then **WC works on both sides** (`use_wc=1`): RC→EP 690, EP→RC 754, bidir 416+513 Mbit/s (no starvation). Low window 0xf1200000 (32-bit non-pref BARs): WC writes dropped, 128-bit stores SError. Vendor `pcie-rkep.c` maps EP BAR2 WC (their BAR2 is presumably 64-bit pref). Earlier EP→RC WC failure (with RC use_wc=0) is not fully explained; with the high-window MW everything works.
  - Bring-up now: EP `modprobe pci-epf-vntb mw_64pref=1; sh /root/net-up.sh ep`, RC `sh /root/net-up.sh rc` (use_wc default Y).
  - Prior art (web, 2026-11-29): 2022 "radeon ring 0 test failed on arm64" thread (RK356x, Peter Geis): GPU only probed with non-cached mappings + memset_io, "32-bit interconnect" limits, memory-type changes turned alignment faults into external aborts: https://lists.infradead.org/pipermail/linux-rockchip/2022-March/030312.html ; RK3588 has no PCIe snooping (AMD GPUs fail): https://www.cnx-software.com/2023/05/02/amd-radeon-pcie-graphics-card-tested-with-a-rockchip-rk3588-sbc-radxa-rock-5b/ ; Jan 2026 "arm64: dts: rockchip: Fix rk3588 PCIe range mappings": https://lists.infradead.org/pipermail/linux-rockchip/2026-January/066264.html (check whether it touches the low window). Nothing found naming the low-window WC/128-bit limitation on RK3588 explicitly.
  - Upstream angle: vNTB MW BARs as 64-bit prefetchable (configfs knob or default when the EPC allows) instead of a ntb_transport WC switch; document/RFC the RK3588 low-window limitation (look for prior reports: lore "rk3588 pcie write combining", GPU/NVMe CMB threads).
- **16 MB MW (2026-11-29, K34 patches 1+2):**
  - K34 `0fa6c26dfca78` "pci-epf-vntb: Report the BAR alignment for memory windows" (mw_get_align = max(roundup_pow_of_two(BAR size), EPC align, 4K)) → 16 MB MW maps (IB2 → 0xda000000).
  - Then RC→EP broke again: **ntb_transport bug** in `ntb_alloc_mw_buffer()` over-allocation path: `PTR_ALIGN(virt)` and `ALIGN(dma)` independently, not congruent for remapped (non-coherent) buffers → CPU reads the RX ring elsewhere. K34 `16e8f8f7b5e1b` uses `virt = alloc + (ALIGN(dma) - dma)`. Both carried as userpatches `zzz-local-vntb-mw-align-k34.patch`, `zzz-local-ntb-transport-mw-align-k34.patch`.
  - Results (WC on, MW 64-bit pref, MW1=16 MB, 255 ring entries): RC→EP 975 Mbit/s, EP→RC 761, bidir 566+550, `-P4 -R` 1.2 Gbit/s. Intermittent iperf3 "unable to receive control message" resets (no reboot).
  - Remaining limit: EP doorbell polling (5 ms, `epf_ntb_cmd_handler`); ping RTT 1–19 ms. Next: MSI doorbell on the RK3588 EP (vNTB `msi_doorbell` path, ITS), then DMA (eDMA).
  - Bring-up: EP `modprobe pci-epf-vntb mw_64pref=1; MW1=0x1000000 sh /root/net-up.sh ep`, RC `sh /root/net-up.sh rc`.
- **MSI doorbell (2026-11-29): ~3.5 Gbit/s.**
  - Blocker 1: Armbian edge had `# CONFIG_PCI_ENDPOINT_MSI_DOORBELL is not set` → `pci_epf_alloc_doorbell()` stub (-ENODATA) → vNTB silently polls every 5 ms. Now `=y` in edge config.
  - Path: the EP node has no msi-map/msi-parent ("Can't find MSI domain for EPC") → "Using embedded (DMA) doorbell fallback": DWC eDMA interrupt emulation (`dw-edma-emul` IRQ) exposed in the reserved BAR4 (RK3588 DMA ctrl window). vNTB needs `db_bar=4` (and then `ctrl_bar=0`, `mw1_bar=2` pinned, else MW1 takes BAR1); RC-side ntb_hw_epf map DB=BAR4 (hack patch updated). vNTB falls back to polling silently on any doorbell error: upstream candidate (dev_info/dev_warn).
  - Bring-up: EP `modprobe pci-epf-vntb mw_64pref=1; DB_BAR=4 MW1=0x1000000 sh /root/net-up.sh ep`, RC `sh /root/net-up.sh rc`.
  - **IRQ placement matters (A55 vs A76):** everything lands on CPU0 (A55). RC: NTB MSI-X IRQs (ITS-PCI-MSIX-0001:11:00.0) → CPU4. EP: `dw-edma-emul` can't take affinity (chained) — move its parents, the `dw-edma-core` GIC IRQs 303/304/301/302 → CPU4. iperf3 pinned to CPU5 (`taskset -c 5`).
  - Results (16 MB MW, WC, 64-bit pref MW, embedded doorbell, A76 IRQs): RC→EP 3.56 Gbit/s, EP→RC 3.07, bidir 2.12+2.03, -P4 3.28; ping RTT 0.38–0.60 ms. Before (polling, A55): 1.25/1.30 and RTT 0.6–1.4 ms with doorbell; 0.6–1 Gbit/s with polling.
  - Next: CPU memcpy is now the limit → eDMA-backed transport (check upstream vNTB/eDMA work); persistent IRQ affinity for Armbian (udev/irqbalance?) if this becomes a feature.
- **Plan (user, 2026-11-29):** apply v10 (+ test his ntb_transport fixes v4) on the Blade 3 pair → Tested-by on the lists; user mails Koichiro: ask for his out-of-tree eDMA transport, share our results and our still-needed patches (vntb mw_get_align, ntb_transport MW virt/dma alignment, 64-bit pref MW / RK3588 low-window WC, silent doorbell fallback).
- **Upstream landscape (lore, 2026-11-29) — Koichiro Den (den@valinux.co.jp) owns this area** (123 commits in v7.4: vNTB, ntb_transport, ntb_netdev, dw-edma, embedded doorbell):
  - "PCI: endpoint: Remote DMA support via vNTB" **v10** https://lore.kernel.org/r/20261113132935.4152566-1-den@valinux.co.jp/ (2026-11-13, based on v7.4-rc1, no deps): vNTB `dma_bar` exports EP eDMA read channels to the RC (ntb_hw_epf discovers them). **Tested on RK3588 Rock 5B with ctrl_bar=0, mw1_bar=2, db_bar=4, dma_bar=5** (our layout). **No DMA consumer included**; his eDMA-backed ntb_transport ("direct TX") is out of tree. Its 06/10 touches `vntb_epf_mw_get_align()` (only the shared MW/DMA BAR case) → our K34 #1 must rebase on it.
  - "NTB: ntb_transport: Miscellaneous fixes" **v4** https://lore.kernel.org/r/20261127020533.2481725-1-den@valinux.co.jp/ (2026-11-27, for ntb-next): "Prepare remote RX info accesses for MW teardown", "Clear QP pointers when freeing an MW", "Drain RX tasklets during link cleanup"… → very likely covers our link-cleanup UAF (K34 #2): test it before writing our own.
  - "dw-edma: Support dynamic LL appends" v8 (2026-11-07). Older: RFC v4 "NTB transport backed by PCI EP embedded DMA" (2026-01, 38 patches, superseded approach): https://lkml.org/lkml/2026/1/18/311 ; superseded "PCI DMA EPF" v7: https://lore.kernel.org/r/20260813063757.3131865-1-den@valinux.co.jp/ ; v10 history: v9 https://lore.kernel.org/r/20261110082459.1798763-1-den@valinux.co.jp/ , v8 https://lore.kernel.org/r/20261022082230.3164834-1-den@valinux.co.jp/ , v5 https://lore.kernel.org/r/20261009045949.1109871-1-den@valinux.co.jp/ ; ntb_transport fixes v3 https://lore.kernel.org/r/20260928152550.3354675-1-den@valinux.co.jp/
- **ntb_hw_epf hack not needed:** vNTB as `1912:0030` (`VID=0x1912 DID=0x0030`) selects the stock `rcar_barno` map (CONFIG/SPAD 0, DB 4, MW1 2) = the embedded-doorbell layout: 3.37/3.07 Gbit/s, same as the hack. K34 #4 → optional proper Rockchip ID only.
  - Bring-up now: EP `modprobe pci-epf-vntb mw_64pref=1; VID=0x1912 DID=0x0030 DB_BAR=4 MW1=0x1000000 sh /root/net-up.sh ep` + dw-edma-core IRQs → CPU4; RC `sh /root/net-up.sh rc` + 0001:11:00.0 IRQs → CPU4; iperf3 `taskset -c 5`.
- **v10 tested on the Blade 3 pair (2026-11-29):** K34 worktree branch `test/vntb-remote-dma-v10-on-7.4` = v7.4-rc4 + v10 (b4 am, clean) + ours (ntb_transport MW align, vntb mw_get_align rebased on v10 06/10: BAR-size align only when the MW owns its BAR, EPC align otherwise; DEBUG mw_64pref) + ntb_transport fixes v4 (15, clean). Armbian userpatches: `zz-den-vntb-remote-dma-v10.patch`, `zzz-local-k34-*`, `zzz-local-zdebug-vntb-mw-64pref.patch`, `zzzz-den-ntb-transport-fixes-v4.patch`; old local patches moved to the session scratchpad (`userpatches-old/`); ntb_hw_epf hack + use_wc debug dropped.
  - dma_bar unset (regression): netdev 3.30/3.01 Gbit/s, RTT 0.6–1.2 ms. `dma_bar=5` (ctrl 0, mw1 2, db 4, 1912:0030): BAR5 appears on the RC, ntb_hw_epf discovers the exported eDMA (**2 dmaengine channels under 0001:11:00.0** on the RC), netdev 3.42/3.05 Gbit/s. → Tested-by material for v10 (new EP + new host, dedicated DMA BAR; regression with DMA export off).
  - With ntb_transport fixes v4 added (`zzzz-den-…`): netdev 3.42/3.05 Gbit/s; **our link-cleanup UAF no longer reproduces** (RC `rmmod ntb_netdev ntb_transport` with EP netdev idle and with EP→RC traffic: EP stays up 2+ min, previously oops at ~80 s). → drop K34 #2 (covered by his v4), give Tested-by.
  - Mail drafts for the user (Tested-by v10 + findings/questions; Tested-by fixes v4): [`k34-koichiro-mail-drafts.md`](k34-koichiro-mail-drafts.md). Superseded: the user replied by hand (2026-11-30).
- **User-facing script + unit (2026-11-29):** armbian-build `userpatches/extensions/mixtile-blade3-vntb-net/`: `blade3-vntb-net.sh auto|ep|rc` (installed as /usr/sbin), `blade3-vntb-net.service` (Type=simple, ROLE=auto, `/etc/default/blade3-vntb-net` for ROLE/IP/MW/CPU), hook installs + enables it and adds `u2-pcie-ep` to DEFAULT_OVERLAYS. `auto`: starts the local EP, then waits for either its own EP link-up (`pcie-sys-ep` IRQ count rises → EP) or `ntb_hw_epf` binding on its RC (→ RC: tears down the never-linked local EP first, so only one ntb_netdev). Tested by hand-installing on both + reboot: blade3a ep, blade3c rc, 3.49/3.04 Gbit/s, RTT ~0.5 ms; manual ep/rc and rc-first ordering also tested. Not yet tested in an image build (`ENABLE_EXTENSIONS=mixtile-blade3-vntb-net`). Relies on the local kernel userpatches (mw_64pref, 16 MB MW fixes).
- Next (old): install the new kernel on both, start pci-epf-test on both EPs, rescan both RCs, see which board enumerates (= which breakout port is J2), run kselftest, then vNTB + iperf3.
- Optional still open: cable continuity of the refclk pins (J2 A7/A8 ↔ J3 C7/C8).

## Sources

- Breakout schematic: <https://downloads.mixtile.com/blade3/file/BLADE3_U2_Breakout_Board_Schematic_V110.pdf> (1 page, 2022-10-13, passive).
- Blade 3 schematic v1.2.0: <https://downloads.mixtile.com/blade3/file/Schematic_Blade_3_v1.2.0.pdf>. Page 12 = RK3588 PCIe3 PHY, page 18 = Au5426 clock buffer + U.2 (SFF-8639) connector.
- Mixtile docs (moved from mixtile.com/docs, which is 410, to docs.mixtile.com): U.2 pinout <https://docs.mixtile.com/blade-3/hardware-usage/u2/>, accessories <https://docs.mixtile.com/blade-3/accessories/> (BB-BLADE3 breakout, SFFC-BLADE3 15 cm SFF-8643 cable: "connect one board's Port A to another board's Port B"). Breakout pin sheet (not read): <https://www.mixtile.com/app/uploads/2022/09/BLADE3_BREAKOUT_BOARD_PIN_INFO_0614.xlsx>.
- Breakout pin sheet `BLADE3_BREAKOUT_BOARD_PIN_INFO_0614.xlsx` (read 2026-11-29): names the PORT0 SFF-8643 "Connector DM" and PORT1 "Connector RC" (so it **agrees with the SoC**; only the docs U.2 page is backwards). No A/B labels. It's an older pinout than schematic V110 (refclk on SFF A1/A2 instead of A7/A8; PORT1_RESET on U.2 P10 instead of E4) and has no DET pins: trust V110 + Blade 3 v1.2.0. PERST# wiring doesn't matter for the link anyway (the Rockchip EP ignores it).
- Mixtile documents **no** EP software for Blade 3. Their Cluster Box uses a separate node image (BSP kernel) where Blade 3 enumerates as "Network controller: Mixtile Limited Blade 3" with a `pci0` netdev (MIOP driver on the MT7620A controller). Not useful for mainline. The Crowd Supply "cluster topology" update returned 403. Vendor DTs (Mixtile 5.10, Armbian rk-6.1) only use x4 aggregation RC.
- Upstream precedent: `rk3588-rock-5b-pcie-ep.dtso` + `rk3588-rock-5b-pcie-srns.dtso` (Niklas Cassel); `7d1163fc08936` disables `mmu600_pcie` in EP mode.

## Hardware findings

- **Only PCIe3 controller 0 (`pcie3x4`, 4L "DM") does EP** (schematic p12 note: "Only PCIE3.0 Controller 0 support RC and EP, Other controller only support RC Mode"). In x2+x2 (`data-lanes = <1 1 2 2>`): lanes 0/1 (PHY PORT0) → `pcie3x4`, lanes 2/3 (PORT1) → `pcie3x2` (RC only).
- **Mixtile's U.2 pin table is backwards**: it labels PORT0 (lanes 0/1) "RC" and PORT1 "DM". Their own resistor options agree with the SoC instead ("EP CLOCK" input and "NC When EP" output are both on SLOT0 = PORT0).
- Breakout: **J2 = PORT0** (lanes 0/1, PORT0 refclk on A7/A8, PORT0_RESET on B1/B2, `lan01_DET` C1); **J3 = PORT1** (lanes 2/3, PORT1 refclk on C7/C8, PORT1_RESET B2/B3, `lan23_DET` C1). Same TX/RX pin positions on both; the cable crosses TX/RX ("从：…收发对接时在线中作交叉", i.e. slave: TX/RX cross inside the cable), so any port can mate with any port electrically. Which one is silkscreened Port A/B: unknown.
- U.2 (page 18) PCIe sideband: E5 `PCIE30X4_PERSTn_M1_L` = **GPIO4_B6** (breakout PORT0_RESET → J2), E4 `PCIE30X4_CLKREQn_M1_L` = **GPIO4_B4** (Mixtile repurposes it as PORT1_RESET → J3), P1 `PCIE30X4_WAKEN_M1_L` (GPIO4_B5, not on the breakout), E25 `DualPort_EN#` (GPIO3_B7, 10K pull-up, Cluster Box/baseboard). P3 PWRDIS / P4 IfDet carry the breakout's lan01/lan23_DET (cable-present, low = mated). GPIO4_B4 is unused in the K12 DT.
- Clocks: Au5426 (U13) fed by its own 100 MHz XO (Y5, CLKin_SEL straps = crystal). Outputs: A0 → `PCIE30_REFCLK*_SLOT0` (U.2 E7/E8 → J2), A1 → `_SLOT1` (E1/E2 → J3), B0 → SoC PORT1 refclk, B1 → SoC PORT0 refclk. Rail `vcc3v3_pcie_refclk` (GPIO1_B2, `PCIE30_PWREN_H`). Taking the refclk from the cable would mean fitting R8067/R8068 (CLKin0 = SLOT0) and R8040, and removing R8050/R8051. Not planned: use **SRNS** (`rockchip,rx-common-refclk-mode = <0 0 0 0>`, each board on its own clock), as the Rock 5B EP overlays do.
- TX pairs have 220 nF caps on the Blade 3, RX none (the peer's TX caps cover it).
- Both boards drive their slot refclk outputs. If the cable joins J2 A7/A8 to J3 C7/C8, two HCSL drivers face each other (33R series, 49.9R termination). Probably harmless and ignored under SRNS; check the cable with a meter.

## Layouts

1. **One link**: board X J2 (`pcie3x4_ep`, x2) ↔ board Y J3 (`pcie3x2` RC, x2).
2. **Ring, two cables** (Mixtile's chain with two boards): also Y J2 ↔ X J3. Both boards load the same overlay, each is EP on one link and RC on the other.
- J2↔J2 (EP ↔ `pcie3x4` RC x2) also works electrically, but isn't useful.

## Overlay sketch (same file on both boards)

```dts
/dts-v1/;
/plugin/;
#include <dt-bindings/gpio/gpio.h>
#include <dt-bindings/pinctrl/rockchip.h>

&pcie30phy {
	data-lanes = <1 1 2 2>;				/* J2 = lanes 0/1, J3 = lanes 2/3 */
	rockchip,rx-common-refclk-mode = <0 0 0 0>;	/* SRNS */
};

&pcie3x4 { status = "disabled"; };

&pcie3x4_ep {						/* J2: endpoint */
	num-lanes = <2>;
	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
	status = "okay";
};

&pcie3x2 {						/* J3: root complex */
	pinctrl-names = "default";
	pinctrl-0 = <&pcie30x2_perst>;			/* new pinctrl node: GPIO4_B4 as GPIO */
	reset-gpios = <&gpio4 RK_PB4 GPIO_ACTIVE_HIGH>;
	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
	status = "okay";
};

&mmu600_pcie { status = "disabled"; };
```

- The EP side leaves GPIO4_B6 as an input (the peer's PERST#); the upstream Rockchip EP driver doesn't read PERST#.
- Armbian: overlay dir `patch/kernel/archive/rockchip64-7.4/overlay/`, board `OVERLAY_PREFIX_BOARD="mixtile-blade3"`.
- The overlay takes the U.2 x4 away from NVMe on U.2 and from Cluster Box mode.

## Software

- EP configfs controller: `a40000000.pcie-ep`.
- **Link test:** EP `pci-epf-test` (vendor 0x1d87, device 0x3588); RC `pci_endpoint_test` plus kselftest `tools/testing/selftests/pci_endpoint` (replaces `pcitest`).
- **Networking:** `pci-epf-vntb` on the EP + `ntb_hw_epf` on the RC, `ntb_transport` + `ntb_netdev` on both (`Documentation/PCI/endpoint/pci-vntb-howto.rst`). vNTB fixes (link state from both sides, bus lifetime, MSI-X) landed in v7.4-rc1, so they're in Armbian edge 7.4. `pci-epf-ntb` (already `=m` in Armbian) needs two EPCs on one SoC, so it doesn't apply here.
- **Optional:** `nvmet` PCI EPF (`CONFIG_NVME_TARGET_PCI_EPF`, `drivers/nvme/target/pci-epf.c`): the EP exports a block device as an NVMe controller. Tested upstream on the Rock 5B.
- **Boot order:** the Rockchip EP ignores PERST#. The RC driver has `suppress_bind_attrs` (no unbind/bind) and no link-up rescan, so start the EP function first, then `echo 1 > /sys/bus/pci/rescan` on the RC (LTSSM keeps retrying detect). If that fails, reboot the RC.
- Gen3 over 2 breakouts + 15 cm cable under SRNS might not train; fallback `max-link-speed = <2>`.
- Armbian 7.4 carries `rk3568-pcie-dw-rockchip-system-suspend-v9-*` (same driver); EP path untested with them.

## Armbian kernel config

Already in `linux-rockchip64-{current,edge}.config`: `PCIE_ROCKCHIP_DW_EP=y`, `PCI_ENDPOINT=y`, `PCI_ENDPOINT_CONFIGFS=y`, `PCI_EPF_NTB=m`, `DW_EDMA=m`, `NVME_TARGET=m`. To add, all modules:

```
CONFIG_PCI_EPF_TEST=m
CONFIG_PCI_ENDPOINT_TEST=m
CONFIG_NTB=m
CONFIG_PCI_EPF_VNTB=m
CONFIG_NTB_EPF=m
CONFIG_NTB_TRANSPORT=m
CONFIG_NTB_NETDEV=m
CONFIG_NTB_TOOL=m              # optional
CONFIG_NTB_PERF=m              # optional
CONFIG_NVME_TARGET_PCI_EPF=m   # optional
```
