# AIC8800: board tests (reComputer RK3576, 2026-12-28)

## Edge 7.4

- OK: upgrade from a DKMS image, autoload, firmware from `aic8800/SDIO/aic8800D80`.
  - Same Wi-Fi and Bluetooth MACs as with DKMS and over two boots.
- OK: scan on 2.4 and 5 GHz, Bluetooth attach and scan, without `aic8800_btlpm_sdio`.
  - The attach ordering was changed on 2026-12-29, see [log.md](log.md).
- OK: association on 5 GHz (WPA2, netplan), iperf3 134 Mbit/s to the board and 296 from it.
- OK: AP mode starts on channel 6 (no client joined).
- OK: Bluetooth LE mouse (MX Master) pairs with stock BlueZ 5.82 and gets its input devices.
- Not tested: Bluetooth audio, suspend, a client on the AP.
- Unloading the modules and loading them again fails with -123 until the SDIO host is re-bound or the board reboots.
  - The DKMS driver does the same.
- Trap: `request_firmware()` adds the file name to the devres of the device it gets.
  - With SDIO function 1 from `aic8800_bsp`, `aic8800_fdrv` can't bind to it ("Resources present before probing").
  - Use the `aic-bsp` platform device.
- Backup of the old kernel and firmware on the board: `/root/aic8800-backup`.

## Vendor 6.1.172

Installed next to edge on the same system (user's choice), with mainline U-Boot and the edge boot script.

- `/boot/armbianEnv.txt` changes:
  - `fdtfile=rockchip/rk3576-recomputer-rk3576-devkit.dtb`
  - `overlay_prefix=recomputer-rk3576-devkit rk3576`
  - `extraargs=console=ttyFIQ0,1500000n8`
- Back to edge: copy `/root/aic8800-backup/armbianEnv.edge.txt` over it.
  - And point `/boot/{Image,uInitrd,dtb}` back as in `boot-links.edge.txt` there.
- OK: autoload, same MACs as edge, scan, 5 GHz association, iperf3 125 Mbit/s to the board and 262 from it, AP mode starts.
- OK: Bluetooth attach on `/dev/ttyS4` without `aic8800_btlpm_sdio`, the mouse reconnects with stock BlueZ 5.82.
- OK, confirmed by the user: the mouse moves, clicks and scrolls; Bose QC35 II paired fresh.
  - Clean A2DP playback (SBC), microphone and playback in call mode (HFP). PipeWire 1.4.2 from Debian.
- Not tested: suspend, a full vendor image built with these changes.
- Test setup left on the board (user: no cleanup):
  - PipeWire and WirePlumber as temporary units `aic-pipewire` / `aic-wireplumber` (gone after a reboot; Debian's user units refuse root).
  - linger for root, `/root/.config/wireplumber`.
- Firmware for test images came from the fork branch `aic8800-sdk-v5` (`common-rpardini.conf`), until the firmware was merged.

## Vendor-next 6.12.81

- First boot froze when `panfrost` loaded, before the AIC8800 driver. Not an AIC8800 problem.
  - UART, last line: `panfrost 27800000.gpu: clock rate = 198000000`.
- Cause: installed live without the overlay that vendor-next images enable by default
  (`DEFAULT_OVERLAYS="rockchip-rk3576-panfrost-gpu"`); the base device tree describes the GPU for the Mali driver.
  - `/boot/armbianEnv.txt` needs `overlays=rockchip-rk3576-panfrost-gpu`. Boots with it; set on the board.
  - One time from the U-Boot prompt: `setenv overlays rockchip-rk3576-panfrost-gpu; boot`.
- OK with the overlay: autoload, same MACs as on the other kernels, scan, 5 GHz association, AP mode starts.
  - iperf3 128 Mbit/s to the board and 302 from it. Bluetooth attach, mouse and headset reconnect with stock BlueZ 5.82.
  - Clean A2DP playback (confirmed by the user). No kernel warnings; no build warnings from the driver.
- Not tested: call audio, a client on the AP, suspend, a vendor-next image.
  - Nor vendor-next's own U-Boot (the board has mainline U-Boot).
- Going back to vendor 6.1 or edge: remove the `overlays=` line.
  - Links and settings as in `boot-links.*.txt` / `armbianEnv.*.txt` in `/root/aic8800-backup`.
