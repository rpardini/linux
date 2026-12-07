#!/usr/bin/env bash
# K36 board test on blade3c: make <label> the extlinux default, reboot, then show the booted
# clk-phase-mmc-hs400, the DLL registers (dllregs.sh) and run a write test on the eMMC.
# Usage: k36-boot-test.sh <extlinux-label> [write [N] | short]
#   write N: blade3c-hs400.sh write mmcblk0 (N x 2 GiB at 8 GiB, guarded; DESTRUCTIVE above 8 GiB)
#   short:   one 4 MiB O_DIRECT write at 8 GiB under a timeout (for taps expected to fail)
set -euo pipefail
B="${B:-root@192.168.66.123}"
D="$(cd "$(dirname "$0")" && pwd)"
S() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$B" "$@"; }
L="${1:?label}"; M="${2:-write}"

S "grep -qx 'label $L' /boot/extlinux/extlinux.conf || { echo 'no label $L'; exit 1; }
   sed -i -E 's/^default .*/default $L/' /boot/extlinux/extlinux.conf; grep '^default' /boot/extlinux/extlinux.conf
   sync; systemctl reboot" || true
sleep 30
for _ in $(seq 1 60); do S true 2>/dev/null && break; sleep 5; done
S 'uptime; f=/proc/device-tree/mmc@fe2e0000/clk-phase-mmc-hs400
   if [ -e $f ]; then echo "booted clk-phase-mmc-hs400: $(od -An -tu4 --endian=big $f)"; else echo "booted clk-phase-mmc-hs400: (none)"; fi'
S 'bash -s' < "$D/dllregs.sh"
case "$M" in
write) N="${3:-2}" "$D/blade3c-hs400.sh" write mmcblk0 ;;
short) timeout 400 ssh -o BatchMode=yes "$B" 'dmesg -C
	timeout -k 10 240 dd if=/dev/urandom of=/dev/mmcblk0 bs=4M count=1 seek=2048 oflag=direct conv=fsync; echo "dd rc=$?"
	echo "cqhci recoveries: $(dmesg | grep -ciE "recovery|halt")"; dmesg | grep -iE "mmc|cqhci" | tail -12' || echo "ssh rc=$?" ;;
*) echo "unknown mode $M" >&2; exit 1 ;;
esac
