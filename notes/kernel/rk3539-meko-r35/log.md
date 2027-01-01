# RK17: log

## 2026-12-10

### Start, decisions

- Goal: vendor kernel 6.1-rkr7.2 (fork `nyanmisaka-rk-6.1-rkr7.2-fixes`) booted by hand from the factory U-Boot on eMMC,
  no Armbian U-Boot. Boot part superseded 2026-12-11 by mainline U-Boot (UA4).
- Decisions (user):
  - GPU: start headless, kbase vs panthor later (panthor chosen the same day).
  - MPP: add `"rockchip,rk3538"` to the board compatible, no MPP patch (reversed 2026-12-12).
  - Boot media: Armbian on USB; Ctrl+C, `usb start`, load `boot.scr` from `usb 0:1`. eMMC (overwrite Android) later.
  - Console: ttyS0 1500000, fiq-debugger disabled in the board DTS.
- Armbian facts at the start: family `rk35xx`, `BRANCH=vendor` → armbian/linux-rockchip `rk-6.1-rkr7.2`.
  - `userpatches/common-rpardini.conf` swaps it for `rpardini/armbian-linux-rockchip-rk3588`, branch above.
  - `linux-rk35xx-vendor.config` lacked `CONFIG_CPU_RK3538` (gates `CLK_RK3538`, `CRYPTO_DEV_ROCKCHIP_CE`, VOP2 bits).
  - No-U-Boot boards use `BOOTCONFIG="none"`; rk35xx `boot-rk35xx.cmd` is installed as `boot.scr` (load 0x9000000).

### First boot (`dumps/meko-r35/uart-log-armbian-vendor-001.txt`)

- Vendor U-Boot `source`: legacy `boot.scr` runs garbage (`Unknown command`), plain `boot.cmd` gives
  `Wrong image format for "source" command`. No boot scripts; use bootstd extlinux.
- Direct `booti` works: 6.1.172-vendor-rk35xx, `Machine model: Mekotronics R35`, HDMI/VOP, FEPHY MAC, mpp probe.
  - U-Boot appends `rw androidboot.fwver=...` to bootargs.
- `ALERT! LABEL=armbi_root does not exist`: stick on the DWC3 port (`usb@fc000000`), Linux left dwc3 in OTG mode.
  - Android forces host with `persist.vendor.otg.mode=host`.
  - Fix: `&usb_drd_dwc3 { dr_mode = "host"; /delete-property/ extcon; }`, fork 51b7ee5226ec.
  - Workarounds: stick in the EHCI port (`fc100000`), or in U-Boot:
    `fdt addr 0x08300000; fdt resize 4096; fdt set /soc/usb@fc000000 dr_mode host; fdt rm /soc/usb@fc000000 extcon`

### Boot via extlinux (board-tested)

- `usb start; bootflow scan -l usb; bootflow select 0; bootflow boot` (or `bootflow scan -lb usb`).
- Raw `initrd.img-<ver>` works; `uInitrd` untested (extlinux passes addr:size, the mkimage header would break it).
- Vendor U-Boot rewrites `console=`: drops `console=tty1`, merges DT `console=ttyS0,1500000n8`.
- First image (booti, EHCI port): compatible has rk3538, FEPHY 100 Mb/s full duplex, HDMI 1080p, eMMC HS200 (100 MHz),
  `/dev/mpp_service`, `/dev/rga`, `card0` + `renderD128`, 1.9 GiB, 41 °C.
  - Noise: `rockchip-spdif ... Could not register PCM` (repeats), rkvdec2 clk/reset "not found" (also in Android).
- Armbian commit "mekotronics-r35: boot via extlinux (vendor U-Boot bootstd), plain initrd": `SRC_EXTLINUX=yes`,
  `NAME_INITRD=initrd.img`, hook `/etc/initramfs/post-update.d/98-initrd-img-symlink`.
- Second image with fork 51b7ee5226ec: extlinux.conf, symlink, DTB `dr_mode = "host"` verified.

