#!/bin/bash
# kvm-smoke.sh <vcpus> <boots>: boot the kvm-smoke disk again and again (changes thrown away) up to the first login prompt.
D=/opt/linuxdev/runs/online-lookups-vm; n=${1:?} boots=${2:?}
if [ ! -w /dev/kvm ]; then [ -z "$KVM_SG" ] || exit 1; export KVM_SG=1; exec sg kvm -c "$0 $*"; fi
r=$D/kvm-smoke/result.$n; : > "$r"
for ((i = 1; i <= boots; i++)); do
  c=$D/kvm-smoke/console.$n.$i; rm -f "$c"; s=$(date +%s%N)
  qemu-system-aarch64 -M virt,gic-version=3 -accel kvm -cpu host -smp "$n" -m 2G -bios /usr/share/qemu-efi-aarch64/QEMU_EFI.fd \
    -drive if=virtio,format=raw,file=$D/kvm-smoke/disk.img,snapshot=on -netdev user,id=n0 -device virtio-net-pci,netdev=n0,romfile= \
    -display none -monitor none -serial file:/dev/null -device virtio-serial-pci -chardev stdio,id=c0,signal=off,logfile="$c" -device virtconsole,chardev=c0 &
  q=$!; res=TIMEOUT
  for ((t = 0; t < 180; t++)); do grep -qa 'Press Enter to start' "$c" 2>/dev/null && { res=login; break; }; kill -0 $q 2>/dev/null || { res=EXITED; break; }; sleep 0.25; done
  e=$(( ($(date +%s%N) - s) / 1000000 )); [ $res = login ] && sleep 3; kill $q 2>/dev/null; wait $q 2>/dev/null
  echo "vcpus=$n boot=$i $res ${e}ms rcu_stalls=$(grep -ac 'rcu.*stall' "$c")" >> "$r"
done
echo; cat "$r"; echo done >> "$r"
