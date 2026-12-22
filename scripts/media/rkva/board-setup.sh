#!/bin/bash
# R58X-Pro (vendor 6.1): panthor overlay + KDE Wayland + Chrome/Chromium + rockchip-vaapi stack
set -euxo pipefail
export DEBIAN_FRONTEND=noninteractive
cd /root/rkva-pkgs
cp -an /boot/armbianEnv.txt /boot/armbianEnv.txt.pre-panthor
grep -q '^overlays=' /boot/armbianEnv.txt || echo 'overlays=rockchip-rk3588-panthor-gpu' >> /boot/armbianEnv.txt
apt-get install -y kde-plasma-desktop plasma-workspace sddm kde-config-sddm konsole pipewire-audio wireplumber \
  libgl1-mesa-dri mesa-vulkan-drivers mesa-utils libegl-mesa0 vainfo mpv ffmpeg chromium curl jq psmisc
curl -fLo chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_arm64.deb
apt-get install -y ./chrome.deb
apt-get install -y ./librockchip-mpp1_*.deb ./librga2_*.deb ./rockchip-vaapi_*.deb
mkdir -p /etc/sddm.conf.d
printf '[Autologin]\nUser=rpardini\nSession=plasma\n[General]\nDisplayServer=wayland\n' > /etc/sddm.conf.d/10-test-autologin.conf
systemctl enable sddm
ls /usr/share/wayland-sessions /usr/share/xsessions || true
systemctl get-default
tail -3 /boot/armbianEnv.txt
dpkg -l | grep -E 'chrom|rockchip|librga|libva|mesa' | awk '{print $1,$2,$3}'
echo SETUP-DONE
