# Rockchip HDMI ARC / eARC (RK3588, RK3576, RK3538/RK3539, RK3528): research

Research 2026-12-15. No STATUS topic yet. Trees: linux-next `next-20261214`, Collabora `rockchip-devel` (2026-12-14),
rockchip-linux `develop-6.1` (`77168c8d5ab8`), `develop-6.12` (`470f9dccbdc4`), Armbian `rk-6.1-rkr7.2` / `rk-6.12-rkr1.1`.
TRM: `reference-material/Rockchip RK3588 TRM V1.0 Part{1,2}.pdf`.

## TL;DR

- **Hardware: yes on RK3588/RK3576/RK3538.**
  - The Synopsys DW HDMI QP **TX** controller has an eARC **RX** block (CMDC + DMAC). It also does legacy HDMI 1.4 ARC.
  - Direction: the board is the HDMI source, and the TV/AVR sends audio back to the board.
  - The sideband rides on dedicated SoC balls `HDMI_TXn_SBDP/SBDN`, which are shared with eDP AUX.
  - The audio lands in an on-die SPDIF RX controller. No external SPDIF pin is involved.
- **HDMI RX (hdmirx): no.** There is no ARC/eARC transmitter, so the board can't be the TV side that sends audio back.
- **Boards:**
  - NanoPC-T6 LTS: wired on both TX ports.
  - Meko R35 (RK3539): not wired.
  - Meko R58X-Pro, Blade 3, reComputer RK3576: unknown, no schematics on disk.
- **Vendor kernel:**
  - eARC bring-up code (`dw_hdmi_qp_set_earc()`) is exported, but nothing calls it: dead code.
  - The `rockchip_spdifrx` driver and SPDIF RX nodes are there.
  - Nothing ties them together, no board uses them, and there's no ARC code at all except in the RK628 bridge.
- **Mainline:**
  - Register defines exist, and the `earc` clock and IRQ are in the binding and the dtsi.
  - The eARC RX register block is in the regmap, but no code uses it.
  - No Rockchip SPDIF RX driver.
  - No ARC/eARC code anywhere in the Rockchip stack.
  - Nothing on lore either: zero ARC/eARC threads for Rockchip, dw-hdmi-qp or snps_hdmirx.

## Hardware (RK3588 TRM)

- **HDMI TX feature list** (Part2, 24.1/24.2, around p.2605):
  - "Support eARC function. The eARC TX uses the HPD and utility lines of the HDMI connector to receive audio samples from HDMI sink to HDMI source, along with bidirectional control data packets."
  - The block list has "EARC: eARC Rx Controller", "SRI: S/PDIF Rx Interface" and "IRI: I2S Rx Interface".
  - 24.3.4: eARC RX output selectable as S/PDIF or I2S, up to 8 channels.
  - 24.6.4: "eARC Programming Model" (CMDC discovery, heartbeat, DMAC receive).
- **Registers:**
  - `EARCRX_CMDC_*` start at 0x1800 in the HDMI TX register space, `EARCRX_DMAC_*` follow, then `EARCRX_0/1_INT_*`.
  - IRQs `irq_hdmitx{0,1}_oearcrx` are the `earc` interrupt in DT.
- **Pins:**
  - `HDMI_TX0_SBDP/eDP_TX0_AUXP`, `HDMI_TX0_SBDN/eDP_TX0_AUXN`, and the same for TX1. These are dedicated PHY balls with no IOMUX.
  - Board wiring: connector pin 14 (Utility/HEAC+) → SBDP and pin 19 (HPD/HEAC-) → SBDN, each through a series capacitor. HPD keeps its own DC path to the HPD GPIO.
- **PHY (Samsung HDPTX combo):**
  - The sideband provides legacy ARC RX (`o_aux_arc_rxdata`), eARC differential RX (`o_earc_dmac_rxclk/rxdata`) and CMDC common-mode.
  - The eARC-mode sequence is in Part2 27.6.2, Table 27-6.
  - In the GRF, `HDPTXPHY_GRF_CON0` has `earc_tx_mode` (bit2), `earc_rx_mode` (bit3, the CMDC receiver) and `aux_tx_mode` (bit4). `hdptx_mode_sel` (bit1) chooses whether these come from the GRF or from the controller.