### Factory U-Boot vs rockchip-linux `v5`

- Worktree `u-boot-vendor-rk-v5` (branch `vendor-rk-v5`, HEAD 18e35f2e75d). Details in [factory](factory.md).
- Decision (user): manual boot for now (Ctrl+C, `bootflow scan -lb`), Android `boot` stays untouched.
  - Never touch Android `boot` or the factory U-Boot (user). Both are gone from our unit since 2026-12-11 (UA4).
  - Later: mainline U-Boot (Kwiboo's tree), clean eMMC, boot from RAMBOOT/USB or SD.
  - Rejected for now: Armbian kernel in an Android boot.img, chainloading a v5 U-Boot, flashing the `uboot` FIT.

### Kodi rkmpp: MPP SoC detection

- MPP (`jellyfin-mpp` and rockchip-linux `develop`, both 2026-11-03) has `rk3538` (vdpu384b_no_avs2 + rkjpegd + vdpu2),
  no `rk3539`. `osal/mpp_soc.c` does `strstr` on the joined compatible; no match gives `mpp_soc_default`, no AV1.
- Added `rockchip,rk3538`: thought harmless (`soc_is_rk3538()` has no callers).
  - Wrong (2026-12-12): VOP2 calls `cpu_is_rk3538()` and caps HDMI at 1080p.

### MPP decode test (board, headless)

- Trixie Docker needs `docker.io` + `docker-cli`. Image `ghcr.io/armsurvivors/kodi-rockchip-deb:trixie-rkmpp-latest`
  (7bfd8711b423, 1.22 GB). Clips `/root/clips`, helper `/root/clips/dec.sh <decoder> <file>` (fps line broken).
- AV1 8-bit 1080p30 ~256 fps, 2160p30 ~76; AV1 10-bit 1080p60 ~241, 2160p60 40 Mb/s ~70 (nv15).
- HEVC 1080p ~304, HEVC 10-bit ~238, VP9 1080p ~292, H.264 1080p ~277; libdav1d 1080p30 ~68 fps. No errors.

### Panthor research for the G310

- 6.1-rkr7.2 panthor: 82 commits, all committed by nyanmisaka (2026-08-06, rebased block).
  - Content: Brezillon "Sync Panthor" squashes, Ivan Podogov's drm-tip sync, mainline fixes (newest 2026-08).
  - In rk-6.1-rkr5.1: Mecid Urganci (2025-04-15), then Jianfeng Liu and Igor. "boogie" not in git metadata.
- 6.1 model table (`panthor_gpu.c`) has only `GPU_MODEL(g610, 10, 7)`; unknown logs `mali-unknown`, probe goes on.
- Mainline G310: 2c0d0a81c0ad5 (2025-08-07, after 94332524b5ccf and c012663b178c4); platform: NXP i.MX95 (`nxp,imx95-mali`,
  6918b7e8230f1, 858a7e416b515), no driver quirks. Mesa: d778df1a607 (2024-01-18), variants 036ec36cba1.
- Firmware `arm/mali/arch10.12/mali_csffw.bin` is on the board (armbian-firmware).
- RK3538 GPU: IRQs 147 GPU, 149 MMU, 148 JOB; clocks `scmi CLK_GPU_CORE`, `cru CLK_GPU_CORE`; `RK3538_PD_GPU`.
  - Supply vdd_logic, shared with DMC. OPPs 400/500 MHz, this chip L3: 500 MHz 900 mV, 400 MHz 850 mV; max 950 mV.

### Panthor on the board

- Fork 72bf6d7ee1da (pushed): mainline 94332524b5ccf, c012663b178c4, 2c0d0a81c0ad5 picked with `-x`
  (50eefdbdfaae, 2e873c89622a, 67fc1fe400a0) + DT `gpu_panthor`. Debs S72bf.
  - backup: `backup/rkr7.2-fixes-pre-panthor-g310-20261210`
- Probe OK: `Mali-G310 id 0xacb4`, MC1, CSF 1.5.0, devfreq 400/500 MHz, vdd_logic 887.8 mV at 400 MHz.
  - "Firmware protected mode entry not be supported" is expected.
- Bug: GPU dies after runtime suspend (`Failed to boot MCU (status=fatal)`, `err=110`).
  - Workaround then: unbind, `echo on > .../fb000000.gpu-panthor/power/control`, bind.
- Trixie mesa 25.0.7 fails (knows G310 only as 0xac74, llvmpipe); >= 25.2 masks the revision (`gpu_prod_id_mask`, 0xac04). Board host upgraded to
  trixie-backports 26.1.6: "Mali-G310v1 MC1 (Panfrost)", GLES 3.1.
- kmscube treats EOF on stdin as a keypress: `setsid bash -c "sleep infinity | kmscube -D /dev/dri/card0 > log 2>&1" &`

### Runtime-resume fix attempt + rebase

- Theory: vendor kbase parks the SCMI clock at 200 MHz and re-sets it on resume so TF-A reprograms the GPU PVTPLL.
  Fork commit "restore the SCMI core clock rate on runtime resume" (`rockchip,rk3538-mali`). `pd_gpu` is always-on.
- Fork rebased onto rk-6.1-rkr7.2 db570128c21f (brings armbian PR 638, 8723721b1157), force-pushed with lease (user OK).
  - backup: `backup/rkr7.2-fixes-pre-rebase-armbian-20261210`
- Armbian commit "rk35xx-vendor: enable CONFIG_ROCKCHIP_DMA": without it SAI/S-PDIF defer, no sound cards.
- Kodi superficial test: AV1 1080p smooth (user), GPU 66% at 500 MHz with EGL render.

### Runtime-resume debugging

- Kernel S4ff5 (fork 4ff556fbacb0): audio OK (hdmi, rk3538-acodec, SPDIF); analog `DAC LEFT/RIGHT LINEOUT`, SAI2.
- The SCMI park does not fix resume (12 failures in 6 cycles), though it parks (198 MHz).
- Module iteration on the board: `/root/panthor-src` with debug knob `rkdbg`, script `/root/gpu-pm-test.sh`;
  `make -C /lib/modules/$(uname -r)/build M=$PWD CONFIG_DRM_PANTHOR=m modules`.
  - `rkdbg=1` hung the board: the knob's own bug (registers touched with clocks off).
- Root cause: no GPU reset on suspend. `rkdbg=2` (slow reset) and `6` (without park): 0 failures; glmark2 score ~600.
- Fork rewritten: park commit replaced by "drm/panthor: rk3538: soft-reset the GPU on suspend (power domain is
  always-on)" (`pm.soft_reset_on_suspend`, `rockchip,rk3538-mali`). Validated as module in `/root/panthor-fix`.
  - backup: `backup/rkr7.2-fixes-pre-panthor-softreset-20261210`
