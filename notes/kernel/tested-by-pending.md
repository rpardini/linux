# Tested-by tags to send (others' series)

Tested-by tags we owe to other people's series: what we tested, and the message to reply to. **Nothing gets sent
without the user's explicit OK.** Reply to the cover letter, or to individual patches if only some were exercised.
After sending, move the entry to "Sent".

Tag: `Tested-by: Ricardo Pardini <ricardo@pardini.net> # Mekotronics R58X-Pro (RK3588)`

## Pending

## Sent

### Igor Paunovic: arm64: dts: rockchip: add HDMI RX audio on RK3588 (v4 3/4)

- https://lore.kernel.org/r/20260721064115.64809-4-royalnet026@gmail.com. Tested on the Meko 2026-12-15 (loopback); facts in [`hdmirx-audio-tested-by.md`](hdmirx-audio-tested-by.md). The user replies.
- **Sent by the user 2026-12-15 13:36 +0100**: https://lore.kernel.org/r/2fad34e7-5731-434f-aca0-2c7811d9418d@pardini.net
- Replies: Dmitry Osipenko "feel free to send fixes" (K37) and asks Heiko to apply the DT ([lore](https://lore.kernel.org/r/798cef54-e6c0-4e79-bfb4-9101fde716af@collabora.com)); Heiko: past -rc7, undecided between a temporary branch now and after the merge window ([lore](https://lore.kernel.org/r/CS85QZpsSnSzhI_U2uHIiQ@sntech.de)); Dmitry: media parts merged ([lore](https://lore.kernel.org/r/897c85e3-c7e2-4173-b2d3-e11a8a3e245d@collabora.com)).


### Andre Eikmeyer: drm/amd/pm: use the VBIOS trained UCLK levels on the MacBookPro16,1 (v1, single patch)

- Patch: https://lore.kernel.org/all/20261024162109.307247-1-dev@deq.rocks/ (amd-gfx, Cc stable)
- **Sent by the user 2026-12-13 13:05 +0100**: https://lore.kernel.org/all/9905e3f5-0600-4b08-90c3-cb01ea43bb9c@pardini.net/
  - Tag: `Tested-by: Ricardo Pardini <ricardo@pardini.net> # MacBookPro16,1, Pro 5500M (106b:020f)`
  - The first Tested-by on the 5500M board (106b:020f); the earlier ones, from James Skillen and Aditya Garg, were on the 5300M (106b:0210)
  - User's words: the first time in years this machine runs Linux properly
- **Applied**: Alex Deucher "Acked and applied" 2026-12-14 ([lore](https://lore.kernel.org/r/CADnq5_OYBi0=9oFG2Z8Sgrw8Q6FDtvTmAYEbckKANNZdqgBGsA@mail.gmail.com)).
- What we tested: user's MacBookPro16,1 (`ssh rpardini@192.168.66.227`, Fedora 45 KDE, t2 DKMS stack), VBIOS 113-D32206U1-020, rev 0x40
  - Stock Fedora 7.3.8-300.fc45 plus an out-of-tree amdgpu carrying the patch (`updates/kait2en-gpu-runtime-pm/amdgpu.ko.xz`)
  - Both `UCLK level 2: 736 -> 598` / `level 3: 750 -> 736` lines at boot and after deep S3 resume; desktop use
  - Before, on stock 7.2.11 (boot of 2026-12-13 10:13): `device lost from bus!` + AllowGfxOff bus error about a minute after boot. The user cut this from the reply.
- Thread state at send: Alex Deucher asked to try his "defer UCLK DPM on selected Apple Navi GPUs" v5 instead ([patchwork](https://patchwork.freedesktop.org/patch/765668/?series=174386&rev=2)). James: v5 alone still hangs at UCLK level 2 and needs the trained levels too. Aditya Garg gave R-b + T-b to Andre's patch. Related issue: https://gitlab.freedesktop.org/drm/amd/-/work_items/6005
- Not reported (user, 2026-12-13): a dGPU runtime resume hung in D state (`runtime_status=resuming`) after about 25 min on that boot, probably from the runtime-PM/T2 stack. sudo on the Mac needs a password; `journalctl -k` works through `wheel`.

### Alexey Charkov: net: Derive stable MAC addresses from a unique device ID v5 (K6)

- **Sent by the user 2026-12-04 03:18 +0100**, reply to the cover letter: https://lore.kernel.org/all/7fcf8e87-fe69-469a-a116-2eede651f843@pardini.net/
  - Tag: `Tested-by: Ricardo Pardini <ricardo@pardini.net> # Seeed reComputer RK3576 Dev Kit`
  - Based on Draft C, reworded by the user. Differences from the draft:
    - says the reComputer DT comes with the upcoming v2 (K11), and describes the forced test as "without u-boot proper" (no mention of the debug hack or the userspace check)
    - Blade 3 marked "not submitted yet"; the RTL8125B own-LAA remark was dropped
    - lists the DT patches we'd send: "Derive GMAC MAC addresses from OTP on RK356x", "... on RK3588", "Move RK3588 OTP cells into a fixed layout", plus per-board "Derive RTL8125 MAC addresses from OTP on Foo"
    - offers to send them once the series lands, "unless you'd rather carry them, just let me know"
- Alexey answered 2026-12-04: we should send the RK3588/RK356x DT patches ourselves ([lore](https://lore.kernel.org/r/CAKTNdwELt+WfahUyM9sc6CsAdynvC+wfVWciS877e=d5HQcGaQ@mail.gmail.com)). Core series still in discussion (David Laight on 3/5), no v6 (checked 2026-12-16). Thread state then: Andrew Lunn R-b on 3/5 (after an EPROBE_DEFER question), Rob Herring R-b on 1/5 and 2/5, Ryan Leung Tested-by on 3/5 (RK3528 NanoPi R28S).
- Thread mbox: `lore/topics/K6/mbox/charkov-v5.mbx` (fetched by hand; K6 isn't a b4 branch).
- Drafts A/B/C dropped from here once sent; they're in git history (linuxdev-status `d4874bf`).

Sebastian Reichel's five below: all sent by the user on 2026-11-21 (to the cover letters, or to the single patch for the OOB cache one), drafts in
[`tested-by-replies-2026-11-20.md`](tested-by-replies-2026-11-20.md). The inno-usb2 entry is obsolete (v5 already applied); kept for the record.

### Sebastian Reichel: usb: dwc3: introduce Rockchip glue driver v19

- Reply to: `<20261114-b4-rockchip-dwc3-rockchip-glue-v19-0-b79fb5f4b42a@collabora.com>` (cover, 6 patches)
- Tested 2026-11-19 together with usbdp part3 v18 (below), on v7.4-rc3 (Armbian bleedingedge + the R58X-Pro DT with `mode-switch` on usbdp_phy0):
  - `dwc3-rockchip` binds all three DWC3 controllers (fc000000, fc400000, fcd00000)
  - Type-C (FUSB302, source-only): a USB 3.0 2.5G NIC (RTL8156) hotplugged normal → reverse → normal: PHY re-init on every flip (`flipped=yes/no`), SuperSpeed (5000M) each time, no SErrors
  - Cold boot with the NIC plugged in reverse: SuperSpeed
  - Before (plain 7.4): reverse after a hotplug flip only worked after a dwc3 rebind

### Sebastian Reichel: phy: rockchip: usbdp: Fix runtime muxing between USB3 and DP v18

- Reply to: `<20261119-b4-rockchip-usbdp-cleanup-part3-v18-0-fb325e336494@collabora.com>` (cover, 7 patches)
- Tested 2026-11-19 together with the dwc3 glue v19 (above); same tests. Note in the reply: the board DT has `mode-switch` + `orientation-switch` as the v18 cover asks; no DP alt mode (USB3 only, `DP=off (0 lanes)`).

### Sebastian Reichel: usb: typec: fusb302: cleanup device driver probe v1

- Reply to: `<20261113-fusb302-probe-cleanup-v1-0-e5c65a8c58c8@collabora.com>` (cover, 8 patches)
- Tested 2026-11-19: fusb302 probes, tcpm registers; attach/detach in both orientations, PD source caps to `SRC_READY`, VBUS on/off. Same kernel as above.
- Caveat: the "IRQ: PD retry failed" spam during boot also happens without the series.

### Sebastian Reichel: phy: rockchip: inno-usb2: ensure PHY is running when clock is requested v4

- Reply to: `<20261110-phy-rockchip-inno-usb2-clock-fix-v4-0-51acc071634f@collabora.com>` (cover, 5 patches)
- **Obsolete (2026-11-20): v5 (`<20261110-phy-rockchip-inno-usb2-clock-fix-v5-0-d2e24582ab22@collabora.com>`) was applied by Vinod Koul on 2026-11-13; no Tested-by to send.** Armbian rk35xx-1243 still carries v4.
- Tested 2026-11-19 (light): boots; USB2 host port (ehci fc880000) enumerates a hub + HID device; Type-C HS side of usb_host0 works (SuperSpeed NIC enumerates through the dwc3 that uses u2phy0). No suspend/resume tested.

### Sebastian Reichel: Synopsys DisplayPort Controller improvements for Rockchip platforms v12

- Reply to: `<20261114-synopsys-dw-dp-improvements-v12-0-d42d3dc5bdd4@collabora.com>` (cover, 23 patches)
- Applied on v7.4-rc3 with prerequisite `941e3acfb358` ("drm/bridge: Do not include <drm/drm_simple_kms_helper.h>", in linux-next): v12 is based on a DRM tree where that include is already gone; without it patch 22 does not apply.
- Tested 2026-11-19 (light): full-size DP (dp1, VP2) to a Dell U3415W: DP-1 connected, 3440x1440 active, no dw-dp errors. DP audio: tested 2026-11-20 on dp0 and dp1 with the CRU mux workaround (see K30 notes "DP audio").
- Tested 2026-11-20: Type-C DP alt mode (dp0, VP1, via usbdp_phy0 + fusb302, K30 local v2 DT) with an Apple USB-C Digital AV Multiport adapter, pin assignment D: 1080p60 stable in both orientations; OOB HPD retrains the link after hot replug/flip. HPD sent before dw-dp binds at boot is lost without Sebastian's "drm/connector: Cache out-of-band hotplug events" (verified 2026-11-20; the reply mentions it).
- Review of v12 (lore, 2026-11-22; none of it is a reply to us):
  - Laurent Pinchart, 06/23 (AUX timeout race): prefers `AUX_RESET, AUX_RESET` / `0` over `FIELD_PREP`; asks why `usleep_range(10, 20)` instead of `fsleep()` and where the delay value comes from (document in the commit message).
  - Arun Iyengar, 06/23: proposed `synchronize_irq()` + `try_wait_for_completion()` after a timeout to catch a late reply (183 → 0 timeouts with an IRQ-thread hog), disclosed as written by Claude. Laurent rejected it as "a big hack" whose author doesn't seem to understand it.
  - Laurent, 14/23 (runtime PM): why `pm_runtime_get_active(..., RPM_TRANSPARENT)` and the `pm_active` flag instead of plain `pm_runtime_resume_and_get()` + put; asks why the IRQ is disabled manually in runtime suspend.
  - Laurent, 16/23 (system PM via `pm_runtime_force_suspend/resume`): questions the need; the display pipeline is shut down and restarted on sleep and should runtime-suspend/resume through 14/23.
  - Expect v13 to rework 14/23 and 16/23 (runtime/system PM). That's the USB-C HPD state path used by K30 DP alt mode, so retest alt mode (hot flip and boot-time HPD) on v13 and resend the Tested-by if Sebastian drops it.

### Sebastian Reichel: drm/connector: Cache out-of-band hotplug events v1

- Reply to: `<20260821-drm-connector-oob-hotplug-cache-v1-1-e92e146fdc7b@collabora.com>` (single patch; Igor Paunovic already gave a Tested-by)
- Tested 2026-11-20: Meko R58X-Pro (RK3588, fusb302, dw-dp v12, usbdp part3), Apple USB-C to HDMI adapter plugged at boot: without the patch DP stays disconnected until re-plug; with it the cached HPD is replayed when the connector registers and the link comes up at boot. Tested via Armbian 7.4-rc3 with Collabora's rebased copy (v1 has stale context on 7.4).
