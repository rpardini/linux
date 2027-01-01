<!-- notes: excerpt of old text -->
# K34: sources, hardware findings, layouts, overlay sketch, software

Cut out of the old K34 note: everything from "Sources" to the end.
Full text: `git show da5651b:notes/kernel/rk3588-mixtile-blade3-pcie-ep.md`.
As written then: check [README.md](README.md) for what is true now (the kernel config list is long since applied).

## Sources

- Breakout schematic: <https://downloads.mixtile.com/blade3/file/BLADE3_U2_Breakout_Board_Schematic_V110.pdf> (1 page, 2022-10-13, passive).
- Blade 3 schematic v1.2.0: <https://downloads.mixtile.com/blade3/file/Schematic_Blade_3_v1.2.0.pdf>. Page 12 = RK3588 PCIe3 PHY, page 18 = Au5426 clock buffer + U.2 (SFF-8639) connector.
- Mixtile docs (moved from mixtile.com/docs, which is 410, to docs.mixtile.com): U.2 pinout <https://docs.mixtile.com/blade-3/hardware-usage/u2/>, accessories <https://docs.mixtile.com/blade-3/accessories/> (BB-BLADE3 breakout, SFFC-BLADE3 15 cm SFF-8643 cable: "connect one board's Port A to another board's Port B"). Breakout pin sheet (not read): <https://www.mixtile.com/app/uploads/2022/09/BLADE3_BREAKOUT_BOARD_PIN_INFO_0614.xlsx>.
- Breakout pin sheet `BLADE3_BREAKOUT_BOARD_PIN_INFO_0614.xlsx` (read 2026-11-29): names the PORT0 SFF-8643 "Connector DM" and PORT1 "Connector RC" (so it **agrees with the SoC**; only the docs U.2 page is backwards). No A/B labels. It's an older pinout than schematic V110 (refclk on SFF A1/A2 instead of A7/A8; PORT1_RESET on U.2 P10 instead of E4) and has no DET pins: trust V110 + Blade 3 v1.2.0. PERST# wiring doesn't matter for the link anyway (the Rockchip EP ignores it).
- Mixtile documents **no** EP software for Blade 3. Their Cluster Box uses a separate node image (BSP kernel) where Blade 3 enumerates as "Network controller: Mixtile Limited Blade 3" with a `pci0` netdev (MIOP driver on the MT7620A controller). Not useful for mainline. The Crowd Supply "cluster topology" update returned 403. Vendor DTs (Mixtile 5.10, Armbian rk-6.1) only use x4 aggregation RC.
- Upstream precedent: `rk3588-rock-5b-pcie-ep.dtso` + `rk3588-rock-5b-pcie-srns.dtso` (Niklas Cassel); `7d1163fc08936` disables `mmu600_pcie` in EP mode.

## Hardware findings

