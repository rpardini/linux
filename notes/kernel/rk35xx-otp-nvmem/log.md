# K6: log

## 2026-11-06

- K6 in `STATUS.md` was "rk35xx MAC addresses from OTP" on branch `mainline/rk35xx-mac-from-otp`
  - on top of K4 and someone else's nvmem serial#/cpuid series, waiting for that dependency

## 2026-12-04

- K6 repointed to Alexey Charkov's unique-id v5 (the user chose to reuse the ID, not a new K36)
  - the old v7.3 approach is superseded
- blade3c tested; Blade 3 commit message reworded: the RTL8125Bs have their own MACs, unique-id overrides them
- GMACs tested on Meko R58X-Pro and reComputer RK3576; Tested-by draft C written
- parked until an RK3568 test board arrived; then RK3568 tested on the Mixtile Edge 2 and unparked
- the user sent the Tested-by to the v5 cover at 03:18, reworded from draft C
  - offers our RK3588/RK356x DT (+ per-board RTL8125) once v5 lands, unless Charkov wants to carry them
  - before the answer, the view was that our RK3588/RK356x adaptations were maybe not for upstream yet
- Charkov answered at 12:50: we should send the DT patches ourselves, having the hardware

## 2026-12-16

- lore checked: core series still in discussion (David Laight on 3/5), no v6
