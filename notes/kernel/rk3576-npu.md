---
id: KA6
title: RK3576 NPU (rocket) in Armbian rockchip64-7.4 (Jiaxing Hu's series)
status: armbian-only
next: "watch rocket v18 upstream; at the 7.5 base drop the pmdomain and Lausen patches"
todo: watch
updated: 2027-01-01
---

# KA6: RK3576 NPU (rocket) in Armbian rockchip64-7.4

Not my series: Jiaxing Hu's rocket + pmdomain series, carried in Armbian `rockchip64-7.4`.

## Resume here

- Armbian carries rocket **v18** since 2026-11-24; the v17 rebase is gone.
- v18 is not in torvalds master (fetched up to 2026-12-24) or linux-next (2026-12-14). Lore not checked for replies.
- At a 7.5 base, `rk3576-npu-pmdomain-applied-ulfh.patch` and the Lausen file should drop: all are in torvalds master.

## Armbian files (`patch/kernel/archive/rockchip64-7.4/`)

- `rk3576-npu-v18-rocket.patch`: the 8 rocket, dt-binding and DTS patches of v18 (was v17 5–12).
  - Added "as posted"; later rewritten against rc6.
- `rk3576-npu-pmdomain-applied-ulfh.patch`: 2 pmdomain patches as Ulf Hansson applied them.
  - 18cf7c17d7eb "manage the RK3576 NPU domain supply", 27d7e7b8210f "settle RK3576 NPUTOP and VOP".
  - Not in v7.4. The third (v17 1/3) was dropped from the file as upstreamed.
- `rk3576-0017-pmdomain-gpu-domain-supply-lausen.patch`: only Leonard Lausen's NanoPi M5 DTS fix is left.
  - ac5f8e47fcb2 upstream, not in v7.4. The pmdomain half (8b2e3ed31c3d) is in v7.4.
- `rk3576-npu-iommu-rockchip-banks.patch`: Jiaxing Hu's "Disable paging on banks that still page before a force reset".
  - Without it an NPU job timeout can leave the NPU unrecoverable until the driver is rebound.
  - Not in torvalds master or linux-next (same dates as above).
- On top, in name order: `rk3588-npu-dvfs-v2.patch` and `rocket-rk356x-01` to `25` (not part of this topic).
  - A replacement of the v18 file must keep them applying.

## Boards with the NPU enabled (RK3576)

- In v18 itself: rock-4d.
- Board patches: armsom-cm5-io, armsom-sige5, anbernic-rg-vita-pro, nanopi-r76s, nanopi-m5.
- Armbian DT files: dshanpi-a1-cm5, h96-max-m9, lubancat-3-v2, recomputer-devkit.
- All depend on the `rk3576.dtsi` nodes from v18.

## v17 review points, as answered in v18 (from the patches)

- Daniel Drake (2026-11-18), by v17 patch:
  - 8, clock/reset counts: done, `devm_clk_bulk_get_all()` / `devm_reset_control_array_get_exclusive()`.
  - 9, count cores in rocket_drv.c: done. The new register comes from Mesa's `registers.xml`.
  - 10, `REG_PC_VERSION`: not taken, the RK3568 reads 0 from it. The version now comes from match data.
  - 10, core 0 may not exist: the version is taken when the first core probes.
  - 10, READ_ONCE: none in v18; open whether the point still applies.
  - 11, why 594 MHz: explained in the commit message.
    - The 786 MHz boot rate at 750 mV is outside the vendor OPP table (up to 600 MHz at 725 mV) and gives wrong results.
  - 12, unused `npu-supply`: kept, the binding requires it (said in the commit message).
- Tags in the v18 file:
  - completion tail: R-b Igor Paunovic and Heiko, T-b Sidong Yang (RK3588, ROCK 5B+)
  - NPU binding: R-b Krzysztof Kozlowski; IOMMU binding: A-b Conor Dooley

## Branch

- `armbian-tree/rk3576-npu-v17-v7.4-rc4`: v7.4-rc4 + Lausen GPU domain supply + rocket v17 5–12 rebased.
  - Historic: Armbian no longer uses an export of it.
- Worktree name: `kernel-rk3576-npu`. It was not checked out on 2027-01-01.

## Log

### 2026-11-23

- Rocket v17 5–12 rebased onto v7.4-rc4 for Armbian 7.4.
  - v17 1–4 landed in v7.4-rc4 through drm-misc-fixes: clocks by name, job_lock, synchronize_irq before reset,
    suspend after reset.
  - Exported with `git format-patch --stdout --zero-commit -k --no-signature 86b3048d51f8..HEAD` (base: rc4 + Lausen dump).
  - Fetched with `b4 am -l -S -s -P 5-12` (trailers up to 2026-11-23).
  - Other rocket fixes in 7.4 that conflicted with v17:
    - 5c4aeafcac8c: `core->iommu_group` instead of `iommu_group_get()`
    - 97e48904cbdb: core index from the DT position
    - the drm_mm UAF fix (`rocket_iommu_domain` renamed to `rocket_vm`); sched array, devres and allocation fixes
  - Conflicts (`[rpardini: ...]` notes in the commits): 5/12 `rocket_job_next_locked()` uses `core->iommu_group`;
    8/12 `rocket_probe()` keeps `rocket_core_hw_index()` and adds `soc`; 9/12 context only.
- Plan for v18 then: if it applies on the 7.4 base, replace the rebased file with a plain dump
  (`30-armbian-b4.sh ext`) and drop what is upstream.
- Lausen 1/2 was in linux-next (Ulf's pmdomain tree, 2026-11-13), 2/2 not yet.
- v17 review state:
  - Daniel Drake also asked on patch 4 to move history text below `---`.
  - Heiko: R-b on 3. Sidong Yang: Tested-by on 2–5 and 8–10 (RK3588).
  - pmdomain v17: Tested-by Vladimir Bely (R76S) and Sidong (RK3588); no maintainer reply yet.
    Ulf dropped v15/v16 on 2026-11-13 and asked for a rebase, which v17 was.

### 2026-11-24

- Armbian moved to rocket v18, pmdomain as applied by Ulf, plus the IOMMU bank fix
  ("rockchip64-7.4: RK3576 NPU: rocket v18, pmdomain as applied, iommu bank fix").

### 2027-01-01

- Note rechecked against the v18 files in `armbian-build`, and upstream state in the local `kernel/` refs.
