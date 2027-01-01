# UA4 / U7: mainline U-Boot for the Mekotronics R35 (RK3539)

Goal: replace the factory (Android, blueberry "v5") U-Boot on the R35 eMMC with mainline v2026.10 + Kwiboo's
RK3538/RK3539 support, as Armbian board patches. RAMBOOT (usb471/472 via `EXT=rkusbboot`), SD and eMMC boot.
Board/kernel side: `notes/kernel/rk3539-meko-r35.md` (RK17).

## Recovery path (proven 2026-12-11)

- Factory U-Boot `rbrom` → host (x13s, USB-A↔A cable to the same port used for `ums`) sees `2207:351b` (RK3538 MaskROM).
- Backups: `dumps/meko-r35/meko_rk3539_full_emmc_dump.img` (full 14.7 GiB), `extract/idblock-0-8192.img`, `uboot.img`.
- With no valid idblock on eMMC the BootROM should try SD, then wait in MaskROM (user plan: wipe the whole eMMC).

## Sources

- Kwiboo: remote `uboot-kwiboo-contrib`, branch `rk3562` (linear, 316 commits on upstream `v2026.10-957`), reference
  worktree `u-boot-kwiboo-rk3562` (detached). RK3538 block: `0e71722e3df..b08a2bad556` (14 commits, ends with
  `generic-rk3538`). His GMAC test (HACK `79b72d61f45`) ran on an RK3539 TV box: `gmac1` + integrated FEPHY at addr 2.
- UART0 M0 = `0xfdc50000` (mainline numbering) = our console.

## UA4 stack on v2026.10 (until 2026-12-25; now see "Rebase to v2027.01-rc5")

- Base: v2026.10 + one commit with all of Armbian's common `patch/u-boot/v2026.10/*.patch` (branch
  `base/armbian-v2026.10`). Needed: Armbian's `general-rk3588-always-initialize-clocks-in-spl.patch` = Kwiboo's
  `f9260ad69d4`, which shifts the context of his rk3588 sysreset-bind commit.
- Kwiboo, 108 commits, `cherry-pick -x`, **no hand edits** (user: take the full set, minimize our changes): the
  sysreset-bind series `496266ef145..6a9ffb108f2` (20), the whole contiguous RK3562 → RV1106 → RV1126B → RV1103B →
  RK3538 range `6b0fceb7db1~1..b08a2bad556` (71), plus 17 prerequisites found by conflict closure (RK3506 DT/OF_UPSTREAM/
  OP-TEE/FIELD_PREP_WM16/variants, part of the TPL series, `ROCKCHIP_SPL_RESERVE_IRAM` on ARMv7). Script:
  `scripts/62-pick-closure.sh` (pick in Kwiboo order; on conflict add his earlier commits touching the conflicted files).
- On top: `board: rockchip: Add Mekotronics R35` (dts, -u-boot.dtsi, `mekotronics-r35-rk3539_defconfig`).
- Backups of earlier tries: `backup/rk3538-try{1,2,3}`.

## Board files (Kwiboo patterns: `rk3539-mekotronics-r35.dts` on his `rk3538.dtsi`)

- aliases mmc0 sdhci (HS200, 150 MHz), mmc1 sdmmc0 (50 MHz, + `sdmmc0_pwren` GPIO6_A1 in pinctrl, as the kernel;
  maybe why the factory U-Boot never saw the SD), ethernet0 gmac1 (FEPHY addr 2), serial0 uart0.
- dwc3 left at dtsi `dr_mode = "otg"` = peripheral in U-Boot (rockusb/ums); EHCI/OHCI on usb2phy_host = USB host.
- Button: mainline `rockchip_dnl_key_pressed()` reads saradc ch1 (0..30) at boot → MaskROM. Needs ADC +
  `SARADC_ROCKCHIP` (the b08 generic defconfig has `# CONFIG_ADC is not set`).
