# K35: FriendlyElec CM3588 NAS HDMI audio (+ node sort)

- Branch `b4/rk3588-cm3588-nas-hdmi-audio`, worktree `kernel-rk3588-cm3588-hdmi-audio`, base `kernel-mmind/v7.5-armsoc/dts64` (has Tim Surber's HDMI RX 5V-detect fix and K4's RTL8125 patch).
- Started 2026-11-30 from the Armbian patch `rk3588-1210-…Enable-HDMI1-and-audio-for-HDMI0and1.patch`. HDMI1 video was already upstream since v7.0 (David Petry, `20251021160603.96934-1-petry103@gmail.com`), so only the audio part is left. Armbian rockchip64-7.4 was trimmed to the audio part on the same day.

## Patches

1. `arm64: dts: rockchip: Enable HDMI audio on FriendlyElec CM3588 NAS`: enables `&hdmi0_sound` and `&hdmi1_sound`. The CPU DAIs `i2s5_8ch` and `i2s6_8ch` are already enabled in `rk3588-friendlyelec-cm3588.dtsi` (since the board was added in 2024).
2. `arm64: dts: rockchip: Sort nodes on FriendlyElec CM3588`: a drive-by cleanup of the `dt-check-style --mode=strict` findings in `-nas.dts` and the SoM `.dtsi`.
   - The root and child nodes are sorted by natural name order, and the `i2s0_8ch` pinctrl-0 continuation is aligned.
   - Rockchip majority practice is kept and not changed (same list as K30, plus two more found here):
     - pinctrl-names before pinctrl-0, and no blank line before status
     - `linux,code` before `press-threshold-microvolt` and before `wakeup-source` (8/8 in for-next)
     - `linux,default-trigger` before pinctrl (37/0)
     - rk860x `fcs,*` first
     - rk806 dcdc→pldo→nldo
     - the `pcie@0,0` bridge property order (`reg, #address-cells, #size-cells, ranges, device_type, bus-range`, as on every other board, from K4)
     - the `ROCKCHIP_VOP2_EP_*` unit addresses
     - names fixed by the binding (`simple-audio-card,*`)
   - `package-warm`/`package-hot` trips are not swapped, because that would renumber the trip points (`trip_point_N` in sysfs).
   - Check: the board was compiled with the old and new sources, and `dtc -s` dts→dts was diffed. It is identical apart from the phandle values.

## Status

- `b4 prep --check` is clean (no SoB yet). `CHECK_DTBS=y` on the NAS dtb (2026-11-30): only base-SoC warnings (vop2 resets, rk3588 dfi clocks), none from these patches. Recipients come from `--auto-to-cc`: Rob/Krzysztof/Conor/Heiko, devicetree, linux-arm-kernel, linux-rockchip, LKML.
- Cover is final in the b4 cover commit. **No test statement** (user, 2026-11-30); the series is sent untested on hardware. If you edit the cover with `GIT_EDITOR="cp <file>" b4 prep --edit-cover`, the To/Cc lines are dropped, so rerun `b4 prep --auto-to-cc` afterwards.
- Open: user SoB, then `b4 send -o` for the user to review. The user sends.
