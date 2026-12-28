# U8: does the boot mode register survive the reset? (R58X-Pro, Edge 2)

For the reply to Massimo ([draft](rockchip-download-key-reply-massimo.txt)). Uses the U-Boot already on the eMMC, no builds.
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
- [ ] **A1**, first reset, width as set by TF-A: `reset`
- [ ] **A2**, first reset, width cleared: `mw.l 0xfd58a004 0xffff0000; md.l 0xfd58a004 1; reset`
- [ ] **A3**, second reset, width untouched: `reset -w` (may hang)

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
- [ ] **B1**, first reset, bit as set by the blob: `reset`
- [ ] **B2**, first reset, bit cleared: `mw.l 0xfdc20104 0x00040000; md.l 0xfdc20104 1; reset`
- [ ] **B3**, real flag, only if the marker survived B2. USB OTG connected to a host:
  `mw.l 0xfdc20104 0x00040000; mw.l 0xfdc20200 0xef08a53c; reset`
  Expect MaskROM: `lsusb` on the host shows `2207:350a`. Power cycle to get out.
- [ ] **B4**, same without clearing the bit, only if the marker was lost in B1:
  `mw.l 0xfdc20200 0xef08a53c; reset`
  Expect a normal boot.

## Results

| Test | SOC_CON1 before reset | Marker after | Reset status after | Notes |
|---|---|---|---|---|
| A1 | | | | |
| A2 | | | | |
| A3 | | | | |
| B1 | | | | |
| B2 | | | | |
| B3 | | n/a | n/a | MaskROM? |
| B4 | | n/a | n/a | MaskROM? |

## Reading them

RK3588:
- A1 lost, A2 survives: the patch does what it says.
- A3 survives: the first reset plus the width is what loses the register, not every reset.
- A2 lost too: the marker register is probably rewritten by an early boot stage; repeat with another one.

RK3568:
- B1 lost, B2 survives, B3 MaskROM: the RK3568 hook is needed with this BL31. Keep it.
- B1 survives: the bit doesn't lose the register. Try the flag without clearing (the B4 command); if that gives MaskROM, drop the hook.
- B1 and B2 lost: repeat with the other marker register; if still lost, run B3 anyway, it decides.
