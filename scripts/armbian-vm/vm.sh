#!/bin/bash
# vm.sh <run>: boot the run's disk. Serial console (hvc0) = this terminal, also in console.log. All traffic in net.pcap.
# Emulated: nested KVM stalls guest CPUs on this host (7.4 kernel, see notes). ACCEL=kvm to try again. Quit: poweroff, or Ctrl-A x.
D=/opt/linuxdev/runs/online-lookups-vm/${1:?}; cd "$D" || exit 1
acc=(-M virt -accel tcg,thread=multi -cpu max,pauth-impdef=on); [ "$ACCEL" = kvm ] && acc=(-M virt,gic-version=host -accel kvm -cpu host)
exec qemu-system-aarch64 -name "$1" "${acc[@]}" -smp 4 -m 2G \
  -bios /usr/share/qemu-efi-aarch64/QEMU_EFI.fd \
  -drive if=virtio,format=raw,file=disk.img -device virtio-rng-pci \
  -netdev user,id=n0 -device virtio-net-pci,netdev=n0,romfile= -object filter-dump,id=f0,netdev=n0,file=net.pcap \
  -display none -serial file:uart.log \
  -device virtio-serial-pci -chardev stdio,id=c0,mux=on,signal=off,logfile=console.log -device virtconsole,chardev=c0 -mon chardev=c0
