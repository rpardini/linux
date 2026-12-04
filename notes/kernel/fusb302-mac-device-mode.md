# fusb302 (AW35615) USB-C device mode with an Intel Mac

Found on K11 (reComputer RK3576, AW35615 driven by `fusb302`, source-only port, `data-role = "dual"`), 2026-12-04. Board test T-TC6 in [`rk3576-recomputer-devkit.md`](rk3576-recomputer-devkit.md).

## Result

- **Device mode worked once:**
  - setup: Armbian edge with the Charkov v2 series ported, PD 3.0, configfs CDC-NCM gadget bound **before** the role swap, after a driver rebind
  - UDC `configured` at high-speed, `usb0` up, ping OK
  - iperf3: Mac→board 336 Mbit/s, board→Mac 357 Mbit/s, 0 retransmits; held more than 10 min, through iperf
- **Not reliable:**
  - Replug 1: the Mac port stopped answering PD (Mac-side).
  - Other Mac port: data role mismatch, then the port wedged.
  - Upstream DT: still don't claim device mode.

## Attempts

| # | Kernel | PD | Gadget | Outcome |
|---|---|---|---|---|
| 11-23 | Armbian | 3.0 | no | contract; Mac's Get_Source_Cap_Extended unanswered → soft/hard reset loop; Mac never sends DR_Swap |
| 1 | Armbian + `PDO_FIXED_DATA_SWAP` | 3.0 | no | Mac now sends DR_Swap; Soft_Reset with UFP role → "Data role mismatch" → error recovery; port wedged in SRC_ATTACH_WAIT |
| 2 | Armbian, `pd-revision` 2.0 (fdtput test dtb `pd2test`) | 2.0 | no | discovery (Identity 05ac:1670, SVIDs 0x8087/0xff01/0x05ac, modes) completes every time; 161/161 swaps followed by a false detach, ~0.5 s loop |
| 3 | Charkov v2 ported | 3.0 | no, then bound | Get_Source_Cap_Extended now seen and answered Not_Supported (TX failed); detach after the swap persists; wedged in TOGGLING |
| 4 | same, driver rebind | 3.0 | yes | **NCM up** after 3 attaches and 1 hard reset |
| 5 | same, replug | 3.0 | yes | Mac port silent: 33× Source_Cap with no GoodCRC, also after a 30 s unplug and a driver rebind; tcpm falls back to non-PD Rp-def |
| 6 | same, other Mac port | 3.0 | yes | PD immediately; DR_Swap → Soft_Reset (UFP) mismatch → error recovery → wedged in SRC_ATTACH_WAIT |

