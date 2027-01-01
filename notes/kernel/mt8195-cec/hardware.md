<!-- notes: excerpt of old text -->
# K23: MT8195 CEC hardware facts and vendor references

Cut out of the old K23 note; only these two sections are here.
Full text: `git show e5d4234:notes/kernel/mt8195-cec.md`. As written then: check [README.md](README.md) for what is true now.

## Hardware facts (from the vendor kernel)

- CEC is a **separate block**, not inside the HDMI TX registers (`0x1c300000`):
  - `cec@10014000`, size 0x100; registers `TR_CONFIG` 0x00 … `INT_STA` 0x7c
  - interrupt `GIC_SPI 680`
  - 4 `infracfg_ao` clock gates: `CLK_INFRA_AO_CEC_66M_H`, `CEC_66M_B`, `HDMI_32K`, `HDMI_26M`. All 4 exist in mainline `mt8195-clk.h`.
- The same block, with the same vendor compatible, exists on MT8188 and MT8370.
- Pin: GPIO33 function `HDMITX20_CEC`. The NIO-12L mainline DT already muxes it in `hdmi_pins` (`pins-cec`, `bias-disable`).
- Timer tick: 10 µs, from the "27M" path with divider 0x82. All bit timings are in these ticks:
  - start bit 3.7/4.5 ms
  - data bit 0.6/1.5 ms low, 2.4 ms total
  - line stuck low 5 ms
- Hardware:
  - 3 logical address slots (`DEVICE_ADDR1..3`); a 4-bit field, 0xf = none
  - automatic ACK for those addresses (`RX_CHK_DST`)
  - a "bypass" receive-all mode
  - hardware retransmit counters (`TX_ARB`)
- The interrupt clear register is level-triggered: write the bits, then write 0. The TX/RX reset bits in `TR_CONFIG` are active low.

## Vendor references

| Tree | Remote / location | Notes |
|---|---|---|
| MediaTek Genio BSP | remote `kernel-mediatek-aiot` = `https://gitlab.com/mediatek/aiot/bsp/linux.git`, branch `mtk-v6.6`; worktree `/opt/linuxdev/kernel-genio-mtk` (detached at `dffa3b70fbc3`) | `drivers/gpu/drm/mediatek/mtk_cec_v2.{c,h}`, commit `737f4ade54b2` "GENIO: drm: mediatek: cec: add mtk_cec_v2 driver", Tommy Chen <tommyyl.chen@mediatek.com>, GPL-2.0, © 2024 MediaTek. Binding `display/mediatek/mediatek,cec2.yaml`. The node is `disabled` in mt8195.dtsi, and **no vendor board enables it** (not even the EVK). Other branches: mtk-v5.15-dev, mtk-v5.10… |
| Canonical linux-mtk (Armbian `BRANCH=vendor`, 5.15) | remote `kernel-canonical-linux-mtk` = `https://git.launchpad.net/~canonical-kernel/ubuntu/+source/linux-mtk/+git/jammy`, branch `master-next` (only branch) | Fetched 2026-11-08: tip `6383daeebb34` "UBUNTU: Ubuntu-mtk-5.15.0-1043.51", 41986 commits on top of v5.15. A plain fetch stalls forever in negotiation: 1301 local refs produce thousands of "have"s, and Launchpad answers slowly. Ubuntu re-applies stable updates as its own commits, so `stable/linux-5.15.y` gives no common commits. **Use `git fetch --negotiation-tip=v5.15 kernel-canonical-linux-mtk master-next`**: ACK at once, then a normal download. (The 5.15.y blobs fetched from `kernel-stable-google` on the way did not help.) Plan: worktree `/opt/linuxdev/kernel-genio-vendor`, branch `armbian/genio-vendor`, plus Armbian `patch/kernel/genio-1200-vendor/` (Mali patch, `dt/mt8395-radxa-nio-12l.dts`, Makefile line). Reference only; not created yet. |

Vendor driver issues (why it is not upstreamable as is):
- non-standard compatible `mediatek,cec2` and property `hdmi`
- lives in `drivers/gpu/drm/mediatek`
- no physical address from HDMI (the vendor HDMI driver registers no notifier), so userspace must set it
- 1 of 3 logical addresses used; the others are never cleared, so a reset value of 0 could ACK the TV's address
- `request_irq` errors ignored
- work queues plus a non-threaded IRQ
- many non-static `inline` functions and static locals in the "start bit error" detection
- PM only behind a Kconfig option

