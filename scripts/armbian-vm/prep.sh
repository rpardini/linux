#!/bin/bash
# prep.sh <run> <yes|no> <keep|none|369>: a disk for one run, from the image; the wizard as published, removed, or the PR package.
set -euo pipefail
D=/opt/linuxdev/runs/online-lookups-vm; run=${1:?} img=${2:?} wiz=${3:?}
mkdir -p "$D/$run"; cp --sparse=always "$D/$img/image.img" "$D/$run/disk.img"; truncate -s 8G "$D/$run/disk.img"
loop=$(sudo -n losetup -fP --show "$D/$run/disk.img"); m=$(mktemp -d)
trap 'sudo -n umount -R "$m" 2>/dev/null || true; sudo -n losetup -d "$loop"; rmdir "$m"' EXIT
sudo -n udevadm settle; root=${loop}p2; [ "$(sudo -n blkid -p -s TYPE -o value "$root")" = ext4 ]; sudo -n mount "$root" "$m"
# the cloud kernel has no ttyAMA0 driver: console on hvc0, boot messages shown
sudo -n sed -i -E '/^\s*linux/{s/console=tty1/console=tty1 console=hvc0 systemd.debug_shell=hvc1'"${CMDLINE:+ $CMDLINE}"'/;s/ quiet| splash| loglevel=3//g}' "$m/boot/grub/grub.cfg"
# the images come from a branch with an older armbian-install, without the --api the wizard needs
sudo -n install -m755 "$D/armbian-install.upstream" "$m/usr/bin/armbian-install"
case "$wiz" in
  none) sudo -n chroot "$m" dpkg -r armbian-firstrun-gui ;;
  369) sudo -n cp "$D"/deb369/armbian-firstrun-gui/trixie/arm64/*.deb "$m/root/w.deb"; sudo -n chroot "$m" dpkg -i /root/w.deb; sudo -n rm "$m/root/w.deb" ;;
esac
echo "== $run: image=$img wizard=$(sudo -n chroot "$m" dpkg-query -W -f '${Status} ${Version}' armbian-firstrun-gui 2>/dev/null || echo none)"
echo "-- /etc/default/armbian-online-lookups:"; sudo -n cat "$m/etc/default/armbian-online-lookups" 2>/dev/null || echo "(no file)"
echo "-- /root/.not_logged_in_yet:"; sudo -n cat "$m/root/.not_logged_in_yet"
echo "-- cloud-init: $(sudo -n chroot "$m" dpkg-query -W -f '${Status}' cloud-init 2>/dev/null || echo no)"
