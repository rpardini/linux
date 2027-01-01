# NIO-12L board state and UFS write recipe
<!-- notes: excerpt of old text -->

Cut out of the old main note. **Read the safety rules in [README.md](README.md) first**: the node is in a production cluster.
Full text: `git show 6eb0c68:notes/media/le-media-kodi-vdec.md` (plan: `...-plan.md`). Current state: [README.md](README.md).

## Board state

### Since 2026-11-16: Armbian k8s node (UFS)

- `root@192.168.66.83` (new host key). Armbian trixie edge, kernel `linux-image-edge-genio` 7.3.4 with 3200–3202, u-boot 2027.01-rc1 (deb in the image; the UFS boot LUNs `sda`/`sdb` keep the earlier lk/fip). cloud-init recipe `arm2027_bare_k8s`, instance id `rk3588ng_2027_nio12l`. The user joined it to their k8s cluster.
- Purpose: real-world testing of the `kodi-gbm-rockchip` container, run as a k8s workload.
- Written 2026-11-15 from LE: `pigz -1 -c img | ssh board 'gunzip -c | dd of=/dev/sdc bs=4M conv=fsync'` (~34 MB/s), then `head -c <size> /dev/sdc | sha256sum` after `drop_caches`.
  - Pitfall: LE's udevil automounts the new `sdc1` rw as soon as the new table appears (`udevil-mount@-dev-sdc1.service`), which changes the superblock and journal and breaks the read-back hash. Unmount it, then `systemctl stop` and `systemctl mask --runtime` that unit, before writing.
  - Pitfall: busybox `dd bs=4M count=1` from an ssh pipe short-reads (64 KB). To patch single chunks, stage them in `/tmp` first.
- Checked 2026-11-16 (read-only; **production cluster: no writes, reboots or risky tests without an OK**):
  - hostname `radxa-nio-12l`, Kubernetes v1.36.6 (kubelet + containerd active), cilium, tailscale; root fs grown to 238 GB (`sdc1`, 18 GB used)
  - `scp.img` now comes from armbian-firmware (same sha256 `995bcf81…`); remoteproc0 `running`. The early-boot load still fails (-2, not in the initrd), which is harmless as before.
  - `video0..4` = jpeg-dec, jpeg-enc, vcodec-enc, vcodec-dec, mdp3 m2m; `media0`, `cec0`, `card0` (GPU), `card1` (mediatek-drm), `renderD128`
  - cloud-init is disabled by a marker file after the first boot (NoCloud seed)
- Gone with the wipe: `/opt/ffmpeg-vdec`, `/root/vdec`, the nerdctl images. The clips are still on the VM.

### Until 2026-11-15: CaptainOS (history)

- `root@192.168.66.83`, CaptainOS (CAPT k8s node image, Debian trixie), Armbian `linux-image-edge-genio` 7.3.4, **build #3** (2026-11-12 15:17 UTC, with 3200/3201/3202).
  - `/boot/extlinux/extlinux.conf` pins the kernel version (`7.3.4-edge-genio`). Fix it after any kernel `dpkg -i` that changes the version, before rebooting.
- Video devices: `video0` jpeg-dec, `video1` jpeg-enc, `video2` vcodec-enc, `video3` vcodec-dec, `video4` mdp3 m2m; `media0`. HDMI-A-1 connected.
- `scp.img` from the linux-firmware clone is at `/usr/lib/firmware/mediatek/mt8195/` (plain file, sha256 `995bcf81…`, `cherry_scp_v2.0.23042-e27728578`).
  - It isn't in the initrd, so the early-boot load fails (-2) and the remoteproc boots on the first decoder open. That's harmless.
- Test dirs: `/root/vdec/{vectors,results}`, FFmpeg at `/opt/ffmpeg-vdec`.
  - Images (nerdctl, default namespace): `vdec/gst-fluster`, `vdec/ffmpeg-run`. The Kodi image is not loaded yet.
  - Containers need `--net=host` (no CNI bridge on the node).
- MT6360 USB-C PMIC: `irq 116 … mt6360_irq` storms and an `irq/116-mt6360-tcpc` thread in D state were seen. Unrelated to video; looks like the board's TCPC.
- containerd, nerdctl (`/usr/local/bin`), crictl and kubelet are present. `/` has 232 GB free. No buildkit and no rsync on the board; use `docker save | ssh nerdctl load` and `tar | ssh`.

