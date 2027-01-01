<!-- notes: excerpt of old text -->
# U8: board tests

Excerpts of the old single note, as written at the time; later entries supersede earlier ones (eg. "Not flashed" for the Edge 2).
Removed: the state, design and history. Full text: `git show 7ff5e82:notes/u-boot/rockchip-download-key.md`.

## Board test (2026-12-14): PASS

R58X-Pro, Armbian build from `extensions` (user pushed + ran `EXT=rkusbboot` on the x13s), MaskROM via the mw.l line,
old U-Boot on eMMC. Key held: `download key: button-recovery pressed` → `entering download mode ...` → reset → MaskROM
(RAMBOOTed again, same build, `Trying to boot from RAM`; a lost flag would have booted the eMMC U-Boot). Released:
`download key: button-recovery released`, autoboot. Log: `rk3588/meko-r58x-uart-logs-ramboot-with-and-without-button.txt`.
ums action (2026-12-14, PASS): Armbian test commit "Recovery key runs ums" (`recovery-action = "ums"` in the
-u-boot.dtsi, maybe discarded later) + usbdp_phy0 high-speed fix: key held → `running "ums 0 mmc 0" ...`, UMS LUN 0 =
eMMC, spinner running; host (x13s): `2207:0010` "USB download gadget", `sda` 122142720 blocks (= 0x747c000, 58.2 GiB) with `sda1`, high-speed. Not tested: rockusb action, ADC opt-in path, HANG_TO_BROM (RK3568: tested by hand at the prompt 2026-12-29).

## Edge 2: `ums` needs the hub port's power switch on (user, 2026-12-29; override works)

- MaskROM works with the hub switch off; `ums 0 ...` doesn't. The R58X-Pro and the reComputer do `ums` with the switch off.
- Theory: no VBUS from the hub -> the USB2 PHY reports bvalid = 0 -> dwc3 doesn't connect. U-Boot's `phy-rockchip-inno-usb2.c` neither checks nor
  overrides it. The USBDP PHY driver's bvalid override (RK3576/RK3588) is `__maybe_unused` and never called, so that isn't the difference.
- Open: do the other two feed their own VBUS (USB-C + fusb302 + `vcc5v0_otg`; the Edge 2 OTG port, also USB-C, has no such supply in its DT), or
  do the SoC defaults differ? The user can't measure VBUS.
- Test, hub switch off, approved by the user (reads on all three, write on the Edge 2):
  - bvalid status: Edge 2 `md.l 0xfdca00c0 1` bit 9; R58X-Pro `md.l 0xfd5d00c0 1` bit 6; reComputer `md.l 0x2602e080 1` bit 0
  - Edge 2 override: `mw.l 0xfdca0008 0xc000c000` (vendor 6.1 `bvalid_grf_sel` = { 0x0008, 15, 14, 0, 3 }), then `ums 0 mmc 0`
- If confirmed, the fix goes in Armbian, Edge 2 only (user); not in U8, not upstream.
- **Results, 2026-12-29, hub switch off:**
  - Edge 2: status 0x00737048; `ums 0 mmc 0` not seen by the host. After the override: status 0x00737859, and the host gets `2207:0010`, 29.1 GB
    disk. Bit 9 stayed 0: the status register seems to show the PHY's own detection, not the overridden value (bit 11 and others did change).
  - Right after the `mw.l`, before the second `ums`, the host saw failing full-speed enumerations: probably the controller left connected by the
    first `ums`. So the patch also drops the override on power off.
  - R58X-Pro: 0x000008c0, bit 6 = 1. reComputer: 0x000000cb, bit 0 = 1. Both report VBUS valid with the hub off. Still open whether the board
    feeds it or it's the SoC's default.
- Fix: Armbian `board_mixtile-edge2/phy-rockchip-inno-usb2-rk3568-otg-force-vbus-valid.patch`, build-tested. To test: `ums` on the new U-Boot with the
  hub switch off, and USB on the OTG port in Linux after `ums` + boot.

