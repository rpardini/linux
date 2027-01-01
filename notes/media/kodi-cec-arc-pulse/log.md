# kodi-cec-arc-pulse: log

## 2026-12-16

- ARC session ends. Kernel done, consolidated into 6 commits on `nyanmisaka-rk-6.1-rkr7.2-fixes` ([RK18](../../kernel/rk-vendor-arc-not-earc/README.md)).
  - backup: `backup/nyanmisaka-rk-6.1-rkr7.2-fixes-pre-consolidate-20261216` = old head `29e11d407bdf4`
  - base of the series then: `746a1a622a0c8`; fork remote `kernel-rpardini-armbian-linux-rockchip-rk3588`
- By hand: CEC handshake with cec-ctl; PulseAudio loopback on the reComputer's k8s pulse pod.
  - `latency_msec=60`: about 57-59 ms end to end over 60 s; one `Overrun!` at start; user heard it ("awesome. works.").
  - The loopback ran at 100 % volume (set-volume failed); unloaded afterwards.
- First `cec-follower` session as audio system: the TV asked for SADs, ARC initiation completed, volume keys arrived.
- Spec written. Test plan started on blade3a.
- Phase 1 (CEC core) written, stdlib only, 37 tests.
  - Struct sizes / ioctls checked against the kernel header: cec_msg 56, cec_log_addrs 92, cec_caps 76, cec_event 80.
- Dry run on the reComputer, 15:51 (user's OK), log `runs/kcap-recomputer-dryrun-20261216-155128.log`.
  - Picked `/dev/cec1` (PA 3.0.0.0), cec0 untouched. Claimed LA4 + LA5.
  - On re-claim only LA4: LA5 was held by blade3a's leftover manual setup. Fix: detect partial claim, retry every 60 s.
- 15:54: blade3a's setup cleared with `cec-ctl -d0 --clear` (user's OK for exactly that command).
- blade3a declared off-limits; all tests on the reComputer.
- **Phase 1 done**, real runs 15:54-15:58 (`runs/kcap-recomputer-real-20261216-155425.log`, `-155845.log`); commit `856ddd7`.
  - TV standby → on: ARC re-initiated, SAM on. 4 SAM broadcasts in 4 min, all on, no ping-pong.
  - 5 s S24_LE captures before and after complete: sync 1, 48 kHz, peak 0.62/0.67 FS.
  - Fixed: the startup power query blocked the tx thread; replies now take ~90 ms in steady state.
- **Phase 2 done**, 16:05-16:08 (`runs/kcap-recomputer-real-20261216-160541.log`); commit `58b767a`.
  - User installed `python3-pulsectl` 24.12.0 on the host. About 54 ms latency; user heard it: "all works".
  - Volume and mute keys followed; unload at TV standby, reload after power-on. Two debug-level underrun lines.
- Phase 3 (Kodi JSON-RPC) written, 54 tests; commit `418eb01`. User scaled Kodi up on rk3588ng (~16:12).
- **Phase 3 board test**, 16:16-16:20 (`runs/kcap-recomputer-real-20261216-161619.log`, standby 1 min).
  - No wake on first connection; no standby while the Fire TV was on screen.
  - Screensaver off: TV switched to Kodi (user confirmed), loopback muted.
  - Directed `STANDBY` after 1 min worked; wake from standby: on in 2 s, confirmed at attempt 4, loopback reloaded muted.
  - Keys to LA4 not tested.
  - 16:22:07 the test timer put the TV into standby again; 16:22:59 the user had the daemon stopped.
- **Phase 4 done**: container image (local arm64 build OK, 340 MB), GHA, compose, READMEs; commit `7273fe7`.
- With the user's OK: kodi-rockchip-deb `main` pushed `8773f81..7273fe7`; GHA run 49832821223 green (trixie, forky).
  - First tag `trixie-20261216-1527` (+ `trixie-latest`), anonymous pull works.
- ~16:35: phase 5 request sent to `kubernetes-clusters-remote` (told: no deploy, no upgrade).
- Peer report: implemented in kohntarkosz-clusters with image `-1527`; 18 tests, 15 pass (3 failures from before).
  - Proposed commit split: mechanism first (disabled), then the rk3588ng vars.
  - The user had the DaemonSet committed: `e7cef08` (switched off), `7b2290f` (on).
- **Real rk3588ng run, 16:48-17:02: no audio after a Fire TV wake.**
  - Log: `dumps/recomputer-rk3588/logs-arc-daemon/cec-arc-pulse-2026-12-16T15-59-47-658Z.log` (image `-1527`, standby 5 min).
  - 16:48:50 screensaver standby worked. HPD bounced about once a minute (16:49:41, 16:50:46), re-claims fine.
  - 16:57:20 the user woke the Fire TV; dmesg 16:57:31 `cec-dw_hdmi_qp: message 44 timed out` (LA4 claim poll).
  - The kernel left PA 3.0.0.0 with no addresses (still so at 17:02): the TV's ARC request went nowhere.
  - The TV's standby mute was also still set (`vol 56 muted (user)`).
- Fix approved and committed: `35f77cf` (claim watchdog, clear mute at TV power-on), 61 tests; image `trixie-20261216-1607`.
- The peer bumped the cluster to `-1607`, committed at the user's request as `1a94e81`; not deployed.
  - The user chose to wait for the fixed image rather than restart the pod.

## 2027-01-01

- Opening of the note checked against kodi-rockchip-deb: phases 1-4 on `main`, newest commit `35f77cf`.
- Note split into a directory; spec compared with the code.
