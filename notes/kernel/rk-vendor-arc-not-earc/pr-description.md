<!-- notes: excerpt of old text -->

# RK18: PR description of armbian/linux-rockchip #650

Removed: the note's header lines and review summary (now in [`README.md`](README.md) and [`log.md`](log.md)).
Full text: `git show 0f2d1d3:notes/kernel/rk-vendor-arc-not-earc.md`.

## PR description

**rk3588: HDMI ARC receive (legacy ARC), with example boards and debugfs**

turns out rk3588 can ARC (not eARC) 
all of it Opus 5.5 medium; severely poked every way, and tested, by me, on multiple boards with a single TV
to enable ARC: set `rockchip,hdmi-arc` on `hdmiN` and `hdptxphyN`, enable `spdif_rxN`, and add a `simple-audio-card` capture card with its own `rockchip,dummy-codec` per card
- the board must AC-couple HDMI pins 14 and 19 to the HDPTX sideband (check schematics; or just try)
- debugfs `/sys/kernel/debug/dri/0/hdmiN/phy` accepts `arc` (start the sideband in ARC mode, no DT change needed) and `sboff` (turn it off)
- audio only flows once userspace has done the CEC ARC handshake with the TV
this gets something going, go take it upstream (I won't)


