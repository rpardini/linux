# AIC8800: from DKMS to armbian/drivers
<!-- todo: fix the SDIO driver panic on card removal (follow-up PR) -->

AIC8800 Wi-Fi/BT is built with the kernel by `drivers_network.sh` (`driver_aic8800`), like `swt6621s`.
The DKMS extensions (`radxa-aic8800`, `brostrend-aic8800-dkms`) are deleted. It has no topic ID.

## Resume here

State checked on 2027-01-01 (GitHub and the local clones):

- All three PRs are merged, on 2026-12-30: [armbian/build#12160](https://github.com/armbian/build/pull/12160),
  [armbian/drivers#5](https://github.com/armbian/drivers/pull/5), [armbian/firmware#170](https://github.com/armbian/firmware/pull/170).
- `drivers_network.sh` on `extensions` still pins armbian/drivers `08a765728462` (the PR's head).
  - Optional: move the pin to the merge commit (`d3acb57` on `drivers-armbian/main`).
- `common-rpardini.conf` has no active firmware override left (it pointed to the fork branch for test images).
- The user builds and tests the full vendor image: no result recorded.

## TODO: SDIO driver panics if the card goes away with a command queued (2026-12-29)

Not now (user). Vendor code, not caused by the Bluetooth fix. Trace: `/opt/linuxdev/dumps/aic8800/panic-1.txt` (not in git).

- Trigger: `ip link set wlan0 down`, then at once unbind `2a320000.mmc` from `dwmmc_rockchip` (vendor-next 6.12.81).
  - Normal boots don't do this.
- Oops in `cmd_mgr_task_process+0x174`, address `dead000000000108`: a second `list_del()` of the same command.
- Cause, `sdio/aic8800_fdrv/rwnx_cmds.c`: at teardown `cmd_mgr_drain()` removes the queued commands and completes them.
  - The worker takes that for a reply and removes its command again. `cmd_mgr_queue()` has the same pattern.
- Fix to port by hand: the USB driver's "aic8800: fix-usb-timed-out-cmd-retire" (<https://github.com/radxa-pkg/aic8800/pull/131>, open).
  - And its follow-ups where they apply: `fix-usb-rejected-cmd-free`, `fix-usb-wake-lock-owner`, `fix-usb-dropped-scan-start`,
    `fix-usb-cmd-worker-stop`. Wake lock and timeout code differ on SDIO.
- Suspected second bug, from reading the code only: `rmmod aic8800_fdrv_sdio` after an unbind.
  - `aicwf_sdio_remove()` frees `sdiodev`, `aicwf_sdio_exit()` still uses `g_rwnx_plat->sdiodev`.
- armbian/drivers#5 is merged, so the fix needs a follow-up PR; the pin in `drivers_network.sh` moves with it.
- Test: repeat the trigger with the UART watched.
  - `sync` first (the panic left freshly written files at 0 bytes). No `rmmod` after the unbind until the second bug is fixed.
  - Copy `/var/lib/systemd/pstore/console-ramoops-0` before the next reboot, which overwrites it.

## Where things are

| What | Where |
|---|---|
| Driver | worktree `armbian-drivers-aic8800`, branch `aic8800`: folder `aic8800/{sdio,usb,pcie}` (PCIe imported, not wired) |
| Firmware | worktree `armbian-firmware-aic8800`, branch `aic8800-sdk-v5`: `aic8800/{SDIO,USB}/<chip>/` |
| Build | `armbian-build`, branch `extensions`: lib, `aic8800-bluetooth` extension, kernel configs, boards |

- Source: Radxa SDK V5.0 (`radxa-pkg/aic8800`) with its Debian patches, plus open Radxa PRs and USB IDs from `Shadowrom2020/aic8800-dkms`.
- Kernel dir and symbols are `aic8800_sdk` / `AIC8800_SDK_*`, so they don't clash with upstream or the Orange Pi / sunxi vendor copies.
- `AIC8800_SDK_SDIO` turns itself off when upstream's `AIC8800_WLAN_SUPPORT` or `BT_AIC` is on.
  - `!FOO` is not enough for that in Kconfig (`!m` = `m`).
- SDIO Bluetooth is on a UART: extension `aic8800-bluetooth` with `AIC8800_BT_UART`. USB Bluetooth needs nothing.
- `aic8800_btlpm_sdio` is needed for the ordering: unblocking its rfkill uploads the firmware or waits for the upload.
  - Without it `hciattach` could run during the upload (iav's review of armbian/build#12160, see [log.md](log.md)).
- Sophgo (`sophgo-sg200x-aic8800.sh`): not touched (user). Its comment still says btlpm only adds an rfkill.
- Seeed's `fcs960k-aic-bluez` is dropped: both devkits' vendor branches use `aic8800-bluetooth`. Untested on the RK3588 devkit.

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

## Open

- Redistribution terms of the firmware: <https://github.com/radxa-pkg/aic8800/issues/109> (open on 2027-01-01).
- The vendor kernels' own drivers (longanpi-4b, sun60iw2) read the same firmware directories.
- Board tests: only the reComputer RK3576 can be tested here.
- Built as real kernels, as recorded 2026-12-28: rk35xx vendor 6.1, rockchip64 edge. CI builds the other families (user, 2026-12-28).
  - Not checked since whether CI built them.
- Upstream drivers, as recorded 2026-12 (not checked on lore on 2027-01-01):
  - Wi-Fi v6, changes requested: <https://lore.kernel.org/r/cover.1797474519.git.yanli.yang@bedmex.com>
  - Bluetooth v5, open comments: <https://lore.kernel.org/r/cover.1790235697.git.yanli.yang@bedmex.com>

## Files

- [tests.md](tests.md): results on the reComputer RK3576 per kernel, traps, test setup left on the board.
- [pr-firmware-170.md](pr-firmware-170.md), [pr-drivers-5.md](pr-drivers-5.md): the PR texts as opened.
- [log.md](log.md): history, the review round of armbian/build#12160.
