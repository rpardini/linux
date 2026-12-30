#!/bin/bash
# vm.sh <run>: boot the run's disk. Serial console (hvc0) = this terminal, also in console.log. All traffic in net.pcap.
# KVM needs kvm-arm.vgic_v3_group1_trap=1 on the host kernel (nested, Apple Silicon). ACCEL=tcg to emulate. Quit: poweroff in the guest. Monitor: mon.sock (not on the console: a shared line loses keys).
D=/opt/linuxdev/runs/online-lookups-vm/${1:?}; cd "$D" || exit 1
if [ ! -w /dev/kvm ]; then [ -z "$KVM_SG" ] || exit 1; export KVM_SG=1; exec sg kvm -c "$0 $1"; fi
acc=(-M virt,gic-version=3 -accel kvm -cpu host); [ "$ACCEL" = tcg ] && acc=(-M virt -accel tcg,thread=multi -cpu max,pauth-impdef=on)
gui=(); [ -n "$GUI" ] && gui=(-device virtio-gpu-pci,xres=1280,yres=800 -device virtio-keyboard-pci -device virtio-tablet-pci)
exec qemu-system-aarch64 -name "$1" "${acc[@]}" "${gui[@]}" -smp 4 -m 2G \
  -bios /usr/share/qemu-efi-aarch64/QEMU_EFI.fd \
  -drive if=virtio,format=raw,file=disk.img -device virtio-rng-pci \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0,romfile= -object filter-dump,id=f0,netdev=n0,file=net.pcap \
  -display none -serial file:uart.log \
  -device virtio-serial-pci -chardev stdio,id=c0,signal=off,logfile=console.log -device virtconsole,chardev=c0 -chardev socket,id=c1,path=dbg.sock,server=on,wait=off,logfile=dbg.log -device virtconsole,chardev=c1 -monitor unix:mon.sock,server,nowait
