<!-- notes: old text, kept as is -->
<!-- Opened 2026-12-28: https://github.com/armbian/firmware/pull/170 . armbian/firmware, base master, head rpardini:aic8800-sdk-v5
Title: aic8800: update SDIO and USB firmware to the V5.0 SDK (January 2026) -->
#### aic8800: update SDIO and USB firmware to the V5.0 SDK (January 2026)

- Goal: one firmware set for the AIC8800 driver that moves from DKMS into Armbian's kernels (PRs for armbian/drivers and armbian/build follow)
- Source: [radxa-pkg/aic8800](https://github.com/radxa-pkg/aic8800/tree/d0b8883ce132d1d80b81ba1677a62ddf1f1d2cd9/src) `5.0+git20260123.5f7be68d-12`, the files its `aic8800-firmware` package installs
- Updated (38 files): AIC8800 and AIC8800DC (SDIO and USB), AIC8800D80 (USB)
- New (73 files): AIC8800D80N and AIC8800D80X2 (SDIO and USB), AIC8800DLN (USB), more AIC8800D80, AIC8800DC and AIC8800 files that newer drivers ask for
- TX power files for TP-Link, Tenda and Mercusys USB adapters, from [Shadowrom2020/aic8800-dkms](https://github.com/Shadowrom2020/aic8800-dkms/tree/3b26528cc08db47b8fbfe4c6cfbad0dfe458d527)
- No file is removed or renamed. The existing AIC8800D80 SDIO files and all of `PCIE/` are unchanged


#### Tests

- [x] reComputer RK3576 (AIC8800D80, SDIO), Linux 7.4 and vendor 6.1, with the new driver: Wi-Fi and Bluetooth work
- [ ] AIC8800, AIC8800DC, AIC8800D80N, AIC8800D80X2 and all USB devices: not tested

🤖 Generated with [Claude Code](https://claude.com/claude-code)