- Split (user): new `rk3538-panthor.dtsi`; boards include it and set `mali-supply = <&vdd_logic>`.
  - Commits: G310 backports, soft reset, "rk3538: add rk3538-panthor.dtsi", "mekotronics-r35: Mali-G310 on panthor".
  - backup: `backup/rkr7.2-fixes-pre-panthor-dtsi-20261210`

### Kernel Sdc52, Kodi direct to plane, audio

- Fork dc52664dfb63 (force-pushed with lease, `KERNEL_GIT_CACHE_TTL=1`): runtime PM `auto`, 0 MCU failures.
- `speaker-test` analog and HDMI L/R correct (user). Analog jack seems 4-pole AV (3-pole plug works halfway in).
- `videoplayer.useprimerenderer` 0 = Direct To Plane (`/root/kj.py Settings.SetSettingValue`). All smooth (user):
  AV1 1080p30 (GPU 20-26%), 2160p30, 10-bit 1080p60 (NV15 on plane), 10-bit 2160p60 40 Mb/s (47 °C).
  - One burst of 10 `POST_BUF_EMPTY_INTR` at plane setup. GUI plane 142, video plane 59 on crtc 94.
- Kodi audio: HDMI and analog OK and in sync (user, BBB H.264 + AAC 5.1 downmixed), S24_LE 2ch 48 kHz.
  - A file copied into `/clips` after listing gets "Invalid params": call `Files.GetDirectory` first.
  - Not tested: S/PDIF, passthrough, multichannel PCM.
