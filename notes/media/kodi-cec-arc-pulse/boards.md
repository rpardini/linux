# Boards, HDMI ports, the reComputer's stack

As recorded 2026-12-16; none of it re-checked since. Safety rules: [README.md](README.md#safety-and-rules).

## Boards with working ARC (vendor 6.1)

| Board | Host | HDMI TX | ARC port | Notes |
|---|---|---|---|---|
| Mixtile Blade 3 (blade3a) | `root@192.168.66.145` | 1 | TX0 | `/dev/cec0`, card `rockchiphdmi0ar`. **Off-limits for this work** |
| Seeed reComputer RK3588 | `root@192.168.66.178` | 2 | **TX1** | `/dev/cec1`, `rockchiphdmi1ar`. **Production k8s node: ask first** |
| Meko R58X-Pro | - | ? | ? | untested, no schematic |

- reComputer: TX0's DDC is dead on this unit (no EDID → PA f.f.f.f). Host Python 3.13.5, cec-ctl installed.
  - ARC worked on TX1 (DT commits `80fdc2a164cae` + `29e11d407bdf4`). The kernel now enables ARC on HDMI1 only.
- blade3a (Armbian trixie, vendor `6.1.172-vendor-rk35xx` on NVMe, mainline U-Boot on eMMC), as recorded:
  - It ran a hand-built debug+ARC kernel from `kernel-rk61-fixes/.build-blade3`.
  - Originals: `/boot/vmlinuz-6.1.172-vendor-rk35xx.orig`, `/boot/dtb/rockchip/rk3588-mixtile-blade3.dtb.orig`.
  - HDMI0 is the only TX; ARC pins 14/19 are AC-coupled to the HDPTX0 sideband (C440/C441, fitted).

## HDMI port selection

One CEC adapter, one ARC card and one PA per HDMI TX port: the daemon uses the same port for all three, plus Kodi's display.

- CEC ↔ controller: `/dev/cecN` → `/sys/dev/char/<maj>:<min>` → `/sys/devices/platform/<addr>.hdmi/cecN`.
  - There is no `/sys/class/cec`; `cec-ctl` shows `Connector Info: None`; the adapter name is always `dw_hdmi_qp`.
  - RK3588: `fde80000.hdmi` = TX0, `fdea0000.hdmi` = TX1. RK3576 has one TX (`27da0000.hdmi`?): unchecked.
- ARC card ↔ port: DT naming only (`rockchip-hdmi<N>-arc`, platform device `hdmi<N>-arc-sound`); spdif_rx0/1 are hard-wired.
- DRM connectors `card0-HDMI-A-1` / `-2` follow probe order (TX0, TX1 on both boards).
- Auto mode: ports with the ARC card and a valid PA; exactly one is used; none → wait; several → exit, set `KCAP_HDMI_PORT`.
  - If the sink moves to the other port, the daemon re-selects (the reComputer test moved the TV from TX0 to TX1).
  - Other adapters stay untouched: never claim addresses on them.
- Overrides: `KCAP_HDMI_PORT=auto|0|1`, or `KCAP_CEC_DEVICE` + `KCAP_ARC_ALSA_CARD`.
- **Kodi must output on the TV's port** (its own display setting): Active Source carries the selected adapter's PA.

## reComputer: the user's PulseAudio stack

Read-only survey, 2026-12-16. The stack (pulse + avahi + sendspin + kodi-rkmpp) "works great"; then only pulse/dbus/avahi ran.

- k8s, not compose: namespace `kodi-rockchip`, pods `kodi-rockchip-pulse-*` and `kodi-rockchip-avahi-*`.
  - Seen with `crictl`; `kubectl` on the node has no kubeconfig. Manifests: see [cluster.md](cluster.md).
- Pulse image `ghcr.io/armsurvivors/kodi-rockchip-deb/pulseaudio:trixie-20261208-1115`, PulseAudio 17.0.
  - `pulseaudio --system --disallow-exit --exit-idle-time=-1 --disable-shm --enable-memfd --realtime --log-target=stderr
    --log-level=debug --log-time=1 --log-meta=1`
  - Mounts `/dev` and **host `/run`** (socket `/run/pulse/native`, owner pulse, mode srwxrwxrwx).
  - `/etc/pulse` from ConfigMap `pulse-config`; `client.conf` and `daemon.conf` had no active lines.
  - Default sample spec s16le 2ch 44100; the sink runs at 48000.
- `system.pa` comes from the ConfigMap, not the repo's:
  ```
  load-module module-alsa-card device_id="CODEC" name="my-usb-soundcard" card_name="alsa_card.my-usb-soundcard" namereg_fail=false tsched=yes fixed_latency_range=no ignore_dB=no deferred_volume=yes use_ucm=yes
  set-card-profile alsa_card.my-usb-soundcard output:analog-stereo
  set-default-sink alsa_output.my-usb-soundcard.analog-stereo
  set-sink-volume alsa_output.my-usb-soundcard.analog-stereo 65536
  set-sink-mute alsa_output.my-usb-soundcard.analog-stereo 0
  load-module module-native-protocol-unix auth-anonymous=1
  load-module module-native-protocol-tcp auth-anonymous=1
  ```
  - No `module-udev-detect`: PA doesn't see the ARC card, so the daemon loads the source itself.
  - No suspend-on-idle, stream-restore or default-device-restore: the sink never suspends, volumes aren't restored.
- Sink `alsa_output.my-usb-soundcard.analog-stereo`: s16le 2ch 48 kHz, 100 % / 0 dB. Idle latency 1.15 s (tsched).
- USB card: **TI PCM2900C** (`08bb:29c0`), `snd-usb-audio`, id `CODEC`, `usb-xhci-hcd.12.auto-1.4`, full speed (12M).
  - `/dev/snd/by-id/usb-BurrBrown_from_Texas_Instruments_USB_AUDIO_CODEC-00`
  - Playback S16_LE only (also S8 / mono altsets), 32/44.1/48 kHz, ADAPTIVE endpoint; mixer `PCM`.
- Also there: a TopSeed eHome IR receiver (`1784:0008`, MCE) used by the irkeymap container.
  `/dev/cec0` and `/dev/cec1` are visible inside the pulse container.

## Leftovers on the reComputer (keep, user)

- `/root/kcap-test/` (source copy), `/run/kodi-cec-arc-pulse/state.json`.
- Host package `python3-pulsectl` (+ libpulse0), installed by the user for the test.
- The host itself had no libpulse and no python venv/ensurepip before that.

## Manual PulseAudio recipe (tested by hand)

`crictl exec <pulse> pactl load-module ...` with the two modules from [spec.md](spec.md#pulseaudio).

- `pactl list short sink-inputs` has no module column: match `Owner Module:` in `pactl list sink-inputs`, or use pulsectl.
