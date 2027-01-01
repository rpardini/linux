<!-- notes: old text, kept as is -->
<!-- Opened 2026-12-28: https://github.com/armbian/drivers/pull/5 . armbian/drivers, base main, head rpardini:aic8800
Replace armbian/firmware#NNN: it is 170.
Title: Unified AICSemi AIC8800 driver (SDIO and USB, from radxa-pkg/aic8800) -->
#### Unified AICSemi AIC8800 driver (SDIO and USB, from radxa-pkg/aic8800)

- Goal: build the AIC8800 driver with the kernel, instead of DKMS packages that are downloaded and built in each image
- Needs the firmware from armbian/firmware#NNN
- Import of [radxa-pkg/aic8800](https://github.com/radxa-pkg/aic8800) `main` at [`d0b8883ce132`](https://github.com/radxa-pkg/aic8800/commit/d0b8883ce132d1d80b81ba1677a62ddf1f1d2cd9) (AIC SDK V5.0) with its history, as `aic8800/{sdio,usb,pcie}`
  - Firmware is filtered out of the history, including the C arrays
  - `pcie/` is imported but not built
- Radxa's `debian/patches`: one commit each, with the original authors
- Open Radxa pull requests, with the original authors: [106](https://github.com/radxa-pkg/aic8800/pull/106), [110](https://github.com/radxa-pkg/aic8800/pull/110), [111](https://github.com/radxa-pkg/aic8800/pull/111), [112](https://github.com/radxa-pkg/aic8800/pull/112), [114](https://github.com/radxa-pkg/aic8800/pull/114), [121](https://github.com/radxa-pkg/aic8800/pull/121), [129](https://github.com/radxa-pkg/aic8800/pull/129) to [135](https://github.com/radxa-pkg/aic8800/pull/135)
  - Not taken: 113 (draft, overlaps 130 and 131), 119 (optional feature, off by default), 125 (the USB ID is already there), 126 (PCIe), 101 (superseded)
- More USB IDs (AIC8800FC, TP-Link, Tenda, Mercusys) from [Shadowrom2020/aic8800-dkms](https://github.com/Shadowrom2020/aic8800-dkms/tree/3b26528cc08db47b8fbfe4c6cfbad0dfe458d527)

#### Changes for the in-kernel build

- Symbols `AIC8800_SDK_SDIO`, `AIC8800_SDK_USB`, `AIC8800_SDK_BTUSB`, in `drivers/net/wireless/aic8800_sdk`. Module names are the ones the DKMS packages install
- Kept apart from the drivers proposed upstream ([Wi-Fi v6](https://lore.kernel.org/r/cover.1797474519.git.yanli.yang@bedmex.com), [Bluetooth v5](https://lore.kernel.org/r/cover.1790235697.git.yanli.yang@bedmex.com)): own driver names and symbol prefixes, and the SDIO driver can't be enabled together with them
- Firmware through `request_firmware()`, from `aic8800/{SDIO,USB}/<chip>/`
- SDIO defaults are what Armbian's boards set in modprobe.d: `custregd=0 ps_on=0 aicwf_dbg_level=0`. USB defaults are unchanged
- Fixes: radiotap header in monitor mode, 32-bit format warning

#### Merging

- Please use a merge commit, not a squash: the import and the patches keep their authors that way
- Order: armbian/firmware#NNN, this PR, then the armbian/build PR
- **CI fails until the armbian/build PR is merged.** The six jobs that list `aic8800` build with armbian/build `main`, which does not add this driver yet, so `check-modules.sh` reports its modules as missing

#### Tests

reComputer RK3576 (AIC8800D80, SDIO), rockchip64 edge 7.4.0, rk35xx vendor 6.1.172 and rk35xx vendor-next 6.12.81:

- [x] All three kernels build, vendor and vendor-next with `CONFIG_WERROR=y`
- [x] Loads at boot; same Wi-Fi and Bluetooth addresses as with the DKMS driver
- [x] Scan, 5 GHz WPA2; iperf3 to / from the board: 134 / 296 Mbit/s on 7.4, 125 / 262 Mbit/s on 6.1, 128 / 302 Mbit/s on 6.12
- [x] AP mode starts (no client joined)
- [x] Bluetooth with Debian's BlueZ: LE mouse on all three kernels, headset playback on 6.1 and 6.12, microphone on 6.1
- [ ] USB devices, AIC8800, AIC8800DC, AIC8800D80N, AIC8800D80X2: not tested. Testers are welcome
- [ ] Other kernel families: not built yet

Known limit, same as the DKMS driver: after unloading the SDIO modules they can't be loaded again until a reboot.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