- Shadertoy OK (GPU 99%, vdd_logic 936 mV, ~46 °C). Font corruption after repeated start/stop (user): the soft reset
  dropped dirty L2 lines. Fix: `panthor_gpu_flush_caches` before forcing the reset; folded into the soft-reset commit.
  - It must come before `panthor_gpu_suspend()`, which masks the IRQs the flush waits on.
  - backup: `backup/rkr7.2-fixes-pre-panthor-flush-20261210`

### WiFi/BT: Seekwave SWT6621S

- Android stack (`extract/seekwave/`): GPL modules built for 32-bit 6.1.157 (reference only); firmware
  `SWT6621S_{DRAM,IRAM}_SDIO.bin`, `NV_SDIO.bin` (= `_SHARE`), `.ini`, SEEKWAVE R0*; BT/WiFi HAL libs.
- Card `1ffe:6621` answers only with chip enable GPIO3_B2 (106) high; that pin was uart2m0 CTS in our DT.
  - Test: `gpioset -c gpiochip3 10=1` + unbind/bind `fdd00000.mmc` → SDR104, phase 135.
- Driver base retro98boy/swt6621s (GPL-2.0, HEAD e49829a 1.1.0, vendor 2.0.250824), successor of
  `swt6621s-archived` (sormy/tvbian pins b1b1501 + 16 patches). Binds `seekwave,sv6160lite` or pdev `sv6160lite`.
- Firmware lookup `<name>.<root-compatible>.<ext>` first. Factory DRAM/IRAM/R00001 differ (20250611 build);
  NV, R00000/R04xxx identical; factory nvbin is 37 B (likely Android HAL format), repo's used.
- Board test without reboot: `/root/swt6621s` modules, `/root/chipen.pid`, `/root/skw-pdev/skw_pdev.ko`,
  `firmware_dir=seekwave` → `trunk_W23.20.2 20250611`, wlan0 scan 2.4+5 GHz, hci0 chip 0x5302.
- Association: 5 GHz VHT40 NSS1 -62 dBm, iperf3 RX ~43, TX ~97 Mbit/s (netplan `/etc/netplan/wifi.yaml`).
  - eth0 and wlan0 share a subnet: needs `ip rule from <wlan ip>` + `arp_ignore=1`, check wlan0 counters.
  - netplan `macaddress:` is ignored (`skw_ndo_set_mac_address` -EBUSY).
- BT: hci0 comes up soft-blocked; `rfkill unblock bluetooth` + `bluetoothctl power on` → scan works.
- Warm reload fails (`CP-ready timeout`, -62) even with chip enable toggled, also upstream modules: power cycle needed.
- Driver repo `armbian-drivers`, branch `swt6621s`: filter-repo import of e49829a into `swt6621s/`, plus tvbian
  0013, 0005 (`skwbt.skip_codec_reads`), 0014 (MAC from `serial-number`), 0002 (`txba_stale_sec`, hand-ported).
  - Not ported: 0003, 0015 (covered), 0016 (conflicts), 0006-0012 (already in).
- DT: GPIO3_B2 as sdio-pwrseq `reset-gpios`, `seekwave,sv6160lite` node, uart2 disabled.

## 2026-12-11

### WiFi packaging and slipstream

- With kernel aed71bf the boot SDIO scan found no card: `wifi_en` (GPIO0_D0) must be high, though Android's regulator
  says active-low. Fork commit "wifi_en is active-high, as the SDIO vmmc" (`vmmc-supply = <&wifi_en>` on `&sdio`).
  - Old DTB on the board: `/root/rk3539-mekotronics-r35.dtb.aed7`.
