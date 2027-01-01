<!-- notes: old text, kept as is -->
# U8: does the boot mode register survive the reset? (R58X-Pro, Edge 2)

For the reply to Massimo (draft (`drafts/u-boot/rockchip-download-key/reply-massimo.txt`)). Uses the U-Boot already on the eMMC, no builds.
Idea: write a marker to a spare OS_REG next to the boot mode register, reset, see if it's still there.

Rules:
- Log the whole UART session of each board.
- Stop autoboot after every reset; don't boot Linux between a reset and its read.
- Every test starts from a fresh boot: BL31 sets `SOC_CON1` again each time.
- If a reset hangs: note it, power cycle, go on. A power cycle always loses the marker, so it's no result.
- Only touch the addresses listed here.

## Both boards, once

- [ ] `version`: write it down
- [ ] `dm tree`: sysreset should be `rockchip_sysreset` only. If `psci-sysreset` is there, stop: `reset` then takes another path.

## A. R58X-Pro (RK3588, mainline TF-A)

| Register | Address |
|---|---|
| `PMU1GRF_SOC_CON1` (reset_width) | `0xfd58a004` |
| `PMU0_GRF_OS_REG9` (marker) | `0xfd588084` |
| `CRU_GLBRST_ST` (reset status) | `0xfd7c0c04` |

Before each test:

```
md.l 0xfd58a004 1            # expect 0000ffff
md.l 0xfd588084 1            # expect 0, or the marker of the test before
mw.l 0xfd588084 0xcafe00NN   # NN = test number: a1, a2, a3
md.l 0xfd588084 1            # must read back
```

After each reset:

```
md.l 0xfd588084 1; md.l 0xfd7c0c04 1
```

- [ ] First time only: if `0xfd588084` is not 0, something uses it. Use `0xfd588088` or `0xfd58808c` instead.
- [x] **A1**, first reset, width as set by TF-A: `reset`
- [x] **A2**, first reset, width cleared: `mw.l 0xfd58a004 0xffff0000; md.l 0xfd58a004 1; reset`
- [x] **A3**, second reset, width untouched: `reset -w` (may hang)
- [x] **A4**, first reset, width 1: `mw.l 0xfd58a004 0xffff0001; md.l 0xfd58a004 1; reset`

## B. Mixtile Edge 2 (RK3568, vendor BL31)

| Register | Address |
|---|---|
| `PMU_GRF_SOC_CON1` ("reset hold", bit 2) | `0xfdc20104` |
| `PMU_GRF_OS_REG11` (marker) | `0xfdc2022c` |
| `CRU_GLB_RST_ST` (reset status) | `0xfdd200e0` |
| Boot mode register (B3 only) | `0xfdc20200` |

Before each test:

```
md.l 0xfdc20104 1            # expect bit 2 set: 00000004
md.l 0xfdc2022c 1            # expect 0, or the marker of the test before
mw.l 0xfdc2022c 0xcafe00NN   # NN = test number: b1, b2
md.l 0xfdc2022c 1            # must read back
```

After each reset:

```
md.l 0xfdc2022c 1; md.l 0xfdd200e0 1
```

- [ ] First time only: if `0xfdc2022c` is not 0, use `0xfdc20228` instead.
- [ ] Bit 2 not set at the prompt? Write it down: this BL31 (v1.44 in Armbian) differs from the ones we disassembled (v1.24, v1.45). Set it by hand for B1: `mw.l 0xfdc20104 0x00040004`
- [x] **B1**, first reset, bit as set by the blob: `reset`
- [x] **B2**, first reset, bit cleared: `mw.l 0xfdc20104 0x00040000; md.l 0xfdc20104 1; reset`
- [x] **B3**, real flag, only if the marker survived B2. USB OTG connected to a host:
  `mw.l 0xfdc20104 0x00040000; mw.l 0xfdc20200 0xef08a53c; reset`
  Expect MaskROM: `lsusb` on the host shows `2207:350a`. Power cycle to get out.
- [x] **B4**, real flag without clearing the bit, always run it:
  `mw.l 0xfdc20200 0xef08a53c; reset`
  Expect a normal boot if B1 lost the marker, MaskROM if it survived.
- [x] **B5**, U-Boot's own `BOOT_UMS` value, bit cleared:
  `mw.l 0xfdc20104 0x00040000; mw.l 0xfdc20200 0x5242c30c; reset`. `ums` starts by itself if the register survived.
- [x] **B6**, same value, bit left alone: `mw.l 0xfdc20200 0x5242c30c; reset`

## Results

