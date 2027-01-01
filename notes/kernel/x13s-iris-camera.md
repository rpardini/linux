---
id: K19
title: "X13s: camera rotation; iris Gen1 firmware and firmware reload on hang"
status: needs port
next: port the rotation and Gen1 patches; answer Tobias Hahn's report with the reload patch
branch: none
updated: 2027-01-01
---

# K19: X13s camera rotation and iris fixes

## Resume here

- No branch on plain upstream: it exists only on [KA4](armbian-tree-sc8280xp-7.3-x13s.md).
  - The camera rotation patch applies. The iris patches conflict in `iris_platform_vpu3x.c`.
  - The picks are in the commented-out `#K19` row of `topics.tsv`.
- Armbian: `sc8280xp-edge/030{1,3}-*`.
  - v7.3.6 and later need the `0017-0` iris autodetect backport: [session notes, section 8](x13s-7.3-session-2026-11-04.md).
- The firmware reload patch has review follow-ups: [iris recovery TODO](x13s-iris-recovery-todo-2026-11-05.md).

## Links

- [Session notes](x13s-7.3-session-2026-11-04.md), [X13s on uefi-arm64-dt](../x13s-uefi-arm64-dt-summary.md)
- Former branch: `mainline/x13s-iris-camera`

## Log

### 2027-01-01

- Checked against torvalds/master a79543c10b202 (2026-12-24) and lore: only the firmware reload patch applies
  - rotation: trivial conflict with `06eadf56c0e0b` (media orientation definitions); Gen1: `iris_platform_vpu3x.c`
  - Tobias Hahn reported what looks like our hang (2026-11-10): https://lore.kernel.org/r/179429427186.1835985.16996823740690159470@mailbox.org
  - Xilin Wu works on HFI Gen2 for sc8280xp: https://lore.kernel.org/r/20260915-sc8280xp-hfi-gen2-v2-1-c52075bc284a@radxa.com