- First packaging: upstream `extensions/swt6621s-dkms.sh` (KickPi K2B v2/K3B, Novice-PG debs) made to build from
  rpardini/armbian-drivers; R35 firmware then in that repo (removed 2026-12-12).
- Boot test kernel 6a528c7 + alias DTB: card at 15 s, modules ~21 s, MAC `fe:fd:fc:3f:c2:44` (from SoC serial).
- Slipstream replaces DKMS: `drivers_network.sh` `driver_swt6621s` (rk35xx vendor), pinned SHA, `CONFIG_SWT6621S=m`.
  - Driver: one `SWT6621S` Kconfig symbol; `-Waddress` fix in `skw_recovery_del_peer()` (`CONFIG_WERROR=y`).
  - Firmware to armbian-firmware `seekwave/*.mekotronics,r35.*`, fork override in `common-rpardini.conf`.
  - At this stage `firmware_dir=seekwave` was needed on all three modules (else -2, ~70 s wait).
- Driver 9426562: autoload by SDIO/platform aliases, empty `firmware_dir` also searches `seekwave/`; no modprobe.d or
  modules-load.d. Boot 36.5 s. Old files on the board in `/root/swt6621s-conf-old/`.
- Predictable names: `ethernet0 = &mac`, `net.ifnames=0` dropped: FEPHY `end0`, WiFi `wlan0`.
  - MAC is now ethaddr `22:3c:66:fe:ab:4d` (was eth1addr `26:3c:66:fe:ab:4d`, the Android one).
- User (2026-12-11): R35 only (widened 2026-12-12).

### Vendor files, schematics, DT follow-ups

- Vendor (Mike) sent two batches, including the factory board DTS source: see [factory](factory.md).
  - Fork commit "mekotronics-r35: add the 0x212 IR remote".
- Schematics arrived (Rockchip reference), read by a Sonnet subagent, spot-checked: see [schematics](schematics.md).
- Vendor reply to Mike drafted in that session: MaskROM pads/button, U-Boot source, eMMC HS400, schematics, remote.
- Three fork commits (squashed 2026-12-12):
  1. "fixes from the schematic": `vcc3v3_sd0` on GPIO6_A7 as `vmmc-supply`, pwren pinmux gone, `vcc_ddr` 1.25 V,
     `cd-gpios` added (broke SD reads).
  2. "fix microSD reads and WiFi boot": `wifi_en` lost `regulator-boot-on`. Before, under mainline U-Boot WiFi failed
     every boot (`-110` cold, `ret=-62` warm). Its SD part didn't work.
     - Manual recovery then: `rmmod skwbt skw_sdio_lite`, unbind/bind `fdd00000.mmc` on `dwmmc_rockchip` (off 3 s),
       `modprobe skw_sdio_lite swt6621s_wifi skwbt`.
  3. "native microSD card detect": drop `cd-gpios`, back to `sdmmc0_detn`.
     - With GPIO2_A6 as GPIO: "no card", D2/D3 switch to `jtag_cpu` m0, every data read fails. Writing `0x0f000100`
       to GPIO2A_IOMUX_SEL_1 (0xFD1E0044) made reads work. grf.c has no RK3538 entry.
- Kept: `clk_32km0_pins` in sdio-pwrseq (user), GPIO3_B2 chip enable. VBUS switches already in `rk3538-evb.dtsi`.
- Board test (eMMC boot, mainline U-Boot, local dtbs): WiFi+BT cold and warm; SP32G hot-plug, 23.9 MB/s, 0 errors.
  - Installed kernel package (fork 8a10042) still had old dtbs.

### microSD

- Same DT as Android. SP32G 29.7 GiB, HS 50 MHz: read 23.8 MB/s, write+verify 22 MB/s, ext4 + fsck clean, 0 errors.
  (Card wiped, user OK.)
- Vendor 6.1 never runtime-suspends `fde00000.mmc`, so native CD works; a mainline DT will still want `cd-gpios`.

### MCE remote, LEDs, button