| Test | SOC_CON1 before reset | Marker after | Reset status after | Notes |
|---|---|---|---|---|
| A1 | `0000ffff` | lost (`924de1d7`) | `00000000` | NUL bytes on the UART; 438 ms from `resetting` to `ch0` |
| A2 | `00000000` | survived | `00000001` | no NULs; 127 ms |
| A3 | `0000ffff` | lost (`d24de1d7`) | `00000000` | NULs; 439 ms; no hang |
| A4 | `00000001` | survived | `00000001` | no NULs; 129 ms |
| B1 | `00000004` | survived | `00000000` | run twice, the second without OTG back-power |
| B2 | `00000000` | survived | `00000001` | |
| B3 | `00000000` | n/a | n/a | MaskROM (`2207:350a`) |
| B4 | `00000004` | n/a | n/a | normal boot, no MaskROM |
| B5 | `00000000` | n/a | n/a | `ums` started: boot mode register kept |
| B6 | `00000004` | n/a | n/a | normal boot: boot mode register lost |

### RK3588 conclusions (2026-12-29, R58X-Pro)

- Setup: U-Boot v2027.01-rc5 (`P6eab`) from the eMMC, mainline BL31 v2.13.0, only `rockchip_sysreset` bound. Power cut before each test.
- Log: [`rk3588/meko-r58x-uart-logs-reset-tests-a1-a4-20261229.txt`](../rk3588/meko-r58x-uart-logs-reset-tests-a1-a4-20261229.txt)
- Width `0xffff`: the global reset (first or second) ends up like a power-on reset: marker lost, reset status 0, NULs on the UART, ~0.3 s longer.
- Width 0 or 1: plain warm reset, marker kept, status bit 0 (first global reset).
- So the length matters, not just non-zero. Only 0, 1 and `0xffff` tested; threshold unknown.
- Likely mechanism, not proven: TF-A `system_reset_init()` enables the first/tsadc/wdt reset output and muxes `tsadc_shut_m0`; the pulse
  goes out on that pin and comes back as NPOR. TF-A's RK3576 code says so for its os_reg0 ("will be reset by NPOR. So disable
  tsadc_shut_m0") and turns the output off for a BootROM request; the RK3588 `rockchip_soc_soft_reset()` doesn't. May depend on the board.
- `0xfd588084` is not 0 after power-on: near-random, a few bits differ per boot. Nothing writes it (A2, A4), so it's a valid marker.
- `reset -w` is no way around clearing the width.
- v2: the comment in patch 1/6 is wrong, the reset doesn't "clear the boot mode register", it becomes a full reset.

### RK3568 conclusions (2026-12-29, Edge 2)

- Setup: Armbian U-Boot v2026.10 (`Pf870`, without U8) from the eMMC, vendor BL31 v1.44, DDR blob v1.21. `reset` = `rockchip_sysreset`
  (`rk8xx_sysreset` is bound too, power off only).
- Log: [`rk3568/edge2-uart-logs-reset-tests-b1-b6-20261229.txt`](../rk3568/edge2-uart-logs-reset-tests-b1-b6-20261229.txt)
- The vendor BL31 sets the reset hold bit. The download flag works only with the bit cleared (B3 vs B4): **the RK3568 hook is needed, keep it**.
- OS_REG11 (marker) survives either way, so it says nothing about the boot mode register (OS_REG0).
- Reset status is 0 with the bit set, 1 with it cleared.
- With the bit set, OS_REG0 is lost before U-Boot reads it (B5 vs B6), not kept and ignored. Most likely the reset clears it; an early
  blob clearing it when the reset status is 0 isn't excluded.
- B5: the x13s saw no USB device while `ums` ran with the hub port off (MaskROM did show up that way in B3). Not investigated.
- Different from RK3588: here it's a warm reset in both cases (marker kept, same timing).
- Trap: the OTG port back-powers the board. Switch the hub port off (USB data still works) and check that the old marker is gone after a power cut.

## C. reComputer RK3576 Dev Kit (vendor BL31): no change needed (2026-12-29)

- U-Boot v2026.07 (`P2e46`, without U8), vendor BL31 v1.24, DDR blob v1.12. `psci-sysreset` is bound first, so `reset` goes through BL31.
- `mw.l 0x26024040 0xef08a53c; reset` → **MaskROM** (`2207:350e`).
- Log: [`rk3576/recomputer-uart-log-download-flag-20261229.txt`](../rk3576/recomputer-uart-log-download-flag-20261229.txt)
- Mainline TF-A has code for it too (`rockchip_soc_soft_reset_check_rstout()`), not tested. All upstream RK3576 defconfigs enable `SYSRESET_PSCI`.
- Not tested: the CRU reset (`rockchip_sysreset`) on RK3576.

## Reading them

RK3588:
- A1 lost, A2 survives: the patch does what it says.
- A3 survives: the first reset plus the width is what loses the register, not every reset.
- A2 lost too: the marker register is probably rewritten by an early boot stage; repeat with another one.

RK3568:
- B1 lost, B2 survives, B3 MaskROM: the RK3568 hook is needed with this BL31. Keep it.
- B1 survives: the bit doesn't lose the register. If B4 gives MaskROM too, drop the hook.
- B1 and B2 lost: repeat with the other marker register; if still lost, run B3 anyway, it decides.
