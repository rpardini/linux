#!/bin/bash
# K6: install the Armbian P150d edge kernel (rc5 + unique-id) on an extlinux board, keep rc4 as rollback.
# otp-install.sh <ip>   (no reboot)
set -e
ip=$1
D=/opt/linuxdev/armbian-build/output/debs
img=$(ls $D/linux-image-edge-rockchip64_23.11.0-trunk_arm64__7.4-rc5-Sfe6f-D7c7d-P150d-*.deb)
dtb=$(ls $D/linux-dtb-edge-rockchip64_23.11.0-trunk_arm64__7.4-rc5-Sfe6f-D7c7d-P150d-*.deb)
[ "$(echo "$img" | wc -l)" = 1 ] && [ "$(echo "$dtb" | wc -l)" = 1 ] || { echo "deb match not unique" >&2; exit 1; }
ssh root@"$ip" 'mkdir -p /root/k6-debs && rm -f /root/k6-debs/*.deb'
scp -q "$img" "$dtb" root@"$ip":/root/k6-debs/
ssh root@"$ip" 'bash -s' <<'EOF'
set -e
old=7.4.0-rc4-edge-rockchip64 new=7.4.0-rc5-edge-rockchip64 B=/boot/bak-pre-otp-20261204
X=/boot/extlinux/extlinux.conf
grep -q "label pre-otp" $X && { echo "already done?" >&2; exit 1; }
mkdir -p $B
cp -a /boot/vmlinuz-$old /boot/initrd.img-$old /boot/dtb-$old $B/
cp -a $X $X.bak-20261204-pre-otp
dpkg -i /root/k6-debs/linux-image-edge-*.deb /root/k6-debs/linux-dtb-edge-*.deb 2>&1 | tail -2
python3 - "$X" "$old" "$new" "$B" <<'PY'
import sys,re
p,old,new,B=sys.argv[1:]
s=open(p).read()
blocks=re.split(r'\n(?=label )', s)
out=[]; edge=None
for b in blocks:
    if b.startswith('label edge\n'):
        edge_old=b
        b=b.replace(old,new)
        edge=b
    out.append(b)
s='\n'.join(out).rstrip('\n')+'\n'
force=edge.rstrip('\n').replace('label edge','label otpforce',1)
force=re.sub(r'(\n\s*append [^\n]*)', r'\1 of_net.force_unique_id=1', force)
force=re.sub(r'(\n\s*menu label )[^\n]*', r'\1K6 rc5 + of_net.force_unique_id=1', force)
pre=edge_old.rstrip('\n').replace('label edge','label pre-otp',1)
pre=pre.replace('/boot/vmlinuz-'+old, B+'/vmlinuz-'+old).replace('/boot/initrd.img-'+old, B+'/initrd.img-'+old).replace('/boot/dtb-'+old+'/', B+'/dtb-'+old+'/')
pre=re.sub(r'(\n\s*menu label )[^\n]*', r'\1rc4 edge before K6 (backup)', pre)
s+='\n'+force+'\n\n'+pre+'\n'
open(p,'w').write(s)
PY
echo "--- extlinux (edge/otpforce/pre-otp)"
sed -n '/^default/p;/^label edge/,/^$/p;/^label otpforce/,/^$/p;/^label pre-otp/,$p' $X
miss=0; for f in $(sed -n '/^label \(edge\|otpforce\|pre-otp\)/,/^$/p' $X | grep -oE '/boot/[^ ]+' | sort -u); do [ -e "$f" ] || { echo "MISSING $f"; miss=1; }; done
[ $miss = 0 ] && echo "paths OK"
f=$(sed -n '/^label edge/,/^$/p' $X | awk '$1=="fdt"{print $2}')
echo "unique-id refs in edge fdt: $(grep -c unique-id "$f")"
strings /boot/vmlinuz-$new | grep -c force_unique_id
EOF
