<!-- notes: excerpt of old text -->
# K30: microSD tests (the slot does not work on this unit)

Cut out of the old K30 note; only the three SD sections are here. Full text: `git show 060292b:notes/kernel/rk3588-meko-r58x-pro.md`.
As written then: check [README.md](README.md) for what is true now.

### SD tests (2026-11-18)

- Native card detect (sdmmc_det, GPIO0_A4) doesn't fire on hot-plug while dw_mmc is runtime-suspended: the IRQ count stays 0. With `cd-gpios = <&gpio0 RK_PA4 GPIO_ACTIVE_LOW>` plus a GPIO-function pinctrl group (as on rock-5a and OPi 5), detection works.
- The card never answers: CMD0 goes out, then CMD8 and all CMD55 return -110 at 400/300/200 kHz. `vcc_3v3_s0` is on and `vccio_sd_s0` is at 3.3 V. The data/cmd lines (GPIO4_D0/D1/D4) twitch on insert.
- The SoC's `sdmmc_pwren` (GPIO0_A5) is used by spi2m2 (the PMIC), so it's not that.
- User: SD worked on the vendor OS, but only in slow mode. No Armbian DT for this family ever had sdmmc.
- **Decision (user):** drop sdmmc from v1. Keep the cd-gpios variant for when it's revisited. Next ideas: dump the vendor kernel's GPIO and regulator state with a card inserted, and look for a switched VDD or a level shifter enable.

### SD revisited (2026-12-02)

