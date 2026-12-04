# Draft: field report on Charkov's fusb302 v2 (not sent)

- Reply-all to `<20261127-fusb302-getsourcecap-v2-0-6770eb1e7945@flipper.net>` ("[PATCH v2 0/6] usb: typec: fusb302: Make full PD 3.0 work on the 2.0-only FUSB302"), Cc Sebastian Reichel.
- Background: [`fusb302-mac-device-mode.md`](fusb302-mac-device-mode.md).
- Before sending:
  - fill in the Mac model / macOS version
  - "three copies with the same MessageID" is measured; "the Mac's retries of one unacked message" is our inference, so the draft words it neutrally
  - "TX pending" ×3 was seen live at 143.868 s in the first Charkov session; the saved dmesg starts at 351 s, so the exact order around it is lost
- Not included (no root cause yet): the port wedges (TOGGLING / SRC_ATTACH_WAIT, seen with both drivers) and tcpm's data-role mismatch on a Soft_Reset right after DR_Swap.

```
Hi Alexey,

Some field data on v2, from a Seeed reComputer RK3576 (Awinic AW35615,
fusb302-compatible, device ID 0x91; source-only port, data-role dual)
against an Intel MacBook as host.

- With v2, the Mac's Get_Source_Cap_Extended now reaches TCPM, and I got
  a DR_Swap into device mode with a working CDC-NCM link once (Mac as
  host, high-speed).

- Right after we Accept the Mac's DR_Swap, though, its
  Get_Source_Cap_Extended still goes unacknowledged: the driver logs
  "not acknowledging PD message, TX pending" three times, TCPM then gets
  three copies with the same MessageID in one burst once
  DR_SWAP_CHANGE_DR is done, and the Mac follows with Soft_Reset. The
  role switch to device takes ~15-30 ms here (dwc3 role switch), and the
  GSCE lands in that window. Logs available if useful.

- Sebastian, Cc'd: v2 conflicts with your "usb: typec: fusb302: cleanup
  device driver probe" (Armbian carries both). 2/6 needed rx_recheck via
  devm_delayed_work_autocancel(), since fusb302_remove() is gone; 4/6
  needed the in-thread handler on chip->irq and the irq_work autocancel
  dropped. 6/6 also fuzzes against "Send PD messages longer than one
  SMBus block" (the loop counter lands in fusb302_pd_pack_message()). It
  might help to agree on an order for the next spins.

No Tested-by from me, since I ran a port and it's not fully working yet.

Thanks,
Ricardo
```
