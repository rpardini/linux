# Rockchip microSD: always use `cd-gpios` (researched 2026-12-01)

**Rule for every Rockchip board DT we write or review (RK3588/RK3582, RK3576, and likely later SoCs):** a removable `&sdmmc` slot gets `cd-gpios` on the SoC's SDMMC_DET pin. Don't rely on the controller's own card detect (the `sdmmc_det` / `sdmmc0_det` pin function). Shawn Lin (Rockchip, dw_mmc) now asks for this in new-board reviews (K11 v1, 2026-12-01).

## Why

- `dw_mmc-rockchip` turns on runtime PM for every slot (50 ms autosuspend). The `sdmmc` node sits in a power domain: RK3588 `RK3588_PD_SDMMC`, RK3576 `RK3576_PD_SDGMAC`. When the domain powers off, the controller's own detect logic stops, so insertions after boot are missed. A card that's present at boot still works (`.get_cd()` says present at probe).
- With `cd-gpios`, the always-on GPIO block raises the interrupt instead.
- RK3576 has extra problems (all fixed upstream by Shawn's Jan 2026 series):
  - the grf "jtag switching" on the det pin, with a wrong offset and only one GRF handled: 3cdc30c42d4a, 75fb63ae0312
  - the controller loses its power-enable bit, so `vmmc-supply` **must** be a GPIO fixed regulator (SDMMC_PWREN, usually GPIO0_B6), not an always-on rail
  - the internal phases are lost over runtime PM: 6465a8bbb0f6 (Cc stable)
- RK3588 jtag switching is disabled by `grf.c` (SOC_CON6 BIT(14)).

## Two accepted styles

- **Keep the function mux** (Shawn's RK3576 EVB1 / NanoPi R76S: 7226664bf952, a9c1acebfe04): add `cd-gpios`, leave `sdmmc0_det` in pinctrl-0. Used in **K11** (user's choice: matches the reviewer).
- **GPIO mux** (Heiko's ROCK 5 ITX/5C, c7a9549ce46e, Naoki's patch with Heiko's amended message): a board-local `sdmmc_det_pin: sdmmc-det-pin { rockchip,pins = <0 RK_PA4 RK_FUNC_GPIO &pcfg_pull_none>; }` replaces `sdmmc_det` in `pinctrl-0 = <&sdmmc_bus4 &sdmmc_clk &sdmmc_cmd &sdmmc_det_pin>` (+ `pinctrl-names`). The in-tree RK3588 precedent. Used in **K12**.
- Pins: RK3588 GPIO0_A4 (`<&gpio0 RK_PA4 GPIO_ACTIVE_LOW>`), RK3576 GPIO0_A7 (`<&gpio0 RK_PA7 GPIO_ACTIVE_LOW>`). Check the schematic: SDMMC_DET_L, CD switch to GND = active low.
- Pull on the GPIO-muxed pin: in-tree it's split (linux-next 2026-12-01). `pcfg_pull_none`: Radxa ROCK 5A/5B/5C/5 ITX. `pcfg_pull_up`: FriendlyELEC rk3588s-nanopi.dtsi, rk3399-nanopi4, LCKFB Taishan Pi 3M. The base `sdmmc_det` function uses `pcfg_pull_up`. Choose from the schematic: with an external pull-up, `pull_none` (Radxa style) is fine.

## Lore / history

- 2024-09 Kever Yang, "mmc: dw_mmc: rockchip: Keep controller working for card detect" (never merged): <https://lore.kernel.org/all/20240912152538.1.I858c2a0bf83606c8b59ba1ab6944978a398d2ac5@changeid/>. Heiko (power cost), Ulf (use a dedicated GPIO, or `broken-cd` polling), Robin (the CD works, it just can't wake a powered-off controller).
- 2025-05 Andy Yan, Cool Pi 4B / CM5 cd-gpios as Fixes: 98570e8cb8b0, e625e284172d (<https://lore.kernel.org/r/20250524064223.5741-1-andyshrk@163.com>).
- 2025-11 Naoki / Heiko, ROCK 5 ITX/5C switch to GPIO: <https://lore.kernel.org/all/20251111071730.126238-2-naoki@radxa.com/>.
- 2026-01 Shawn Lin, "Fix sd card support for RK3576 platform" v4: <https://lore.kernel.org/all/1768524932-163929-1-git-send-email-shawn.lin@rock-chips.com/>, after Marco Schirrmeister's NanoPi R76S report. "the only way for upstream RK3576 boards to use sd cards is to insert the card before booting": <https://lore.kernel.org/all/a346ba30-43f1-4579-91e7-f10d2ccff039@rock-chips.com/>.
- 2026-12-01 Shawn on K11 v1 2/2: "Please change to use cd-gpios method for hot-plug support." <https://lore.kernel.org/all/8e4cd322-a3f3-40ac-8c4e-3531f0851251@rock-chips.com/>
- Coverage, linux-next 2026-12-01: RK3576 4/13 boards with cd-gpios, RK3588/RK3582 21/39 removable slots. Boards still get applied without it (eg. Vicharak Axon Lite, 7.5), so absence in tree isn't a precedent.
- Lore search kept: `lore/research/shawn-cd-gpios` (Shawn's mails mentioning cd-gpios).

## Our boards

| Topic | Board | State |
|---|---|---|
| K11 | reComputer RK3576 | v2 local: cd-gpios GPIO0_A7, function mux kept; GPIO vmmc already there. Armbian commit added. Hot-plug tested OK 2026-12-04 (remove/insert detected while runtime-suspended) |
| K12 | Mixtile Blade 3 | **Exception (2026-12-03): `broken-cd` only, no cd-gpios.** Socket CD is a separate spring contact: never closes on our two v1.1.1 units, intermittent (wear) on evtest-hash's. Wiring: SDMMC_DET_L GPIO0_A4, external 100K (R298) pull-up, active low (p.24). Explained in the v1 cover |
| K30 | Meko R58X-Pro | v3 local (2026-12-02): cd-gpios GPIO0_A4 + `sdmmc_det_pin` (GPIO mux, pull_up, no schematic), card power GPIO0_D5 as `vmmc-supply`, no UHS. Armbian commit added. Untested (user) |
| K10 | reComputer RK3588 | check before sending |

## RK3538 exception (RK17 Meko R35, 2026-12-11)

- **Don't use `cd-gpios` on RK3538 sdmmc0.**
  - With GPIO2_A6 as GPIO, the controller's own detect says "no card" and D2/D3 (GPIO2_A2/A3) switch to `jtag_cpu` m0.
  - The card still identifies, but every data read fails.
  - `grf.c` has no RK3538 entry to turn that switching off.
- "Keep the function mux" doesn't help either: the Rockchip GPIO driver remuxes the pin as GPIO when cd-gpios sets
  it to input, whatever `pinctrl-0` says. Check `GPIOx_IOMUX_SEL` with devmem, not debugfs `pinmux-pins` (which
  still showed the function group).
- RK3576/RK3588 boards here are fine: grf.c turns off their jtag switching.
- Mainline RK3538 support would need a grf.c entry (PMUIO IOC `grf_jtag_con0/1`, 0xa04/0xa08, bits unknown) before
  cd-gpios.

## Forcing card detect (debug, 2026-12-02)

To use a card in a slot whose CD switch doesn't work, without a reboot (RK3588 GPIO0_A4 = bit 4 of GPIO0 at 0xfd8a0000; Rockchip GPIO v2 registers take a write-mask in the upper 16 bits):

```sh
B=0xfd8a0000
busybox devmem $B 32 0x00100000          # SWPORT_DR_L bit4 = 0
busybox devmem $((B+8)) 32 0x00100010    # SWPORT_DDR_L bit4 = output: pad low, but no IRQ (GPIO IRQs only fire on inputs)
busybox devmem $((B+8)) 32 0x00100000    # back to input (edge IRQ fires)...
busybox devmem $((B+8)) 32 0x00100010    # ...and output-low again before the 200 ms debounced rescan reads the pin
# release: busybox devmem $((B+8)) 32 0x00100000  -> "card removed"
```

`busybox devmem $((B+0x70)) 32` (EXT_PORT) reads the pad level. Alternative: a test dtb with `broken-cd` (polling).

## Checklist for a new Rockchip board DT

1. Is `&sdmmc` removable? Then `cd-gpios` (style per the subarch precedent above).
2. RK3576: `vmmc-supply` must be the GPIO-switched SD regulator (SDMMC_PWREN), not an always-on rail.
3. Test hot-plug after boot, with the controller idle for a while (insert, `dmesg`, remove, reinsert).

## broken-cd together with cd-gpios (2026-12-03, K12)

- `broken-cd` (MMC_CAP_NEEDS_POLL) wins: `mmc_gpiod_request_cd_irq()` requests no IRQ and dw_mmc `get_cd()` returns 1, so the GPIO is never used; detection is 1 s polling. So the Blade 3 dropped cd-gpios and uses `broken-cd` alone (2026-12-03).