- The Armbian Meko DTs never had `&sdmmc`; the block tried on 2026-11-18 came from vendor `rk3588-blueberry-edge-v12.dtsi` (vqmmc only, no vmmc, no cd-gpios, SDR104 at 150 MHz).
- **Likely cause of the CMD8/CMD55 timeouts: no card power.** The sibling R58-4x4 vendor DT (`rk3588-blueberry-r58-4X4.dtsi`) has an always-on `vcc_sd` on GPIO0_D5 (its pinctrl points at GPIO2_C6, a vendor slip; Armbian's R58-4x4 DT uses it as `vmmc-supply = <&vdd_3v3_sd>`). In edge-v12, GPIO0_D5 is the `power-on_gpio` of a `rockchip,modem` node (the Pro has no modem), so the vendor kernel drives it high, and SD works there. Nothing drives it on mainline. Unverified (no schematic; board was offline).
- DT (user decisions): `vcc3v3_sd` fixed regulator on GPIO0_D5 (active high, vin `vcc_3v3_s0`, pinctrl `sd_pwren`, pull_none); `cd-gpios` GPIO0_A4 active low with the GPIO mux `sdmmc_det_pin` (pull_up, no schematic); `cap-sd-highspeed` only, no UHS (user: long internal flat cable, vendor only worked "slow"); `mmc1` alias. CHECK_DTBS W=1 clean; dt-check-style only the documented exceptions.
- Test plan: boot with a card in (`dmesg | grep mmc`, `cat /sys/kernel/debug/gpio` for GPIO0_D5 high, `vcc3v3_sd` enabled in `/sys/kernel/debug/regulator/regulator_summary`), read speed (`dd` 1 GiB direct), then hot-plug after the controller has idled (remove, reinsert, `dmesg`). If the card still doesn't answer: check GPIO0_D5 under the vendor kernel (`vendor` extlinux entry) with a card in.

### SD tests (2026-12-04, local v3 SD DT, edge 7.4-rc5)

Board on edge 7.4-rc5 (Armbian dtb, SD nodes identical to local v3). Live tests only, no reboot; tools: tracefs `mmc:mmc_request_*`, `regulator:*`, `gpio:*` (board copies `/root/sd-trace-{1,2}.txt`), rebind `fe2c0000.mmc` on `dwmmc_rockchip` to re-run init, `busybox devmem`. Cards: a black SanDisk and an AmazonBasics (the user says both are known good).

- **cd-gpios (GPIO0_A4, active low): works.** The IRQ fires on insert, removal and swap while dw_mmc is runtime-suspended.
- **GPIO0_D5 is not the card power.** The regulator toggles as expected (GPIO 541), but with D5 forced to input/low (GPIO0 `DDR_H` bit 13, `0xfd8a000c`) the SanDisk behaves exactly the same. So the 12-02 `vcc3v3_sd` guess is wrong for the Pro.
- SanDisk, GPIO0_A0 low (mainline default: unclaimed, input, low): CMD0 OK, CMD8 `0x1aa`, CMD55 OK, ACMD41 (`0x48300000`) always returns OCR `0x00ff8000` with busy bit 31 never set, so `Card stuck being busy` / -110 at 400/300/200 kHz; each CMD55 after an ACMD41 times out once first. Note the core's power cycle is only ~1.3 ms off (useless anyway with D5).
- AmazonBasics, GPIO0_A0 low: no answer at all (CMD8/CMD55 -110), the 11-18 symptom.
- **GPIO0_A0 high** (vendor edge-v12 drives it as the fake `rockchip,modem` `reset_gpio`; held with `gpioset -z -c gpiochip0 0=1`): the AmazonBasics card answers CMD8/CMD55/ACMD41 inquiry, then the next round gets CRC (-84) and response errors (-5) even at 200 kHz. A 3 s A0-low cycle changes nothing.
- Drive strength on GPIO4_D0–D5 (VCCIO2 IOC `0xfd5fb098` D0–D3, `0xfd5fb09c` D4/D5, 4 bits per pin, default level 2 = 8 mA; written right after `bind`, since only the driver core applies pinctrl): **level 0** = every response CRC-fails (the card does answer, `0x1aa` visible); **level 3 (A0 high)** = clean commands, ACMD41 completes, the card **enumerates** (`mmc1:b368 SMI-S 1.00 GiB`, manfid 0x04, date 2001, "lacks mandatory switch function"; odd ID, maybe the card or a bad read) at 25 MHz 4-bit legacy, then CMD17 data reads fail and the card stops answering altogether (CMD17/13/12 -110), also when re-initialised and dropped to 400 kHz via `/sys/kernel/debug/mmc1/clock`.
- Reading: the card answers while idle and drops off once it has to do real work, which looks like **brown-out (card VDD weak or backfed through the 3.3 V pull-ups)**, not cable timing. GPIO0_A0 affects the SD path (a load switch or level shifter on the SD daughterboard?), but doesn't fully explain it. The vendor `&sdmmc` has no vmmc, and all of the vendor RK806 always-on rails are also on in mainline.
- Board restored: GPIO0_A0 back to input, pinctrl back to 8 mA, trace events cleared.
- **The vendor premise was wrong:** vendor 6.1 (rk-6.1-rkr7.2) has no driver for `rockchip,modem`, so nothing drives GPIO0_D5/A0 there. The vendor and mainline `sdmmc` setup is identical (controller node, pinctrl pull-up/drive level 2, vqmmc); there's no io-domain config in either DT. The user's own Armbian vendor patch `userpatches/kernel/rk35xx-vendor-6.1/mekotronics-rk3588-fixes-for-SD-card-slow-but-works.patch` (2025-01) only drops `sd-uhs-sdr104` ("10cm-long flat cable").
- **Vendor boot (2026-12-04, `vendor` entry, extlinux backup `extlinux.conf.bak-20261204-pre-vendor-sd`):** GPIO0_D5 unclaimed, input, pull-up → reads high; GPIO0_A0 unclaimed, input, pull-down → low; SD pins 8 mA; native `sdmmc_det`. With the black SanDisk inserted: **same failure as mainline**: `error -123`, then `card never left busy state` / -110 at 400/300/200 kHz, 5 rounds. Dumps on the board in `/root/sd-vendor/`. Board back on `default edge` (7.4-rc5) afterwards.
- Vendor, white SanDisk EVO (the user remembers it working once): same, `error -123` then `card never left busy state` / -110. The user says the 2025-01 "slow but works" patch was tested on **this** R58X-Pro, so SD worked on this unit once: suspect the flat cable / SD daughterboard (seating, damage) or the card power on it.
- **Conclusion: SD on this R58X-Pro unit doesn't work on vendor either; not a mainline DT/driver problem.** Likely hardware (SD daughterboard/flat cable, card power), or the 2025 patch was tested on another Meko board.
- (Superseded by the vendor result below) Next (needs the user): multimeter on microSD pin 4 (VDD) vs pin 6 (GND) with A0 low/high; vendor boot with a card in (does SD work, GPIO0 DR/DDR/EXT, IOC drive on GPIO4_D, mmc clock/timing in `/sys/kernel/debug/mmc1/ios`). v3: decide after those (user); until then the local v3 / Armbian `vcc3v3_sd` on D5 is known wrong (both dropped later that day).

