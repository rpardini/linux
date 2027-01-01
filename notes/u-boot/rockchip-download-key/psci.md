<!-- notes: old text, kept as is -->
# U8: why not just reset through PSCI? (2026-12-30)

Side research for [U8](README.md), from code, disassembly and the RK3588 TRM only. Nothing new was run on a board, no code changed.

## Short answer

- A PSCI reset is the same CRU reset (`0xfdb9` to `CRU_GLB_SRST_FST`), issued by BL31. What matters is what BL31 does right before it.
- RK3576's BL31 has code for the download flag, RK3588's doesn't. **PSCI alone doesn't keep the flag on RK3588.**
- **Keep the U8 hook.** It works before any `do_reset()`, whichever sysreset driver is bound. Hook + PSCI together: not tested.

## BL31 per SoC

Mainline = TF-A integration 1776a4e (2026-12-29). Vendor = blobs in `armbian-rkbin/rk35`, disassembled.

| SoC | BL31 at init | BL31 on PSCI reset | PSCI enough? |
|---|---|---|---|
| RK3576 | mainline: width `0xffff`, reset output on | flag set: copy to OS_REG0, reset output off, clear holds | yes (tested, vendor v1.24) |
| RK3568 vendor | sets reset hold bit | always clears it (v1.24, v1.32, v1.44, v1.45) | should be, not tested |
| RK3568 mainline | never sets it | plain CRU reset | should be, and so is a CRU reset; not tested |
| RK3588 vendor | same as mainline (v1.42, v1.51) | PLLs to slow mode, CRU reset (v1.51) | no |
| RK3588 mainline | width `0xffff`, reset output on, `tsadc_shut_m0` mux | same | no |

- RK3576 vendor blobs: flag check present in v1.12, v1.20, v1.24; not in v1.04.
- RK3588 vendor blobs: all of v1.22, v1.32, v1.42, v1.48, v1.51 write `0xffffffff` to `0xfd58a004`; no other direct reference to it found.
- Jonas's 2024 RFC already said it: PSCI "currently works on RK356x bl31 blobs but not on the RK3588 bl31 blobs"
  (https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se).

RK3588 TRM: `PMU1GRF_SOC_CON1.reset_width` = "chip output reset width, equals to reset_width*256", reset value 0. GPIO0_A1 is muxed to
TSADC_SHUT by default. No RK3568/RK3576 TRM here.

## `SYSRESET_PSCI` in upstream U-Boot (af98660d596)

- Set in defconfigs: RK3576 7 of 7, RK3568 4 of 31, RK3588 3 of 32 (generic, roc-pc-rk3588s, rock-5c). RK3528: `imply ... if SPL_ATF`.
- Not usable in SPL (before BL31), so no help for hang-to-BROM there.
- It would change every reset, not only the download one.

## Vendor U-Boot v5

- `rk3588_defconfig` **does** use `SYSRESET_PSCI`, and the driver is named `a_psci_sysreset` to come before the CRU one. next-dev's `rk3588_defconfig` doesn't set it.
- `rbrom` = flag + `do_reset()`, so through PSCI. No reset width handling found in its RK3588 code.
- No evidence seen that `rbrom` works on RK3588 there. If it does, the RK806 reset mode below is the likelier reason, not PSCI.

## RK806 reset mode (RST_FUN, SYS_CFG3 bits 7:6): new suspect

What RK806 does when its reset pin is pulled:

- 0: restart the PMU, regulators briefly interrupted
- 1: reset its registers, stay ACTIVE
- 2: as 1, and pull RESETB low for 5 ms

Who sets it:

- Vendor RK3588 RK806 DTs (6.1): `pmic-reset-func = <1>`; v5 U-Boot applies it.
- Mainline U-Boot rk8xx driver: `rockchip,reset-mode`, else **2**. Mainline Linux: the same property, else untouched.
- Jaguar and Tiger want 0 on purpose (companion MCU).
- Our R58X-Pro: no `PMIC_RK8XX` in the defconfig, no property in the DT, so silicon default (value unknown, no datasheet).

Theory, **not proven**: with width `0xffff` the pulse makes RK806 restart, so the R58X-Pro loses power for a moment.

- For: the marker came back near-random in A1/A3, as after a power cut, not 0 (the TRM reset value); ~0.3 s longer.
- If so, "comes back as NPOR" in the message of patch 1/8 may be incomplete: the PMIC may cut power as well.
- And mode 1 might keep the flag without the hook, with a CRU reset, too.

## Test that would settle it (not planned: user, 2026-12-30)

R58X-Pro from RAM, without the hook, `PMIC_RK8XX` + SPI on, `rockchip,reset-mode` 0/1/2, each with CRU and PSCI reset; marker test as in
[reset tests](reset-tests.md). Only the mode matters = theory confirmed.

## Possible follow-ups, separate from U8

- TF-A: RK3588 `rockchip_soc_soft_reset()` handling the download flag like RK3576.
- U-Boot: `imply SYSRESET_PSCI` for RK3568/RK3588, like RK3528.
