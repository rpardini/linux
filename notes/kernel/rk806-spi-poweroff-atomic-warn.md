# RK806 (SPI) poweroff: "Voluntary context switch within RCU read-side critical section"

Seen 2026-12-04 on K30 (Meko R58X-Pro, Armbian `7.4.0-rc5-edge-rockchip64`) at `poweroff`; very similar on K12 (Blade 3), log lost.
Harmless so far: the WARNING is printed after `reboot: Power down` and the board still powers off fully.

Decision (user, 2026-12-04): **wait for 7.5**. No Armbian backport, no revert.

## Cause

- `128115b520c6 mfd: rk8xx: Register poweroff handler in atomic phase` (Eric Anderson, in 7.4) moved `rk808_power_off()` from `SYS_OFF_MODE_POWER_OFF_PREPARE` to `SYS_OFF_MODE_POWER_OFF`, which fixed RK3288 Veyron (PMIC on I2C, atomic xfer exists).
- `POWER_OFF` runs in `atomic_notifier_call_chain` with IRQs off. The RK806 on RK3588 is on SPI: `regmap_update_bits` → `rk806_spi_bus_read` → `__spi_sync` → `wait_for_completion_timeout` sleeps → WARNING at `kernel/rcu/tree_plugin.h:330`.
- Affects every RK806-on-SPI board (in practice all RK3588).
- The `xhci-hcd.5.auto: Host halt failed, -110` line just before it is unrelated.

## Fix in flight

- linux-next (next-20261127+), Mark Brown's "spi: Implement a atomic transfer as a last resort" merge (`90dd4b568849`): SPI core atomic sync transfers + `324d55c0103c spi: rockchip: Add an atomic transfer function` (Heiko).
- Collabora `rockchip-devel` only (not in next yet): `73d269a8abcf regmap: Support mutex-locked maps during atomic shutdown` (Sebastian). Without it the regmap mutex gives lockdep `Invalid wait context` on the same path.
- Related, linux-next: `0965b97b137f reboot: halt when power off fails` (Breno Leitao).

## Check on 7.5-rc1

- Both SPI patches and the regmap patch in mainline? (`git merge-base --is-ancestor`)
- `poweroff` on K30 or K12: no trace after `reboot: Power down`, board fully off.
- Open: whether `128115b520c6` (has `Fixes:`) reached 7.3.y / older stable, which would hit Armbian `current` too.
