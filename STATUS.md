# LinuxDev work status

Human-edited tracker for kernel / u-boot work that used to live in Mac-local `/Volumes/LinuxDev`.
Branch-level data the scripts need lives in `topics.tsv` (keep the IDs in sync); everything here is free-form.

- Lore, my posts: <https://lore.kernel.org/all/?q=f%3Aricardo%40pardini.net>
- Forks: kernel `rpardini/linux` (remote `kernel-rpardini-linux`), vendor 6.1 `rpardini/armbian-linux-rockchip-rk3588` (remote `kernel-rpardini-armbian-linux-rockchip-rk3588`), u-boot `rpardini/armbian-patched-u-boot` (remote `uboot-rpardini-armbian`). Remotes are prefixed per clone (`kernel-*`, `uboot-*`, `armbian-*`); list in `remotes.tsv`.
- Armbian patch paths are relative to `armbian-build/patch/`.
- Branch names below are **local** names. On the forks everything lives under `linuxdev-work/`: `b4/x` → `linuxdev-work/b4/x`, `mainline/x` → `linuxdev-work/mainline/x`, `armbian-tree/x` (full Armbian-patched trees) → `linuxdev-work/armbian-tree/x`, `rk61/x` → `linuxdev-work/rk61/x`. `11-vm-checkout.sh` maps them back, so b4 branches stay `b4/*` locally. Pre-existing un-prefixed copies on the forks (old `b4/*`, `pxe-http-boot`, the x13s branch…) are leftovers that can be deleted.
- Status words: `merged` · `sent vN` · `prepared` (b4 ready, unsent) · `wip` · `needs port` (only exists on an Armbian tree; picks do not apply on plain upstream) · `armbian-only` · `debug` · `parked` · `landed` · `drop`

Inventory as of 2026-11-06 (kernel v7.3 / u-boot v2026.10).

## Sent series: links

