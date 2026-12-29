# AIC8800: from DKMS to armbian/drivers

AIC8800 Wi-Fi/BT is built with the kernel by `drivers_network.sh` (`driver_aic8800`), like `swt6621s`.
The DKMS extensions (`radxa-aic8800`, `brostrend-aic8800-dkms`) are deleted.

## Where things are

| What | Where |
|---|---|
| Driver | worktree `armbian-drivers-aic8800`, branch `aic8800`: folder `aic8800/{sdio,usb,pcie}` (PCIe imported, not wired) |
| Firmware | worktree `armbian-firmware-aic8800`, branch `aic8800-sdk-v5`: `aic8800/{SDIO,USB}/<chip>/` |
| Build | `armbian-build`, branch `extensions`: lib, `aic8800-bluetooth` extension, kernel configs, boards |

- Source: Radxa SDK V5.0 (`radxa-pkg/aic8800`) with its Debian patches, plus open Radxa PRs and USB IDs from `Shadowrom2020/aic8800-dkms`.
- Kernel dir and symbols are `aic8800_sdk` / `AIC8800_SDK_*`, so they don't clash with upstream or the Orange Pi / sunxi vendor copies.
- `AIC8800_SDK_SDIO` turns itself off when upstream's `AIC8800_WLAN_SUPPORT` or `BT_AIC` is on. `!FOO` is not enough for that in Kconfig (`!m` = `m`).
- SDIO Bluetooth is on a UART: extension `aic8800-bluetooth` with `AIC8800_BT_UART`. USB Bluetooth needs nothing.
- `aic8800_btlpm_sdio` is needed for the ordering (iav's review, see below): unblocking its rfkill uploads the firmware or waits for the upload.

## Upstream (2026-12)

- Wi-Fi v6, changes requested: <https://lore.kernel.org/r/cover.1797474519.git.yanli.yang@bedmex.com>
- Bluetooth v5, open comments: <https://lore.kernel.org/r/cover.1790235697.git.yanli.yang@bedmex.com>

## Upgrading an installed system

DKMS modules are in `/lib/modules/<version>/updates/dkms` and win over the kernel's own. After the kernel and firmware upgrade:

```
sudo apt purge 'aic8800-*-dkms' aic8800-firmware aic8800-dkms
ls /etc/modprobe.d/ | grep -i aic    # options for custregd, ps_on and aicwf_dbg_level are the defaults now
sudo reboot
modinfo -n aic8800_fdrv_sdio         # must be under kernel/drivers/net/wireless/aic8800_sdk (USB: aic8800_fdrv_usb)
```

- kickpik2b images have an `aic_fw_path` option in `aic8800-wireless.conf`: remove that file.
- Kernel headers are no longer forced into images for this.

## Review of armbian/build#12160: attach before the firmware upload (2026-12-29)

- iav: <https://github.com/armbian/build/pull/12160#discussion_r5081338150>. Correct: without btlpm, `aic-bluetooth` only waited for the SDIO device, so `hciattach` could run during the upload.
- Fix, a separate commit on `extensions` ("extensions: aic8800-bluetooth: wait for the firmware before the attach"): load btlpm again, and move `rfkill unblock all` from `ExecStartPre` into `aic-bluetooth`, after the card is found. With a late card the driver gives up after 2 s and the rfkill callback still returns 0.
- Tested on the reComputer RK3576, vendor-next 6.12.81, two boots: attach and scan OK; the log shows the unblock waiting for the Wi-Fi driver's upload. The fix is installed on the board.
- Not tested: a late card. A normal boot can't show the race there: the attach runs 15 to 45 s after the upload.
- Sophgo: not touched (user). Its comment in `sophgo-sg200x-aic8800.sh` still says btlpm only adds an rfkill.
- The reply to iav is a draft (user posts it, once the commit is in the PR):

(draft text removed)

## TODO: SDIO driver panics if the card goes away with a command queued (2026-12-29)

Not now (user). Vendor code, not caused by the Bluetooth fix. Trace: `/opt/linuxdev/dumps/aic8800/panic-1.txt` (not in git).

- Trigger: `ip link set wlan0 down`, then at once unbind `2a320000.mmc` from `dwmmc_rockchip` (vendor-next 6.12.81). Normal boots don't do this.
- Oops in `cmd_mgr_task_process+0x174`, address `dead000000000108`: a second `list_del()` of the same command.
- Cause, `sdio/aic8800_fdrv/rwnx_cmds.c`: at teardown `cmd_mgr_drain()` removes the queued commands and completes them; the worker takes that for a reply and removes its command again. `cmd_mgr_queue()` has the same pattern.
- Fix to port by hand: the USB driver's "aic8800: fix-usb-timed-out-cmd-retire" (<https://github.com/radxa-pkg/aic8800/pull/131>), and its follow-ups where they apply (`fix-usb-rejected-cmd-free`, `fix-usb-wake-lock-owner`, `fix-usb-dropped-scan-start`, `fix-usb-cmd-worker-stop`). Wake lock and timeout code differ on SDIO.
- Suspected second bug, from reading the code only: `rmmod aic8800_fdrv_sdio` after an unbind. `aicwf_sdio_remove()` frees `sdiodev`, `aicwf_sdio_exit()` still uses `g_rwnx_plat->sdiodev`.
- The fix would go into armbian/drivers#5 (or a follow-up PR); the pin in `drivers_network.sh` moves with it.
- Test: repeat the trigger with the UART watched, `sync` first (the panic left freshly written files at 0 bytes). No `rmmod` after the unbind until the second bug is fixed. Copy `/var/lib/systemd/pstore/console-ramoops-0` before the next reboot, which overwrites it.

## Open

- Redistribution terms of the firmware: <https://github.com/radxa-pkg/aic8800/issues/109>
- The vendor kernels' own drivers (longanpi-4b, sun60iw2) read the same firmware directories.
- Board tests: only the reComputer RK3576 can be tested here.
- Built as real kernels so far: rk35xx vendor 6.1, rockchip64 edge. The other families are committed but unbuilt: CI builds them (user, 2026-12-28).
- PRs opened 2026-12-28, merge in this order: firmware <https://github.com/armbian/firmware/pull/170>, drivers <https://github.com/armbian/drivers/pull/5> (merge commit, no squash), then armbian/build (no draft yet).
- Pushing to the fork branches `aic8800-sdk-v5` and `aic8800` changes these PRs.
- `drivers_network.sh` is pinned to the PR's head commit, from armbian/drivers itself: GitHub serves it through `refs/pull/5/head`, so no fork URL is needed. If the PR gets new commits, move the pin.
- After the merges: optionally move the pin to the merge commit; point `common-rpardini.conf` back to upstream firmware.
- CI of armbian/drivers uses armbian/build `main`: its aic8800 jobs fail until the armbian/build PR is merged.
- The user builds and tests the full vendor image.

## reComputer RK3576, edge 7.4 (2026-12-28)

- OK: upgrade from a DKMS image, autoload, firmware from `aic8800/SDIO/aic8800D80`, same Wi-Fi and Bluetooth MACs as with DKMS and over two boots, scan on 2.4 and 5 GHz, Bluetooth attach and scan, without `aic8800_btlpm_sdio`.
- OK: association on 5 GHz (WPA2, netplan), iperf3 134 Mbit/s to the board and 296 from it, AP mode starts on channel 6 (no client joined), Bluetooth LE mouse (MX Master) pairs with stock BlueZ 5.82 and gets its input devices.
- Not tested: Bluetooth audio, suspend, a client on the AP.
- Unloading the modules and loading them again fails with -123 until the SDIO host is re-bound or the board reboots. The DKMS driver does the same.
- Trap: `request_firmware()` adds the file name to the devres of the device it gets. With SDIO function 1 from `aic8800_bsp`, `aic8800_fdrv` can't bind to it ("Resources present before probing"). Use the `aic-bsp` platform device.
- Backup of the old kernel and firmware on the board: `/root/aic8800-backup`.

## reComputer RK3576, vendor 6.1.172 (2026-12-28)

Installed next to edge on the same system (user's choice), with mainline U-Boot and the edge boot script.

- `/boot/armbianEnv.txt` changes: `fdtfile=rockchip/rk3576-recomputer-rk3576-devkit.dtb`, `overlay_prefix=recomputer-rk3576-devkit rk3576`, `extraargs=console=ttyFIQ0,1500000n8`.
- Back to edge: copy `/root/aic8800-backup/armbianEnv.edge.txt` over it and point `/boot/{Image,uInitrd,dtb}` back as in `boot-links.edge.txt` there.
- OK: autoload, same MACs as edge, scan, 5 GHz association, iperf3 125 Mbit/s to the board and 262 from it, AP mode starts, Bluetooth attach on `/dev/ttyS4` without `aic8800_btlpm_sdio`, the mouse reconnects with stock BlueZ 5.82.
- OK, confirmed by the user: the mouse moves, clicks and scrolls; Bose QC35 II paired fresh, clean A2DP playback (SBC), microphone and playback in call mode (HFP). PipeWire 1.4.2 from Debian.
- Not tested: suspend, a full vendor image built with these changes.
- Seeed's `fcs960k-aic-bluez` is dropped (2026-12-28): both devkits' vendor branches use the `aic8800-bluetooth` extension. Untested on the RK3588 devkit.
- Test setup left on the board (user: no cleanup): PipeWire and WirePlumber as temporary units `aic-pipewire` / `aic-wireplumber` (gone after a reboot; Debian's user units refuse root), linger for root, `/root/.config/wireplumber`.
- Firmware for test images: `common-rpardini.conf` points to the fork branch `aic8800-sdk-v5`; go back to upstream when the firmware is merged.

## reComputer RK3576, vendor-next 6.12.81 (2026-12-28)

- First boot froze when `panfrost` loaded (UART: last line `panfrost 27800000.gpu: clock rate = 198000000`), before the AIC8800 driver. Not an AIC8800 problem.
- Cause: installed live without the overlay that vendor-next images enable by default (`DEFAULT_OVERLAYS="rockchip-rk3576-panfrost-gpu"`); the base device tree describes the GPU for the Mali driver. `/boot/armbianEnv.txt` needs `overlays=rockchip-rk3576-panfrost-gpu`. Boots with it; now set on the board.
- One time from the U-Boot prompt: `setenv overlays rockchip-rk3576-panfrost-gpu; boot`.
- OK with the overlay: autoload, same MACs as on the other kernels, scan, 5 GHz association, iperf3 128 Mbit/s to the board and 302 from it, AP mode starts, Bluetooth attach, mouse and headset reconnect with stock BlueZ 5.82, clean A2DP playback (confirmed by the user). No kernel warnings; no build warnings from the driver.
- Not tested: call audio, a client on the AP, suspend, a vendor-next image, vendor-next's own U-Boot (the board has mainline U-Boot).
- Going back to vendor 6.1 or edge: remove the `overlays=` line, links and settings as in `boot-links.*.txt` / `armbianEnv.*.txt` in `/root/aic8800-backup`.
