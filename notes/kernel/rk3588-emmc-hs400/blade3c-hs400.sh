#!/usr/bin/env bash
# blade3c eMMC HS400 retest (K12, Shawn Lin's v1 3/4 review). Runs here, drives the board over ssh.
# Phases:  pre | mkdtb | verify | read | write <dev>   (write is destructive: whole-device pattern test)
set -euo pipefail
B="${B:-root@192.168.66.123}"
S() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$B" "$@"; }
SDHCI=/sys/devices/platform/fe2e0000.mmc

case "${1:-}" in
pre) # state before touching anything: must boot from NVMe, eMMC unused
	S 'set -x; uname -a; cat /proc/cmdline; findmnt -no SOURCE /; findmnt -no SOURCE /boot || true
	lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS,MODEL; ls '"$SDHCI"'/mmc_host/
	h=$(ls '"$SDHCI"'/mmc_host/); cat /sys/kernel/debug/$h/ios
	for f in name manfid oemid date fwrev cid; do echo "$f=$(cat /sys/class/mmc_host/$h/$h:0001/$f 2>/dev/null)"; done
	cat /boot/extlinux/extlinux.conf; command -v fdtput fio mmc python3 || true
	dmesg | grep -iE "mmc|sdhci" | tail -20' ;;
mkdtb) # /boot/dtb-hs400test/<dtb>: default label's fdt with hs200 -> hs400 + ES; new label hs400 = default
	S 'set -eux; C=/boot/extlinux/extlinux.conf; cp -a $C $C.bak-20261207-pre-hs400
	python3 -I - "$C" <<"EOF"
import re, sys, shutil, os, subprocess
p = sys.argv[1]; s = open(p).read()
dflt = re.search(r"^\s*default\s+(\S+)", s, re.M | re.I).group(1)
blocks = re.split(r"(?m)^(?=\s*label\s)", s)
blk = next(b for b in blocks if re.match(r"\s*label\s+" + re.escape(dflt) + r"\s*$", b.splitlines()[0], re.I))
fdt = re.search(r"^\s*(?:fdt|devicetree)\s+(\S+)", blk, re.M | re.I).group(1)
src = fdt if fdt.startswith("/boot") else "/boot" + fdt
os.makedirs("/boot/dtb-hs400test", exist_ok=True)
dst = "/boot/dtb-hs400test/" + os.path.basename(src).replace(".dtb", "-hs400.dtb")
shutil.copy(src, dst)
n = "/mmc@fe2e0000"
subprocess.run(["fdtput", "-d", dst, n, "mmc-hs200-1_8v"], check=False)
for prop in ("mmc-hs400-1_8v", "mmc-hs400-enhanced-strobe"):
    subprocess.run(["fdtput", dst, n, prop], check=True)
nb = blk.replace(blk.splitlines()[0], blk.splitlines()[0].replace(dflt, "hs400"), 1).replace(fdt, dst if fdt.startswith("/boot") else dst[len("/boot"):])
s = re.sub(r"(?mi)^(\s*default\s+)\S+", r"\g<1>hs400", s, count=1)
s = s.rstrip("\n") + "\n\n" + nb.rstrip("\n") + "\n"
open(p, "w").write(s)
print("default was", dflt, "; fdt", src, "->", dst)
EOF
	cat $C; fdtget -p /boot/dtb-hs400test/*.dtb /mmc@fe2e0000' ;;
verify) # after reboot: timing must say HS400 enhanced strobe
	S 'h=$(ls '"$SDHCI"'/mmc_host/); cat /proc/cmdline; cat /sys/kernel/debug/$h/ios
	dmesg | grep -iE "mmc|sdhci|dwcmshc" | tail -30' ;;
read) # 3x direct read of the first 4 GiB, hashes must match; throughput from dd
	S 'set -e; h=$(ls '"$SDHCI"'/mmc_host/); d=/dev/$(ls /sys/class/mmc_host/$h/$h:0001/block/)
	for i in 1 2 3; do dd if=$d bs=4M count=1024 iflag=direct status=none | sha256sum; done
	dd if=$d of=/dev/null bs=4M count=1024 iflag=direct 2>&1 | tail -1
	dmesg | grep -iE "mmc.*(error|timeout|crc)" | tail || true' ;;
write) # DESTRUCTIVE: N passes of a random 2 GiB pattern at 8 GiB into the given eMMC, read back + cmp.
	# Blade 3 has no SPI NOR: the bootloader (idbloader @ sector 64, u-boot.itb @ 16384) is on this eMMC.
	# Never write below 8 GiB (restored p1 ends at ~2.85 GiB); the first 3 GiB are hashed before/after and must not change.
	[[ "${2:-}" =~ ^mmcblk[0-9]+$ ]] || { echo "usage: $0 write mmcblkN" >&2; exit 1; }
	S 'set -e; d=/dev/'"$2"'; h=$(ls '"$SDHCI"'/mmc_host/)
	[ -e /sys/class/mmc_host/$h/$h:0001/block/'"$2"' ] || { echo "'"$2"' is not the sdhci eMMC"; exit 1; }
	! grep -q "^$d" /proc/mounts || { echo "$d mounted"; exit 1; }
	boot0=$(dd if=$d bs=4M count=768 iflag=direct status=none | sha256sum)
	echo "loader area magic @ sector 64: $(dd if=$d bs=512 skip=64 count=1 status=none | head -c 4 | od -An -c)"
	head -c 2G /dev/urandom > /root/hs400.pat; want=$(sha256sum < /root/hs400.pat)
	for i in $(seq 1 '"${N:-2}"'); do
		dd if=/root/hs400.pat of=$d bs=4M seek=2048 oflag=direct conv=fsync status=none
		got=$(dd if=$d bs=4M skip=2048 count=512 iflag=direct status=none | sha256sum)
		[ "$got" = "$want" ] && echo "pass $i OK" || { echo "pass $i MISMATCH"; break; }
	done
	dd if=/root/hs400.pat of=$d bs=4M seek=2048 oflag=direct conv=fsync 2>&1 | tail -1
	rm -f /root/hs400.pat
	[ "$(dd if=$d bs=4M count=768 iflag=direct status=none | sha256sum)" = "$boot0" ] && echo "first 3 GiB unchanged" || echo "FIRST 3 GiB CHANGED"
	dmesg | grep -iE "mmc.*(error|timeout|crc)" | tail || true' ;;
*) sed -n '2,3p' "$0"; exit 1 ;;
esac
