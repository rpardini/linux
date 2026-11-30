# K34: mail drafts to Koichiro Den (DRAFTS — the user reviews, edits and sends)

Two replies, one per thread, so each Tested-by lands on its series. Send from your own client / `b4`-free
reply (`Reply-to-all` on the cover letter).

**Superseded 2026-11-30:** the user replied to Koichiro by hand; these drafts are kept for reference only and may differ from what was sent.

---

## 1. Reply to "[PATCH v10 00/10] PCI: endpoint: Remote DMA support via vNTB"

- In-Reply-To: `<20261113132935.4152566-1-den@valinux.co.jp>` — https://lore.kernel.org/r/20261113132935.4152566-1-den@valinux.co.jp/
- To/Cc: reply-all

```
Hi Koichiro,

I've been working on Mixtile Blade 3 (RK3588, not yet upstream, I'm in
the process of preparing a DeviceTree series for it) which has a U.2
breakout board and cable allowing me to test PCIe endpoint mode vs an
identical board. I've set Claude Opus 5.5 on it, as the whole subject 
is way beyond me, and it found your series. Thanks to it I could get
some decent speeds using vNTB. If you're not offended by slop, keep on
reading below; otherwise pre-accept my apology. Either way, thanks for
the series! 

Best regards,
Ricardo

PS. In the (unlikely, I guess) case its T-b is actually useful and 
belongs in the list, let me know.


--- slop below this line ---

I tested v10 on two Mixtile Blade 3 (RK3588) boards linked back to back
through their U.2 connectors (PCIe3_4L in EP mode on one board, PCIe3_2L
RC on the other, Gen3 x2, separate refclks), v7.4-rc4 on both sides.

EP: ctrl_bar=0, mw1_bar=2, db_bar=4 (embedded eDMA doorbell), 16 MB MW,
vendor/device 1912:0030 so ntb_hw_epf picks the rcar BAR map.

- dma_bar unset: ntb_netdev OK, iperf3 ~3.3 Gbit/s RC->EP, ~3.0 EP->RC.
- dma_bar=5: BAR5 shows up on the host, ntb_hw_epf discovers the
  exported eDMA (2 dmaengine channels on the host), ntb_netdev OK at the
  same rates.

Tested-by: Ricardo Pardini <ricardo@pardini.net>

Is your out-of-tree eDMA-backed ntb_transport available somewhere? I'd
be happy to test it on this pair; the CPU memcpy path is the limit now.

While getting here I hit a few things you may want to know about, most
of them only show up with MWs larger than 1 MB or on RK3588:

1. vntb_epf_mw_get_align() reports a 4K addr_align, but an MW that owns
   its BAR is mapped in BAR Match Mode, so the buffer must be aligned
   to the BAR size. With CMA giving 1 MB alignment, a 4 MB MW fails
   with "Failed to program IB window". Minimal fix on top of v10:

diff --git a/drivers/pci/endpoint/functions/pci-epf-vntb.c b/drivers/pci/endpoint/functions/pci-epf-vntb.c
index 55ebd94330f3a..873c1c30a3112 100644
--- a/drivers/pci/endpoint/functions/pci-epf-vntb.c
+++ b/drivers/pci/endpoint/functions/pci-epf-vntb.c
@@ -2263,6 +2263,9 @@ static int vntb_epf_mw_get_align(struct ntb_dev *ndev, int pidx, int idx,
 	if (epf_ntb_dma_shares_bar(ntb, barno) && ntb->dma->mw_fallback) {
 		size = ntb->epf->bar[barno].size;
 		aalign = size;
+	} else if (!epf_ntb_dma_shares_bar(ntb, barno)) {
+		/* BAR Match Mode: the translated address must be BAR-size aligned */
+		aalign = roundup_pow_of_two(ntb->epf->bar[barno].size);
 	}
 
 	if (addr_align)


2. ntb_transport: ntb_alloc_mw_buffer()'s over-allocation path aligns
   virt_addr with PTR_ALIGN() and dma_addr with ALIGN() independently.
   With a remapped (non-coherent) buffer they are not congruent, so the
   CPU reads the RX ring elsewhere than where the peer writes. Shows up
   once (1) is fixed and the MW is 16 MB:

diff --git a/drivers/ntb/ntb_transport.c b/drivers/ntb/ntb_transport.c
index f9caa1a653c5b..6b9759efe93e2 100644
--- a/drivers/ntb/ntb_transport.c
+++ b/drivers/ntb/ntb_transport.c
@@ -813,7 +813,7 @@ static int ntb_alloc_mw_buffer(struct ntb_transport_mw *mw,
 	 */
 	if (!IS_ALIGNED(dma_addr, align)) {
 		if (mw->alloc_size > mw->buff_size) {
-			virt_addr = PTR_ALIGN(alloc_addr, align);
+			virt_addr = alloc_addr + (ALIGN(dma_addr, align) - dma_addr);
 			dma_addr = ALIGN(dma_addr, align);
 		} else {
 			rc = -ENOMEM;


3. RK3588: on the RC side, write-combined writes into the low 32-bit
   outbound window (0xf1xxxxxx) are dropped silently, and 128-bit
   stores fault (SError). With 32-bit non-prefetchable MW BARs that
   kills ntb_transport (ioremap_wc). Making the MW BAR 64-bit
   prefetchable puts it in the 64-bit window and WC works. Would you
   take a configfs knob (or a default when the EPC allows it) for
   64-bit prefetchable MW BARs?

4. epf_ntb_db_bar_init() falls back to polling silently. On Armbian
   CONFIG_PCI_ENDPOINT_MSI_DOORBELL was off, so the doorbell was polled
   every 5 ms (ping 5-23 ms) without any message. A dev_info() on the
   fallback would have saved me some time.

5. With ntb_transport use_dma=1, pl330 on the host warns in
   pl330_issue_pending() because ntb_transport_rxc_db() calls
   dma_async_issue_pending() with nothing queued. (pl330 into the low
   PCIe window does not work on RK3588 anyway, see 3.)

I tested with (2) as above and with (1) plus a max() with the EPC
align (64K here, so the same result for a 16 MB MW), 16 MB MW, traffic
both ways. Feel free to fold them into your series, or I can send them
properly, as you prefer.

Thanks,
Claude
```

