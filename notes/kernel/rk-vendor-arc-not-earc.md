# RK18: rk-vendor-arc-not-earc: HDMI ARC receive on vendor 6.1 (legacy ARC, not eARC)

- Branch: `nyanmisaka-rk-6.1-rkr7.2-fixes` (worktree `kernel-rk61-fixes`), 6 commits on top of "arm64: dts: rockchip: rk3539-mekotronics-r35: eMMC HS200"
- Target: armbian/linux-rockchip (one PR; the user opens it)
- History: consolidated 2026-12-16; pre-consolidation commits on `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216`
- Background, tests and the eARC attempt: [`rockchip-hdmi-arc-earc.md`](rockchip-hdmi-arc-earc.md); userspace / CEC daemon: [`../media/kodi-cec-arc-pulse.md`](../media/kodi-cec-arc-pulse.md)

## PR description

**rk3588: HDMI ARC receive (legacy ARC), with example boards and debugfs**

- **Kernel**
  - `ASoC: rockchip: spdifrx`: offer only S24_LE on IP versions before `VER_2312`, which have no DAT_JOIN
    - each sample arrives as a 24-bit value in a 32-bit word; with S16_LE the data was broken, and with S32_LE it was 48 dB too quiet
  - `phy: rockchip: samsung-hdptx`: start the sideband in ARC mode after HDMI power-on
    - same sequence as `rk_hdptx_dp_aux_init()`, with ARC instead of AUX
  - `drm/rockchip: dw_hdmi_qp`: send PHY ARC data to SPDIF_RXn (GRF `VO1_CON4/7[7:6] = 1`)
    - module param `rockchipdrm.hdmi_arc` (default on) switches it off
  - both are enabled with a new DT flag, `rockchip,hdmi-arc`, on the `hdmiN` and `hdptxphyN` nodes
  - legacy (HDMI 1.4b) ARC only; the eARC RX controller is never used
    - eARC was tried and doesn't work: the vendor eARC support is half-done, CMDC discovery always times out, and Rockchip's own boards use an external IT6621
- **Example boards**
  - to enable ARC: set `rockchip,hdmi-arc` on `hdmiN` and `hdptxphyN`, enable `spdif_rxN`, and add a `simple-audio-card` capture card with its own `rockchip,dummy-codec` per card
  - `rk3588-mixtile-blade3`: HDMI0, tested with a TCL TV
  - `rk3588-recomputer-rk3588-devkit`: HDMI1, tested
- **Bringing up ARC on another board**
  - the board must AC-couple HDMI pins 14 and 19 to the HDPTX sideband; check the schematic, since those capacitors may not be fitted
  - debugfs `/sys/kernel/debug/dri/0/hdmiN/phy` accepts `arc` (start the sideband in ARC mode, no DT change needed) and `sboff` (turn it off)
  - so you can try ARC on a board before adding the DT flags
- **Using it**
  - the sound card is capture-only, 2ch S24_LE; the TVs tested send 48 kHz PCM
  - audio only flows once userspace has done the CEC ARC handshake with the TV