Per-series links for what's on the lists. Lore `b:` search by change-id finds every version's cover letter; open the thread for replies. Local copies: `lore/topics/<ID>/` (`scripts/20-lore.sh all <ID>`; `up` re-fetches every topic's per-version mboxes). Last checked 2026-12-05.

### K4: RTL8125 PCIe Ethernet in DT (merged, Heiko's tree)

- v6 applied (6/6) by Heiko Stuebner 2026-11-13: 1/6 `4eda11fb5710`, 2/6 `cd745c39406c`, 3/6 `2184164a940c`, 4/6 `ce3c2a83e246`, 5/6 `1d3e2e77edc3`, 6/6 `44020ac2d5ed`
- v6 2/6 (ROCK 5 family): Sebastian Reichel R-b + T-b (ROCK 5B+), 2026-11-11
- Lore, v6 thread: <https://lore.kernel.org/all/20261109-rk3588-dts-rtl-eth-describe-dt-alias-v6-0-91f1efefba0b@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20260524-rk3588-dts-rtl-eth-describe-dt-alias-c1ed187b7c50>
- Patchwork, linux-rockchip (v6 cover): <https://patchwork.kernel.org/project/linux-rockchip/cover/20261109-rk3588-dts-rtl-eth-describe-dt-alias-v6-0-91f1efefba0b@pardini.net/>
- Sashiko:
  - v6 (no findings): <https://sashiko.dev/#/patchset/20261109-rk3588-dts-rtl-eth-describe-dt-alias-v6-0-91f1efefba0b%40pardini.net>
  - v5 (2/7 with findings): <https://sashiko.dev/#/patchset/20260910-rk3588-dts-rtl-eth-describe-dt-alias-v5-0-c1b9e5f10cd6%40pardini.net>
  - v1–v4: `lore/topics/K4/sashiko/v{1..4}.md` (each has its web link)

### K4b: dt-bindings: net: realtek,rtl8125 (merged into net-next)

- Applied to net-next by Jakub Kicinski 2026-11-11: <https://git.kernel.org/netdev/net-next/c/711c458f6f34>
- Lore, v1 thread: <https://lore.kernel.org/all/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/>
- Patchwork:
  - netdevbpf: <https://patchwork.kernel.org/project/netdevbpf/patch/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/>
  - devicetree: <https://patchwork.kernel.org/project/devicetree/patch/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66@pardini.net/>
- Sashiko v1 (no findings): <https://sashiko.dev/#/patchset/20261109-dt-bindings-net-realtek-rtl8125-v1-1-cff4b8a8be66%40pardini.net>

### K9: RK3588 naneng-combphy SATA pipe_con1 (sent v2)

- Lore, v2 thread (R-b: Shawn Lin, Manivannan Sadhasivam, Heiko Stuebner): <https://lore.kernel.org/all/20261115-rk3588-combphy-sata2-6g-v2-1-778e0e8011fe@pardini.net/>
- Lore, v1 thread (Sebastian's review + my T-b request): <https://lore.kernel.org/all/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20261024-rk3588-combphy-sata2-6g-03bb30151552>
- Patchwork:
  - linux-phy: <https://patchwork.kernel.org/project/linux-phy/patch/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/>
  - linux-rockchip: <https://patchwork.kernel.org/project/linux-rockchip/patch/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a@pardini.net/>
- Sashiko v1 (no findings): <https://sashiko.dev/#/patchset/20261109-rk3588-combphy-sata2-6g-v1-1-e9135c91de6a%40pardini.net>
- Sashiko v2 (no findings): <https://sashiko.dev/#/patchset/20261115-rk3588-combphy-sata2-6g-v2-1-778e0e8011fe%40pardini.net>

### K11: Seeed reComputer RK3576 Dev Kit board DT (sent v3)

- Lore, v3 thread: <https://lore.kernel.org/all/20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net/>
- Lore, v2 thread: <https://lore.kernel.org/all/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net/>
- Lore, v1 thread (Shawn Lin: cd-gpios): <https://lore.kernel.org/all/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20261123-rk3576-recomputer-devkit-656fcfcb1051>
- Sashiko v1 (no findings): <https://sashiko.dev/#/patchset/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d%40pardini.net>
- Sashiko v2 (4 findings on 2/2, fixed in v3): <https://sashiko.dev/#/patchset/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e%40pardini.net>
- Sashiko v3 (no findings): <https://sashiko.dev/#/patchset/20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c%40pardini.net>

### K12: Mixtile Blade 3 board DT (sent v1)

- Lore, v1 thread: <https://lore.kernel.org/all/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20261128-rk3588-mixtile-blade3-840833cfb8bc>
- Sashiko v1 (2 Low findings: 3/4 root port bus-range, 4/4 EP vpcie3v3-supply = Rob's c72d9039a00d): <https://sashiko.dev/#/patchset/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968%40pardini.net>

### K30: Mekotronics R58X-Pro board DT (sent v3)

- Lore, v1 thread: <https://lore.kernel.org/all/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20261118-rk3588-mekotronics-r58x-pro-54cfda4bd8a4>
- Patchwork, linux-rockchip (v1 cover): <https://patchwork.kernel.org/project/linux-rockchip/cover/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4@pardini.net/>
- Lore, v2 thread: <https://lore.kernel.org/all/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net/>
- Patchwork, linux-rockchip (v2 cover): <https://patchwork.kernel.org/project/linux-rockchip/cover/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88@pardini.net/>
- Sashiko v1 (3 findings on 3/3, fixed in v2): <https://sashiko.dev/#/patchset/20261120-rk3588-mekotronics-r58x-pro-v1-0-4e70c077c7b4%40pardini.net>
- Sashiko v2 (no findings): <https://sashiko.dev/#/patchset/20261123-rk3588-mekotronics-r58x-pro-v2-0-2a3430cf5f88%40pardini.net>
- Lore, v3 thread: <https://lore.kernel.org/all/20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net/>
- Sashiko v3 (1 finding on 3/3, volume dial polarity; resolved locally for v4, no reply on-list, see the K30 row): <https://sashiko.dev/#/patchset/20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13%40pardini.net>

### U1: RK3588/RK356x SATA fixes, u-boot (sent v2)

- Lore, v2 thread: <https://lore.kernel.org/u-boot/20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net/>
- Patchwork, U-Boot (ozlabs, v2 cover): <https://patchwork.ozlabs.org/project/uboot/cover/20261127-rk3588-sata-fixes-v2027-01-v2-0-dbdf7770972a@pardini.net/>
- Lore, v1 thread: <https://lore.kernel.org/u-boot/20261109-rk3588-sata-fixes-v2027-01-v1-0-e54ca8e68f18@pardini.net/>
- Lore, all versions: <https://lore.kernel.org/all/?q=b%3A20261024-rk3588-sata-fixes-v2027-01-892bf10a3512>
- Patchwork, U-Boot (ozlabs, v1 cover): <https://patchwork.ozlabs.org/project/uboot/cover/20261109-rk3588-sata-fixes-v2027-01-v1-0-e54ca8e68f18@pardini.net/>
- Sashiko: none (doesn't cover the U-Boot list)

## Kernel mainline (K)

| ID | Topic | Branch | Status | Next | Notes |
|---|---|---|---|---|---|
| K1 | rk3588 NPU enablements | `b4/arm64-dts-rockchip-rk3588-npu-enablements` | merged (v2, v6.20/7.0 cycle) | — | change-id `20251230-arm64-dts-rockchip-rk3588-npu-enablements-1e2830d2e7b0` |
| K2 | Radxa Zero 2: type-C controller, NPU | `b4/arm64-dts-amlogic-radxa-zero2-additions` | merged (v2, v6.20/7.0 cycle) | — | change-id `20260114-arm64-dts-amlogic-radxa-zero2-additions-905549fbed3e` |
| K3 | NanoPC-T6 regulator names per schematic | `b4/rk3588-dts-rockchip-nanopct6-fix-schematic-names` | merged (v1) | — | change-id `20260603-rk3588-dts-rockchip-nanopct6-fix-schematic-names-a1b8d27f82e7` |
| K4 | RTL8125 PCIe Ethernet in DT (NanoPC-T6, ROCK 5 family/ITX, CM3588-NAS, R5S, R6C) | `b4/rk3588-dts-rtl-eth-describe-dt-alias-v6-v7.4` | merged (v6 applied by Heiko 2026-11-13, all 6 patches; sent 2026-11-09 on v7.4-rc1, binding split out to K4b) | — (drop the Armbian patch once the tree has it). Sebastian Reichel R-b + T-b (ROCK 5B+) on 2/6; Sashiko v6 no findings. Links: [Sent series](#k4-rtl8125-pcie-ethernet-in-dt-merged-heikos-tree) | change-id `20260524-rk3588-dts-rtl-eth-describe-dt-alias-c1ed187b7c50`; worktree `kernel-rk3588-rtl-eth`; Arm: `kernel/archive/rockchip64-7.4/rk3588-1220-…-many-boards.patch` (b4 dump; 7.3 hand-made, v6 does not apply); notes `notes/kernel/rk3588-rtl8125-dt.md`; lore `lore/topics/K4` |
| K4b | dt-bindings: net: `realtek,rtl8125` (split from K4 v5 1/7, Rob's R-b) | `b4/dt-bindings-net-realtek-rtl8125` | merged (v1 applied to net-next 2026-11-11, `711c458f6f34`; mainline in the 7.5 merge window) | — (drop the Armbian patch once the tree has it). Sashiko v1 no findings. Links: [Sent series](#k4b-dt-bindings-net-realtekrtl8125-merged-into-net-next) | change-id `20261108-dt-bindings-net-realtek-rtl8125-991226c1733f`; base net-next/main; worktree `kernel-rtl8125-binding`; Arm: `kernel/archive/rockchip64-7.4/rk3588-1219-dt-bindings-net-realtek-rtl8125-v1.patch`; notes `notes/kernel/rk3588-rtl8125-dt.md` |
| K6 | rk35xx MAC addresses from OTP, on top of Alexey Charkov's "net: Derive stable MAC addresses from a unique device ID" v5 (of_net `unique-id` NVMEM cell + `rockchip,cpuid`, RK3576 only): our RK3588 fixed-layout + GMAC refs, RK356x GMAC refs, Mixtile Blade 3 RTL8125 refs (K12 cherry-picked, K12 itself untouched), local DEBUG of_net logging + `of_net.force_unique_id=1` | `mainline/rk35xx-otp-nvmem` | wip | 2026-12-04: tested OK, derived == U-Boot's + forced path: blade3c (2x RTL8125B), Meko R58X-Pro (RK3588 gmac0/1), reComputer RK3576 (Alexey's own DT, gmac0/1), Mixtile Edge 2 (RK3568 gmac1; gmac0 build-only); **Tested-by sent 2026-12-04 to the v5 cover** ([lore](https://lore.kernel.org/all/7fcf8e87-fe69-469a-a116-2eede651f843@pardini.net/)), offering our RK3588/RK356x DT once v5 lands; **Alexey 2026-12-04: we should send them ourselves** (he has no hardware) ([lore](https://lore.kernel.org/all/CAKTNdwELt+WfahUyM9sc6CsAdynvC+wfVWciS877e=d5HQcGaQ@mail.gmail.com/)); David Laight objects to the derivation itself (SHA-256, locally administered bit), Alexey keeps it to match U-Boot; Armbian `extensions` rk35xx-6600..6602 + Blade 3 dt committed; Tested-by entry in [`tested-by-pending.md`](notes/kernel/tested-by-pending.md) (Sent) | base `v7.4-rc5` + Charkov v5 (`20261125-rk3576-otp-cpuid-mac-v5-0-b3125c9a5fc8@flipper.net`) + K12 4 patches; worktree `kernel-rk35xx-otp-nvmem`; notes [`notes/kernel/rk35xx-otp-nvmem.md`](notes/kernel/rk35xx-otp-nvmem.md); old v7.3 approach on the fork branch `v7.3-rcX-rk35xx-MAC-from-OTP-plus-RTL-DT` (superseded) |
| K7 | Nio-12L: i2c3 on 40-pin, drop i2c2 drive-strength | `b4/nio-12l-add-i2c-40-pin` | parked | outdated (v7.1 base); folded into K8 (2026-12-01). v1/v2 had no human replies (Sashiko only) | change-id `20260624-nio-12l-add-i2c-40-pin-19e0482fd835` |
| K8 | Nio-12L DT: UFS lanes-per-direction (v7.2 regression), i2c2 drive-strength + i2c3 on 40-pin (from K7), onboard LEDs | `b4/nio-12l-fixes` | prepared | new b4 series v1 (2026-12-01), base torvalds master (v7.4-rc5+): 4 DT patches + draft cover (needs user review). CHECK_DTBS W=1 clean (only SoC-level mt8195 jpeg warnings), dt-check-style strict no new findings, `b4 prep --check` clean, `--auto-to-cc` done. Open: Fixes tag on the UFS patch, subject case, SoB (user). No board retest (user) | change-id `20261201-nio-12l-fixes-ad45ec9aff2c`; ASoC commit dropped (landed upstream differently: 6cb1f09e1f69, 50c5d7f3a9b4); worktree `kernel-nio-12l-fixes`; backups `backup/nio-12l-fixes-v7.2`, `backup/b4-nio-12l-fixes-pre-style-20261201`; notes [`notes/kernel/nio-12l-fixes.md`](notes/kernel/nio-12l-fixes.md); Arm: `kernel/archive/genio-7.3/300{3,4}-*` |
| K9 | RK3588 naneng-combphy SATA pipe_con1 offset (SATA stuck at 1.5 Gb/s) | `b4/rk3588-combphy-sata2-6g` | sent v2 (2026-11-15; v1 2026-11-09; Fixes + stable) | await review / apply (Vinod, linux-phy). Armbian `914-*` stays as is until K9 is merged; regenerate it then (user 2026-11-15). v2 does Sebastian Reichel's review (Yifeng Zhao author + SoB, `[rewrite commit message]`, R-b Sebastian); R-b on v2: Shawn Lin (2026-11-16), Manivannan Sadhasivam (2026-11-27), Heiko Stuebner (2026-11-29); Lucas Tanure Cc'd at tanure@linux.com, Andrew Powers-Holmes dropped. T-b asked 2026-11-10 from &sata2 board owners (Firefly ITX-3588J, ROC-RK3588-RT): none yet. Sashiko v1, v2 no findings. Checked lore 2026-12-05: not applied yet. Links: [Sent series](#k9-rk3588-naneng-combphy-sata-pipe_con1-sent-v2) | change-id `20261024-rk3588-combphy-sata2-6g-03bb30151552`; worktree `kernel-rk3588-combphy-sata2-6g`; Arm: `rockchip64-7.{3,4}/914-*`; u-boot twin U1; notes `notes/kernel/rk3588-combphy-sata2-6g.md` |
| K10 | Seeed reComputer RK3588 Dev Kit (binding + 15 DT patches) | `mainline/recomputer-rk3588-devkit` | wip | b4 prep | includes K11 + PWMv4/counter build fixups underneath; alt attempts `v7.2-rc2-…-claude`, `…-copilot-FAIL` |
| K11 | Seeed reComputer RK3576 Dev Kit: rockchip.yaml + one DTS (to go before K10). DTS = Armbian DT reworked: dt-check-style strict, DP alt mode on USB-C (EVB1-style usbdp `ports`, vdo 0x1c46), `pd_gpu` domain-supply, LEDs led-0/1/2; fan (PWMv4), NPU, DP audio stay Armbian-only | `b4/rk3576-recomputer-devkit` | sent v3 (2026-12-05; v2 2026-12-04, v1 2026-12-01) | await review (Rob/Krzysztof/Conor bindings, Heiko); Krzysztof Kozlowski Acked-by on v3 1/2 (2026-12-07; not picked up locally yet, user); no other human review on v2/v3. v3 = Sashiko v2's 4 findings on 2/2 (drop &tsadc, node `sound`, `PDO_FIXED_DATA_SWAP`, dynamic ES8311 MCLK: 22.05/44.1/48/96k board-tested); Sashiko v3 clean (checked 2026-12-07). Armbian DT synced to v3 (extensions; built, on the board). Intel Mac device mode: worked once (NCM, 336/357 Mbit/s) with the Charkov v2 fusb302 series ported (dropped from armbian-build, patches kept in notes; report draft not sent) + gadget bound before the swap; not reliable, still unclaimed ([notes](notes/kernel/fusb302-mac-device-mode.md)). [Sent series](#k11-seeed-recomputer-rk3576-dev-kit-board-dt-sent-v3), [v3](https://lore.kernel.org/all/20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net/), [v2](https://lore.kernel.org/all/20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net/), [v1](https://lore.kernel.org/all/20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net/) (Shawn Lin: cd-gpios, done in v2) | base linux-next next-20261130 since 2026-12-01 (needs rk3576 `pd_gpu` label ac5f8e47fcb2e, not in v7.4-rc5; backup `b4/rk3576-recomputer-devkit-pre-rebase-20261201` = old mmind dts64 base); manual Cc Zhangqun Ming; worktree `kernel-rk3576-recomputer-rk3576-devkit`; notes [`notes/kernel/rk3576-recomputer-devkit.md`](notes/kernel/rk3576-recomputer-devkit.md); old fork branch `mainline/recomputer-rk3576-devkit` (v7.2-rc2, 6 DTS commits + PWMv4) superseded |
| K12 | Mixtile Blade 3 (RK3588) new-board series: vendor prefix + rockchip.yaml + dts, from the Armbian rockchip64-7.4 DT, checked against the public schematic: RTL8125B x2 behind ASM1182e (aliases), USB-C0 dual-role / USB-C1 sink-only (power input), DP alt mode on both ports, HDMI out + HDMI-RX, 5V PWM fan (2 trips), sata0 (U.2), header i2c5/pwm14/pwm15. Not in v1: mSATA .dtso, CAN2 | `b4/rk3588-mixtile-blade3` | sent v1 (2026-12-06) | await review (Heiko, Rob/Conor). Shawn Lin on 3/4 (2026-12-07): `mmc-hs200-1_8v` redundant (sdhci reads speeds from caps, except HS400), and `broken-cd`: "no detect pin?" (user answers on-list); **v2 prepared 2026-12-07** (user): 3/4 drops `mmc-hs200-1_8v` (Shawn; stock DTB still HS200 on blade3c), no trailers on v1; changelog in cover; CHECK_DTBS only the known EP vpcie3v3 warning, dt-check-style same as v1, `b4 prep --check` only MAINTAINERS, `b4 send -o` 5 signed; Armbian 7.4 DT commit "eMMC: drop redundant mmc-hs200-1_8v"; backup `backup/b4-blade3-pre-v2-hs200-20261207`. Draft reply to Shawn: `notes/kernel/rk3588-emmc-hs400/reply-shawn-k12-v1-3of4.txt` (user sends, before K36). Sashiko v1: 2 Low findings: 3/4 root port bus-range (in-tree precedent; reply to Heiko drafted, not on lore yet 2026-12-07), 4/4 EP vpcie3v3-supply binding (already fixed by Rob, c72d9039a00d in pci/linux-next) (checked 2026-12-07). Links: [Sent series](#k12-mixtile-blade-3-board-dt-sent-v1), [v1](https://lore.kernel.org/all/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net/). v1 includes the PD DRD/DRP bits on both USB-C PDOs (K11/K30 Sashiko lesson; board-tested on blade3c). **2026-12-03 (later):** `&sdmmc` now `broken-cd` only (cd-gpios + `sdmmc_det_pin` dropped, cover paragraph expanded; checks OK; Armbian commit amended the same way); ready to send. Earlier 2026-12-03: `broken-cd` added next to cd-gpios, 4 patches incl. 4/4 (2026-12-01 late: `&sdmmc` cd-gpios on GPIO0_A4 + GPIO-mux `sdmmc_det_pin` (pull_none: the board has an external 100K pull-up; one-line cover note), Heiko's Rock 5 ITX style, amended into 3/4 and the Armbian DT commit). **2026-12-02:** cd-gpios kept in v1 as confirmed by evtest-hash (user: assume a newer PCB revision); our v1.1.1 blade3a/blade3c never assert card detect (cards/SDR104 OK), (2026-12-03: handled by `broken-cd` in the DT, upstream and Armbian); cover reworded by the user (schematic page only), `b4 send -o`/dry-run OK again; 3/4: 30-pin header + Kevin Zhuang's Co-developed-by/SoB (2026-12-02), checks OK; **2026-12-02 rebased onto v7.4-rc5** (dt_binding_check clean, CHECK_DTBS only the EP vpcie3v3 warning, `b4 prep --check` only MAINTAINERS, `b4 send -o`/dry-run OK), ready, user sends U.2 PCIe EP overlay (SoB on all, `b4 send -o`/dry-run OK 2026-12-01; CHECK_DTBS OK except one EP-binding vpcie3v3 warning on the overlay, same as Rock 5B); user sends; then `20-lore.sh all K12` and the lore link in the Armbian DT commit. Board-tested 2026-11-28 (+ 2026-12-01 blade3a mSATA): DP alt mode on both ports (USB-C1 needs a data role swap to host), HDMI + audio, 2x 2.5GbE, GPU, NPU, fan | base `v7.4-rc5` (rebased 2026-12-02 from mmind `v7.5-armsoc/dts64`, backup `b4/rk3588-mixtile-blade3-bak-mmind-20261202`; also applies cleanly on linux-next); worktree `kernel-rk3588-mixtile-blade3`; notes [`notes/kernel/rk3588-mixtile-blade3.md`](notes/kernel/rk3588-mixtile-blade3.md), U.2 PCIe EP [`notes/kernel/rk3588-mixtile-blade3-pcie-ep.md`](notes/kernel/rk3588-mixtile-blade3-pcie-ep.md); poweroff WARNING (RK806 SPI, wait for 7.5) [`notes/kernel/rk806-spi-poweroff-atomic-warn.md`](notes/kernel/rk806-spi-poweroff-atomic-warn.md); Armbian `extensions`: series DT + vendor fan curve (local); old fork branch `mainline/mixtile-blade3-rework` (v7.2) superseded |
| K13 | RK3528 TSADC: binding, thermal driver, dtsi, E24C enable | — (on KA1; was `mainline/rk3528-tsadc`) | needs port | port onto v7.3, then b4 prep | conflicts in `rockchip_thermal.c` at patch 2/4 (binding applies); picks in `topics.tsv` (commented-out row) |
| K14 | pmdomain/rockchip: dev_err_probe() on probe errors | — (on KA1; was `mainline/pmdomain-rockchip-dev-err-probe`) | needs port | port onto v7.3 | conflicts in `pm-domains.c`; from KA1; original sat on top of a revert of Bozeman's pmdomain patch |
| K15 | Radxa E24C mainline DT: USB, EEPROM MACs | — (on KA1/KA2; was `mainline/radxa-e24c-mainline-dt`) | needs port | port onto v7.3 | `rk3528-radxa-e24c.dts` is not in v7.3; from KA1/KA2; vendor-kernel twin RK11 (landed) |
| K16 | fusb302: drain RX FIFO on TX_SUCCESS/GCRCSENT | `mainline/fusb302-drain-rx-fifo` | wip | send | Arm: `rockchip64-7.{3,4}/912-*`; DEBUG tracing patch only on KA3 |
| K17 | drm/rockchip vop2: arm POST_BUF_EMPTY irq after modeset | `mainline/vop2-post-buf-empty-irq` | wip | test + send | from KA1; **not in Armbian** |
| K18 | net: stmmac: Phytium DWMAC glue | `mainline/phytium-stmmac` | wip | | Arm: `uefi-arm64-7.3/0001-*` |
| K19 | X13s: camera rotation; iris accept Gen1 fw; iris fw reload on hang | — (on KA4; was `mainline/x13s-iris-camera`) | needs port | port onto v7.3 | camera rotation applies; iris patches conflict in `iris_platform_vpu3x.c`; Arm: `sc8280xp-edge/030{1,3}-*` (v7.3.6+ needs the `0017-0` iris autodetect backport, see notes §8); notes in `notes/kernel/x13s-*`; Armbian context KA4 |
| K20 | Sunvell T95Z Plus: DT, IR pull-up, blue remote keytable | — (on KA5; was `mainline/t95z-plus`) | needs port | port onto v7.3 | `meson-gxm-t95z-plus.dts` is not in v7.3; from KA5 |
| K21 | rk3588: enable NPU on all remaining boards | `mainline/rk3588-npu-all-boards` | wip | rebase on v7.3, drop what K1 merged | alt `v7.1-rc4-add-rk3588-npu-all{,-sonnet}` |
| K22 | auxdisplay TM16xx: fix SPI autoload (on Jean-François Lessard's TM16xx v6 series) | `mainline/tm16xx-spi-autoload` | wip | reply on Lessard's thread | branch includes his 6 patches; Arm: `meson64-7.3/general-driver-tm16xx-v6.patch` |
| K23 | MediaTek MT8195 HDMI CEC: binding, `drivers/media/cec` driver, drm/mediatek HDMI v2 CEC notifier, mt8195.dtsi, Nio-12L enable | `b4/mt8195-cec` | prepared (v1, 6 patches, base v7.4-rc2, board-tested 2026-11-12 vs Blade 3 HDMI-in; cec-compliance clean; 2026-11-14 Armbian PR review fixes in patch 2: IRQ-thread deadlock, suspend guards, poll SFT) | review wording, SoB, send; TV test optional (sparse clean) | change-id `20261108-b4-mt8195-cec-7f2840a477aa`; Arm: `kernel/archive/genio-7.3/310{0..4}-*` + `CONFIG_CEC_MTK=m`; vendor ref `kernel-mediatek-aiot/mtk-v6.6`; notes `notes/kernel/mt8195-cec.md` |
| K24 | snps_hdmirx (RK3588 HDMI RX): CEC adapter takes the source's PA from its own EDID (should be the parent, 0.0.0.0), so `--tv` gets LA 14 | — | parked | analyze + fix later | found with K23 (Blade 3 RX); notes `notes/kernel/snps-hdmirx-cec-phys-addr.md` |
| K25 | MT8195 HDMI unplug: `vblank wait timed out` WARN in `mtk_crtc_atomic_disable` + runtime PM underflow (ETHDR / MDP-RDMA) | — | parked | prove pre-existing (build without K23 `3102`), check lore, analyze | found with K23 hotplug test; likely not CEC; notes `notes/kernel/mt8195-hdmi-unplug-vblank-warn.md`; also fires on reboot via `mtk_drm_shutdown` with HDMI connected (2026-11-14), so not HPD-specific |
| K26 | mtk-vcodec stateless: guard empty capture queue in `mtk_vdec_stateless_cap_to_disp` (upstream oopses on NULL) | `mainline/mtk-vcodec-cap-to-disp-guard` (pick of Collabora `29c8b5f5bf593` onto v7.3) | wip | **hit for real 2026-11-12: panic on FFmpeg AV1 svc vectors**; check if upstream-bound; carried in Armbian genio edge (3201, media PR commit on `extensions`) and LE Mediatek | from `kernel-collabora-mediatek` `wip/mtk/mtk-staging`; part of the [MediaTek vdec / Kodi](#mediatek-vdec--kodi-le-media-kodi-vdec) work |
| K27 | MDP3: MT2110T/MT2110R (10-bit MediaTek tiled) input on MT8195 | `mainline/mtk-mdp3-mt2110` (`037c58f9c881`, worktree `kernel-mdp3-mt2110`) | parked | mainline already has `MDP_COLOR_420_BLK_10_V/_H` and `rdma_support_10bit`; the patch maps MT2110T→BLK_10_V, MT2110R→BLK_10_H. **SCP fw (cherry_scp_v2.0.23042) watchdogs on it**; Genio AIoT fw is older, and the Genio BSP does MDP setup on the AP (`mdp_alg_*`, 10-bit capable). Armbian `3203` reverted; the NIO runs a kernel without it | 10-bit via CPU detile works already; notes `notes/media/le-media-kodi-vdec.md` |
| K28 | videobuf2 dma-contig: real cache maintenance in dma-buf `begin/end_cpu_access` for non-coherent buffers (chewitt) | `mainline/vb2-dc-noncoherent-cpu-sync` (LE `amlogic-0116` applied on v7.3) | wip | carried in Armbian genio edge (3202) and LE Mediatek; LE master also has it as `amlogic-0174`; not on lore yet (chewitt's) | needed by chewitt's FFmpeg cached CAPTURE buffers: without it, `hwdownload` reads stale cache lines (VP8 20/61 → 59/61 with hints off) |
| K29 | mtk-mdp3: pm_runtime for GCE power control (Jason-JH Lin, [PATCH v2 3/3] `20250829091727.3745415-4-jason-jh.lin@mediatek.com`) | `mainline/mtk-mdp3-gce-pm-runtime` (Collabora carry `604b6c37dba8` on v7.3, amended as "v3": GCE PM refs of all pipes taken before the first send, dropped for unsent packets, from the Armbian PR review 2026-11-14, Angelo's R-b dropped; worktree `kernel-K29`) | wip | **fixes the MDP3 hang (confirmed on the NIO-12L 2026-11-12)**: patches 1/3 (mailbox drops pm_runtime from send, v6.18) and 2/3 (drm) merged, 3/3 never did, so since v6.18 MDP3 sends to an autosuspended GCE1 and the job never completes. Carried in Armbian genio-7.3 as 3200 and in LE Mediatek. Candidate for a ping/resend upstream (user decides; status note sent to Nicolas Dufresne 2026-11-13) | notes `notes/media/le-media-kodi-vdec.md` |
| K30 | Mekotronics R58X-Pro (RK3588) board DT: vendor prefix + rockchip.yaml + dts, from the Armbian DT, with Type-C (fusb302, source-only USB3, mode-switch), full-size DP (dp1), USB3 host2; SD left out (slot broken on this unit, also on vendor). v2 adds DP alt mode (dp0 via usbdp_phy0) | `b4/rk3588-mekotronics-r58x-pro` | sent v3 (2026-12-05; v2 2026-11-23, v1 2026-11-20) | await review (Rob/Krzysztof/Conor bindings, Heiko); Krzysztof Kozlowski Acked-by on v3 1/3 + 2/3 (2026-12-07, picked up into local v4 with `b4 trailers -u`); no other human replies (checked 2026-12-07). v3 = DP altmode vdo 0x1c46 + `usbdp_phy0_dp_out` label (after Sebastian's USB-C DP AltMode v1 series), `PDO_FIXED_DATA_SWAP` on the source PDO (from K11 Sashiko v2), headphone routing LOUT1 → LOUT2/ROUT2 (jack wiring found by ear test; also in Armbian). **Sashiko v3: 1 finding on 3/3 (Medium), resolved locally:** volume dial `GPIO_ACTIVE_HIGH` with `pcfg_pull_up` "inverted". Board test 2026-12-05: the dial circuit drives both lines (low at rest under any bias, one active-high pulse per detent, CW/CCW on separate lines), so polarity is right, but the pull-up was pointless. **Local v4** = `dial_pins` `pcfg_pull_none` (evtest OK on Armbian edge; also in Armbian), cover credits "(Sashiko)"; the user sends v4 later; no reply to Sashiko on-list (user). es8388 MCLK stays fixed 48k after a board test (es8328 only takes 44.1/48 sysclk families; notes). microSD: tried for v3 (2026-12-02), dropped again 2026-12-04: the slot fails on vendor 6.1 too (hardware: cable/SD board), see notes. v2 vs v1: Sashiko's 3 findings on 3/3 fixed (host1 usb3-phy override, BT wake pull, hdmi0 frl pinctrl) + DP alt mode, tested with an Apple A2119 USB-C→HDMI adapter (1080p60, Dell 3440x1440@50, both orientations, USB 3 on the adapter). Boot-time HPD needs Sebastian's "drm/connector: Cache out-of-band hotplug events" (Armbian rk35xx-1246). Tested-by replies for Sebastian's dwc3 glue v19, usbdp part3 v18, fusb302 cleanup v1, dw-dp v12 and the OOB cache patch sent 2026-11-21; dw-dp v12 PM rework requested by Laurent Pinchart 2026-11-22, retest alt mode on v13 ([`tested-by-pending.md`](notes/kernel/tested-by-pending.md)); inno-usb2 v5 already applied. DP audio (S/PDIF) works on dp0/dp1, Armbian-only DT addition, needs the K32 clk fix. Armbian `extensions` history reworked 2026-11-20 (series DT = v2 + audio commit). Links: [Sent series](#k30-mekotronics-r58x-pro-board-dt-sent-v3) | base torvalds master (v7.4-rc3 merge); applies on mmind v7.5-armsoc/dts64; worktree `kernel-rk3588-meko-r58x-pro`; notes [`notes/kernel/rk3588-meko-r58x-pro.md`](notes/kernel/rk3588-meko-r58x-pro.md); poweroff WARNING (RK806 SPI, wait for 7.5) [`notes/kernel/rk806-spi-poweroff-atomic-warn.md`](notes/kernel/rk806-spi-poweroff-atomic-warn.md); lore research `lore/research/rk3588-*` |
| K31 | Khadas Edge2 (RK3588S) MCU + fan control: `khadas,edge2-mcu` compatible, Edge2 variant on the 7.4 per-variant khadas-mcu (VIM4 register map), fan via the VIM4 path, DT node + 5-trip package thermal zone. **Efe's series to send** (Muhammed Efe Cetin; his v3 `cover.1761059314.git.efectn@protonmail.com`, Oct 2025, unmerged, predates the VIM4 rework); we only track it | `mainline/khadas-edge2-mcu` (v7.4-rc3 + Armbian 1040 + 4 commits; worktree `kernel-khadas-edge2-mcu`) | wip | build/DT-schema checked, untested on hardware; Armbian `rk3588-1041-board-khadas-edge2-mcu` restored on `extensions` (separate PR, user cuts it); ask Efe to review/test and take it upstream | notes [`notes/kernel/khadas-edge2-mcu.md`](notes/kernel/khadas-edge2-mcu.md) |
| K32 | clk core: send POST_RATE_CHANGE whenever PRE_RATE_CHANGE was sent. PRE goes out on the predicted rate, POST only if the read-back rate changed; on RK3588 the CRU's assigned AUPLL rate (786432000) rounds to the current 786431991, so the spdif2/spdif5 frac notifiers remux to the gated frac divider and never back (DP audio over S/PDIF: no DMA, EIO). Found on the Meko (K30) | `mainline/clk-post-rate-change` (v7.4-rc3 + 1 commit; worktree `kernel-clk-post-rate-change`) | wip | tested on the Meko (DP0/DP1 audio, PRE/POST paired at boot); Armbian `rk35xx-1247-clk-send-post-rate-change-when-pre-was-sent`. Before b4: run clk KUnit, add a test for the unchanged-rate case; To linux-clk (Stephen Boyd, Michael Turquette), Cc linux-rockchip | notes [`notes/kernel/rk3588-meko-r58x-pro.md`](notes/kernel/rk3588-meko-r58x-pro.md) ("DP audio") |
| K33 | OnePlus 5 (cheeseburger, MSM8998) on mainline for Armbian: 6.1 OnePlus stack forward-ported to v7.4-rc3 + sdm660 7.2 picks + CPR3/CPRh cpufreq (SoMainline cpr3hh) + Dmitry's MSM8998 icc v1 | `mainline/msm8998-oneplus5` (v7.4-rc3 + 71; worktree `kernel-msm8998`) | wip | flashed (boot+userdata); Armbian 7.4 full system boots (panel, touch, USB net bridged + cloud-init, charger, CPRh cpufreq OK); modem/WiFi/IPA off (WCN3990 fw crashes the modem); reboots work (u_serial gs_close fix); see notes "Resume here" | notes [`notes/kernel/msm8998-oneplus5.md`](notes/kernel/msm8998-oneplus5.md) |
| K34 | PCIe EP / vNTB fixes found on the Blade 3 U.2 board-to-board link (K12 follow-up): pci-epf-vntb `mw_get_align` 4K vs DWC BAR-match size alignment (WIP commit); ntb_transport MW buffer virt/dma misalignment on over-allocation (WIP commit); ntb_netdev tx_timer / ntb_transport link-cleanup UAF (covered by Koichiro's ntb_transport fixes v4, tested); arm64 defconfig `DW_EDMA=m` vs built-in `PCIE_DW`; ntb_hw_epf RK3588 BAR map; RK3588 low 32-bit PCIe window drops WC/burst writes → vNTB MW BARs should be 64-bit prefetchable (then WC works, ~700 Mbit/s each way); ntb_transport issue_pending-with-nothing-queued WARN on pl330; vNTB silent fallback to doorbell polling; ntb_hw_epf RK3588 map needs DB=BAR4 (embedded doorbell). One worktree for now, split into b4 branches to send | `mainline/pcie-ep-ntb-fixes` (linux-next 20261127; worktree `kernel-pcie-ep-ntb`) | parked | v10 Remote DMA via vNTB + ntb_transport fixes v4 tested on the pair (user replied to Koichiro by hand 2026-11-30); parked 2026-11-29 (3.5 Gbit/s < 2x RTL8125; ceiling est. ~8–10 Gbit/s/dir only with an eDMA transport, ~15–20 with a custom x4 cable; see note); vNTB ~3.5 Gbit/s each way: 16 MB MW (K34 commits 1+2), embedded eDMA doorbell (`PCI_ENDPOINT_MSI_DOORBELL=y`, db_bar=4), A76 IRQ affinity; debug `mw_64pref=1` | notes [`notes/kernel/rk3588-mixtile-blade3-pcie-ep.md`](notes/kernel/rk3588-mixtile-blade3-pcie-ep.md) |
| K35 | FriendlyElec CM3588 NAS: enable HDMI0/HDMI1 audio (`hdmi0_sound`/`hdmi1_sound`; I2S already on in SoM dtsi) + drive-by node sort for dt-check-style strict (no DTB change) | `b4/rk3588-cm3588-nas-hdmi-audio` (v7.5-armsoc/dts64 + 2; worktree `kernel-rk3588-cm3588-hdmi-audio`) | prepared | user SoB, then `b4 send -o` (no test statement, by decision) | [notes](notes/kernel/rk3588-cm3588-nas-hdmi-audio.md) |
| K36 | RK3588 eMMC HS400 writes: sdhci-of-dwcmshc HS400 TX DLL tap 0xA → 0x9 for RK3588 (vendor ed08d01ec6a94, 2022-03; Fixes c6f361cba51c, Cc stable), RK3576 unchanged; + honour `rockchip,txclk-tapnum` in HS400 (board override). Found via Shawn Lin's K12 v1 3/4 review (`mmc-hs200-1_8v`) | `b4/rk3588-emmc-hs400-txtap` (v7.4-rc6 + 2; worktree `kernel-rk3588-emmc-hs400-txtap`) | prepared | no SoB yet (user); cover + auto-to-cc done, Shawn Lin added as To (user). Clean Armbian edge + K36 port re-test 2026-12-07: 26 GiB HS400 writes OK, 1 recovered CQE recovery. Board-tested blade3c (Armbian edge 7.4-rc6 port `zzz-local-k36-…-test.patch`, uncommitted userpatch): tap 9 14 GiB written / 10 GiB read back clean; DT tap 0xA fails, 0x5 OK. Notes [`notes/kernel/rk3588-emmc-hs400.md`](notes/kernel/rk3588-emmc-hs400.md); debug worktree `kernel-rk3588-emmc-hs400` (branches `emmc-hs400-debug`, `k36-armbian-test`) |

### Kernel Armbian trees (KA; full patched trees, README commit + my work on top)

| ID | Branch | Holds |
|---|---|---|
| KA1 | `armbian-tree/rockchip64-7.2-20260915` | K13, K14, K15, K17 + rkvdec VP9 picks |
| KA2 | `armbian-tree/rockchip64-7.2-20260813-e24c` | E24C USB + Kwiboo/Bozeman pmdomain picks |
| KA3 | `armbian-tree/rockchip64-7.3-20261022-blade3-fusb302` | K16 + fusb302 DEBUG + K9 |
| KA4 | `armbian-tree/sc8280xp-7.3-20261104-x13s` | K19 + claude notes |
| KA5 | `armbian-tree/meson64-7.2-20260923-t95z` | K20, K22 |
| KA6 | `armbian-tree/rk3576-npu-v17-v7.4-rc4` (worktree `kernel-rk3576-npu`) | v7.4-rc4 + Lausen GPU domain supply + Jiaxing Hu's rocket v17 5–12 rebased (1–4 landed in rc4); source of armbian `rockchip64-7.4/rk3576-npu-v17-rocket-rebased-fixed.patch`; notes [`notes/kernel/rk3576-npu.md`](notes/kernel/rk3576-npu.md) |

## Rockchip vendor 6.1 (RK; rkr7.2 / rkr5.1) → armbian/linux-rockchip

| ID | Topic | Branch | Status | Next | Notes |
|---|---|---|---|---|---|
| RK1 | Blade 3 fusb302 PD console tracing | `rk61/blade3-fusb302-pd-debug` | debug | keep | DO NOT UPSTREAM |
| RK2 | bcmdhd: build SDIO and PCIe as two modules | `rk61/bcmdhd-pcie-sdio` | PR draft open | someone else picking it up | |
| RK15 | reComputer RK3576 Dev Kit: adc keys (recovery press threshold, maskrom key) | `nyanmisaka-rk-6.1-rkr7.2-fixes` (on top of RK1's DEBUG commit) | wip | board-tested 2026-11-23 on vendor 6.1.172; PR to armbian/linux-rockchip (user) | DT fixes V1/V2 from K11 board tests; worktree `kernel-rk61-fixes`; notes [`notes/kernel/rk3576-recomputer-devkit.md`](notes/kernel/rk3576-recomputer-devkit.md) |

### Landed in armbian/linux-rockchip (checked 2026-11-06; not migrated)

| ID | Topic | Old local branch | Landed as |
|---|---|---|---|
| RK3 | mfd/clk rk8xx: platform_device_id names | `nyanmisaka-rk-6.1-rkr7.2-fixes-batch1` | rkr7.2 57b1edc5, a79b3a75 |
| RK4 | Mixtile Edge 2 clkout2; Blade 3 RTL8125 + fan | `rk-6.1-rkr7.2-mixtile-edge2-blade3-fixes` | rkr7.2 7fab4e2c, d3e25dbc, 5aa56286 |
| RK5 | reComputer RK3588: RTL8125 in DT | `rk-6.1-rkr7.2-seeed-rek3588-stable-mac-rtl` | rkr7.2 8a0a8989 |
| RK6 | reComputer RK3588: fan curve | `rk-6.1-rkr7.2-rek3588-fine-tune-fan` | rkr7.2 a2d22aab |
| RK7 | vk2c21: sysfs brightness | `rk-6.1-rkr7.2-vk2c21-brightness` | rkr7.2 5ef479b1 |
| RK8 | Meko R58X-Pro VK2C21 auxdisplay rework | `meko-r58x-pro-LCD-rework` | rkr7.2 f75077c7, 23680736, 0fb7359e, bdbf9f62 |
| RK9 | remotectl rockchip-pwm channel-3 IRQ (landed, then reverted) | `input-remotectl-rockchip-pwm-irq-fix`, `rk-6.1-rkr{5.1,7.2}-pwm_remotectl_3chan_revert` | rkr7.2 3626ff8b + revert 057c0edb; rkr5.1 9d6ab8fb + revert fd9f8236 |
| RK10 | rk3528: drop pcie2x1 skip-reset-in-config | `rk3528_pcie_fix_rkr7.2` | rkr7.2 4375436b |
| RK11 | Radxa E24C: labels/LEDs, EEPROM MACs, eth0 alias | `e24c-fixes` | rkr7.2 428ab271, 7554973e, c5ab76fb, 6b54ea8c |
| RK12 | drop in-tree aic8800 sdio | `rk-6.1-rkr7.2-drop-aic8800-sdio-in-tree` | rkr7.2 e27e16b7 |
| RK13 | CM3588 dynamic dclk fix | `cm3588-backport-dclk-fix-from-fe` | rkr7.2 45f76186 |
| RK14 | stmmac: no IFF_UNICAST_FLT without address regs (+ backport) | `stmmac_unicast_sans_address_registers` | rkr7.2 7a450901, 5ec51316 |

Dropped: `mpp-report-zero-load-for-idle` — not needed on rkr7.2 (Rockchip solved it differently).

## U-Boot (U; UA = Armbian trees)

| ID | Topic | Branch | Status | Next | Notes |
|---|---|---|---|---|---|
| U1 | RK3588/RK356x SATA: dwc_ahci sata-port PHY, ahci READ CAPACITY last LBA, combphy pipe_con1 (sata2 6G, K9 twin) | `b4/rk35xx-sata-fixes` | sent v2 (2026-11-27, 4 patches; v1 2026-11-09, main v2027.01-rc1+) | await review / apply (Kever). v2 tested on Blade 3 (scsi scan, SATA boot, UMS). Quentin Schulz reviewed v1 2026-11-26: R-b on 2/3 and 3/3, 1/3 reworked to match Linux's libahci_platform and split in two at his request (2026-11-27, see notes); v2: Quentin's R-b on 1/4 and 2/4 too (2026-11-27), so all 4 patches have R-b (checked 2026-12-05, nothing new); 3/3 Yifeng authorship (as in K9 v2) waits for K9 to be merged (user 2026-11-15); no Sashiko (U-Boot list not covered). Links: [Sent series](#u1-rk3588rk356x-sata-fixes-u-boot-sent-v2) | change-id `20261024-rk3588-sata-fixes-v2027-01-892bf10a3512`; worktree `u-boot-rk35xx-sata-fixes`; Arm: `u-boot/v2026.10/rk35xx-sata-fixes-v2.patch`; notes `notes/u-boot/rk35xx-sata-fixes.md`, `notes/u-boot/BLADE3-SATA-REPORT.md` |
| U2 | tcpm/fusb302: drain RX FIFO, delay BC_LVL; Blade 3 USB-C1 sink-only; Sebastian Reichel's tcpm fixes | — (on UA1; was `mainline/blade3-fusb302-tcpm`) | needs port | port onto v2026.10 | `rk3588-mixtile-blade3-u-boot.dtsi` is not in v2026.10; Arm: `u-boot/v2026.10/board_mixtile-blade3/020-*`; reports `notes/u-boot/BLADE3-USBPD-REPORT.md`, `Blade3-usbpd-powering-submit.md` |
| UA1 | Armbian context for U2 (+DEBUG, + full PD logs "keep forever") | `armbian-tree/blade3-edge-20261022-debug-usbpd` | debug | keep | |
| U3 | PXE/extlinux over HTTP(S) + docs | `mainline/pxe-http-boot` | wip | b4 prep | Arm: `u-boot/v2026.{07,10}/pxe-over-http-v0.patch`; Armbian context UA2 `armbian-tree/pxe-http-boot` (has DEBUG) |
| U4 | RK3528: SFC/WDT/VPU/OTP/USB nodes + Radxa E24C board | `mainline/rk3528-e24c` | wip | | on Kwiboo's WIP rk3528; Arm: `u-boot/v2026.07/board_radxa-e24c/` |
| U5 | RK3588 stable GMAC MAC fdt fixup | `mainline/rk3588-stable-gmac-mac` | parked | | from `rk3588-stable-gmac-of-wip`; `rk3588-stable-gmac-of` has copilot-iteration history |
| U6 | Genio mt8195 / Nio-12L: boot order, mem size fixup, bind, btrfs, load addrs | `mainline/genio-mt8195-nio-12l` | armbian-only | | Arm: `u-boot/u-boot-genio/33xx-*` |
| UA3 | Blade 3 vendor u-boot PD tracing | `armbian-tree/blade3-vendor-20261022-pd-debug` | debug | | from `armbian-armsurvivors-mixtile-blade3-vendor-20261022` (diverged from fork) |

## MediaTek vdec / Kodi (`le-media-kodi-vdec`)

HW video decode on Genio 1200 (NIO-12L): mtk-vcodec MM21/MT2110 → FFmpeg v4l2request → Kodi (EGL / MDP3→plane), via kodi-rockchip-deb on Armbian kernels, later LibreELEC ([PR #10891](https://github.com/LibreELEC/LibreELEC.tv/pull/10891)). Started 2026-11-12. Userspace has no IDs; it's tracked in the notes. Kernel parts: K26, K27, K28, K29.

- Clones: `/opt/linuxdev/le-media-kodi-vdec/{kodi-rockchip-deb,ffmpeg,libreelec,kodi,gstreamer,mesa,fluster,linux-firmware}` (remotes in `remotes.tsv`)
- Findings and test recipes: `notes/media/le-media-kodi-vdec.md`
- Plan and how to resume: `notes/media/le-media-kodi-vdec-plan.md`
- Status 2026-11-12: decode works on hardware (FFmpeg + GStreamer conformance in the note); **"one frame then hang" (MDP3) fixed by K29**; board runs Armbian genio edge with K26/K28/K29 (`genio-7.3/3200-3202`). Next: Kodi on the board, FFmpeg-vs-driver mismatches (VP8/AV1), K29 upstream ping.
- PR #10891 summary: `notes/media/libreelec-pr-10891.md`
- Status: plan written, nothing executed beyond the clones. The board (CaptainOS node) has no `scp.img`, so decode can't work yet. Board work waits for K23 testing to finish.

## Not migrated (stay on the Mac volume until it's retired)

- Snapshots / mirrors: `*-pristine`, `stable-google-*`, `android_*`, `torvalds-master-*`, `linux-6.19.y`, `friendlyelec_*`, `radxa-linux-*`, `collabora-*`, `kwiboo-*`, `flipperdevices-*`, `v6.18.44-openwrt-*`, `odroid-6.17.y-rebased`, u-boot `v20*-pristine`, `master-*`, `rockchip-linux-v5-*`, `kwiboo-denx-*`.
- Dated integration branches: `rk-6.1-rkr7.2-2026MMDD*`, `rk-6.1-rkr5.1-2026MMDD*`, `nyanmisaka-rk-6.1-rkr7{,.2}`.
- README branches with nothing on top: `armbian-armsurvivors-*` not listed above (u-boot `radxa-e24c-edge-*`, `mixtile-blade3-edge-2026{0411,0718}`, `radxa-nio-12l-*`).
- Superseded: `b4/rk3588-dts-rtl-eth-describe-dt-alias-{v5,ALL-BOARDS}` (`-v6` and `-v6-next`/K5 deleted 2026-11-08, after K4's `-v6-v7.4` replaced them), `v7.2-rc2-add-recomputer-rk3588-devkit-{claude,copilot-FAIL}`, `v7.1-rc4-add-rk3588-npu-all{,-sonnet}`, `rk3576-devkit-rework`, `meko-r58x-pro-LCD-brightness-claude`, `zero2-stuff`, `radxa-zero2-fusb302-*`, `radxa-e24c-26.07`, `rk3588-stable-gmac-of`, `work-genio-mt8195`, `rpardini-armbian-workbranch` (e24c hang debug), `rk-6.1-rkr7.2-fix-arm-32-bits-build-drop-missing-dt` (in armbian already), the landed B branches listed in section B, `backup/*`, `backup-before-mathh-rework`.
- Dropped: u-boot `v2026.01-opi5plus` (odroid-sm1 regulator-boot-on).

## Scripts

All default to dry-run (print only); `DRY_RUN=0` executes. `ONLY='^(K9|U1)$'` restricts to topic ids.

On the Mac (`LINUXDEV_ROOT=/Volumes/LinuxDev`, the default here):
1. `scripts/01-make-branches.sh` — create `mainline/*`, `armbian-tree/*`, `rk61/*` branches (copy, or cherry-pick onto v7.3 / v2026.10; failed picks are reported, not created).
2. `scripts/02-push.sh` — push them as `linuxdev-work/<branch>`, plus b4 `sent/*` tags and this `linuxdev-work/status` branch (remote `linuxdev-status-rpardini`), no force.
3. `scripts/03-verify.sh` — local vs fork, per topic (read-only).

Anywhere: `scripts/20-lore.sh init|mine|topic <ID>|sashiko <ID>|all <ID>|up` — lore mail via lei + Sashiko reviews into `$LINUXDEV_ROOT/lore` (how-to: `notes/lore-lei.md`). Agent instructions: `AGENTS.md`.

On a VM / remote host:
```sh
mkdir -p ~/linuxdev && cd ~/linuxdev
git clone -o linuxdev-status-rpardini -b linuxdev-work/status --single-branch git@github.com:rpardini/linux.git linuxdev-status
DRY_RUN=0 linuxdev-status/scripts/10-vm-clone-main.sh kernel --blobless   # main tree ~/linuxdev/kernel
DRY_RUN=0 linuxdev-status/scripts/10-vm-clone-main.sh u-boot
DRY_RUN=0 linuxdev-status/scripts/11-vm-checkout.sh K9                    # switch main tree to K9's branch
DRY_RUN=0 linuxdev-status/scripts/11-vm-checkout.sh U1 --worktree         # ~/linuxdev/u-boot-<slug|U1> (slug column in topics.tsv)
```
