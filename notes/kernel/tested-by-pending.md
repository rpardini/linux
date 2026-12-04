# Tested-by tags to send (others' series)

Tested-by tags we owe to other people's series: what we tested, and the message to reply to. **Nothing gets sent
without the user's explicit OK.** Reply to the cover letter, or to individual patches if only some were exercised.
After sending, move the entry to "Sent".

Tag: `Tested-by: Ricardo Pardini <ricardo@pardini.net> # Mekotronics R58X-Pro (RK3588)`

## Pending

### Alexey Charkov: net: Derive stable MAC addresses from a unique device ID v5 (K6)

- Reply to 3/5 only (the of_net change; 1/5 and 2/5 are its bindings, 4/5 and 5/5 are RK3576 DT, not tested), like Ryan Leung did:
  `<20261125-rk3576-otp-cpuid-mac-v5-3-b3125c9a5fc8@flipper.net>`
- Tested 2026-12-04 on blade3c, Armbian edge 7.4.0-rc5 + v5 + our RK3588 dtsi/Blade 3 patches + local DEBUG:
  - normal boot: U-Boot (mainline v2026.10) `local-mac-address` wins; the derived addresses match it for ethernet0/1 (`…:45:db` / `…:45:da`)
  - `of_net.force_unique_id=1`: both RTL8125B take the unique-id path, same addresses
  - the userspace sha256 of the OTP id@7 hex agrees with both
  - RTL8125B carry their own LAA addresses in MAC0_BKP; r8169 asks the DT first, so unique-id overrides them

Draft (user's voice; not sent):

```
Hi Alexey,

Tested-by: Ricardo Pardini <ricardo@pardini.net> # RK3588 Mixtile Blade 3, 2x RTL8125B over PCIe

Tested on v7.4-rc5 on a Mixtile Blade 3 (RK3588). The two RTL8125B NICs sit
behind a PCIe switch, are described in the DT with ethernet0/1 aliases, and
each references the RK3588 CPU ID cell as "unique-id". The RK3588 OTP cells
were moved into a fixed layout and the CPU ID cell got "rockchip,cpuid", the
same as you did for RK3576.

On a normal boot, U-Boot's local-mac-address still wins. With a local debug
hack that skips the other sources, both NICs got exactly the addresses
mainline U-Boot fixes up (index 0 and 1). Those are also the addresses I get
by hashing the OTP CPU ID in userspace.

One thing to keep in mind for PCIe NICs: r8169 calls of_get_mac_address()
before it reads the NIC's own address, so a unique-id reference overrides an
address stored in the NIC. The Blade 3 RTL8125Bs do have (locally
administered) addresses of their own, but U-Boot overrides them anyway, so
that's what I want there. It would matter on boards where the NIC has a
real OUI address.

I can send the RK3588 and RK356x DT counterparts once this lands, unless
you'd rather carry them.

Thanks,
Ricardo
```

Draft B (alternative, broader "works on RK35xx" angle; user's voice; not sent). Same reply target (3/5):

```
Hi Alexey,

Tested-by: Ricardo Pardini <ricardo@pardini.net> # RK3588 Mixtile Blade 3, 2x RTL8125B over PCIe

I tried carrying this approach over to the other RK35xx SoCs on top of
v7.4-rc5, and it fits them well:

- the RK3588 OTP cells move into a fixed layout without trouble, the same
  as your RK3576 patch (labels and node names unchanged, existing users
  keep working); RK356x already had one
- the "rockchip,cpuid" compatible goes onto the RK3588 (id@7) and RK356x
  (id@a) CPU ID cells as is
- the GMAC "unique-id" references apply the same way (RK3588 gmac0/gmac1,
  RK356x gmac0/gmac1), and CHECK_DTBS is clean
- it even works for PCIe NICs: on the Blade 3, the two RTL8125B behind
  the PCIe switch get ethernet0/1 aliases and a "unique-id" reference
  each, and r8169 picks the derived addresses up through
  of_get_mac_address() with no driver changes

On the Blade 3, both NICs got exactly the addresses mainline U-Boot fixes
up into the DT (index 0 and 1), also with the other sources skipped by a
local debug hack, and those match what I compute in userspace from the
OTP CPU ID. RK356x was only build- and dtbs_check-tested, and the GMACs
weren't board-tested, as the Blade 3 doesn't use them.

So all in all, the approach works and carries over nicely to RK35xx. I
can send the RK3588 and RK356x DT patches once this lands, unless you'd
rather carry them.

Thanks,
Ricardo
```

Draft C (preferred after the 2026-12-04 GMAC bench; user's voice; not sent). Reply to the **cover letter**
`<20261125-rk3576-otp-cpuid-mac-v5-0-b3125c9a5fc8@flipper.net>`: the reComputer ran the whole series as is, including
the RK3576 DT patches 4/5 and 5/5.

```
Hi Alexey,

Tested-by: Ricardo Pardini <ricardo@pardini.net> # RK3576 Seeed reComputer RK3576 Dev Kit

Tested the whole series on v7.4-rc5 on a Seeed reComputer RK3576 Dev Kit
(both GMACs, ethernet0/1). With U-Boot (mainline v2026.07) the fixed-up
local-mac-address still wins, as intended. I had a local debug hack that
also derives from the unique-id cell and compares, and it gave the same
addresses. Forcing the unique-id path by skipping the other sources gives
both GMACs exactly the addresses U-Boot assigns, and both links come up.
The addresses also match what I compute in userspace from the OTP CPU ID.

I also carried the approach over to RK3588 and RK356x, and it fits them
well:

- the RK3588 OTP cells move into a fixed layout without trouble, the same
  as your RK3576 patch; RK356x already had one
- the "rockchip,cpuid" compatible goes onto the RK3588 (id@7) and RK356x
  (id@a) CPU ID cells as is
- the GMAC "unique-id" references apply the same way. On a Mekotronics
  R58X-Pro (RK3588, gmac0 + gmac1) both GMACs got exactly U-Boot's
  addresses, also with the other sources skipped, and so did the single
  GMAC (gmac1) on a Mixtile Edge 2 (RK3568)
- it even works for PCIe NICs: on a Mixtile Blade 3 (RK3588), the two
  RTL8125B behind the PCIe switch get ethernet0/1 aliases and a
  "unique-id" reference each, and r8169 picks the derived addresses up
  through of_get_mac_address() with no driver changes. The RTL8125Bs have
  (locally administered) addresses of their own, which this overrides,
  just like U-Boot does

RK3568 gmac0 was only build- and dtbs_check-tested, as the Edge 2 doesn't
use it.

So all in all, the approach works and carries over nicely to RK35xx. I
can send the RK3588 and RK356x DT patches once this lands, unless you'd
rather carry them.

Thanks,
Ricardo
```

## Sent

All five sent by the user on 2026-11-21 (to the cover letters, or to the single patch for the OOB cache one), drafts in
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