Logs on the board, `/root`:
- `tcpm-mac.log` (11-23)
- `tcpm-mac-datasw.log` (#1)
- `tcpm-mac-pd2.log` + `dmesg-mac-pd2.txt` (#2)
- `tcpm-mac-charkov.log` + `dmesg-mac-charkov.txt` (#3–6)

Capture script: `/root/tcpm-capture.sh <file>` (drains the tcpm debugfs log every 200 ms). Gadget: `/root/gadget-ncm.sh` (configfs CDC-NCM, usb0 10.66.0.1/24; lasts until reboot).

## Findings

1. **`PDO_FIXED_DATA_SWAP` is needed.** Without it the Mac never tries DR_Swap. EVB1 and Sige5 set it too. It's in K11 v3 (from Sashiko's v2 review).
2. **The FUSB302 is PD 2.0 hardware.** Its 4-bit message type decodes PD 3.0 Get_Source_Cap_Extended (0x11) as GoodCRC (0x1), never acks it, and the driver never sees it: Apple soft/hard-reset loops. Alexey Charkov's series fixes it:
   - "usb: typec: fusb302: Make full PD 3.0 work on the 2.0-only FUSB302" v2: <https://lore.kernel.org/all/20261127-fusb302-getsourcecap-v2-0-6770eb1e7945@flipper.net/>
   - tested on RK3576 Flipper One, iPhone 17 Pro, Apple Studio Display; Heikki acked 1/6; Sashiko raised Medium issues on 2, 3, 5, 6
   - the workaround without the series is `pd-revision = /bits/ 8 <0x2 0x0 0x1 0x2>` (as rk3588-rock-5b-5bp-5t.dtsi does, "fusb302 supports PD Rev 2.0 Ver 1.2"): discovery then always completed with the Mac
   - **Upstream DT decision pending** (user: decide after the test). The AW35615 datasheet's PD revision hasn't been checked.
3. **False detach after every DR_Swap.**
   - About 10–50 ms after the board switches dwc3 to device mode, FUSB302 `COMP_CHNG comp=true` (STATUS0 0xb3, VBUSOK still set). The driver acts on that one sample (`fusb302.c`, `comp_result` → `TYPEC_CC_OPEN` + `tcpm_cc_change`).
   - CC then stays Open for more than 100 ms while toggling, so the **Mac really drops Rd**, not a glitch. No PR_Swap from the Mac in any log.
   - Device mode only worked with a gadget bound before the swap.
   - Theory: as host, the Mac gives up on a port with no USB device.
   - So device mode needs the gadget bound at boot, not after the swap. In Armbian that would be a service; not done.
4. **Data role mismatch on Soft_Reset.** In a few swaps the Mac's first message after our Accept is a Soft_Reset (or a second DR_Swap) with Port Data Role = UFP. tcpm treats any mismatch as fatal ("Data role mismatch, initiating error recovery"). Whether the Mac or tcpm is right is not resolved: check the PD spec on Soft_Reset and roles, and look at the lore list.
5. **Port wedges (fusb302/tcpm):**
   - in TOGGLING after `set_cc` (Rp-def) turns toggling off with Rd present; a later `COMP_CHNG comp=false` is ignored
   - in SRC_ATTACH_WAIT with no attach timer pending
   - both recover only by driver rebind (`echo 4-0022 > /sys/bus/i2c/drivers/typec_fusb302/unbind` then `bind`)
   - not the same as Ilia Snezhkov's tcpm "restart DRP toggling on Ra/Open in TOGGLING" v2 (TCPCI DRP only): <https://lore.kernel.org/all/20261130222659.37286-1-iasnezhkov@gmail.com/>
6. **Mac-side PD silence.** After many hard resets, one Mac USB-C port stopped GoodCRC'ing everything (33/33 Source_Caps), even after a 30 s unplug and a fresh driver. The other port was fine at once. Likely clears with a Mac sleep or reboot.

## Charkov v2 port onto Armbian rockchip64-7.4

Armbian carries Sebastian Reichel's fusb302 probe cleanup:
- rk35xx-1242: <https://lore.kernel.org/all/20261113-fusb302-probe-cleanup-v1-0-e5c65a8c58c8@collabora.com/>
- Alexey's long-TX v1 (rk35xx-1249)
- his v1 drain (rk35xx-1248)

Charkov v2 is based on usb-next without the cleanup, so patches 2/6 and 4/6 don't apply. Ported by hand (scratch worktree, branch `test/charkov-fusb302-v2-port` in `kernel/`, base = v7.4-rc5 + the Armbian typec patches in order). Each changed commit carries a `[ported ...]` note:

- 2/6: `rx_recheck` via `devm_delayed_work_autocancel()` after `bc_lvl_handler` (no `fusb302_remove()` any more).
- 4/6: in-thread `fusb302_irq_intn()` on `chip->irq` (the cleanup already requests a threaded IRQ with IRQF_ONESHOT); `irq_work` autocancel dropped from probe; suspend/resume on `chip->irq`.
- 5/6: `irq_wake_thread(chip->irq, ...)`.
- 6/6: fuzz put the `u8 i` of 1249's block-write loop into the new `fusb302_pd_pack_message()`; moved back to `fusb302_pd_send_message()`.
- W=1 clean.

**Not in armbian-build any more** (user, 2026-12-04): the local WIP commit "rockchip64-7.4: fusb302: Charkov v2 PD 3.0 series (TEST: ported onto the probe cleanup)" was dropped from `extensions`; backup branch `backup/extensions-pre-drop-charkov-port-20261204`. The patch files are kept here for later, in [`fusb302-charkov-v2-port/`](fusb302-charkov-v2-port/), as they were in the commit:
- `rk35xx-1261-usb-typec-fusb302-irq-read-error-v2.patch`: b4 dump (30-armbian-b4.sh ext, with the user's SoB).
- `rk35xx-1262-usb-typec-fusb302-pd3-getsourcecap-v2.patch`: the ported series, format-patch --zero-commit, no SoB from the user.
- To use them: drop rk35xx-1248 (drain v1), add both files to `patch/kernel/archive/rockchip64-7.4/`.
- Port sources: branch `test/charkov-fusb302-v2-port` in `kernel/` (its worktree was in a session scratchpad).

The board still runs a kernel built with the port (2026-12-04): no regressions seen with the Mac. RTL8156 and DP alt mode (A2119) were not retested with it. Going back means reinstalling a kernel built without it.

Report draft for Alexey / Sebastian (not sent): [`fusb302-charkov-v2-report-draft.md`](fusb302-charkov-v2-report-draft.md).

The upstream DT (v3) and the K11 cover don't change: device mode stays unclaimed.

## Next, if picked up again

- Bind the gadget at boot, then replug several times: is the detach after the swap gone for good?
- Look into tcpm's data-role-mismatch handling for a Soft_Reset right after DR_Swap (PD spec + lore).
- Reproduce the wedges, then report them to the list or Alexey with logs.
- Before putting the port back into Armbian: retest RTL8156 (T-TC3/4) and DP alt mode with the A2119.
