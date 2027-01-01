---
id: KA6
title: RK3576 NPU (rocket) in Armbian rockchip64-7.4 (Jiaxing Hu's series)
status: armbian-only
next: "recheck this note against armbian-build: it has v18-named NPU patches now, the note describes v17"
updated: 2026-11-23
---

# KA6: RK3576 NPU (rocket) in Armbian rockchip64-7.4

Not my series: Jiaxing Hu's rocket + pmdomain series, carried in Armbian `rockchip64-7.4`.

## Resume here

- The state below is from 2026-11-23, on rocket v17 and pmdomain v17.
- Open (seen at conversion, 2027-01-01, not analyzed): `rockchip64-7.4` has neither `v17` file listed below.
  - It has `rk3576-npu-v18-rocket.patch` and `rk3576-npu-pmdomain-applied-ulfh.patch`.

## Branch

- `armbian-tree/rk3576-npu-v17-v7.4-rc4`: v7.4-rc4 + Lausen GPU domain supply + rocket v17 5–12 rebased.
- Worktree name: `kernel-rk3576-npu`. It was not checked out at conversion (2027-01-01).

## Armbian files on 2026-11-23 (`patch/kernel/archive/rockchip64-7.4/`)

- `rk3576-0017-pmdomain-gpu-domain-supply-lausen.patch`: b4 dump of Leonard Lausen's 2 patches.
  - 1/2 is in linux-next (Ulf's pmdomain tree, 2026-11-13), so it should be in 7.5.
  - 2/2 (NanoPi M5 DTS) wasn't in linux-next yet.
- `rk3576-npu-v17-pmdomain.patch`: b4 dump of pmdomain v17 1–3. Still applied on rc4; not merged.
- `rk3576-npu-v17-rocket-rebased-fixed.patch`: rocket v17 5–12, rebased onto v7.4-rc4.
  - Exported from the KA6 worktree; the base is rc4 + the Lausen dump:
    `git format-patch --stdout --zero-commit -k --no-signature 86b3048d51f8..HEAD`
  - Fetched with `b4 am -l -S -s -P 5-12` (picks up the trailers up to 2026-11-23).
- Board NPU enables (armsom-cm5-io, dshanpi-a1-cm5, nanopi-r76s) depend on the rk3576.dtsi nodes from rocket 11/12.

## What landed in v7.4-rc4

- Rocket v17 1–4, through drm-misc-fixes:
  - clocks by name, job_lock, synchronize_irq before reset, suspend after reset
- Other rocket fixes in 7.4 that conflicted with v17:
  - 5c4aeafcac8c: `core->iommu_group` instead of `iommu_group_get()`.
  - 97e48904cbdb: core index from the DT position.
  - The drm_mm UAF fix, which renamed `rocket_iommu_domain` to `rocket_vm`.
  - The sched array, devres and allocation fixes.

## Conflict resolutions (each has an `[rpardini: ...]` note in the commit)

- 5/12: the new `rocket_job_next_locked()` uses `core->iommu_group`.
- 8/12: `rocket_probe()` keeps upstream's `rocket_core_hw_index()`, and adds `soc` and its NULL check.
- 9/12: rocket_drv.h, context only.
- 6, 7, 10, 11, 12 apply unchanged. GET_PARAM (10/12) is kept as is.

## Open review on v17 (re-check against v18)

- Daniel Drake (2026-11-18), by patch:
  - 4: history text belongs below `---`.
  - 8: drop the clock/reset counts; use `devm_clk_bulk_get_all()` / `devm_reset_control_array_get_exclusive()`.
  - 9: count the cores in rocket_drv.c; move the register definition into Mesa's XML.
  - 10: `REG_PC_VERSION` instead of a new enum (a uAPI change is possible); core 0 may not exist; READ_ONCE.
  - 11: why 594 MHz?
  - 12: nothing uses `npu-supply`.
- Heiko: R-b on 3.
- Sidong Yang: Tested-by on 2–5 and 8–10 (RK3588).
- pmdomain v17:
  - Tested-by from Vladimir Bely (R76S) and Sidong (RK3588).
  - No maintainer reply yet. Ulf dropped v15/v16 on 2026-11-13 and asked for a rebase, which v17 is.

## When v18 comes

- If v18 applies on the 7.4 base, replace the rebased file with a plain b4 dump (`30-armbian-b4.sh ext`).
- Drop whatever is upstream by then.

## Log

## 2026-11-23

- Rocket v17 5–12 rebased onto v7.4-rc4 for Armbian 7.4.
