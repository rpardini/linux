#!/bin/bash
# Read-only K6 check on a board: otp-mac-check.sh <ip> <rk3588|rk3568|rk3576>
# Prints boot info, the DT MACs U-Boot provided, the MACs expected from the OTP CPU ID
# (Rockchip derivation), and the kernel's of_net DEBUG lines.
set -e
ip=$1 soc=$2
case $soc in
rk3588) off=7 ;;   # otp_id: id@7, 16 bytes
rk3568|rk3576) off=10 ;;  # otp_id: id@a, 16 bytes
*) echo "usage: $0 <ip> <rk3588|rk3568|rk3576>" >&2; exit 1 ;;
esac
ssh -o ConnectTimeout=5 root@"$ip" "bash -s" "$off" <<'EOF'
off=$1
echo "== $(hostname) $(uname -r) | u-boot: $(tr -d '\0' </proc/device-tree/chosen/u-boot,version 2>/dev/null)"
echo "cmdline extras: $(grep -o 'of_net[^ ]*' /proc/cmdline || echo none)"
for a in /proc/device-tree/aliases/ethernet*; do
	n=$(tr -d '\0' <"$a"); d=/proc/device-tree$n
	mac=$( [ -f "$d/local-mac-address" ] && od -An -tx1 "$d/local-mac-address" | tr -s ' ' | sed 's/^ //;s/ /:/g' || echo none)
	echo "$(basename "$a") = $n  dt local-mac-address: $mac  status: $( { tr -d '\0' <"$d/status"; } 2>/dev/null || echo -)"
done
id=$(dd if=/sys/bus/nvmem/devices/rockchip-otp0/nvmem bs=1 skip="$off" count=16 2>/dev/null | od -An -tx1 | tr -d ' \n')
echo "otp cpuid: $id"
python3 -c '
import hashlib,sys
d=hashlib.sha256(sys.argv[1].encode()).digest()
for i in range(2):
    a=bytearray(d[:6]); a[0]=(a[0]&0xfe)|2; a[5]^=i
    print("expected ethernet%d:" % i, ":".join("%02x" % b for b in a))' "$id"
echo "-- dmesg of_net / MAC"
dmesg | grep -E 'of_net: DEBUG|Link is Up' || true
echo "-- links"
ip -br link | grep -vE '^(lo|veth|docker|br-|cni|flannel)'
EOF
