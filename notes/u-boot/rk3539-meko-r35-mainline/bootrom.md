# R35 mainline U-Boot: BootROM, loader and DDR reference
<!-- notes: excerpt of old text -->

Cut from the old UA4 note; removed: the test rounds, decisions and build notes (now in `README.md` and `log.md`).
Full text: `git show ac2fc80:notes/u-boot/rk3539-meko-r35-mainline.md`.

## DDR, factory blobs (rkbin)

- Rockchip rkbin: `rk3538_ddr_1184MHz_v1.03.bin`, `rk3538_bl31_v1.04.elf`, `rk3538_bl32_v1.05.bin` (not used:
  BL31-only), `rk3538_{rboot,dboot}_v1.00`, `rk3538_spl_v1.02`, `rk3538_usbplug_v1.00`, `RKBOOT/RK3538MINIALL.ini`.
- Factory idblock (`RKNS` v2): rboot @0xfafe4000, DDR @0xfafd1000, vendor SPL @0x03d00000. Mainline skips rboot
  (BootROM → DDR blob as `ROCKCHIP_TPL` → SPL), per Kwiboo's doc.
- Factory DDR = `a6c7176952` v1.02 built 26/04/10 (custom, not in rkbin; rkbin v1.02 is the same commit).
  `ddrbin_tool.py -g` diff vs rkbin v1.02: only **`lp3_freq=933`** (rkbin 1056) and **`lp3_odten_freq_mhz=1056`**
  (rkbin 333, i.e. LPDDR3 ODT never on). Rockchip v1.02→v1.03 only changes DDR3/DDR4 params (not LPDDR3).
- DDR blob UART defaults (v1.03): uart0 m0, 1500000, `0xfdc50000`: no change needed.
- Factory BL31 v1.02 (rkbin now v1.04: CPU/GPU freq tables, PMUMCU bus idle).

## Lore on dboot/rboot (2026-12-11)

- `EXT=rkusbboot` sent usb471 (= bare DDR blob) + usb472: nothing on UART, not even the DDR blob.
- Cause: RK3538 BootROM needs Rockchip's `rk3538_dboot_v1.00.bin` as the first 471 stage (loaded at 0xfafe4000), which
  then takes the DDR blob (linked at 0xfafd1000) as a second 471 stage. `RK3538MINIALL.ini`: CODE471 NUM=2. All other
  RK35xx/RV11xx loaders send only the DDR blob. rkusbboot only does one 471 + one 472.
- Lore (`lore/search/rk3538.mbx`, `rboot.mbx`):
  - Kwiboo, 2026-07-13, "fix boot from SDMMC on RK3576" <b09297f9-f22d-493a-974f-47749955e532@kwiboo.se>: "For e.g.
    RK3572 and RK3538 there may be dboot/rboot blobs needed prior to ddr-init, along with choosing to load SPL to a
    different DRAM address"; maybe a future binman rkimage etype.
  - Kwiboo, 2026-10-22, "RK3572 / OK3572-C support on top of your rk3562 branch"
    <eb5ff808-d165-44f4-8620-48d68028ff71@kwiboo.se>: he uses boot_merger with `RK3572MINIALL-ramboot.ini` in his
    build/test workflow: https://github.com/Kwiboo/scripts/blob/main/u-boot/RK3538MINIALL-ramboot.ini (exists for RK3538:
    471 = dboot + usb471, 472 = usb472; also `CREATE_IDB` → `u-boot-rockchip-idblock.bin` = rboot + DDR + SPL, which his
    u-boot.sh dd's at 32 KiB *over* u-boot-rockchip.bin; i.e. SD/eMMC boot also wants rboot).
  - Cunhao Lu has RBOOT + DDR + SPL three-stage support for mkimage/binman (RK3572), not posted.
  - Kwiboo/Alexey, 2026-07-24 <e4bcf339-6ced-4f4d-88dd-b033abc431b6@kwiboo.se>: usb472 BootROM CRC is slow; crc=0
    skips it (tested rk3506/rk3528/rk3576/rv1106, "likely" RK3538 2207:351b too).
  - Kwiboo's plan (2026-11-20): rk3538/rk3572 upstream held back pending upstream Linux dt-bindings.
- Test loader (same as Kwiboo's ini; usb471 == rkbin ddr v1.03): `dumps/meko-r35/ramboot/r35-ramboot-loader.bin`,
  `rkdeveloptool db`; Rockchip's own `rk3538_loader_v1.03.102.bin` as a control.


## RKNS UsbHead header

- boot_merger's loader (parsed, scratchpad `rkloader.py`) has **3** usb471 entries: `UsbHead` (2048 bytes, an RKNS
  idblock-v2 header describing the images), dboot padded to 22528, DDR padded to 61440; then usb472. So the RK3538 BootROM
  wants the RKNS header first, even over USB. Header: LDR_HDR 0x66, 471 num/off/esize at 0x19/0x1a/0x1e, 472 at
  0x1f/0x20/0x24, rc4Flag at 0x2c; entry 57 bytes: name UTF-16 @5, data off/size/delay(ms) @45/49/53.

