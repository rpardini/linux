# UA4: log

## 2026-12-11

- Started UA4 (Armbian v2026.10, `board_mekotronics-r35/`) and U7 (board on Kwiboo's `rk3562`).
- Recovery path proven: factory `rbrom` gives MaskROM `2207:351b` on the `ums` port.
  - Plan then: with no valid idblock the BootROM should try SD, then wait in MaskROM; user wipes the whole eMMC.
- Source: Kwiboo `rk3562` (316 commits on `v2026.10-957`); RK3538 block `0e71722e3df..b08a2bad556` (14, ends `generic-rk3538`).
  - His GMAC test (HACK `79b72d61f45`) ran on an RK3539 TV box: `gmac1` + integrated FEPHY at addr 2.
  - UART0 M0 = `0xfdc50000` = our console.
- v2026.10 stack: one commit with Armbian's common patches (`base/armbian-v2026.10`), then 108 Kwiboo commits, then the board.
  - Common patches needed: `general-rk3588-always-initialize-clocks-in-spl.patch` = his `f9260ad69d4`, shifts context.
  - sysreset-bind `496266ef145..6a9ffb108f2` (20), RK3562..RK3538 `6b0fceb7db1~1..b08a2bad556` (71), 17 prerequisites
  - prerequisites: RK3506 DT/OF_UPSTREAM/OP-TEE/FIELD_PREP_WM16/variants, part of TPL, `ROCKCHIP_SPL_RESERVE_IRAM` (ARMv7)
  - user: take the full set, minimize our changes
  - backups: `backup/rk3538-try{1,2,3}`
- Board files, as Kwiboo's patterns (`rk3539-mekotronics-r35.dts` on `rk3538.dtsi`):
  - aliases: mmc0 sdhci (HS200 150 MHz), mmc1 sdmmc0 (50 MHz), ethernet0 gmac1, serial0 uart0
  - `sdmmc0_pwren` GPIO6_A1 in pinctrl, as the kernel (maybe why the factory U-Boot never saw the SD)
  - dwc3 stays `dr_mode = "otg"` = peripheral in U-Boot (rockusb/ums); EHCI/OHCI on usb2phy_host = host
  - key: `rockchip_dnl_key_pressed()` reads saradc ch1 (0..30); needs ADC + `SARADC_ROCKCHIP`
  - defconfig vs generic: MASKROM_IMAGE, ADC/SARADC, BUTTON_ADC, LED_GPIO, GMAC, EHCI/OHCI, XHCI, CMD_USB/ADC/LED/BUTTON
  - Armbian extras in `post_config_uboot_target`: EFI dbg, btrfs, lzo/bzip2/zstd, lwIP + wget https, NFS/DNS, ACM
  - expected: binman `_binman_payload_prop_*` warnings (MASKROM_IMAGE), `tee-os` missing (BL31-only)
- Armbian `extensions` commits: "mekotronics-r35: mainline U-Boot v2026.10 with Kwiboo's RK3538/RK3539 support",
  "rpardini: conf: rkbin from my fork, branch rk3538-blobs"
  - `patch/u-boot/v2026.10/board_mekotronics-r35/kwiboo-rk3538-rk3539.patch` (108-patch mbox), `dt_uboot/`, `defconfig/`
  - `.csc`: BOOT_SCENARIO=binman, DDR/BL31/ROCKUSB blobs, target map with usb471/472, dd at 32 KiB
  - rkbin override for local tests: `RKBIN_GIT_URL=file:///opt/linuxdev/armbian-rkbin`
  - `./compile.sh rpardini-generic uboot BOARD=mekotronics-r35 BRANCH=vendor`: 124/124 patches
- Test plan (user): RAMBOOT first; only then the user wipes the eMMC (ask), then SD, then eMMC boot; U7 after the board works.
  - If DDR init had failed: v1.03 + vendor `lp3_freq=933`, `lp3_odten_freq_mhz=1056` via ddrbin_tool.
- rkbin: armbian/rkbin had no RK3538 files, fork `master` 84 behind; made fork branch `rk3538-blobs` (remotes in `armbian-rkbin/`:
  `rkbin-rpardini`, `rkbin-armbian`, `rkbin-rockchip`).
  - ddr v1.03, bl31 v1.04, usbplug v1.00, `rk3538_spl_loader_v1.03.102.bin` (boot_merger under qemu), `patch-notes/RK3538_EN.md`
  - not used: `rk3538_bl32_v1.05.bin`
- RAMBOOT attempt 1: no serial output (bare DDR blob as usb471; dboot missing). See [`bootrom.md`](bootrom.md).
  - Test loader `dumps/meko-r35/ramboot/r35-ramboot-loader.bin`; Rockchip's `rk3538_loader_v1.03.102.bin` as control.
- RAMBOOT attempt 2 works with `rkdeveloptool db` (`dumps/meko-r35/uart-log-rkdeveloptool-1.txt`).
  - LPDDR3 2 CS 32-bit 2048 MB, trained 324/528/780, 1056 MHz final; SPL, BL31 v1.04, U-Boot `Model: Mekotronics R35`
  - MMC 0 = eMMC, 1 = SD; vendor 6.1 kernel starts from the Armbian USB stick
  - ethaddr `d6:37:11:f5:6f:b1` (from cpuid hash)
- Prompt tests (`uart-logs-rkdevtool-commands-2.txt`): SD (SP32G), USB, LED, `ums 0 mmc 1` OK.
  - `dhcp` "Could not get PHY": picked upstream `58cf22423a0`, `82d06a3e723`, `b1b75b67624`, `2aae070fbca`
    onto `base/armbian-v2026.10-net`; 113 commits; loader `r35-ramboot-loader-net.bin`
  - `adc single saradc 1` fails: the device is `adc@fdda0000`, and boot_mode.c matches "saradc", so the key didn't work
  - Armbian base adds CMD_FILEENV: `make olddefconfig` after a defconfig in the worktree
- Round 3 (`uart-logs-rkdevtool-net-commands-3.txt`): `mii info` all 0, suspect SRST_MACPHY asserted.
  - Linux dump: VOCRU `0xfd060000` GATE_CON1 0x73F, SOFTRST_CON1 0 (bit 10 MACPHY, bit 9 P_MACPHY)
  - VO_GRF 0x44=0x8028, 0x4c=0x0400D002, 0x50=0x80000050, 0x54=0, as U-Boot's `rk3538_set_clock_selection()`
  - clk_in_macphy (mux of xin24m) owned by `ethernet-phy@2`; pclk_macphy gated even in Linux
  - key: 8190 released (1.80 V), 91 pressed (20 mV), 13-bit; fix "rockchip: boot_mode: Fix download key on newer SARADC"
    (10-bit limit 30 scaled to 240), separate Armbian .patch (user); loader `r35-ramboot-loader-dnl.bin`
  - Linux under mainline U-Boot fine; optee probe fails (harmless); userspace ~40 s, 22 s of it time-wait-sync
  - `stressapptest -M 1200 -s 180 -W` at 1056 MHz: PASS, 0 errors, 5.5 GB/s, SoC 70 °C
- Round 4 (`uart-logs-rkdevtool-net-commands-4.txt`): root cause SRST_MACPHY (SOFTRST_CON1 = 0x400).
  - `mw.l 0xfd060a04 0x06000000` then `dhcp` binds; PHY 0x02 OUI 0x1A020 model 0x10 rev 1
  - fix "net: dwc_eth_qos_rockchip: Deassert resets of integrated PHY"; loader `r35-ramboot-loader-phyrst.bin`
- Round 5 (`uart-logs-rkdevtool-net-commands-5-works.txt`, U-Boot `2026.10-00116-g61d7977d9cf0`): Ethernet and key work.
  - button held through RAMBOOT reaches MaskROM (user confirmed); `wget` missing only in worktree builds
- Evening: Armbian patches applied by filename: `kwiboo-rk3538-rk3539.patch`, `net-dwc-eth-qos-backports-v2027.01.patch`,
  `net-dwc_eth_qos_rockchip-deassert-integrated-phy-resets.patch`, `rockchip-boot_mode-dnl-key-newer-saradc.patch`; 130/130.
  - board file: boot_merger postprocess, idblock 194 KiB, `RKUSBBOOT_TPL_PREFIX_BLOBS=rk3538_dboot`, USB before eMMC
  - rkusbboot fork commit "Support several usb471 stages" (remotes rkusbboot-rpardini, rkusbboot-radxanaoki)
  - U7 branch made on `uboot-kwiboo-contrib/rk3562`: 2 fixes + board, no SoB
    (`mainline/rk3539-mekotronics-r35`, worktree `u-boot-rk3539-meko-r35-kwiboo`)
- rkusbboot with raw dboot + usb471: no output; the BootROM wants the RKNS header first.
  - reverted the comma list (`2dc681e`), added `rkusbboot loader.bin` mode (`bc1670d`), same bytes as rkdeveloptool
  - Armbian: `RKUSBBOOT_LOADER_BLOB=u-boot-rockchip-loader.bin`
- Loader mode stalled after `dboot start`: armbian/rkbin `boot_merger` v1.35 writes 0xffffffff for dboot (v1.38: 0xfafe4000).
  - fix: rkbin `rk3538-blobs` "tools: boot_merger: update to v1.38" (`1e21605`)
  - **`EXT=rkusbboot` RAMBOOT works** (user)
- SD boot: eMMC fully wiped (user area + boot0/boot1), BootROM skips SD, MaskROM.
  - SD image verified (RKNS at sector 64, sha256 `2439f83b…` of sectors 64..2111)
  - override `mw.l 0xfd181000 0xef085a38; reset` boots SD; full chain to Linux (`uart-logs-from-sd.txt`)
  - SARADC and override details: [`bootrom.md`](bootrom.md); the RK17 schematics table later settled the strap
- **eMMC boot works**: user wrote an Armbian image via `ums 0 mmc 0` (`uart-logs-emmc-mainline.txt`).
  - kernel DT there: HS400 + mmc0/1/2 aliases, squashed into the board commit (`kernel-rk61-fixes`; HS changed later, see RK17)
  - factory Android/U-Boot gone

## 2026-12-12

- "Bad page state pfn:13932" on eMMC boots: every boot in `mem_init()`; one boot Oopsed in `__kernfs_remove` and hung.
  - not seen with factory U-Boot + USB, nor mainline + microSD (`uart-logs-panic-1.txt`)
  - cause: bootstd's USB hunter runs `usb start` with no SD; OHCI stays running into Linux and writes the HCCA frame number
  - `ohci-generic`/`ehci-generic` lacked `DM_FLAG_OS_PREPARE`/`ACTIVE_DMA`; EHCI probably harmless
  - unexplained: done_head `0x97fffd60` in panic-1
  - precedent `3a90b50a32b` (ohci-da8xx): https://lore.kernel.org/u-boot/89390dd8-04b9-c50f-cd26-c63da32b63fb@denx.de/
- Confirmed by 3 boots at the prompt: `mmc0` only clean; `usb start` bad (taint 32); `usb start; usb stop` clean.
  - each followed by `setenv boot_targets mmc0; boot`; the bad one: pfn 0x13932, flags `0x00e7d70000000599`
- Fixed by our own `DM_FLAG_OS_PREPARE` commit (deb P8a76): clean cold boot.
  - as an Armbian common patch too: `usb-host-ohci-ehci-generic-os-prepare.patch`
- Already upstream: `f8ae7682494` "usb: stop generic OHCI and EHCI at OS handoff" (khaliforce, v2027.01-rc3), so no own series.
  - https://lore.kernel.org/u-boot/20261006155833.68374-1-kforce@gmail.com/
  - first check was wrong: used stale `master` (v2026.07) and the old list; upstream is `main`
  - the list is now `u-boot.lists.u-boot-project.org`; Marek's ordering concern was resolved 2026-11-01
- Replaced ours by the backport (user: amend): `cherry-pick -x` in UA4; Armbian b4 dump (`30-armbian-b4.sh ext`)
  `usb-stop-generic-ohci-ehci-at-os-handoff.patch`, "u-boot: v26.10: usb: stop generic OHCI and EHCI at OS handoff (backport)".
  - backups: `backup/rk3538-own-usb-os-prepare`, `backup/rk3538-pre-usb-os-prepare`
  - 131/131, deb Pf584 on the eMMC: reboot and cold boot clean. Closed.
- Env in eMMC boot0/boot1: Armbian `extensions` "mekotronics-r35: u-boot env in eMMC boot0/boot1" (board .csc).
  - hwpart mode: ENV_IS_IN_MMC, ENV_REDUNDANT, offsets 0/0, size 0x20000, ENV_MMC_EMMC_HW_PARTITION=1, device 0
  - boot0/boot1 4 MiB each, were empty; deb Ha27b written from Linux
  - `saveenv` then `fw_setenv` round trip OK both ways

## 2026-12-25

- Rebased to `v2027.01-rc5` on Kwiboo's rebased `rk3562` (`f66f1556d34`, on next = rc5 + 870; `rk3506` is its first 26).
  - RK3538 commits unchanged by range-diff (arch, TPL, board, clk, GMAC, DT)
  - 106 of 108: the RK3506 DT and `ROCKCHIP_SPL_RESERVE_IRAM` ones are gone from his branch under those names
  - U8 patches 1-5 replace the small SARADC fix; 4 net backports and OHCI/EHCI fix dropped (in rc5)
- Armbian `extensions`, 3 commits: common patches to `v2027.01/`, R35 bump, R58X-Pro bump.
  - builds OK: R35 vendor 136/136, R58X-Pro edge 22/22; both board-tested on eMMC
- Backups: `backup/*-pre-kwiboo-rebase-20261225` (our 4 branches + Kwiboo's old rk3562, rk3506, ci-clk).
- R35 tests: see the results in [`ramboot-checklist.md`](ramboot-checklist.md).
- U7 untouched, to be re-thought (user).