- `rk3539-mekotronics-r35-mce-ir.dts`: `gpio-ir-receiver` + `rc-rc6-mce` on GPIO0_A3, vendor NEC remotectl off (no IR
  wake). Not the default: extlinux `fdt` points to it (`extlinux.conf.bak-pre-mce`).
  - Rosewill remote: 0x800f041e-0x800f0421 arrows, 0x800f0410 VOLUMEUP.
  - Needed `userpatches/kernel/rk35xx-vendor-6.1/0000.patching_config.yaml`, else `dt/` was silently ignored.
- Only `pwr-red` is populated (user). Recovery button evtest OK (user).

### eMMC HS400 + mmc aliases

- Q2J96R: EXT_CSD card type 0x57, STROBE_SUPPORT[184] = 0. HS200 125.6/37.6 MB/s, 3918/4201 IOPS;
  HS400 156.2/40.2 MB/s, 3907/4452 IOPS; fio verify clean, 44.6 °C. Debugfs "actual clock 100000000" looks wrong.
- Tested with Linux on SD and a test DTB (original kept as `.dtb.orig`). Bench script: scratchpad `emmc-bench.sh`.
- DT commit "rk3539-mekotronics-r35: mmc aliases, eMMC HS400" (mmc0 sdhci, mmc1 sdmmc0, mmc2 sdio), squashed into
  the board commit. Boots from eMMC under mainline U-Boot.
  - backup: `backup/r35-pre-hs400-squash`

### Fork reorder, PRs

- Reordered into PR blocks: (1) not R35: fusb302 DEBUG, recomputer adc keys, clk-phase-mmc-hs400, meko HS400;
  (2) panthor (3 `[BACKPORT]`, soft reset, dtsi); (3) ".gitignore: use mainline's top-level .gitignore";
  (4) "add Mekotronics R35 (RK3539)" (8 commits squashed).
  - backups: `nyanmisaka-rk-6.1-rkr7.2-fixes-bak-20261211` (old order), `-bak2-20261211` (before `[BACKPORT]`)
- PRs cut by the user with prtool: armbian/linux-rockchip #645, #646, #647.
- Kodi image ext `kodi-gbm` (was `kodi-gbm-rkmpp`; vendor → rkmpp, edge* → v4l2requests, backports mesa, panthor
  overlay only rk3588 vendor) + hook `/etc/armbian/firstlogin/on-completed-start-units.d/`. Meant for upstream.

### Board extras installed by hand (state of 2026-12-11)

- docker.io + docker-cli, kmscube/glmark2/mesa-utils/alsa-utils, mesa from trixie-backports, kernel headers
  (+ bison flex libssl-dev libelf-dev pahole).
- `/root/clips` (+ `dec.sh`), `/root/kj.py` (Kodi JSON-RPC :8080), `/root/gpu-pm-test.sh`, `/root/panthor-src`,
  `/root/panthor-fix` (both obsolete), `/srv/kodi`, `/root/swt6621s-conf-old/` (can go).
- The board was `.246` while booting from the USB stick; `192.168.66.24` on eMMC.

## 2026-12-12

### Fork squash

- The 4 follow-ups (schematic fixes, wifi_en not boot-on, native detect, no rk3538 compatible) squashed into the board
  commit, .gitignore moved before it, DT comments cut. Fork then needed a force push (user).
  - backup: `backup/rk61-fixes-pre-r35-squash-20261212`

### Seekwave

- Firmware out of the driver history (user): filter-repo in a scratch clone, tip commit "firmware lives in
  armbian-firmware, not here"; `src/` byte-identical.
  - backups: `swt6621s-backup-20261212`, `seekwave-mekotronics-r35-backup-20261212`,
    bundles in `dumps/backups-20261212-seekwave/`
- Firmware branch: "seekwave: add generic SWT6621S firmware" (author retro98boy, runtime set only) + R35 commit.
- Both forks force-pushed (user OK); `extensions` pins 6c98e084fef2. Old SHAs stay on GitHub until GC.
- PRs sent: armbian/drivers#1 (`swt6621s`), armbian/firmware#166 (`seekwave-mekotronics-r35`).
  - Planned after merge: drop the firmware override, take the driver from armbian/drivers and repin.
