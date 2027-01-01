---
id: K35
title: FriendlyElec CM3588 NAS HDMI audio (+ node sort)
status: prepared
next: "user adds SoB, then b4 send -o for review (no test statement); the user sends"
updated: 2026-11-30
---

# K35: FriendlyElec CM3588 NAS HDMI audio (+ node sort)

Enables `hdmi0_sound`/`hdmi1_sound` (I2S is already on in the SoM dtsi), plus a drive-by node sort.

## Resume here

- Prepared, not sent; **untested on hardware**.
- Open: user SoB, then `b4 send -o` for the user to review. The user sends.
- Cover is final in the b4 cover commit, with **no test statement** (user, 2026-11-30).
- `b4 prep --check` is clean (no SoB yet).

## Branch

- `b4/rk3588-cm3588-nas-hdmi-audio`, worktree `kernel-rk3588-cm3588-hdmi-audio`.
- Base: `kernel-mmind/v7.5-armsoc/dts64` + 2 patches.
  - The base has Tim Surber's HDMI RX 5V-detect fix and K4's RTL8125 patch.

## Patches

1. `arm64: dts: rockchip: Enable HDMI audio on FriendlyElec CM3588 NAS`
   - Enables `&hdmi0_sound` and `&hdmi1_sound`.
   - The CPU DAIs `i2s5_8ch` and `i2s6_8ch` are already enabled in `rk3588-friendlyelec-cm3588.dtsi` (since 2024).
2. `arm64: dts: rockchip: Sort nodes on FriendlyElec CM3588`
   - Cleans up the `dt-check-style --mode=strict` findings in `-nas.dts` and the SoM `.dtsi`.
   - Root and child nodes sorted by natural name order; `i2s0_8ch` pinctrl-0 continuation aligned.
   - No DTB change: old and new sources compiled and `dtc -s` dts to dts diffed, identical apart from phandle values.

## Kept as Rockchip majority practice (same list as K30, plus two found here)

- pinctrl-names before pinctrl-0, and no blank line before status
- `linux,code` before `press-threshold-microvolt` and before `wakeup-source` (8/8 in for-next)
- `linux,default-trigger` before pinctrl (37/0)
- rk860x `fcs,*` first
- rk806 dcdc→pldo→nldo
- the `pcie@0,0` bridge property order, as on every other board (from K4)
  - `reg, #address-cells, #size-cells, ranges, device_type, bus-range`
- the `ROCKCHIP_VOP2_EP_*` unit addresses
- names fixed by the binding (`simple-audio-card,*`)
- `package-warm`/`package-hot` trips are not swapped: it would renumber the trip points (`trip_point_N` in sysfs).

## Checks (2026-11-30)

- `CHECK_DTBS=y` on the NAS dtb: only base-SoC warnings (vop2 resets, rk3588 dfi clocks), none from these patches.
- Recipients from `--auto-to-cc`: Rob/Krzysztof/Conor/Heiko, devicetree, linux-arm-kernel, linux-rockchip, LKML.

## Editing the cover

- `GIT_EDITOR="cp <file>" b4 prep --edit-cover` drops the To/Cc lines: rerun `b4 prep --auto-to-cc` afterwards.

## Links

- HDMI1 video is upstream since v7.0 (David Petry):
  <https://lore.kernel.org/r/20251021160603.96934-1-petry103@gmail.com>
- Armbian source patch: `rk3588-1210-…Enable-HDMI1-and-audio-for-HDMI0and1.patch`.

## Log

### 2026-11-30

- Started from the Armbian `rk3588-1210` patch; HDMI1 video was already upstream, so only the audio part is left.
- Armbian `rockchip64-7.4` trimmed to the audio part.
- Series prepared, cover final; no test statement (user).
