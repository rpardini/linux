# K23: log

## 2026-11-08

- Series written on v7.4-rc1+ (`d164c7d754f0`), 5 commits, module `mtk-cec.c`; not tested on hardware.
  - First design: 1 hardware retry each (arbitration/collision/NAK), as the vendor driver; the core retried too.
  - Dropped from the vendor driver: "start bit error" FSM workaround (TX FSM 0x20→0x08 → reset).
    - Also the busy-wait retry loop in transmit (now resets TX if the FSM is not idle) and passing polls to the core.
  - TX status mapping: DATA_FINISH → OK; LINE_LOW_LONG → ERROR + TX reset.
    - After FAIL_RETRANSMIT: broadcast header/data ACK fail → OK (vendor code: nobody rejected).
    - SRC fail → ARB_LOST; HEADER/DATA fail → ERROR; header/data ACK fail → NACK.
- Commits carried `Assisted-by: Claude Opus 5.5` and no SoB; this tree's checkpatch flags the trailer.
  - User: the kernel takes no `Assisted-by:` any more; dropped later.
- Checks: `make W=1` of the driver dirs and the NIO dtb, on the upstream base and on v7.3 + Armbian genio-7.3.
  - `dt_binding_check` and `CHECK_DTBS=y` clean.
  - Installed on the host: `python3-pip` (apt); `dtschema`, `yamllint`, `b4` 0.16.0 (pip `--user`).
  - Build dir: `/tmp/claude-501/-opt-linuxdev/60a64c1f-a25e-4c3b-87db-599f1ce9650a/scratchpad/kbuild-cec`.
- Armbian: patches 3100–3104 and `CONFIG_CEC_MTK=m` added.

## 2026-11-12

- Board-tested on the NIO-12L against a Blade 3 HDMI-in: see [testing.md](testing.md).
- Module name clash found: `mtk-cec.c` → `mtk_cec`, same as DRM's. Renamed to `mtk-hdmi-cec.c`.
  - Backup `b4/mt8195-cec-backup-pre-rename`.
- Armbian: original commit and rename / SFT / re-export follow-ups squashed into one commit on `extensions`.
  - Message = bullet version of the cover, no internal IDs.
  - Backups `extensions-backup-pre-cec-squash`, `extensions-backup-pre-cec-reword`.
- Submission prep. Learned from RK3588 CEC (Cristian Ciocaltea) and from Hans Verkuil's reviews:
  - BSP author as `Co-developed-by` + SoB; generic patches independent of platform ones; defconfig patch last.
  - RK3588 used the DRM HDMI CEC adapter helpers (CEC inside the HDMI controller); ours is separate: notifier.
  - `cec-compliance -A` from both sides; check retries, signal free time, transmit with HPD low; `C=1`.
  - Cover: how it was found + concrete test results, `[n]` links, no `---` lines (the K4 v6 b4 bug).
- SFT measured: 4 bit periods between own messages, whatever `TX_ARB` BCNT_* is (even 15).
  - Driver now records `bus_free` and delays TX_READY (hrtimer when needed). After: 7 (repeat), 5 (new initiator).
  - Each side measures the other's replies about 1 bit period short (timestamp bias).
- Retries moved to the core (hardware counts 0).
- Final v1 results: `-A` NIO 11/11 and Blade 3 11/11, no warnings; `-r 4` 84/84 (1 cec-follower warning).
- Patch 6 (defconfig) added. Backups `b4/mt8195-cec-backup-pre-sft`, `-pre-msgs`.
- Armbian 3100–3104 re-exported from the final v1 commits; file names kept, defconfig patch not needed.
- b4 gotcha: `b4 prep --edit-cover` feeds the editor the cover without the tracking block and re-adds it.
  - Text that already has `--- b4-submit-tracking ---` duplicates it; b4 then can't load the cover.
    - The error is `ValueError: too many values to unpack`.
  - Fixed by amending the cover commit (backup `b4/mt8195-cec-backup-pre-coverfix`). Only feed cover + To/Cc.
- Debian's sparse 0.6.4 lacks `__typeof_unqual__`, so `C=1` was silently skipped.
  - Built from git.kernel.org/pub/scm/devel/sparse/sparse.git (tip `84ec065`, 2026-10-22) in `/opt/linuxdev/sparse-src`.
  - Installed as `~/.local/bin/sparse` (still says 0.6.4: shallow clone). smatch not installed (not in Debian).
  - `make O=.build W=1 C=2 CHECK=$HOME/.local/bin/sparse CF=-D__CHECK_ENDIAN__ <objs>`
  - Clean: `mtk-hdmi-cec.c`, `mtk_hdmi.c`, `mtk_hdmi_common.c`, `mtk_hdmi_v2.c` (V=1 confirms it ran).

## 2026-11-14

- Armbian PR #11362: approved by Igor. CodeRabbit's 3 findings are valid, fixed in patch 2 (squashed):
  - Deadlock: `disable_irq()` under `adap->lock` waits for an IRQ thread that can be blocked on that lock.
  - Suspend: the core keeps the adapter enabled while the driver has it powered off.
  - Polls: `bus_free` is now updated on every `CEC_RX_BUF_READY`.
  - Backup `b4/mt8195-cec-backup-pre-cr-fixes`; Armbian `3101` and LE `3101` updated.
- Round 2: TX-before-RX order, `remove()` IRQ order, `pm_lock` + `suspended`.
  - Backup `b4/mt8195-cec-backup-pre-cr2`.
- W=1 + sparse clean. TV test planned on LE image #4 (see `notes/media/`).

## 2026-11-15

- Rebased onto v7.4-rc2, clean. Backups `b4/mt8195-cec-backup-pre-rc2-rebase`, `-pre-devm-obj`, `-pre-cover-rc2`.
- Patch 2: `devm_kzalloc(dev, sizeof(*cec), GFP_KERNEL)` → `devm_kzalloc_obj(dev, *cec)`.
- Cover: "The series is based on v7.4-rc2."; not-tested list now "a TV (beyond basic use with Kodi)".
- Checks on the new base: W=1 + sparse, `dt_binding_check` clean; `CHECK_DTBS` only the old jpeg warnings.
  - checkpatch / `b4 prep --check`: only the missing SoB + the MAINTAINERS note. `--auto-to-cc`: nothing new.