- User: K3B (rockchip64 edge) and K2B V2 (sunxi64 current/edge) slipstreamed too; `swt6621s-dkms` and their
  module-loading BSP files dropped (local). 7.4 key-op fix (pin 1bf33515e70c, README note on firmware filtering).
  - Driver-only builds OK on 6.18.65, 7.3.6, 7.4; no board tests. K2B V2 needs the generic firmware from #166.

### HDMI 1080p cap, MPP, CEC

- Found, fixed and tested the same day: [media](media.md).
- Handed to the `kodi-rockchip-gbm-updates-nyanmisaka` session: newer MPP, maybe FFmpeg and librga.
- `extensions` 74214e5bb8 "kodi-gbm: use kodi-rockchip-deb's stable .deb names" (release 20261212-0430).

### Plymouth on the Kodi image (board-tested, user: handover "perfect")

- Junk on HDMI and serial (image `cf880283f1`): extlinux dropped `splash` (`d03371a0f7`), plymouthd ran anyway.
- `extensions` commits: `a3244e3b79` extlinux `splash plymouth.ignore-serial-consoles` (`BOOT_LOGO=no` →
  `plymouth.enable=0`); `42e69f789c` theme `armbian-line-logo`; `74ae351de0` kodi-gbm handover drop-in.
- By hand on the board: `extlinux.conf.orig-noplymouth` backup, theme, drop-ins; gdb installed.
- `armbian` theme segfaults in trixie plymouth 24.004.60 with LED-less keyboards + XKB layout (`get_keymap()`);
  fixed upstream 709f21e (26.x only); `plymouth.use-legacy-input` avoids it.