## Edge 2 RAMBOOT on v2027.01-rc5, 2026-12-29 (`P9024`, `EXT=rkusbboot`, hub switch off)

- [x] Boots to the prompt, vendor BL31 v1.44. The default env is expected on RAMBOOT (SPL reports the SD as boot device, as on the R35).
  Confirmed 2026-12-29: `/chosen/u-boot,spl-boot-device = "/mmc@fe2b0000"` (SD, no card), hence `Card did not respond` + default env.
- [x] `Pa994` from RAM: `rockusb 0 mmc 0` + `rkdeveloptool rd 3` -> MaskROM (first time on RK3568); Linux 7.4-rc5 boots from eMMC.
- **Flashed to eMMC 2026-12-29** (`Pa994-Hd4dd`, from its own Linux, read back identical, GPT and env unchanged).
  Backup of the first 16 MiB: `runs/backups/mixtile-edge2-emmc-first16MiB-20261229.img`.
  - [x] from eMMC (reboot, no cold boot done): env OK, `ums 0 mmc 0` seen by the x13s (hub off), `rbrom` -> MaskROM, power cycle -> Linux.
  - The saved env boots the NVMe install; from RAM (default env) it boots the eMMC one. Not a regression.
- [x] `ums 0 mmc 0` without the manual override: 29.1 GB disk on the host. After Ctrl+C `0xfdca0008` = 0, so the override is dropped.
- [x] `rbrom` -> `2207:350a`. First run of the RK3568 `rockchip_dnl_flag_retain_on_reset()` hook on a board.
- [x] Recovery key reads `released`.
- [ ] Recovery key **pressed**: can't be tested, the key isn't reachable from outside the case and the user won't open it. Don't ask again. The reset
  part is the same function as `rbrom`; that GPIO0_D6 is really this key is only known from the DT.
- Not flashed; the eMMC still has v2026.10.
- For the U8 cover before v2 goes out: add the Edge 2 `rbrom` result to the "Tested on" part.
- x13s: `build_armbian rpardini-generic uboot BOARD=... BRANCH=edge EXT=rkusbboot ARTIFACT_IGNORE_CACHE=yes` (pulls `extensions` itself with the user's
  SSH agent; it goes on with the old tree if the pull fails). rkusbboot takes the first MaskROM device: only one board at a time.

## reComputer RK3576 RAMBOOT on v2027.01-rc5, 2026-12-29 (`P9024`, vendor BL31 v1.24, hub switch off)

- [x] Boots to the prompt, 8 GiB, env loaded from SPI NOR. (`pca953x gpio@21: Error reading output register` twice, same as on v2026.07.)
- [x] Recovery key (ADC, `button-recovery`): `released`, and `pressed` when held. So the saradc works with its vref from the RK806.
- [x] `rbrom` -> `2207:350e`, through PSCI, without a SoC hook.
- [x] Key held -> `rockusb 0 mmc 0`, seen by the host. `rkdeveloptool ld` calls it "Maskrom" even so; iProduct "USB download gadget" tells them
  apart. Probably because the gadget has bcdUSB 2.00 and rkdeveloptool looks at its low bit (from memory, not checked).
- [x] `rkdeveloptool rd 3` from there -> MaskROM, then rkusbboot boots (second try; the first one failed, see below) (bcdDevice 1.00, no strings); the tool says "Reset Device OK". The UART shows one
  `dwc3-generic-peripheral ...: request ... was not queued to ep1in-bulk` before the reset; cause not looked into, no visible effect.
  - rkusbboot sent usb471 and usb472 ("Done." twice), but no UART output at all, not even from the DDR blob, and the device stayed enumerated.
    After `rbrom` the same command booted fine. Cause unknown: `rd 3` itself (reset with the dwc3 gadget active), or Claude's `lsusb -v` on the
    MaskROM device in between, or a one-off. Repeated without
    `lsusb -v`: U-Boot booted. One failure and one success, so `rd 3` works, but the cause of the first failure isn't proven.
