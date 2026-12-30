#!/bin/bash
# Test images for armbian/build#12214: one with IMAGE_ONLINE_LOOKUPS=no, one with yes.
cd /opt/linuxdev/armbian-build || exit 1
for v in no yes; do
  PREFER_DOCKER=no ./compile.sh build BOARD=uefi-arm64 BRANCH=cloud RELEASE=trixie BUILD_MINIMAL=no BUILD_DESKTOP=no KERNEL_CONFIGURE=no COMPRESS_OUTPUTIMAGE=img IMAGE_ONLINE_LOOKUPS=$v DONT_BUILD_ARTIFACTS=kernel || exit 1
  d=/opt/linuxdev/runs/online-lookups-vm/$v; mkdir -p "$d"
  f=$(ls -t output/images/Armbian*[Uu]efi-arm64*trixie*.img | head -1); echo "image for $v: $f"; mv -v "$f" "$d/image.img" || exit 1
done
