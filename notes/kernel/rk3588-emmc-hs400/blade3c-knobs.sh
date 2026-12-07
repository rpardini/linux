#!/usr/bin/env bash
# Set debug knobs on blade3c's debug edge kernel, rebind the eMMC controller, show the DLL setup, do one
# 4 MiB O_DIRECT write at 8 GiB (never below: U-Boot + restored p1 live in the first ~2.85 GiB).
# Usage: blade3c-knobs.sh [knob=value ...]   (unset knobs go back to defaults: vendor_dll=0, overrides -1, cqhci 0)
set -euo pipefail
B="${B:-root@192.168.66.123}"
declare -A K=([dbg_rk3588_vendor_dll]=0 [dbg_hs400_tx_tap]=-1 [dbg_hs400_cmd_tap]=-1 [dbg_hs400_strbin_tap]=-1
	[dbg_tap_value_sel]=-1 [dbg_dll_cmd_out]=-1 [dbg_ctl_clear_before_doorbell]=0 [dbg_hw_reset_after_recovery]=0)
for kv in "$@"; do K[${kv%%=*}]=${kv#*=}; done
set_cmds=""
for k in "${!K[@]}"; do
	m=sdhci_of_dwcmshc; [[ $k == dbg_ctl_* || $k == dbg_hw_* ]] && m=cqhci
	set_cmds+="echo ${K[$k]} > /sys/module/$m/parameters/$k; "
done
ssh -o BatchMode=yes "$B" "set -e; $set_cmds
	dmesg -C
	echo fe2e0000.mmc > /sys/bus/platform/drivers/sdhci-dwcmshc/unbind; sleep 1
	echo fe2e0000.mmc > /sys/bus/platform/drivers/sdhci-dwcmshc/bind
	for i in \$(seq 1 20); do [ -b /dev/mmcblk0 ] && break; sleep 0.5; done; sleep 1
	grep -H . /sys/module/sdhci_of_dwcmshc/parameters/* /sys/module/cqhci/parameters/* | sed 's|.*/parameters/||' | tr '\n' ' '; echo
	grep -E 'timing|actual' /sys/kernel/debug/mmc0/ios | tr -s '\t' ' ' | tr '\n' ' '; echo
	dmesg | grep 'dbg: clk' | tail -1 | sed 's/.*dbg: //'
	dd if=/dev/urandom of=/dev/mmcblk0 bs=4M count=1 seek=2048 oflag=direct conv=fsync 2>&1 | tail -1
	echo \"errors: \$(dmesg | grep -cE 'I/O error, dev mmcblk0|CQE recovery') recov: \$(dmesg | grep -c 'running CQE recovery') hwreset: \$(dmesg | grep -c 'dbg: hw reset')\""
