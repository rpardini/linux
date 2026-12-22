#!/bin/bash
export PATH=/usr/bin:/bin  # not /usr/local/bin: the Kodi ffmpeg there has no VA-API
# md5cmp.sh <clip> : first 120 frames, VA-API (rockchip) vs software
export LIBVA_DRIVER_NAME=rockchip LIBVA_DRIVERS_PATH=/usr/lib/aarch64-linux-gnu/dri
f=$1; b=$(basename "$f"); D=/dev/dri/renderD130; t=$(mktemp -d)
pix=$(ffprobe -v error -select_streams v:0 -show_entries stream=pix_fmt -of csv=p=0 "$f" | head -1 | tr -d ,)
case $pix in *10*) o=p010le;; *) o=nv12;; esac
export RK_VAAPI_LOG=$t/rk.log
timeout 50 ffmpeg -nostdin -v error -init_hw_device vaapi=va:$D -hwaccel vaapi -hwaccel_output_format vaapi -i "$f" -map 0:v:0 -frames:v 120 -vf "hwdownload,format=$o" -f framemd5 $t/hw 2>$t/hw.err; r1=$?
unset RK_VAAPI_LOG
timeout 50 ffmpeg -nostdin -v error -i "$f" -map 0:v:0 -frames:v 120 -pix_fmt $o -f framemd5 $t/sw 2>$t/sw.err; r2=$?
awk -F, '!/^#/{print $NF}' $t/hw >$t/h 2>/dev/null; awk -F, '!/^#/{print $NF}' $t/sw >$t/s
echo "$b $(ffprobe -v error -select_streams v:0 -show_entries stream=profile,width,height,r_frame_rate -of csv=p=0 "$f"|head -1) $pix rc=$r1/$r2 frames=$(wc -l <$t/h)/$(wc -l <$t/s) differ=$(paste $t/h $t/s | awk '$1!=$2' | wc -l) mpp_init=$(grep -c 'mpp_init OK' $t/rk.log)"
head -2 $t/hw.err; grep -hE 'deferred refresh|rga:|vgem' $t/rk.log | sort -u | head -3