## SARADC ch0 strap and boot-media override

- SARADC (Linux, 13-bit, scale 0.2197 mV): **ch0 = 8191 (full scale, 1.8 V)**, ch1 = 8191 (download key released),
  ch2..7 ~1056-1577.
- Quentin Schulz on the list (rboot.mbx, 2026-08-20, "rockchip: doc: add back to ROM section"): some RK35xx ROMs read
  SARADC ch0 at boot to pick boot media. RK3576 table (https://docs.flipper.net/one/hardware/rk3576/boot-rom):
  full scale (1.708-1.800 V) = mode 11 = "eMMC, USB" (no SD); SD only in modes 8/9/10 (1.165-1.708 V);
  0-0.091 V = USB only. Also forced modes via PMU GRF OS_REG (warm reboot) and OTP.
- Hypothesis (unconfirmed for RK3538): same scheme, R35 straps ch0 to 1.8 V = eMMC then USB; SD never tried.
- **Warm-reset boot-media override works** (2026-12-11): from (RAMBOOT) U-Boot `mw.l 0xfd181000 0xef085a38; reset`
  → BootROM boots the SD card. `0xfd181000` = PMU_GRF os_reg[0] (same reg as BOOT_BROM_DOWNLOAD 0xef08a53c → MaskROM).
  RK3576-style magic `0xEF085A3x` (x = mode), but RK3538 numbering differs: x=a and x=9 → MaskROM (blank eMMC), **x=8 → SD**.
  Cold power-on still follows the SARADC ch0 strap (full scale, no SD). Linux reboot overwrites the reg (0x5242c3xx).
- **Full SD boot chain works** (log `dumps/meko-r35/uart-logs-from-sd.txt`): `rboot start … boot dev id:0x5` (SD;
  factory eMMC = 0x2), `idb addr: 0x40`, DDR v1.03 → `rboot out` → mainline SPL (load addr 0xffffffff is fine) →
  `Trying to boot from MMC2`, FIT hashes OK → BL31 v1.04 → U-Boot proper → extlinux from mmc1 → Linux (vendor 6.1).
  So the Armbian rboot idblock (Kwiboo's ini) is validated from storage; same block goes to eMMC.
  Noise: EFI boot manager `Boot0000 'mmc 1'`/`Boot0001 'mmc 0'` failed (err=-14) before bootstd scan; harmless.
- RK3528 SARADC ch0 strap table (`notes/u-boot/rk3528/rk3528_saradc_pulls.png`, 10-bit ADC, Rup/Rdown):
  L1 DNP/100K=0 USB(MaskROM); L3 100K/27K=228 FSPI-USB; L6 100K/120K=570 eMMC-USB; L7 100K/200K=683 eMMC-SD-USB;
  L8 100K/330K=796 SD-USB; L10 100K/DNP=1023 FSPI-eMMC-SD-USB; L2/4/5/9 blank.
  RK3538 override: mode 8 = SD (matches L8), mode 9 no (blank, matches), mode a no SD (≠ RK3528 L10, and the
  full-scale strap doesn't try SD either) → hypothesis: RK3538 = RK3528 levels except L10 without SD.
  If so, mode 7 (100K/200K ≈ 1.2 V) = eMMC-SD-USB is the resistor mod to aim for; L1 (pull to GND) = MaskROM.
  Cheap checks: override 0x…5a37 (expect SD boot), 0x…5a31 (expect MaskROM even with SD).

## Bad page: the corrupted struct page

- The bad struct page is only bad in its `flags` word: `0x0000000000000c12` (`uart-logs-emmc-mainline.txt`),
  `0x97fffd6000000598` (`uart-logs-panic-1.txt`). The lru list_head is self-linked as init left it. So the low dword is
  a small counter, and the struct page sits at offset 0x80 in a 256-byte block (vmemmap `...4c80`).
- That is the OHCI HCCA layout: `struct ohci_hcca` (256-aligned, memalign'd in U-Boot's malloc area at the top of
  RAM) holds `u16 frame_no; u16 pad1 (=0)` at 0x80 and `u32 done_head` at 0x84. A running OHCI writes the frame number
  every 1 ms. 0xc12 = 3090 frames, 0x598 = 1432 frames, roughly the ms between `usb start` and memblock_free_all. The
  high dword (done_head) `0x97fffd60` in panic-1 is not explained (stale DoneHead writeback?).