- [ ] Reading/writing the microSD over rockusb.
- [x] New DT: NVMe OK; `ethernet@2a220000` gets a DHCP lease; Linux (6.12 vendor-next) boots from NVMe, both Ethernet links up at 1 Gbps.
- [ ] microSD: no card in the slot. `ethernet@2a230000` not tried in U-Boot.
- [x] **USB host in U-Boot, fixed.** At first only the root hub, while Linux finds the on-board 05e3:0610 hub and a dongle. Suspect: `pca953x gpio@21: Error reading
  output register`; that expander switches `vcc5v0_usb30_host`. v2026.07 prints the same error, but its USB host wasn't tested.
  - Cause (code + `dm tree`): boot-on regulators probe in DT order; `vsys_3v3_exp` (the expander's supply) is last, so the expander isn't powered
    when `vcc5v0_host` / `vcc5v0_usb30_host` ask for their GPIO, and they aren't retried. Also GPIO_HOG was off, so the hub reset hog did nothing.
  - Fix in Armbian (**board-tested OK 2026-12-29**, `Pa994`, RAMBOOT: no expander errors, both hubs, dongle, USB 3 stick at 5 Gb/s; core
    init about 0.4 s faster without the I2C timeouts): `gpio-pca953x-enable-vcc-supply.patch`, 5 ms startup delay, GPIO_HOG=y. The driver patch is generic, a candidate for upstream (ask the user).
- **Flashed to SPI 2026-12-29** from Linux (`flashcp -p`, `Pa994-Haa3a`, no backup, user's choice); read back identical, env at 0xc00000 unchanged.
  - [x] Cold boot from SPI: `Pa994-Haa3a`, env OK, no expander errors, key `released`, Linux from NVMe, both Ethernet links up.
  - [x] From SPI, after a power-off: Recovery key held at power-on -> rockusb, `rd 3` -> MaskROM (bcdDevice 1.00), power cycle -> normal boot.
  - reComputer done, except microSD and the second Ethernet port in U-Boot.
- U8 cover: add the reComputer results (rbrom, key, rd 3) before v2 goes out.


### R58X-Pro (RK3588), updated series, RAMBOOT 2026-12-29

- `P8d98-H1b10`, from RAM (`EXT=rkusbboot`), hub power switch off. eMMC not written, it still has the 2026-12-25 build (`P6eab`, no `rbrom`).
- [x] env from eMMC OK; key `released` -> prompt
- [x] `rbrom` -> MaskROM (`2207:350b`, bcdDevice 1.00)
- [x] Recovery key held -> `pressed` -> MaskROM
- [x] `rockusb 0 mmc 0` (bcdDevice 7e.b1), `rkdeveloptool rd 3` -> MaskROM
- Same `request ... was not queued to ep1in-bulk` line on `rd 3` as on the reComputer, so not RK3576-specific; harmless here, cause not looked into.
- **Flashed to eMMC 2026-12-29** from Linux on NVMe (`P8d98-H1e62`, read back identical, GPT and env unchanged).
  Backup of the first 16 MiB: `runs/backups/r58x-pro-emmc-first16MiB-20261229.img`.
  - [x] from eMMC: starts, env OK, `rbrom` -> MaskROM, power cycle -> Linux from NVMe. Key and `rd 3` were tested from RAM; not repeated from eMMC.
- R35 not tested with the updated series: board away (user, 2026-12-29).

### `request ... was not queued to ep1in-bulk` on `rd 3`: old, harmless (code read, 2026-12-29)

- `rockusb_tx_write()` calls `usb_ep_dequeue()` on the IN request before queueing every reply, in case the previous one is still pending; the return value is ignored.
- Nothing pending (eg. the first reply): dwc3's `dwc3_gadget_ep_dequeue()` doesn't find it in its lists and logs that error. The reply is then queued normally.
- In f_rockusb since bf2b72bef14 (2017), copied from f_fastboot (bc9071c9f31, 2015). The series doesn't touch it; we only see it because `rd` is the first command we send.
- Expected with other commands, too, and without patch 7 (not tested). A fix would be a separate usb: gadget patch, not part of this series.

