# K12: log

History, oldest first. Current state: [README.md](README.md).

## 2026-11-28

- Series started from the Armbian rockchip64-7.4 DT
  - base: `kernel-mmind/v7.5-armsoc/dts64` b4f857a1d2ca5
  - plan: `~/.claude/plans/tender-beaming-yeti-of-eff2b3e9-f340-40d1-8ec3-a12d987a9752.md`
  - considered: mSATA `.dtso` in the series (precedent `rk3568-ok3568-c-fit-pcie-sata.dtso`); dropped, untested here
- State of blade3c before: Armbian edge 7.4.0-rc4 (#15, built 2026-11-22), booted through boot.scr
  - both RTL8125 (end0 up), both fusb302 ports registered, pwm-fan 234 RPM at level 1
  - dmesg: `hdmi0-sound` deferred (asoc-simple-card parse error), `dw-dp ... failed to get follow-up bridge` on dp0/dp1
  - dmesg: pm-domain "supply domain not found" (no pd_npu/pd_gpu domain-supply)
- Schematic cross-check: report in the session scratchpad, `sch/crosscheck.md` (Sonnet; key points verified by hand)
- 3 patches + cover ready, wording approved by the user
  - 1 `dt-bindings: vendor-prefixes: Add Mixtile`
  - 2 `dt-bindings: arm: rockchip: Add Mixtile Blade 3`
  - 3 `arm64: dts: rockchip: Add Mixtile Blade 3` ("4-pin 5V PWM fan header" is the user's addition)
  - cover text also in the session scratchpad, `k12-cover.txt`
- `b4 prep --auto-to-cc`
  - To: Rob Herring, Krzysztof Kozlowski, Conor Dooley, Heiko Stuebner
  - Cc: devicetree, LKML, linux-arm-kernel, linux-rockchip; single block, no duplicate
- Checks
  - CHECK_DTBS W=1: clean for board nodes; SoC-level vop resets + dfi clocks warnings, as on every rk3588 board of that mmind tip
  - dt_binding_check for rockchip.yaml + vendor-prefixes: clean
  - dt-check-style strict: only the documented exceptions
  - &label order natural: pwm8 before pwm14; pcie30phy before pcie3x4, as all upstream
  - checkpatch --strict and `b4 prep --check`: only MAINTAINERS (+ SoB, until the user added it on 1–3)
  - `b4 send -o`: 4 messages `[PATCH 0/3..3/3]`, signed (openpgp), no AI trailers; `b4 send --dry-run` OK
- Cover: sentence about the USB-C1 data role swap removed (user)
- armbian-build `extensions`
  - "rockchip64-7.4: mixtile-blade3: DT from the upstream submission" (byte-identical to the series)
  - "…: vendor 5-step fan curve (Armbian-only)"
  - "mixtile-blade3: udev rule to make USB-C1 the USB host on attach"
- The udev rule: board `.csc`, `post_family_tweaks__mixtile_blade3_usbc1_data_role_host`, non-vendor branches
  - `90-mixtile-blade3-usbc1-host.rules`: typec_partner add under `1-0022` → `systemd-run`
  - `/usr/lib/armbian/mixtile-blade3-usbc1-host` writes `host` to data_role, retrying on EAGAIN
  - installed by hand on blade3c; reboot with the dock on USB-C1: host, DP alt mode D, console on the dock's monitor (user)
  - same boot: dock USB 3 at 5 Gbps, 12 V held
- Power loss at 21:36: my test swapped USB-C1 back to device while DP alt mode was active
  - replaying the attach event late after that gave DP but no USB 3 ("USB0 root hub has no ports")
  - a dwc3/usbdp runtime-muxing race, not seen at boot; watch for it in Sebastian's series
- blade3c: extlinux `default k12` (series dtb in `/boot/dtb-k12/`), powered through the dock on USB-C1
  - installed: iperf3, kmscube, libdrm-tests, edid-decode, alsa-utils, v4l-utils (user OK)
  - pulled: `ghcr.io/rpardini/mesa-teflon-etnaviv-rocket-docker:latest`
- Backups
  - `backup/k12-pre-wording-20261128`, `backup/k12-pre-auto-to-cc-20261128`, `backup/k12-pre-cover-noswap-20261128`
  - armbian-build: `backup/extensions-pre-blade3-upstream-dt-20261128`

## 2026-12-01

- Armbian PR 11607 feedback addressed, amended into `extensions`
  - evtest-hash: AX200 in mini-PCIe didn't link → `vcc3v3_minipcie` always-on + boot-on restored, in K12 too
  - no upstream credit tag for evtest-hash for now (user); changed 2026-12-02
  - iav: udev rule + helper moved to `post_family_tweaks_bsp__`, PREBOOT quoting comment fixed
    - BSP-owned plain files: Armbian's BSP conffiles are an allow-list
  - iav: helper exits quietly on EINVAL (non-PD charger); CodeRabbit: `LC_ALL=C` in the helper
- Cover: one sentence on vcc3v3_minipcie always-on/boot-on (AX200, mSATA)
  - no `&sata2` in the DT: already disabled in rk3588-base.dtsi (user)
- Tested on blade3a + blade3c: edge 7.4.0-rc5, extlinux `u2ep` with updated pinned versions (`.bak-20261201`)
  - blade3a: mSATA links at 6 Gbps; before, link down, regulator disabled after probe
  - both: 2x 2.5GbE, DRM binds; blade3c HDMI console OK (user)
  - BSP debs from `output/debs` installed, dpkg owns the rule; blade3a USB-C1 swapped to host
  - blade3c on a plain PD supply that rejects DR_SWAP: helper logs "Operation not supported", kept on purpose (user)
  - AX200 itself not tested (no card)
- v1 ready with 3 patches, cover reworded by the user
  - intro "notable": two FUSB302, U.2 + breakout allows PCIe EP mode; NIC paragraph shortened
  - "Tested … v7.4-rc5" kept, although most items were tested on rc4 (user)
  - EP mode mentioned without an overlay in the series (user)
  - checks OK, 4 messages, CHECK_DTBS same output as 2026-11-28
- Later: patch 4/4 added, `arm64: dts: rockchip: Add Mixtile Blade 3 U.2 PCIe endpoint overlay`
  - `rk3588-mixtile-blade3-u2-pcie-ep.dtso`, byte-identical to Armbian's `mixtile-blade3-u2-pcie-ep.dtso` (Armbian keeps its name, user)
  - Makefile: `.dtbo` and a combined `-dtbs` dtb; precedent Rock 5B (`40658534756f`)
  - new CHECK_DTBS warning: `vpcie3v3-supply` on `pcie-ep` isn't in `rockchip-dw-pcie-ep.yaml`
    - `rockchip_pcie_probe()` enables it in both modes; upstream `rk3588-rock-5b-pcie-ep.dtb` has the same warning; kept (user)
  - cover by the user: "…binding fix separately later if you all agree" (before: "I might send a binding fix separately later")
  - user's SoB on 4/4; 5 messages `[PATCH 0/4..4/4]`; get_maintainer adds only git-fallback names for 4/4
- Late: microSD card detect as a GPIO, Heiko's Rock 5 ITX style (user)
  - `cd-gpios = <&gpio0 RK_PA4 GPIO_ACTIVE_LOW>`, new `sdmmc_det_pin` (GPIO0_A4, RK_FUNC_GPIO) in the `sdmmc {}` pinctrl group
  - pinctrl-0 = `sdmmc_bus4 sdmmc_clk sdmmc_cmd sdmmc_det_pin`
  - user chose `pcfg_pull_none`; in-tree split: Radxa pull_none (Heiko-applied), FriendlyELEC/LCKFB pull_up
  - amended into 3/4 and the Armbian DT commit, with a cover paragraph
  - why a GPIO: runtime PM, see [`rockchip-sdmmc-cd-gpios.md`](../rockchip-sdmmc-cd-gpios.md)
- Backups
  - `backup/rk3588-mixtile-blade3-20261201-pre-minipcie`
  - `backup/rk3588-mixtile-blade3-20261201-pre-cover-regulator`
  - `backup/rk3588-mixtile-blade3-20261201-pre-cover-fixes`
  - `backup/rk3588-mixtile-blade3-20261201-pre-ep-overlay`
  - `backup/rk3588-mixtile-blade3-20261201-pre-cover-patch4`
  - `backup/b4-blade3-pre-cd-gpios-20261201`, `backup/b4-blade3-pre-pull-none-20261201`
  - armbian-build: `backup/extensions-20261201-pre-pr11607-feedback`
  - armbian-build: `backup/extensions-pre-cd-gpios-20261201`, `backup/extensions-pre-pull-none-20261201`

## 2026-12-02

- microSD tested with cd-gpios on blade3a + blade3c: card detect never asserts on our two units
  - CI debs 26.12.02-2175, edge 7.4.0-rc5
  - DT side correct: GPIO muxed, bias disabled, `cd` IRQ registered ("Got CD GPIO"), reads high with an empty slot
  - with a card, GPIO0_A4 stays 1 on both: 3 cards, re-seated, logged every 100 ms
  - the controller's CDETECT (0xfe2c0050, `sdmmc_det` function + internal pull-up, sdmmc powered) says no card either
  - the cards work: test dtb in `/boot/dtb-sdtest/`, extlinux label `sdtest`, `broken-cd` + `sdmmc_det` mux
  - blade3a back on `u2ep` (backup `extlinux.conf.bak-20261202-sdtest`)
- The kernel's cd-gpios path works: GPIO0_A4 forced low through devmem on blade3c
  - IRQ → 200 ms debounced rescan → card found; released → "card removed"
  - method: "Forcing card detect" in [rockchip-sdmmc-cd-gpios.md](../rockchip-sdmmc-cd-gpios.md)
- evtest-hash on PR 11607: on their unit GPIO0_A4 goes low with a card
  - cd-gpios + pull_none works for boot, removal and hot re-insert; without cd-gpios, no card at all
- Schematic v1.1.0 and v1.2.0: sheet 24 identical except for the title block
- U-Boot ruled out: Armbian U-Boot 2026.10 leaves nothing behind that matters
  - its DT: `dt_upstream_rockchip/rk3588-mixtile-blade3.dts`, older 7.3-era copy, no cd-gpios, `sdmmc_det` function
  - the kernel's iomux/DDR/bias were verified at runtime, and the pad follows when driven low
- Rebased from mmind to `v7.4-rc5` (user); range-diff: all 5 identical
  - nothing in the series needs mmind; 3-way merges cleanly on rc5, torvalds/master and next-20261201
  - dt_binding_check clean; CHECK_DTBS only the EP `vpcie3v3-supply` warning (the vop/dfi ones came from mmind)
- Decision (user): keep cd-gpios in v1, as confirmed by evtest-hash (assumed newer PCB revision)
  - superseded on 2026-12-03
  - question for evtest-hash: revision, socket part, CD on all their units (draft in that session)
- 3/4 from PR 11607: "30-pin GPIO header" (was 40-pin), Kevin Zhuang credited (user). PR 11607 merged
  - `Co-developed-by:` + `Signed-off-by: Kevin Zhuang <kevin.zhuang@focalcrest.com>`, before the user's SoB
  - a lone extra SoB would mean "transported" (submitting-patches.rst)
  - precedent: MNT Reform 2 5324af2d029d, Anbernic RG-DS 9e3f8ae04000, Axelera 111c 4cfbc536b872
  - b4 adds Kevin to Cc on 0/4 and 3/4
- Cover by the user: "The DT was Co-developed-by Kevin Zhuang (Focalcrest/Mixtile) and was checked against the public schematic [1]."
- Armbian overlay `sd-broken-cd` + rpardini default (dropped again 2026-12-03)
  - `mixtile-blade3-sd-broken-cd.dtso`, 7.4 only: overlays can't delete `cd-gpios`, but dw_mmc get_cd() checks NEEDS_POLL first
  - "rpardini: conf: mixtile-blade3: `sd-broken-cd` overlay by default (current, *edge)" in `common-rpardini.conf`
  - bleedingedge (7.5) had no rockchip64-7.5 patch dir: a no-op there
- Boards: extlinux label `sdbcd` (= u2ep + `/boot/dtb-sdtest/mixtile-blade3-sd-broken-cd.dtbo`) is the default
  - blade3c backup: `extlinux.conf.bak-20261202-sdbcd`
  - both find cards by polling, GPIO0_A4 still 1
  - blade3c's card wiped afterwards (it held an ext4 `kernel` + `rootfs` image)
- Backups
  - `b4/rk3588-mixtile-blade3-bak-mmind-20261202`, `backup/b4-blade3-pre-cover-sd-confirmed-20261202`
  - `backup/b4-blade3-pre-30pin-kevin-sob-20261202`, `backup/b4-blade3-pre-codevelopedby-20261202`
  - `backup/b4-blade3-pre-cover-zhuang-20261202`

## 2026-12-03

- `broken-cd` added next to `cd-gpios` (user's proposal on PR 11647), then superseded the same day
  - evtest-hash: on v1.1.1 the contact is a separate spring, flaky/worn on their unit too
  - precedent with both on one node: `stm32f769-disco.dts`; comment in `armada-388-gp.dts`
  - comment in the DT was `/* The card detect contact is unreliable on some boards: poll */`
  - Armbian: overlay and rpardini default dropped; Igor asked to hold the merge of PR 11647 until this update
  - the boards' `sdbcd` label still loads the old overlay: harmless, switch when reflashing
- Later: `broken-cd` only; `cd-gpios` and `sdmmc_det_pin` dropped (user, after evtest-hash: the combination only polls anyway)
  - no comment and no pinctrl override: inherits the dtsi's `sdmmc_det` function mux
  - cover paragraph shortened by the user:
    - "The microSD slot uses broken-cd (polling) and no cd-gpios. The socket's card detect is a separate mechanical spring contact, and it's unreliable."
    - "The SDMMC_DET_L wiring itself is fine (GPIO0_A4, external 100K pull-up, [1] page 24)."
  - checks OK, one dt-check-style warning fewer; no board re-test (user)
  - Armbian: commit amended, now "rockchip64-7.4: mixtile-blade3: microSD: broken-cd (poll)"
  - PR 11647 description not updated (user)
- Backups
  - `backup/b4-blade3-pre-broken-cd-20261203`, `backup/b4-blade3-pre-cover-broken-cd-20261203`
  - `backup/b4-blade3-pre-broken-cd-only-20261203`, `backup/b4-blade3-pre-cover-broken-cd-only-20261203`
  - `backup/b4-blade3-pre-cover-trailing-ws-20261203`
  - armbian-build: `backup/extensions-pre-blade3-broken-cd-20261203`, `backup/extensions-pre-blade3-broken-cd-only-20261203`

## 2026-12-06

- K11/K30 review feedback checked against K12: only the PD role bits were missing (first deferred 2026-12-04)
  - covered: `hdmi0_tx_on_h` pinctrl, no xHCI `phys` override, vdo 0x1c46, pd_gpu/pd_npu domain-supply, label order
  - not applicable: no BT, no gpio-keys, no analog codec; `&tsadc` okay is needed on RK3588
- PD DRD/DRP bits squashed into 3/4 (user), tested on blade3c; checks unchanged
  - test dtb: `/boot/dtb-pdtest/rk3588-mixtile-blade3-pd-drd.dtb`, an fdtput copy of the Armbian dtb
  - extlinux label `pddrd` (= sdbcd + that dtb) is now the default (user); backup `extlinux.conf.bak-20261206-pre-pddrd`
  - Armbian: "rockchip64-7.4: mixtile-blade3: USB-C PDOs advertise DR_Swap (and PR_Swap on USB-C0)", v1 lore link amended in
- **v1 sent** by the user: `<20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>`
  - tag `sent/20261128-rk3588-mixtile-blade3-840833cfb8bc-v1`, base v7.4-rc5
  - the Armbian DT/overlay/broken-cd commits were already in Armbian main
- Sashiko on v1: 1/4 and 2/4 clean, 2 Low findings
  - 3/4: root port `pcie@0,0` under `&pcie2x1l0` has `bus-range = <0x20 0x2f>`; it wants `<0x21 …>`
    - no runtime effect: Linux only parses bus-range on the host bridge
    - our range had precedent, all applied by Heiko: rk3588-evb1-v10 3948b4a9bbbb, rk3588-h96-max-v58 b53864811b35
    - also rk3588-armsom-sige7 d6166ea4cc49, rk3588s-khadas-edge2 5d3bc83cc095, rk3588-youyeetoo-yy3588 66f407e2c3b9
    - also rk3576-evb1-v10, rk3576-khadas-edge-2l
    - reply to `<sashiko-outbox-252687@kernel.org>` asking Heiko drafted, never sent: `lore/topics/K12/drafts/v1-3of4-sashiko-bus-range-reply.txt`
  - 4/4: `vpcie3v3-supply` not in the EP binding; already fixed by Rob Herring, no reply (user)
    - [dt-bindings: PCI: rockchip-dw: Allow endpoint supply](https://lore.kernel.org/all/20261109184948.477095-1-robh@kernel.org/), R-b Heiko
    - applied by Mani 2026-11-24 as c72d9039a00d (`pci/controller/dwc-rockchip`), in next-20261204, not in v7.4-rc5
    - found with `scripts/20-lore.sh search pcie-ep-vpcie3v3`
- Backups: `backup/b4-blade3-pre-pd-drd-20261206`; armbian-build: `backup/extensions-pre-blade3-pd-drd-20261206`

## 2026-12-07

- Shawn Lin on v1 3/4: `mmc-hs200-1_8v` is redundant; and "no detect pin?" about `broken-cd`
  - sdhci sets HS200 from caps1 SDR104, see `sdhci_setup_host()`; only HS400 needs DT
  - in-tree rk3588: 36 boards with hs400; 6 with hs200 (sige7, tiger, jaguar, nanopi, radxa-cm5, blade3)
    - 2 with neither (orangepi-5b, -5-pro)
  - no maintainer ruling on lore; Johan Jonker asked to remove it on Helios64 (2020)
  - draft reply: `drafts/kernel/rk3588-emmc-hs400/reply-shawn-k12-v1-3of4.txt`
- v2 prepared (user): 3/4 drops `mmc-hs200-1_8v`; the stock DTB still gets HS200 on blade3c; no trailers on v1
  - Armbian: "eMMC: drop redundant mmc-hs200-1_8v" in the 7.4 DT
- HS400 history
  - the vendor 6.1 DT has HS400 + enhanced strobe
  - Armbian switched to HS200 (user, 2024-06): "hs400 causes immediate trouble, hs200 works at around 150mb/s"
  - that predates Shawn's a28352cf2d2f (2025-10-20, DLL_STRBIN_TAPNUM_DEFAULT 0x4)
    - it fixed HS400 corruption on NanoPC-T6 (Dragan Simic: HS200 downgrades no longer needed)
- HS400 retest on blade3c: reads OK, writes fail at once (edge 7.4.0-rc6, rootfs on NVMe)
  - eMMC SanDisk DA4128 116 GiB (manfid 0x45, 02/2022), CARD_TYPE 0x57 (HS400), STROBE_SUPPORT 1
  - DTB through fdtput: hs200 → hs400-1_8v + enhanced-strobe; "new HS400 Enhanced strobe MMC card", 187.5 MHz
  - 3x 4 GiB O_DIRECT reads identical, 179 MB/s
  - first O_DIRECT write: "running CQE recovery", "cqhci: Failed to halt", "spurious TCN for tag 2"
    - WARNING in cqhci_irq, I/O errors from sector 0
  - control with the HS200 DTB, same kernel: 6 passes of 2 GiB write + read-back OK
  - not tried: HS400 without enhanced strobe, HS400 with CQE off
- Root cause: mainline's HS400 TX DLL tap 0xA is one past the working window (0..9) → topic K36
  - vendor uses 9 since 2022-03 (ed08d01ec6a94); write-up: [rk3588-emmc-hs400](../rk3588-emmc-hs400/README.md)
- The HS200 control wrote from sector 0 and wiped U-Boot on the eMMC; the user restores it
  - the test script now writes at 1 GiB only
- blade3c: vendor 6.1.172 kernel installed (fork 13d072474436, DT HS400 ES, `supports-cqe`), not tested at that point
  - extlinux labels `vendor` (default), `edge-hs200`, `edge-hs400`
- Backup: `backup/b4-blade3-pre-v2-hs200-20261207`

## 2026-12-08

- v2 also changes the root port to `bus-range = <0x21 0x2f>` (user; the draft to Heiko is obsolete)
  - Armbian: "rockchip64-7.4: mixtile-blade3: PCIe root port bus-range starts at its secondary bus" (7.3 copy left as is)
- Rebased onto next-20261207, which has Rob's c72d9039a00d: CHECK_DTBS W=1 fully clean
  - log: `runs/rk3588-mixtile-blade3-checkdtbs-20261208-163926.log`
  - cover: patch-4 paragraph cites Rob's fix as [7], changelog added
- **v2 sent** by the user: `<20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>`
  - tag `sent/20261128-rk3588-mixtile-blade3-840833cfb8bc-v2` (= local tree)
- Shawn on `broken-cd`: "No need for that now, I was just curious" (the rest of that mail is K36)
- Backups
  - `backup/b4-blade3-pre-v2-bus-range-20261208`, `backup/b4-blade3-pre-next-rebase-20261208`
  - `backup/b4-blade3-pre-v2-cover-20261208`

## 2026-12-16

- Mail check: Krzysztof acked v2 1/4 + 2/4 (2026-12-09), nothing from Heiko
  - Sashiko on v2: 1 High on 3/4, USB-C1 `status = "fail"`; not answered, undecided

## 2027-01-01

- Note converted from one file (`notes/kernel/rk3588-mixtile-blade3.md`) and its `STATUS.md` rows
  - the old text: `git show d233dbe:notes/kernel/rk3588-mixtile-blade3.md`