- defconfig vs generic: MASKROM_IMAGE, ADC/SARADC, BUTTON_ADC, LED_GPIO, GMAC, EHCI/OHCI, XHCI (dwc3-generic host
  half links xhci), CMD_USB/ADC/LED/BUTTON. Extras in Armbian `post_config_uboot_target` (EFI dbg, btrfs, lzo/bzip2/
  zstd, lwIP + wget https, NFS/DNS, ACM), like the R58X-Pro.
- binman warnings `_binman_payload_prop_*` in simple-bin: expected with MASKROM_IMAGE (SPL_RAM_DEVICE payload only
  exists in usb472); `tee-os` missing: BL31-only.

## Armbian (branch `extensions`: "mekotronics-r35: mainline U-Boot v2026.10 with Kwiboo's RK3538/RK3539 support" + "rpardini: conf: rkbin from my fork, branch rk3538-blobs")

- `patch/u-boot/v2026.10/board_mekotronics-r35/kwiboo-rk3538-rk3539.patch` (108-patch mbox, base = Armbian common
  patches; sorts after `general-*`, before mtd/pxe/sata, no file overlap with those), `dt_uboot/rk3539-mekotronics-r35*`,
  `defconfig/mekotronics-r35-rk3539_defconfig`.
- `mekotronics-r35.csc`: BOOTCONFIG, BOOT_SCENARIO=binman, DDR/BL31/ROCKUSB blobs, mainline BOOTSOURCE v2026.10,
  target map incl. usb471/472, `write_uboot_platform` dd at 32 KiB.
- `common-rpardini.conf`: RKBIN_GIT_URL/BRANCH = rpardini/armbian-rkbin `rk3538-blobs` (overridable; local test with
  `RKBIN_GIT_URL=file:///opt/linuxdev/armbian-rkbin`).
- `./compile.sh rpardini-generic uboot BOARD=mekotronics-r35 BRANCH=vendor`: 124/124 patches, deb has
  u-boot-rockchip.bin + usb471/472 (2026-12-11).

## Test plan (user decisions 2026-12-11)

1. RAMBOOT first (`EXT=rkusbboot`, MaskROM via factory `rbrom`), rkbin DDR v1.03 defaults (1056 MHz LPDDR3). If DRAM
   init fails: v1.03 + vendor's `lp3_freq=933`, `lp3_odten_freq_mhz=1056` via ddrbin_tool.