- **Only PCIe3 controller 0 (`pcie3x4`, 4L "DM") does EP** (schematic p12 note: "Only PCIE3.0 Controller 0 support RC and EP, Other controller only support RC Mode"). In x2+x2 (`data-lanes = <1 1 2 2>`): lanes 0/1 (PHY PORT0) → `pcie3x4`, lanes 2/3 (PORT1) → `pcie3x2` (RC only).
- **Mixtile's U.2 pin table is backwards**: it labels PORT0 (lanes 0/1) "RC" and PORT1 "DM". Their own resistor options agree with the SoC instead ("EP CLOCK" input and "NC When EP" output are both on SLOT0 = PORT0).
- Breakout: **J2 = PORT0** (lanes 0/1, PORT0 refclk on A7/A8, PORT0_RESET on B1/B2, `lan01_DET` C1); **J3 = PORT1** (lanes 2/3, PORT1 refclk on C7/C8, PORT1_RESET B2/B3, `lan23_DET` C1). Same TX/RX pin positions on both; the cable crosses TX/RX ("从：…收发对接时在线中作交叉", i.e. slave: TX/RX cross inside the cable), so any port can mate with any port electrically. Which one is silkscreened Port A/B: unknown.
- U.2 (page 18) PCIe sideband: E5 `PCIE30X4_PERSTn_M1_L` = **GPIO4_B6** (breakout PORT0_RESET → J2), E4 `PCIE30X4_CLKREQn_M1_L` = **GPIO4_B4** (Mixtile repurposes it as PORT1_RESET → J3), P1 `PCIE30X4_WAKEN_M1_L` (GPIO4_B5, not on the breakout), E25 `DualPort_EN#` (GPIO3_B7, 10K pull-up, Cluster Box/baseboard). P3 PWRDIS / P4 IfDet carry the breakout's lan01/lan23_DET (cable-present, low = mated). GPIO4_B4 is unused in the K12 DT.
- Clocks: Au5426 (U13) fed by its own 100 MHz XO (Y5, CLKin_SEL straps = crystal). Outputs: A0 → `PCIE30_REFCLK*_SLOT0` (U.2 E7/E8 → J2), A1 → `_SLOT1` (E1/E2 → J3), B0 → SoC PORT1 refclk, B1 → SoC PORT0 refclk. Rail `vcc3v3_pcie_refclk` (GPIO1_B2, `PCIE30_PWREN_H`). Taking the refclk from the cable would mean fitting R8067/R8068 (CLKin0 = SLOT0) and R8040, and removing R8050/R8051. Not planned: use **SRNS** (`rockchip,rx-common-refclk-mode = <0 0 0 0>`, each board on its own clock), as the Rock 5B EP overlays do.
- TX pairs have 220 nF caps on the Blade 3, RX none (the peer's TX caps cover it).
- Both boards drive their slot refclk outputs. If the cable joins J2 A7/A8 to J3 C7/C8, two HCSL drivers face each other (33R series, 49.9R termination). Probably harmless and ignored under SRNS; check the cable with a meter.

## Layouts

1. **One link**: board X J2 (`pcie3x4_ep`, x2) ↔ board Y J3 (`pcie3x2` RC, x2).
2. **Ring, two cables** (Mixtile's chain with two boards): also Y J2 ↔ X J3. Both boards load the same overlay, each is EP on one link and RC on the other.
- J2↔J2 (EP ↔ `pcie3x4` RC x2) also works electrically, but isn't useful.

## Overlay sketch (same file on both boards)

```dts
/dts-v1/;
/plugin/;
#include <dt-bindings/gpio/gpio.h>
#include <dt-bindings/pinctrl/rockchip.h>

&pcie30phy {
	data-lanes = <1 1 2 2>;				/* J2 = lanes 0/1, J3 = lanes 2/3 */
	rockchip,rx-common-refclk-mode = <0 0 0 0>;	/* SRNS */
};

&pcie3x4 { status = "disabled"; };

&pcie3x4_ep {						/* J2: endpoint */
	num-lanes = <2>;
	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
	status = "okay";
};

&pcie3x2 {						/* J3: root complex */
	pinctrl-names = "default";
	pinctrl-0 = <&pcie30x2_perst>;			/* new pinctrl node: GPIO4_B4 as GPIO */
	reset-gpios = <&gpio4 RK_PB4 GPIO_ACTIVE_HIGH>;
	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
	status = "okay";
};

&mmu600_pcie { status = "disabled"; };
```

- The EP side leaves GPIO4_B6 as an input (the peer's PERST#); the upstream Rockchip EP driver doesn't read PERST#.
- Armbian: overlay dir `patch/kernel/archive/rockchip64-7.4/overlay/`, board `OVERLAY_PREFIX_BOARD="mixtile-blade3"`.
- The overlay takes the U.2 x4 away from NVMe on U.2 and from Cluster Box mode.

## Software

- EP configfs controller: `a40000000.pcie-ep`.
- **Link test:** EP `pci-epf-test` (vendor 0x1d87, device 0x3588); RC `pci_endpoint_test` plus kselftest `tools/testing/selftests/pci_endpoint` (replaces `pcitest`).
- **Networking:** `pci-epf-vntb` on the EP + `ntb_hw_epf` on the RC, `ntb_transport` + `ntb_netdev` on both (`Documentation/PCI/endpoint/pci-vntb-howto.rst`). vNTB fixes (link state from both sides, bus lifetime, MSI-X) landed in v7.4-rc1, so they're in Armbian edge 7.4. `pci-epf-ntb` (already `=m` in Armbian) needs two EPCs on one SoC, so it doesn't apply here.
- **Optional:** `nvmet` PCI EPF (`CONFIG_NVME_TARGET_PCI_EPF`, `drivers/nvme/target/pci-epf.c`): the EP exports a block device as an NVMe controller. Tested upstream on the Rock 5B.
- **Boot order:** the Rockchip EP ignores PERST#. The RC driver has `suppress_bind_attrs` (no unbind/bind) and no link-up rescan, so start the EP function first, then `echo 1 > /sys/bus/pci/rescan` on the RC (LTSSM keeps retrying detect). If that fails, reboot the RC.
- Gen3 over 2 breakouts + 15 cm cable under SRNS might not train; fallback `max-link-speed = <2>`.
- Armbian 7.4 carries `rk3568-pcie-dw-rockchip-system-suspend-v9-*` (same driver); EP path untested with them.

## Armbian kernel config

Already in `linux-rockchip64-{current,edge}.config`: `PCIE_ROCKCHIP_DW_EP=y`, `PCI_ENDPOINT=y`, `PCI_ENDPOINT_CONFIGFS=y`, `PCI_EPF_NTB=m`, `DW_EDMA=m`, `NVME_TARGET=m`. To add, all modules:

```
CONFIG_PCI_EPF_TEST=m
CONFIG_PCI_ENDPOINT_TEST=m
CONFIG_NTB=m
CONFIG_PCI_EPF_VNTB=m
CONFIG_NTB_EPF=m
CONFIG_NTB_TRANSPORT=m
CONFIG_NTB_NETDEV=m
CONFIG_NTB_TOOL=m              # optional
CONFIG_NTB_PERF=m              # optional
CONFIG_NVME_TARGET_PCI_EPF=m   # optional
```
