---
id: K37
title: "snps_hdmirx (RK3588 HDMI RX) audio cold start: reset the audio domain"
status: prepared
next: user sends the series; then 20-lore.sh all K37 and regen Armbian 1235 with the lore link
updated: 2026-12-15
---

# K37: snps_hdmirx audio cold start

Found on the Meko R58X-Pro (K30), while fixing NicoD's "no HDMI-In audio" report.

## Resume here

- Ready for the user to send, 2 patches: SoB, cover, `--auto-to-cc`, `b4 prep --check` clean.
  - `b4 send -o` gave 3 signed mails (2026-12-15).
- After the send: `scripts/20-lore.sh all K37`, then regenerate the Armbian 1235 file with the lore link.
- Open: the old row and the branch cover list different recipients; see below.
- Open: not checked on lore whether the user sent it since 2026-12-15 (no sent tag on the branch, 2027-01-01).

## The series

- 1/2 `hdmirx_audio_setup()` sets `AUDIO_ENABLE` but never resets the audio domain; add that reset.
  - `AUDIO_SWRESETREQ` (BIT(9)) to `GLOBAL_SWRESET_REQUEST`, as the vendor driver does right after it.
  - `Fixes: d667a3c4d003`.
- 2/2 moves the audio work to `system_dfl_wq`.
  - The code used `system_unbound_wq`, which gives a deprecated-workqueue warning.
  - The other hdmirx work moved to `system_dfl_wq` in `54eff31301a0e`.

## The bug

- After boot or a replug, the i2s7 RX gets no bit clock until one video STREAMON.
  - The first `arecord` gets EIO; later ones fail in prepare (ASoC -110).
  - "rockchip-i2s-tdm fddf8000.i2s: clear still pending (0x2), no bit clock?"
- Igor Paunovic described it in the v3 testing note
  ([lore](https://lore.kernel.org/r/CAEWPSH7b=KaVhz_Vhyrbj4mM2KANYSEzXPPqNSj1bW0xPLLRGw@mail.gmail.com)).
- Not fixed by this: the same errors when the **source sends no audio** (receiver gives no bit clock then).
  - NicoD's second report; see [K30 hdmirx-audio.md](rk3588-meko-r58x-pro/hdmirx-audio.md).

## Branch

- `b4/hdmirx-audio-cold-start`, base linux-next `next-20261207`, worktree `kernel-hdmirx-audio-cold-start`.
- change-id `20261215-hdmirx-audio-cold-start-1e7198fd5914`.
- Backup: `backup/b4-hdmirx-audio-cold-start-pre-cover-20261215`.
- The cover's `[2]` is Igor's pending DT patch
  ([3/4](https://lore.kernel.org/r/20260721064115.64809-4-royalnet026@gmail.com)), which enables the card.

## Recipients

- Old `STATUS.md` row: To Dmitry Osipenko, Mauro, linux-media; Cc Igor Paunovic, Hans Verkuil, linux-rockchip.
- Branch cover (2027-01-01): To Dmitry Osipenko, Mauro, **Heiko Stuebner**.
  - Cc Igor, Hans (`hverkuil+cisco@kernel.org`), linux-rockchip, linux-media, `kernel@collabora.com`,
    linux-arm-kernel.
  - tested-by facts (`drafts/kernel/hdmirx-audio-tested-by.md`) also say Heiko is in To.

## Armbian

- `rk3588-1235-media-synopsys-hdmirx-reset-audio-on-enable.patch`: pre-send dump (format-patch), no lore link.
- `rk3588-1234-…` is Igor's DT 3/4 + 4/4, not part of K37; see [K30 hdmirx-audio.md](rk3588-meko-r58x-pro/hdmirx-audio.md).

## Testing (Meko, HDMI0 looped back into HDMI-In, 2160p30)

- With the fix: `arecord` right after boot works, with no video ever streamed.
  - 3× replug at 48k, 2× replug at 44.1k and 60 s at 48k all OK; tones exact; no "no bit clock", no wq warning.
- Replug state without a reboot: `v4l2-ctl --clear-edid`, then `--set-edid` (EDID in `/root/edid.hex` on the board).
  - The hdmirx video node number changes across boots (video6 → video4): look up `stream_hdmirx`.
- Root cause was found with `busybox devmem 0xfdee0020 32 0x200`, poked as `AUDIO_ENABLE` went up (3/3 OK).
  - `CED_DYN_CONTROL` (0x76c) bus-errors on read and isn't needed.

## Links

- Tested-by facts for Igor's 3/4 (`drafts/kernel/hdmirx-audio-tested-by.md`), with a short version of this fix.
- The user's Tested-by reply announces this fix
  ([lore](https://lore.kernel.org/r/2fad34e7-5731-434f-aca0-2c7811d9418d@pardini.net)).
  - Dmitry answered "feel free to send fixes"
    ([lore](https://lore.kernel.org/r/798cef54-e6c0-4e79-bfb4-9101fde716af@collabora.com)).

## Log

### 2026-12-15

- Cold-start EIO root-caused and fixed on the Meko; K37 prepared.
- The fix went into Armbian as 1235.
- Tested-by for Igor's 3/4 sent by the user; it says a separate fix will go to linux-media.
- SoB, cover, `--auto-to-cc`, `b4 prep --check` and `b4 send -o` done; backup branch made before the cover.