- Follow-ups: wordmark reds → `#f26522` (host got librsvg2-bin); dropped the `ShowStatus=error` drop-in (reverses part
  of Igor's #11596), so `[ OK ]` lines show on serial only.
- nl_NL locale came from firstlogin geolocation (user: fine).
- Image 26.12.12 showed only the line: stale cached initrd. Fix "initrd: cache hash covers the Plymouth theme";
  board fixed with `update-initramfs -u` (reboot to confirm).
- `BUG: Bad page state pfn:13932` at ~2.9 s on eMMC boots via mainline U-Boot, once an Oops and hang
  (`dumps/meko-r35/uart-logs-panic-1.txt`). Fixed later, see UA4.

## 2026-12-13

- Image meko-26.12.13-2213 (HS400); user flashed it per its README with rkdeveloptool: works.
- Mail to Mike (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-13.txt`): image ready for testing.
- #645 and #647 merged.

## 2026-12-14

- HS400 failed on Mike's unit: at ~128 s `Can't reduce the clock below 52MHz` floods, root read-only. Photos in
  `dumps/meko-r35/mike-issues-v1/`.
- Three DTBs: default HS200 150 MHz, driver type 4 (= Android), `-emmc-slow` (52 MHz), `-emmc-hs400`.
  Fork commit "eMMC HS200 default, slow/HS400 variants", kept separate (user).
  - backup: `backup/rk61-fixes-pre-emmc-variants-20261214`
- Local image build (`runs/mekotronics-r35-vendor-20261214-145914.log`), DTBs checked; not booted on a board.
- meko-26.12.14-2214 built (HS200 default, kernel `1d7e591675bf`, run 49304067635).
- Mainline U-Boot is already HS200 at 150 MHz (`MMC_HS200_SUPPORT=y`); "U-Boot runs HS400" was about the factory one.
- User: keep extlinux, no boot.scr. extlinux can't pick root per boot device.
  - bootstd extlinux sets no devtype/devnum, and `append` has only `${var}` expansion.

## 2026-12-15

### Mike's logs (`dumps/meko-r35/mike-uart-captures-1/`, UTF-16LE)

- 13-2213: `#5 Dec 12 17:43:22` = `b65fd6eab0e4` (`6.1.172-Sb65f-…`, runs 49164867142 / 49111681117).
  Root UUID 13: `30143249-6f1e-41f5-b9a7-492edeed0d5e`; 14: `ef49876a-ee01-4457-a1ad-d3f938200622`.
- His eMMC is `RX14MB` 29.1 GiB (ours `Q2J96R` 14.7 GiB), RAM LPDDR3 4096 MB Col=11 MID 0x1 (ours 2048, Col=10, 0xff).
  - Vendor IDs from memory 0x01 Samsung, 0xff Micron: unverified.
- Mainline U-Boot (HS400) reads it fine; kernel HS400 errors 85 ms after init (6124 clock lines, 42+175 I/O errors).
  Our Q2J96R on the same kernel + DTB (`uart-logs-emmc-mainline.txt`): 0 errors.
- The clock message is a symptom: `dwcmshc_rk3568_set_clock()` refuses <= 52 MHz while timing is HS200/HS400.
  No public hits for `RX14MB` / `Q2J96R`.
- `usb-log.log`: stick on the OTG port, kernel still loaded from eMMC; root on `sda1` only by the UUID race.
- 14-2214 from eMMC (`emmc-log-2.log`): HS200, no errors, 43 s to login. 3 clock lines at init are baseline.
  - Mike (via user): Kodi plays; his part is an eMCP (eMMC + 4 GB LPDDR3). Still no manfid/CID/EXT_CSD.

### eMMC decision

- User: HS200 default only, variant DTBs dropped; HS400 in the MCE IR DT (`extensions` "R35 MCE IR: eMMC HS400").
- Fork commit amended to "rk3539-mekotronics-r35: eMMC HS200" (`36f466f71efa`), sent by the user as linux-rockchip #649.
  - backup: `backup/rk61-fixes-pre-emmc-hs200-only-20261215`

### Fork rebase

- Rebased onto armbian rk-6.1-rkr7.2 42f1738d098d (#645-#647 merged, their 7 commits dropped), force-pushed (user OK).
  - 5 commits left: fusb302 DEBUG, adc keys, clk-phase-mmc-hs400, meko HS400, R35 eMMC HS200.
  - backup: `backup/rkr7.2-fixes-pre-rebase-armbian-20261215`
- #646 merged by now; #649 merged by 2026-12-16.

### USB ports

- OTG/MaskROM port = DWC3 `usb@fc000000`; host port = EHCI/OHCI `fc100000` / `fc180000`.
- Mainline U-Boot v2026.10 keeps `dr_mode = "otg"`: binds the gadget, never scans it (`dwc3_glue_bind_common()`).
  - The 12-10 "U-Boot runs it as xHCI host" was the factory U-Boot.
- Boot order `mmc1 usb mmc0 pxe dhcp` (board file). Booting a stick on the host port: untested then.

### Mails

- eMMC findings (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15.txt`), HS200 + soak test (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-hs200.txt`).
- No desktop on R35, offer R58X-Pro (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-desktop.txt`) (superseded 12-22);
  asks Mike for a 4 GB unit and old test units.
- GNOME via armbian-config (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-15-desktop-2-configng.txt`).

## 2026-12-20

- armbian/firmware#166 merged.

## 2026-12-22

- armbian/build board PR merged.
- GNOME + Chrome image boots; hardware decoding once `/dev/mpp_service` is accessible (rk35xx has no udev rule;
  fixed in the `rockchip-vaapi` extension).
- GHA profile builds R35 GNOME next to Kodi (user).
- Mail to Mike (`drafts/kernel/rk3539-meko-r35/rk3539-meko-r35-email-mike-2026-12-22-chrome.txt`): release meko-26.12.22-2245.

## 2026-12-27

- Rebuilt GNOME image decoded YouTube on the CPU: `libva-drm2` missing. Fixed in the extension and by hand on the
  board; YouTube plays in hardware (user).

## 2027-01-01

- Drive-scan theory for Mike's wizard report; rebuilt images as meko-27.01.01-2269, mail written.