- **Routing:** `VO1_GRF_VO1_CON4` (TX0) and `VO1_GRF_VO1_CON7` (TX1):

  | Field | Bits | Meaning |
  |---|---|---|
  | `hdmitxN_select_sao_spdifrx` | 7:6 | Source of the "ARC serial audio output to SPDIF": `01` = PHY `aux_arc_rxdata` (legacy ARC), `10` = PHY `earc_or_arc_dmac_rxdata`, `00`/`11` (default) = controller eARC RX output `oearcrx_dmac_sao_spdif` |
  | `hdmitxN_earc_selcru` | 8 | eARC bit clock from the PHY (0) or the CRU (1) |

  - `VO1_GRF_VO1_STS4/6`: `oearctx_h14arc_sel` (1.4 ARC active), DMAC/CMDC enables.
- **SPDIF RX** (Part1 24.5): "SPDIF_RX0/SPDIF_RX1 are connected to HDMI TX Controller0/HDMI TX Controller1 respectively, while SPDIF_RX2 is connected to HDMIRX."
  - These are on-die and have no pins: 0xfde08000, 0xfde10000, 0xfde18000, in the VO1 power domain.
  - Clocks `MCLK/HCLK_SPDIFRX0..2` are in mainline clk-rk3588.
  - **So the eARC/ARC capture path is:** connector → HDPTX sideband → (eARC RX controller | legacy ARC) → GRF select → SPDIF_RXn → DMA → ALSA capture.
- **HDMI RX:** chapter 25 has no ARC/eARC TX. Its audio leaves as I2S/SPDIF into the SoC (SPDIF_RX2 per the line above). This is a negative grep result, not a quote.
- **RK3576** (no TRM on disk; vendor DT only):
  - Same IP. The hdmi node has `CLK_HDMITX0_EARC` and an `earc` IRQ, in mainline too.
  - Three SPDIF RX:
    - `spdif_rx0`/`spdif_rx1` have external pinctrl.
    - `spdif_rx2` (0x27d30000) sits in the VO0 domain on `hclk_vo0_root`. It is probably the HDMI-attached one (inference).
- **RK3538/RK3539** (vendor DT):
  - The hdmi node has an `earc` IRQ and `CLK_HDMITX_EARC`.
  - A dedicated `spdif-rx@fdb20000` (`rockchip,rk3538-spdifrx`) has clocks `MCLK_SPDIF_ARC_RX_SRC`/`HCLK_SPDIF_ARC_RX`.
  - The CRU has `CLK_EARCRXPHY_*` and `mclk_from_earcrx_to_sai1`.
  - The eARC is a separate "eARC PHY" (R35 schematic: balls K19/K20/1E8 = RFU1..3) next to an HDMI 2.0 PHY.
- **RK3528:** no `earc` or SPDIF RX anywhere in the vendor DT. Mainline has no RK3528 HDMI TX at all (see `rk3528-rk3538-mainline-display-decode-estimate.md`).

## Boards