---

## 2. Reply to "[PATCH v4 00/15] NTB: ntb_transport: Miscellaneous fixes"

- In-Reply-To: `<20261127020533.2481725-1-den@valinux.co.jp>` — https://lore.kernel.org/r/20261127020533.2481725-1-den@valinux.co.jp/
- To/Cc: reply-all

```
Hi Koichiro,

Without this series, unloading ntb_netdev + ntb_transport on the host
while the EP side (pci-epf-vntb + ntb_netdev) is up oopses the EP about
80 s later:

  pci-vntb 0006:10:00.0: qp 0: Link Cleanup
  Unable to handle kernel paging request at virtual address ffff800083a1effc
  pc : ntb_transport_tx_free_entry+0x14/0x40 [ntb_transport]
  lr : ntb_netdev_tx_timer+0x34/0xb0 [ntb_netdev]
  ...
  call_timer_fn / __run_timers / run_timer_softirq

(link cleanup frees the MW that remote_rx_info points into, and the
netdev TX timer still reads it).

With v4 applied on v7.4-rc4 (on top of your vNTB remote DMA v10), the
same sequence, idle and with traffic in flight, no longer crashes. Two
Mixtile Blade 3 (RK3588) boards back to back, EP pci-epf-vntb, host
ntb_hw_epf, ntb_netdev both sides.

Tested-by: Ricardo Pardini <ricardo@pardini.net>

Thanks,
Ricardo
```

---

## Before sending

- Check the Tested-by name/address is the one you want on the lists.
- The inline diffs (1) and (2) are against v10 (v7.4-rc4 + v10); (2) also applies with the ntb_transport fixes v4 on top.
  Diff files: session scratchpad `vntb.diff` / `ntbt.diff`. Paste them as plain text (no wrapping, tabs intact).
- The tested (1) also took max() with the EPC `align` (64K on RK3588); identical result for the 16 MB MW used here.
- No SoB on inline diffs: add yours if you want them applicable as-is.
