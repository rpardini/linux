# K33: sources and what came from the 6.1 stack

## Sources (remotes, all fetch=n in `remotes.tsv`)

- `kernel-msm8998-mainline` `qcom-msm8998-6.1.y`: the OnePlus 5 stack (Jami Kettunen et al.); forward-port source.
- `kernel-msm8998-mainline` `qcom-msm8998-6.18.y`: Nubia-only, nothing for OnePlus.
- `kernel-sdm660-mainline` `qcom-sdm660-7.2.y`: 7.2-rebased SMMU (TTBR1 skip, mss identity), WLED irq fix,
  DSI reset, Yassine's `pmi8998_fg` + fixes.
- `kernel-somainline` `topic/cpr3hh` (2024-07): CPR3+ (= Konrad's v15 `20240708-topic-cpr3h-v15`),
  qcom-hw CPRh/OSM, msm8998 SAW/cpufreq DT.
- lore `20261019-msm8998-icc-v1-0-c2da3934b6c8@oss.qualcomm.com`: Dmitry's icc-rpm based MSM8998 interconnect
  (8 patches), replaces the 2020 driver.
- 2023 attempt (dead at v6.1.1): `armbian-build/userpatches/` (`oneplus5.wip`, `msm8998.conf`,
  `fastboot_image.sh`, `initramfs_usb_gadget/`, `kernel/msm8998-edge/`, `oneplus5.README.md`).
  - Kernel branch `kernel-rpardini-linux/armbian-next-msm8998-6.1-20231025`.

## Triage of the 6.1 stack

- Already upstream: SMB2 charger (now `qcom_smbx`), RRADC, RMI4 F1A, AW9523 binding, sagit DT, cpufreq-dt
  blocklist, `qcom,freq-domain` binding, mmcc enabled by default.
- Dropped:
  - pm8998 VADC channels (buggy: both REF_GND).
  - a5xx "TTBR1 extravaganza" (sdm660 runs a5xx with the TTBR1 skip only).
  - a540 `MODULE_FIRMWARE` (msm has none upstream; an Armbian initramfs hook adds the firmware).
  - ath10k fake-MSA hack → DT `qcom,no-msa-ready-indicator` on the OP5 wifi node.
  - WIP reserved-mem renames, defconfigs, -O3/A73/initcall tweaks, Nubia/Fxtec/Sony DTs.
- Deferred:
  - SMMU bypass/secure context banks (2–5, LPASS IOMMU = audio).
  - SPMI haptics: upstream `qcom,spmi-haptics.yaml` is now PMIH0108; ours would need renaming.
  - Audio (wcd9335/lpass/TFA9890; was disabled on OP5 in 2023 anyway).
- Ported by hand:
  - gcc critical flags (the MISC part is upstream).
  - Panels → `devm_drm_panel_alloc()` / `drm_of_get_panel_orientation()`.
  - DT dsi labels → `mdss_dsi0*`, pinctrl `-state` names.
  - simple-battery moved out of reserved-memory; fg node `battery@4000`.
  - CPR common code moved onto upstream `drivers/pmdomain/qcom/cpr.c`.
  - qcom-cpufreq-hw: 3-way replay of the upstream 6.10→7.4 delta onto the CPRh version (+ Shikra LUT mask).
  - `devm_pm_opp_attach_genpd` → `devm_pm_domain_attach_list()`.