| Board | ARC/eARC wiring | Source |
|---|---|---|
| NanoPC-T6 LTS (rev 2310) | **Yes, HDMI TX0 and TX1.** Pin 14 → C9861/C9877 1µF → `HDMIn_TX_SBDP/eDPn_TX_AUXP`; pin 19 → C9862/C9878 1µF → `HDMIn_TX_SBDN`, plus a discrete MOSFET HPD level shifter on the same pin. Only ESD to GND. No eDP connector, so the sideband balls are HDMI-only. HDMI-In: pin 14 NC. No SPDIF RX pin wired | `dumps/nanopc-t6-lts/schematics/NanoPC-T6_LTS_2310_SCH.pdf` p12, p25-27 |
| Meko R35 (RK3539) | **No.** Pin 14 NC; eARC PHY balls RFU1..3 NC; pin 19 net `HDMITX_HPDIN/HDMITX_SBDN` (naming only, HPD via 20K) | `dumps/meko-r35/schematics/rk3539_emcp_347_00_v20_20260320.pdf` |
| Meko R58X-Pro, Mixtile Blade 3, reComputer RK3576 | unknown (no schematic on disk; a DT can't show it) | - |

- NanoPC-T6 LTS is the obvious test board. The user's T6 LTS is a production box (hands off), so testing needs another T6 / T6 LTS.
- The non-LTS NanoPC-T6 probably uses the same HDMI design (inference, unchecked).

## Vendor kernels (develop-6.1 / develop-6.12, and the identical Armbian rk-6.1-rkr7.2 / rk-6.12-rkr1.1)

- `drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c:1407` (6.12) `dw_hdmi_qp_set_earc()` does:
  1. PHY `set_mode(HDMI_PHY_EARC_MASK = BIT(29))` and PHY enable.
  2. Unmasks the CMDC discovery done/timeout IRQs, sets `EARCRX_CMDC_DISCOVERY_EN` and `EARCRX_CONNECTOR_HPD`, then waits 100 ms on `earc_cmp`.
  3. `EARCRX_DMAC_PHY_CONTROL=1`, `CMDC_SWINIT_P`, `DMAC_CONFIG=0xf3`, `CONTROL0=0x63`, `CONTROL1=0xff`.
  4. Channel-status streamer defaults.

  It has been in the driver since b73433e36e58 "drm/rockchip: Add dw-hdmi-qp driver" (Algea Cao, 2021).
- **No caller in either tree.** `EXPORT_SYMBOL_GPL` with its prototype in `include/drm/bridge/dw_hdmi.h:406`. Maybe an Android HAL or out-of-tree module calls it (inference).
- The eARC IRQ (index 2) is requested with hardirq/thread handlers that fill `earc_intr` and complete `earc_cmp`. The glue enables the optional `earc` clock.
- No legacy-ARC code. Nothing programs `VO1_GRF_CON4[7:6]`; the default selects the eARC RX controller output.
- `sound/soc/rockchip/rockchip_spdifrx.c`: a generic SPDIF receiver, `rockchip,rk3308-spdifrx` plus SoC compatibles that fall back to it. It has FS-change detection and rate estimation, and no HDMI awareness.
- **DT:** SPDIF RX nodes are in rk3588s/rk3588/rk3576/rk3538/rk3572 dtsi. No board links an SPDIF RX to HDMI in a sound card.
- **RK628 (HDMI→CSI bridge chip):** the only ARC code. It is an `arc_enable` sysfs flag, plus a workaround that skips the HPD plugout while ARC is on (e5c8e1cc2f04 / 8008e8505874, 2024). It isn't relevant to SoC HDMI TX.
- **CEC:** no ARC logic in the vendor CEC drivers. ARC negotiation is left to userspace (libcec / cec-ctl).
- The vendor HDPTX PHY defines and programs `SB_EARC_*` sideband bits in its common init. The `HDMI_PHY_EARC_MASK` mode bit selects eARC mode.

## Mainline / Collabora

- `dw-hdmi-qp.h`: the full `EARCRX_*` register map, including CMDC at 0x1800 and DMAC.
  - `dw-hdmi-qp.c` uses it only for `.max_register = EARCRX_1_INT_FORCE`.
  - There is no ARC/eARC code.
  - It came with the original library, 5bd0d8e687bf.
- Binding `rockchip,rk3588-dw-hdmi-qp.yaml`: an optional `earc` clock ("EARC RX biphase clock") and an `earc` IRQ.
  - Wired in `rk3588-base.dtsi`, `rk3588-extra.dtsi` and `rk3576.dtsi`.
  - No property linking to an audio consumer.
- dw-hdmi-qp CEC adapter: merged (`CONFIG_DRM_DW_HDMI_QP_CEC`, `drm_hdmi_cec_helper`). The CEC core only validates the ARC opcodes, so ARC negotiation is userspace's job.
- `phy-rockchip-samsung-hdptx.c` (mainline) has the same `SB_EARC_*` defines and the same two writes in the common init.
  - It has no eARC/ARC mode and no API to request one.
  - The v1 PHY series (2024-01) carried an `earc_en` flag passed through `bus_width`. Cristian dropped it with FRL/10-bit because the generic PHY API had no clean way to pass it: https://lore.kernel.org/r/ba848de7-1a20-47ee-9013-10500eb3da00@collabora.com
- No Rockchip SPDIF RX driver or binding in mainline.
  - A RK3308 `rockchip_spdifrx` submission, 2021-10, was reviewed by Mark Brown but never merged: https://lore.kernel.org/r/20211024094317.1641949-2-t123yh@outlook.com
  - The `MCLK/HCLK_SPDIFRX*` clocks exist in clk-rk3588.
- Collabora `rockchip-devel` has about 250 commits over next, covering FRL, TxFFE and HDMI audio serialisation. None touch ARC, eARC or SPDIF RX.
- The initial RK3588 HDMI TX series listed eARC as an IP feature and kept audio, CEC and HDMI 2.1 out of scope: https://lore.kernel.org/r/20240601-b4-rk3588-bridge-upstream-v1-0-f6203753232b@collabora.com
- **Generic pieces:**
  - The CEC uAPI has the ARC opcodes and feature bits.
  - `SNDRV_PCM_RATE_128000` (Jerome Brunet's eARC rates, https://lore.kernel.org/r/20240628122429.2018059-1-jbrunet@baylibre.com) is merged.
  - The only mainline eARC/ARC receiver is NXP `sound/soc/fsl/fsl_xcvr.c` (i.MX8MP), an ASoC CPU DAI on its own XCVR block. It is the closest reference for the ALSA side. Latest: https://lore.kernel.org/r/20261214081435.2822997-1-shengjiu.wang@oss.nxp.com
  - There is no DRM or hdmi-codec ARC/eARC API.

## What's missing (mainline, RK3588/RK3576 first)

1. **SPDIF RX driver + binding** (`rockchip,rk3588-spdifrx` and similar).
   - Port the vendor `rockchip_spdifrx.c`, or revive the 2021 RK3308 submission.
   - Add dtsi nodes `spdif_rx0/1` (VO1 domain). They have no pinctrl because they're internal.
   - This is useful on its own, and RK3576 `spdif_rx0/1` also have external pins.
2. **HDPTX PHY:**
   - A way to enable the sideband in ARC or eARC mode alongside HDMI TMDS/FRL mode. That means a `phy_configure_opts_hdmi` extension or a submode, plus the GRF `HDPTXPHY_GRF_CON0` bits.
   - This needs agreement with the PHY maintainers (Vinod) and Cristian. It's the part dropped in 2024.
3. **dw-hdmi-qp bridge:**
   - The eARC RX state machine: CMDC discovery on HPD, heartbeat, latency/capability (RXCAP) exchange, DMAC enable, and the `earc` IRQ handler. The vendor function is only a happy-path seed with no heartbeat or capability-data handling.
   - Legacy ARC mode, the HDMI 1.4 `h14arc` path via `VO1_GRF_CON4[7:6]=01`.
   - The `earc` clock enable and the GRF select in the Rockchip glue.
4. **Audio side:**
   - A capture DAI: SPDIF RX as the CPU DAI, plus a DT sound card linking it to the HDMI port.
   - An ALSA control or jack reporting eARC/ARC link state and the stream format. eARC carries LPCM 2-8 ch up to 192k and compressed HBR.
5. **Control plane:**
   - Who decides to start ARC? Legacy ARC needs CEC `Initiate ARC` (userspace, cec-ctl/libcec), after which the kernel only switches the path.
   - eARC is HPD/CMDC-driven, with no CEC needed. A sysfs/ALSA-control enable or automatic start on HPD is a design question for DRM/ALSA maintainers; nobody has proposed one yet.
6. **RK3538/RK3539/RK3528:** HDMI TX itself is not in mainline yet, so ARC/eARC there comes later. RK3538 also has a separate eARC PHY and `spdif_rx`.
7. **HDMI RX as an ARC transmitter:** not possible (no hardware).

## Ideas for a first test (not started; ask before touching boards)

- Vendor kernel on a NanoPC-T6 (LTS or not) with an eARC AVR or TV:
  - Call `dw_hdmi_qp_set_earc()` from a debugfs hook.
  - Enable `spdif_rx0` with a simple-audio-card plus a dummy codec, then `arecord`.
  - This proves the hardware path before any mainline design work.
- Legacy ARC on the same board: set the GRF select to `01`, put the PHY sideband in ARC mode, send `cec-ctl --initiate-arc` / respond to the TV's request, then capture from `spdif_rx0`.