2. Only after RAMBOOT works: the user wipes the eMMC themselves (ask). Then SD, then eMMC boot.
3. U7 (board on top of Kwiboo's own branch, to contribute) after the board works.

## rkbin (clone `armbian-rkbin/`: remotes `rkbin-rpardini`, `rkbin-armbian`, `rkbin-rockchip`)

- armbian/rkbin has no RK3538 files; rpardini fork `master` is from 2022 (84 behind armbian).
- Fork branch `rk3538-blobs` (from armbian/rkbin master; used via RKBIN_GIT_URL in common-rpardini.conf): ddr v1.03, bl31 v1.04, usbplug v1.00,
  `rk3538_spl_loader_v1.03.102.bin` (boot_merger 1.38 under qemu, upstream MINIALL.ini), patch-notes/RK3538_EN.md.
- Rockchip rkbin: `rk3538_ddr_1184MHz_v1.03.bin`, `rk3538_bl31_v1.04.elf`, `rk3538_bl32_v1.05.bin` (not used:
  BL31-only), `rk3538_{rboot,dboot}_v1.00`, `rk3538_spl_v1.02`, `rk3538_usbplug_v1.00`, `RKBOOT/RK3538MINIALL.ini`.
- Factory idblock (`RKNS` v2): rboot @0xfafe4000, DDR @0xfafd1000, vendor SPL @0x03d00000. Mainline skips rboot
  (BootROM → DDR blob as `ROCKCHIP_TPL` → SPL), per Kwiboo's doc.
- Factory DDR = `a6c7176952` v1.02 built 26/04/10 (custom, not in rkbin; rkbin v1.02 is the same commit).
  `ddrbin_tool.py -g` diff vs rkbin v1.02: only **`lp3_freq=933`** (rkbin 1056) and **`lp3_odten_freq_mhz=1056`**
  (rkbin 333, i.e. LPDDR3 ODT never on). Rockchip v1.02→v1.03 only changes DDR3/DDR4 params (not LPDDR3).
- DDR blob UART defaults (v1.03): uart0 m0, 1500000, `0xfdc50000`: no change needed.
- Factory BL31 v1.02 (rkbin now v1.04: CPU/GPU freq tables, PMUMCU bus idle).

## RAMBOOT attempt 1 (2026-12-11): no serial output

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

## RAMBOOT attempt 2 (2026-12-11): works (`dumps/meko-r35/uart-log-rkdeveloptool-1.txt`)

- `rkdeveloptool db r35-ramboot-loader.bin`: dboot 1.00 → DDR v1.03: LPDDR3, 2 CS, 32-bit, 2048 MB, trained at
  324/528/780 → **1056 MHz final** (factory ran 933 MHz) → SPL from RAM (FIT hashes OK) → BL31 v1.04 (OP-TEE absent
  warning, expected) → U-Boot: `Model: Mekotronics R35`, SoC RK3539, 2 GiB, MMC 0 = eMMC, 1 = SD, `eth0: ethernet@fdb50000`.
- bootstd: efi_mgr, SD ("Card did not respond to voltage select! : -110"), eMMC (Android, nothing), USB EHCI → extlinux
  on the Armbian USB stick → vendor 6.1 kernel starts. Log ends at kernel start.
- ethaddr `d6:37:11:f5:6f:b1` (mainline, from cpuid hash; factory/vendor storage gave 22:3c:66:fe:ab:4d).

## U-Boot prompt tests (2026-12-11, `dumps/meko-r35/uart-logs-rkdevtool-commands-2.txt`)

- OK: SD (`mmc info`: SP32G 29.7 GiB, SD HS 50 MHz, 4-bit; the -110 in log 1 was an empty slot), `usb start`/`usb tree`
  (EHCI + SanDisk stick), `led list` (pwr-red on), `ums 0 mmc 1` (host sees it).
- FAIL `dhcp`: "Could not get PHY for ethernet@fdb50000: addr 2". Kwiboo's RK3538 GMAC work sits on upstream next
  (v2026.10-957), which has `58cf22423a0` "net: dwc_eth_qos_rockchip: Do not keep reset controls asserted" (MDIO dead
  while resets asserted), `82d06a3e723` (relax reset deps), `b1b75b67624` (PHY up before DMA SWR; our RMII ref clock
  comes from the integrated PHY), `2aae070fbca` (phy lookup). Picked onto the base as `base/armbian-v2026.10-net`
  (clean); Kwiboo's 108 re-closed on it unchanged (113 commits). Test loader: `dumps/meko-r35/ramboot/r35-ramboot-loader-net.bin`.
- FAIL `adc single saradc 1` (-19): the device is `adc@fdda0000`. Same bug in mainline `rockchip_dnl_key_pressed()`
  (boot_mode.c matches `dev->name` prefix "saradc"; Kwiboo's rk3538.dtsi and upstream rk3399 use `adc@`; rk3588/rk356x
  use `saradc@`). So the button→MaskROM download key does not work as built.
- Kconfig: the Armbian base adds CMD_FILEENV (NEW): run `make olddefconfig` after a defconfig in the worktree build.

## Round 3 (2026-12-11, `uart-logs-rkdevtool-net-commands-3.txt`, loader with the 4 upstream net commits)

- `mii info`: all 32 addresses read 0 → the FEPHY doesn't answer MDIO at all; `dhcp` same "Could not get PHY".
- Linux (vendor 6.1, working end0) register dump: VOCRU (0xfd060000) GATE_CON1 0x73F, SOFTRST_CON1 0x0 (SRST_MACPHY
  bit 10, SRST_P_MACPHY bit 9 released); VO_GRF 0x44=0x8028, 0x4c=0x0400D002, 0x50=0x80000050, 0x54=0 = exactly what
  U-Boot's rk3538_set_clock_selection() writes. clk_summary: clk_in_macphy (mux of xin24m, no gate) owned by
  ethernet-phy@2; pclk_macphy gated even in Linux. Suspect: SRST_MACPHY (PHY node `resets`) asserted in U-Boot, which
  nothing releases (Linux's mdio core does).
- Button: `adc single adc@fdda0000 1` → 8190 (1.80 V) released, 91 (20 mV) pressed: 13-bit SARADC.
  Fix commit "rockchip: boot_mode: Fix download key on newer SARADC" (match rockchip_saradc driver + scale the 10-bit
  KEY_DOWN_MAX_VAL 30 to the ADC resolution → 240). Separate Armbian .patch (user). Loader: `ramboot/r35-ramboot-loader-dnl.bin`.
- Linux under mainline U-Boot: fine. new MAC d6:37:11:f5:6f:b1 (stable across 2 boots), optee probe fails (no OP-TEE,
  harmless). Boot time same as factory U-Boot boots (userspace ~40 s, 22 s of it time-wait-sync); the felt delay is
  pre-Linux (usb472 BootROM CRC, bootstd scanning efi_mgr/SD/eMMC before USB).
- DDR at 1056 MHz (rkbin v1.03 defaults): `stressapptest -M 1200 -s 180 -W` in Linux: PASS, 0 errors, 5.5 GB/s, SoC
  70 °C at the end (2026-12-11).

## Round 4 (2026-12-11, `uart-logs-rkdevtool-net-commands-4.txt`): Ethernet root cause

- At U-Boot prompt VOCRU SOFTRST_CON1 = 0x400 → **SRST_MACPHY asserted** (Linux: 0). After
  `mw.l 0xfd060a04 0x06000000`: `dhcp` bound in 6 ms, `mii info` → PHY 0x02 OUI 0x1A020 model 0x10 rev 1.
- Fix commit "net: dwc_eth_qos_rockchip: Deassert resets of integrated PHY" (probe: reset_get_by_index_nodev on the
  phy-handle node when phy-is-integrated, deassert + free). Loader: `ramboot/r35-ramboot-loader-phyrst.bin`
  (also has the dnl key fix). Still to check: whether the 4 upstream net backports are needed at all.

## Round 5 (2026-12-11, `uart-logs-rkdevtool-net-commands-5-works.txt`): Ethernet + button work

- Loader `r35-ramboot-loader-phyrst.bin` (U-Boot 2026.10-00116-g61d7977d9cf0): `dhcp` bound in 6 ms with no manual
  reset poke; `ping 192.168.66.1` alive. `wget` missing only because worktree builds lack Armbian's
  post_config_uboot_target extras (CMD_WGET, lwIP, https).
- Button held through RAMBOOT: "download key pressed, entering download mode...resetting" → MaskROM (user confirmed).
- Board-tested so far (RAMBOOT): DDR 1056 MHz + stressapptest, SPL/BL31/U-Boot, SD (mmc info, ums), USB host (stick,
  extlinux boot of the vendor 6.1 Armbian), OTG ums, LED, ADC button/download key, Ethernet. Not yet: eMMC/SD boot
  (needs rboot idblock), rockusb, eMMC access in U-Boot beyond bootstd's scan.

## State 2026-12-11 evening (user decisions)

- Armbian (`extensions`): `board_mekotronics-r35/` = `kwiboo-rk3538-rk3539.patch` (108) → `net-dwc-eth-qos-backports-v2027.01.patch`
  (4 upstream, kept) → `net-dwc_eth_qos_rockchip-deassert-integrated-phy-resets.patch` → `rockchip-boot_mode-dnl-key-newer-saradc.patch`
  (patcher applies by filename; UA4 worktree branch is that exact order + board commit). 130/130 patches apply.
- Board file: boot_merger postprocess (Kwiboo's RK3538MINIALL-ramboot.ini with RKBIN paths) → `u-boot-rockchip-loader.bin`
  + `u-boot-rockchip-idblock.bin` (rboot + DDR + SPL, 194 KiB), `write_uboot_platform` dd's u-boot-rockchip.bin then the idblock
  at 32 KiB; `RKUSBBOOT_TPL_PREFIX_BLOBS=rk3538_dboot`; BOOT_TARGETS `mmc1 usb mmc0 pxe dhcp` (user: USB before eMMC).
- wget/lwIP/https: Armbian extras only (user), not in the defconfig.
- rkusbboot: clone `rkusbboot/` (remotes rkusbboot-rpardini, rkusbboot-radxanaoki); commit "Support several usb471 stages"
  (comma-separated tpl list, 100 ms apart); Armbian extension fetches the fork, always rebuilds.
- rkbin `rk3538-blobs` (+ dboot/rboot v1.00): ready for the user's PR to armbian/rkbin.
- U7 `mainline/rk3539-mekotronics-r35` on `uboot-kwiboo-contrib/rk3562` (worktree `u-boot-rk3539-meko-r35-kwiboo`): the 2 fixes
  + board (MAINTAINERS + rockchip.rst entry), detailed messages with test logs, no SoB. For the user to send to Kwiboo.
- User: no crc=0 USB speedup; keep mainline MAC; no OP-TEE for now (maybe later); eMMC wipe + SD/eMMC boot tests: wait.

## rkusbboot attempt (2026-12-11): raw dboot + usb471 = no output; loader mode

- `EXT=rkusbboot` with dboot,usb471 as two raw usb471 stages: nothing on serial (not even "dboot start").
- boot_merger's loader (parsed, scratchpad `rkloader.py`) has **3** usb471 entries: `UsbHead` (2048 bytes, an RKNS
  idblock-v2 header describing the images), dboot padded to 22528, DDR padded to 61440; then usb472. So the RK3538 BootROM
  wants the RKNS header first, even over USB. Header: LDR_HDR 0x66, 471 num/off/esize at 0x19/0x1a/0x1e, 472 at
  0x1f/0x20/0x24, rc4Flag at 0x2c; entry 57 bytes: name UTF-16 @5, data off/size/delay(ms) @45/49/53.
- rkusbboot fork: reverted the comma-list commit (2dc681e), added `rkusbboot loader.bin` mode (bc1670d), dry-run with
  a stubbed libusb transfer = same bytes as rkdeveloptool. Armbian: `RKUSBBOOT_LOADER_BLOB=u-boot-rockchip-loader.bin`
  (extension + board commits), replacing RKUSBBOOT_TPL_PREFIX_BLOBS.

## rkusbboot loader mode on the board (2026-12-11): dboot starts, then stalls → boot_merger 1.35

- Serial: `dboot start ... boot dev id:0x81`, then nothing (no "dboot out", no DDR).
- rkusbboot sends the same bytes/timing as rkdeveloptool (delay field = ms in both: RKDevice.cpp DownloadBoot usleep(dwDelay*1000)).
- Cause: armbian/rkbin `tools/boot_merger` is **v1.35**; it writes 0xffffffff into the RKNS UsbHead image table for
  dboot (DOWNLOADBOOT1_PARAM ignored). Rockchip v1.38 writes 0xfafe4000 (my working loaders were built with 1.38).
  The SD/eMMC idblock had the right rboot/DDR addresses even with 1.35. Parser: scratchpad `rkns.py`.
- Fix: rkbin `rk3538-blobs` commit "tools: boot_merger: update to v1.38" (1e21605). Local Armbian build with it: UsbHead
  img0 0xfafe4000.
- Gotcha: the u-boot artifact hash does not cover the rkbin revision: a rkbin-only change reuses the cached deb (no rkbin
  fetch either). Rebuild with `ARTIFACT_IGNORE_CACHE=yes`.
- **2026-12-11: `EXT=rkusbboot` RAMBOOT works** (user) with rkbin boot_merger 1.38 + rkusbboot loader mode +
  `ARTIFACT_IGNORE_CACHE=yes`. Next (user's call): eMMC wipe (user does it), then SD boot, then eMMC boot (idblock with rboot).

## SD boot attempt (2026-12-11): BootROM skips SD

- eMMC fully wiped (user area + boot0/boot1: all zero). SD has a valid Armbian image (RKNS at sector 64, all
  SHA-256 hashes ok, `sha256 2439f83b…` of sectors 64..2111 = image). Power-on: **nothing on UART** (rboot prints
  `rboot start` first on the factory eMMC boot), host sees MaskROM `2207:351b`. Same with no SD.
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

## eMMC boot (2026-12-11): works

- User wrote a fresh Armbian image (U-Boot inside, kernel DT with HS400 + mmc aliases) to the eMMC via `ums 0 mmc 0`.
- Cold power-on, no SD (log `dumps/meko-r35/uart-logs-emmc-mainline.txt`): `rboot start … boot dev id:0x2` →
  DDR v1.03 → SPL `Trying to boot from MMC1` (SPL HS200 eMMC read ok) → BL31 v1.04 → U-Boot → EFI mgr noise →
  extlinux from `mmc@fde10000` part 1 → Linux, `mmc0: new HS400 MMC card` → login.
- Factory Android/U-Boot is gone from the board; recovery = download key (U-Boot) or `mw.l 0xfd181000 0xef08a53c; reset`,
  then RAMBOOT. Untested hard recovery: eMMC pads (Mike's photo) or SARADC ch0 → GND (if RK3528-like level 1).
- Open: EFI boot manager Boot0000/0001 failing before bootstd (cosmetic); rockusb; HS400 in U-Boot (stays HS200).

## "Bad page state pfn:13932" on eMMC boots (2026-12-12): OHCI left running by U-Boot (FIXED 2026-12-12: DM_FLAG_OS_PREPARE on ohci-/ehci-generic)

- Every kernel boot from eMMC via mainline U-Boot: `BUG: Bad page state in process swapper pfn:13932` in
  `mem_init()`/`memblock_free_all()`, same pfn every boot. Not seen: factory U-Boot + USB, mainline U-Boot + microSD.
  One boot Oopsed later (`__kernfs_remove`, bad pointer) and hung: same corruption, still being written.
- The bad struct page is only bad in its `flags` word: `0x0000000000000c12` (`uart-logs-emmc-mainline.txt`),
  `0x97fffd6000000598` (`uart-logs-panic-1.txt`). The lru list_head is self-linked as init left it. So the low dword is
  a small counter, and the struct page sits at offset 0x80 in a 256-byte block (vmemmap `...4c80`).
- That is the OHCI HCCA layout: `struct ohci_hcca` (256-aligned, memalign'd in U-Boot's malloc area at the top of
  RAM) holds `u16 frame_no; u16 pad1 (=0)` at 0x80 and `u32 done_head` at 0x84. A running OHCI writes the frame number
  every 1 ms. 0xc12 = 3090 frames, 0x598 = 1432 frames, roughly the ms between `usb start` and memblock_free_all. The
  high dword (done_head) `0x97fffd60` in panic-1 is not explained (stale DoneHead writeback?).
- Why only eMMC: BOOT_TARGETS `mmc1 usb mmc0`. With no SD, bootstd's USB hunter runs `usb start` (`USB EHCI 1.00`,
  `USB OHCI 1.0` in the eMMC log, absent from the SD log), then boots from mmc0. The kernel's memmap is allocated at the
  top of RAM, where U-Boot's relocated malloc area was.
- Root cause (also upstream master): `ohci-generic` and `ehci-generic` only set `DM_FLAG_ALLOC_PRIV_DMA`. `bootm_final()`
  (and EFI ExitBootServices) only call `dm_remove_devices_active()`, which removes only `DM_FLAG_OS_PREPARE` /
  `DM_FLAG_ACTIVE_DMA` devices, and nothing calls `usb_stop()`. So the OHCI stays operational into Linux until the
  kernel's ohci driver resets it. EHCI is probably harmless here (U-Boot turns off the async schedule after each
  transfer, no periodic schedule without a USB keyboard), but it is left running too.
- Precedent: `3a90b50a32b usb: ohci: ohci-da8xx: ... fix flags` (2019); Marek asked for it on the da8xx DM patch:
  "Add DM_FLAG_OS_PREPARE for this to work IIRC." https://lore.kernel.org/u-boot/89390dd8-04b9-c50f-cd26-c63da32b63fb@denx.de/
  `xhci-pci`, `cdns3-ti`/`-starfive` set it too.
- **Already fixed upstream** (found 2026-12-12; my first check used the stale `uboot-upstream/master` = v2026.07, and lei
  `l:u-boot.lists.denx.de`; the list is now `u-boot.lists.u-boot-project.org`, upstream branch `main`):
  `f8ae7682494 usb: stop generic OHCI and EHCI at OS handoff` (khaliforce, `DM_FLAG_ACTIVE_DMA` on both, per Neil
  Armstrong), in **v2027.01-rc3**. v2: https://lore.kernel.org/u-boot/20261006155833.68374-1-kforce@gmail.com/
  Marek wanted usb_stop()-like ordering checked (cascaded hubs + sticks); the author tested it and Marek said "That
  resolves my concern" (2026-11-01). So no own series (U8 not created); Armbian should carry the upstream backport.
- Proposed fix (not yet made): `.flags = DM_FLAG_ALLOC_PRIV_DMA | DM_FLAG_OS_PREPARE` in ohci-generic (+ ehci-generic),
  so `ohci_usb_remove()` → `ohci_deregister()` → `hc_reset()` runs before the jump to Linux. Upstreamable (Marek/USB),
  plus an Armbian board patch meanwhile.
- Cheap confirmation without a rebuild, at the U-Boot prompt (eMMC boot, no SD):
  `setenv boot_targets mmc0; boot` → expect no Bad page; `usb start; setenv boot_targets mmc0; boot` → expect it back;
  `usb start; usb stop; setenv boot_targets mmc0; boot` → expect no Bad page.
- Test 1 done (2026-12-12): `setenv boot_targets mmc0; boot` → **no Bad page, kernel not tainted** (journal: the 2
  previous default boots each had one).
- Test 2 done (2026-12-12): `usb start; setenv boot_targets mmc0; boot` → **Bad page is back**, same pfn 0x13932,
  flags `0x00e7d70000000599` (low dword = frame_no 0x599, pad1 0), taint 32 (TAINT_BAD_PAGE).
- Test 3 done (2026-12-12): `usb start; usb stop; setenv boot_targets mmc0; boot` → **no Bad page, taint 0**.
  **Confirmed**: USB host left running by U-Boot.
- Fix (2026-12-12): first our own DM_FLAG_OS_PREPARE commit, board-tested on the R35 eMMC (deb P8a76): cold boot, no SD,
  default order: **no Bad page, taint 0**. Then replaced (user: amend) by the upstream backport:
  - UA4 worktree: `cherry-pick -x f8ae7682494` on top of the board commit (own commit kept as
    `backup/rk3538-own-usb-os-prepare`; pre-fix state `backup/rk3538-pre-usb-os-prepare`).
  - Armbian: `patch/u-boot/v2026.10/usb-stop-generic-ohci-ehci-at-os-handoff.patch` = b4 dump of the v2 (`30-armbian-b4.sh
    ext`), commit "u-boot: v26.10: usb: stop generic OHCI and EHCI at OS handoff (backport)" (amended). 131/131 apply,
    deb Pf584, written to the R35 eMMC 2026-12-12 (readback verified); reboot, no SD (USB hunter runs): U-Boot
    Pf584 per /chosen/u-boot,version, **no Bad page, taint 0**. Cold boot too (serial: U-Boot started USB OHCI): clean.
    **Closed.**

## U-Boot env in eMMC boot0/boot1 (2026-12-12)

- armbian-build `extensions`: "mekotronics-r35: u-boot env in eMMC boot0/boot1" = `enable_extension
  "uboot-mainline-mmc-env-storage"` in the board .csc (rk35xx → hwpart mode: ENV_IS_IN_MMC, ENV_REDUNDANT, offsets 0x0/0x0,
  size 0x20000, ENV_MMC_EMMC_HW_PARTITION=1, device index 0 = sdhci). boot0/boot1 are 4 MiB each and were empty.
- deb Ha27b written to the R35 eMMC from Linux (`write_uboot_platform`, readback cmp OK). Backup of the first 16 MiB +
  boot0/boot1 before: `dumps/meko-r35/uboot-backup-20261212-env/`.
- First boot: "bad CRC, using default environment" (expected); user `saveenv` on UART → copy 0 in boot0 (flag 1);
  reset → "Loading Environment from MMC... OK".
- Round trip OK: U-Boot `printenv raios` showed the value set by `fw_setenv` (2026-12-12).
- Board by hand (the image gets it from the extension): `libubootenv-tool` + `/etc/fw_env.config` (boot0/boot1, 0x0,
  0x20000). `fw_printenv` OK (28 vars); `fw_setenv` → copy 1 in boot1 (flag 2); force_ro restored.
- **Never `fw_setenv` on an empty env**: it would save an env with only that variable (no bootcmd). First save from U-Boot.

## Rebase to v2027.01-rc5 (2026-12-25)

- Kwiboo rebased `rk3562` (f66f1556d34, 2026-12-23) onto uboot-upstream/next (rc5 + 870); `rk3506` is its first 26 commits. The
  RK3538 commits compared (arch, TPL, board, clk, GMAC, DT) are unchanged by range-diff.
- UA4 = `armbian-tree/v2027.01-rk3538-meko-r35`, same worktree, on tag v2027.01-rc5:
  1. `base/armbian-v2027.01`: Armbian's common v2027.01 patches
  2. `base/armbian-v2027.01-prereq`: 7 upstream commits from next (NanoPi R28S board, rockchip docs), context for his patches
  3. `mark/kwiboo-106-v2027.01`: 106 of his commits, `cherry-pick -x`, no hand edits. Of the old 108, the RK3506 DT and
     `ROCKCHIP_SPL_RESERVE_IRAM` ones are gone from his branch under those names
  4. FEPHY reset fix, U8 patches 1-5 (replace the small SARADC fix), board + `recovery-button`
- The 4 net backports and the OHCI/EHCI fix are in rc5: dropped.
- Armbian `extensions`, 3 commits: common patches carried to `v2027.01/`; R35 bump; R58X-Pro bump. Files moved out of `v2026.10/`.
- Builds OK (Armbian debs: R35 vendor 136/136 patches, R58X-Pro edge 22/22). Board-tested 2026-12-25, both on eMMC: R35 (results in
  the [checklist](rk3539-meko-r35-ramboot-checklist.md)) and R58X-Pro ([U8 notes](rockchip-download-key/README.md)).
- Backups: `backup/*-pre-kwiboo-rebase-20261225` (our 4 branches + Kwiboo's old rk3562, rk3506, ci-clk).
- U7 untouched, to be re-thought (user).
- Next: the U7 rethink. Optional on the R35: microSD, USB stick and `ums` in U-Boot, `mw.l` → MaskROM. Loader in `dumps/meko-r35/ramboot/`
  (`P7f52`, from before the ums/rockusb parser fix).
- Two Armbian U-Boot builds at the same time can collide on the shared git-bare worktree `index.lock` (exit 128): run them one by one.
