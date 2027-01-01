---
id: K12
title: Mixtile Blade 3 (RK3588) board DT
status: sent v2
next: decide on Sashiko's USB-C1 finding (v2 3/4), then wait for Heiko
updated: 2026-12-16
---

# K12: Mixtile Blade 3 (RK3588) board DT

New board, not upstream before: vendor prefix, `rockchip.yaml` entry, DTS and a U.2 PCIe endpoint overlay.

## Resume here

- v2 is on the list since 2026-12-08: 4 patches, based on linux-next `next-20261207`.
- Reviews of v2 (last mail check 2026-12-16):
  - Krzysztof: Acked-by on [1/4](https://lore.kernel.org/r/20261209-lovely-coati-of-camouflage-2bfcff@quoll) and [2/4](https://lore.kernel.org/r/20261209-majestic-evasive-asp-4345dc@quoll). Not picked up locally.
  - Heiko: nothing yet.
  - Shawn Lin: fine with `broken-cd` ("just curious"). His HS200 remark on v1 is addressed in v2.
  - Sashiko: one High finding on 3/4, not answered. See below.
- Check for new mail: `scripts/20-lore.sh all K12`.

### Open: USB-C1 `status = "fail"` (Sashiko, v2 3/4)

- Claim: the USB-C1 fusb302 should have `status = "fail"`, as in `rk3588-rock-5b-5bp-5t.dtsi`.
  - USB-C1 is the power input. With defconfig, TCPM and FUSB302 are modules.
  - They probe after the supply stops sending Source_Capabilities. A hard reset follows, VBUS drops, and the board loops.
- Our test: 12 V stable over 3 reboots, no hard resets. But that was the Armbian kernel, not defconfig.
- Undecided (user): reply, change it in v3, or ignore it.

## Work tree

- Branch `b4/rk3588-mixtile-blade3`, worktree `kernel-rk3588-mixtile-blade3`. b4 is at revision 3.
- Edit the cover: `GIT_EDITOR="cp <file>" b4 prep --edit-cover`, with the text without the tracking block.
- `git rebase --autosquash` hits the b4 cover commit (same subject as 3/4). Use an explicit todo.
- Expected check output: `CHECK_DTBS` W=1 clean, `b4 prep --check` only MAINTAINERS.
  - `dt-check-style`: only the documented exceptions.

## Decisions (user)

- Scope: DP alt mode on both USB-C ports, HDMI out, HDMI-RX, sata0 (U.2), fan, header i2c5/pwm14/pwm15.
  - Left out: CAN2, mSATA `.dtso`, i2c3 (camera FPC), i2c4 (U.2 SMBus), adc-keys.
- Copyright: "Mixtile Limited" + "Ricardo Pardini". The user is the author.
  - Kevin Zhuang (Focalcrest/Mixtile; evtest-hash on GitHub) has Co-developed-by + SoB on 3/4.
- No extra Cc (not Sebastian, not Mixtile).
- USB-C0: dual-role, try-sink, 5 V/1 A. USB-C1: sink-only, the only power input.
- microSD: `broken-cd` only, no `cd-gpios`. Why: [hardware.md](hardware.md#microsd-card-detect).
- eMMC: no speed property. HS200 comes from the controller caps. HS400 is topic K36.
- Root port `bus-range = <0x21 0x2f>`: changed in v2 instead of asking Heiko.
- Fan: 2 trips upstream. The vendor 5-step curve is Armbian-only.
- Overlay: one file as tested, not split like Rock 5B's.

## Armbian

- rockchip64-7.4 DT in `armbian-build` `extensions`: in sync with v2, plus the fan curve and HDMI-In audio.
- After each new version: sync that DT. The U-Boot DT copy and the 7.3 copy stay as they are.
- A udev rule makes USB-C1 the USB host on attach, because tcpm has no policy for that.

## Later

- HDMI-In audio upstream, after Igor's hdmirx DT patch 3/4 lands. See [hardware.md](hardware.md#hdmi).
- mSATA `.dtso`: blade3a has the card.
- Data role of USB-C1 in the kernel instead of the udev rule.

## Files

- [hardware.md](hardware.md): sources, schematic, DT details per block.
- [board-tests.md](board-tests.md): boards, safety rules, test results, what isn't tested.
- [log.md](log.md): history, backups.
- Related notes:
  - [U.2 PCIe endpoint, board to board](../rk3588-mixtile-blade3-pcie-ep/README.md) (parked; fixes in K34)
  - [eMMC HS400](../rk3588-emmc-hs400/README.md) (K36)
  - [RK806 warning at poweroff](../rk806-spi-poweroff-atomic-warn.md) (wait for 7.5)
  - U-Boot: [SATA](../../u-boot/rk35xx-sata-fixes/blade3-debugging.md), [USB-PD](../../u-boot/BLADE3-USBPD-REPORT.md), [USB-PD powering](../../u-boot/Blade3-usbpd-powering-submit.md)

## Links

- v2: [thread](https://lore.kernel.org/all/20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net/), [Sashiko](https://sashiko.dev/#/patchset/20261208-rk3588-mixtile-blade3-v2-0-be24817106e1%40pardini.net)
- v1: [thread](https://lore.kernel.org/all/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net/), [Sashiko](https://sashiko.dev/#/patchset/20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968%40pardini.net)
- [All versions](https://lore.kernel.org/all/?q=b%3A20261128-rk3588-mixtile-blade3-840833cfb8bc) (change-id search)
