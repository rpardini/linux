# RK3528 / RK3538 / RK3539: mainline display + decode, rough port estimate

Written 2026-12-12. Quick survey based on greps, not a code read. Inputs:

- mainline `v7.4-rc6`
- vendor `kernel-armbian-linux-rockchip/rk-6.1-rkr7.2` and `rk-6.12-rkr1.1` (already fetched in `kernel/`)
- `kernel-collabora-rockchip-devel`
- Kwiboo U-Boot (`u-boot-rk3539-meko-r35-kwiboo`, RK17 / UA4)

Related: [rk3539-meko-r35.md](rk3539-meko-r35.md), [rk3539-media-rkmpp.md](rk3539-media-rkmpp.md).

## What exists

| | Mainline v7.4-rc6 | Vendor (6.1-rkr7.2 / 6.12-rkr1.1, same coverage) |
|---|---|---|
| RK3528 base | done: clk/rst, pinctrl, pmdomain, inno-usb2, naneng-combphy, dwmac, OTP, saradc, 10 boards | – |
| RK3528 display | nothing (only a comment in `rockchip_drm_vop2.c`) | VOP2 data (VOP3-style per-VP ovl, 2 VPs), `dw_hdmi-rockchip` (HDMI 2.0 TX, RK3568 class), inno-hdmi-phy variant, TVE |
| RK3538/39 base | nothing | `clk-rk3538.c` (943 lines), `rk3538.dtsi` (2670 lines), pinctrl, pm_domains. `rk3539` appears nowhere: it runs as a rk3538 variant |
| RK3538 display | – | VOP2 data, dw-hdmi-qp + inno-hdmi-phy (not hdptx) |
| Decode | rkvdec: legacy (RK3399, has VP9), vdpu381 (RK3588) and vdpu383 (RK3576), H.264 + HEVC only on those two. AV1 only on RK3588, through hantro vpu981. Nothing pending in the Collabora devel tree | MPP `mpp_rkvdec2.c`: RK3528 = vdpu382; RK3538 = vdpu384a; RK3539 = vdpu384b (MPP userspace `6736d8a8c0a0`). vdpu384 does AV1/HEVC/VP9/H.264 in one block |
| U-Boot (Kwiboo) | – | rk3538 clk, pinctrl, reset, sdram, dtsi (~1k lines): DT starting point, cross-check for the CRU |

## Size estimates

### 1. RK3528 HDMI + VOP: medium (about 6–10 patches, 1.5–2.5k lines)

- VOP2 rk3528 data plus quirks. The VOP3-style plumbing already exists for RK3576, so this is mostly data and a few code paths.
- Add rk3528 to mainline's `phy-rockchip-inno-hdmi.c`, next to rk3228/rk3328.
- `dw_hdmi-rockchip` glue, bindings, DT.
- 4K: mainline dw-hdmi already does scrambling/SCDC, so 4K60 is probably fine if the PHY reaches 594 MHz. 4K30 without scrambling is the safe first target.
- Best value: the base SoC is already upstream.

### 2. RK3538/39 upstream: large

- Full base SoC bring-up, several series over multiple review cycles: CRU, pinctrl, pmdomain, GRF/syscon, dtsi, bindings, then each peripheral.
- The display benefits from #1. The inno-hdmi-phy work is shared, and dw-hdmi-qp exists for RK3576/3588. But "qp controller + inno PHY" is a combination mainline hasn't seen, so the glue needs new code.
- RK3539: its own compatible with a rk3538 fallback. The VOP 1080p clamp seen on RK17 (from the rk3538 compat) must be handled properly.
- Display alone is about 1.5× the RK3528 work, but it only becomes useful after the base work lands.

### 3. Decode (rkvdec, stateless V4L2)

- H.264/HEVC: small to medium.
  - RK3528 vdpu382 is close to vdpu381, and RK3538/39 vdpu384a/b is close to vdpu383.
  - Variant data plus register deltas, a few hundred lines per SoC.
  - That reaches RK3588/RK3576 parity, since parity only means H.264 + HEVC.
- VP9/AV1 on vdpu38x: large.
  - New backends with no upstream vdpu38x reference, about 2–3k lines each.
  - AV1 would be the first rkvdec-native AV1 decoder, ahead of RK3576.
- The RK3538/39 part depends on #2.

## Order by value per effort

1. 3a for RK3528 (H.264/HEVC)
2. #1 RK3528 display
3. 3a for RK3538/39, after #2
4. #2 RK3538/39 base
5. VP9/AV1

## Open questions

- Lore: the quick `lei q` returned nothing, so it is unconfirmed whether someone already has RK3528 VOP/HDMI or vdpu382 series pending. Check properly before starting.
- 6.12 vendor tree: is `rk-6.12-rkr1.1` the right one, or should a newer `rk-6.12-rkr*` be fetched?
- RK3528 test board: still to be chosen. RK17 (Meko R35) is the only RK3539 board here.
- Scope of #3: H.264/HEVC parity only, or VP9/AV1 too? That decides between "small" and "large".
