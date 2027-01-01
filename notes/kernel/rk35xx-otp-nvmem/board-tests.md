# K6: board tests (2026-12-04)

Kernel: Armbian P150d debs (7.4-rc5 + `unique-id`). The board states below are as left on 2026-12-04.

## Summary

| Board | SoC | MAC users tested | Result |
|---|---|---|---|
| blade3c (Mixtile Blade 3) | RK3588 | 2x RTL8125B | OK |
| Meko R58X-Pro | RK3588 | gmac0, gmac1 | OK |
| reComputer RK3576 Dev Kit | RK3576 | gmac0, gmac1 (Charkov's own DT) | OK |
| Mixtile Edge 2 | RK3568 | gmac1 | OK |

- OK = derived address equals U-Boot's, on a normal boot and on a forced `unique-id` boot.
- Not covered: RK3568 gmac0 (`rk3568.dtsi`), build-only. The Edge 2 only uses gmac1.

## blade3c

- U-Boot: mainline v2026.10 (Armbian). OTP id@7 (RK3588 CPU ID) = `41323446560000000000000000170c1e`.
- Userspace sha256 of the hex string: `52:7a:b6:3d:45:db` (index 0), `…:da` (index 1), same as `local-mac-address`.
- Normal boot: `MAC … from local-mac-address`, `unique-id would give … (match)` for both RTL8125B.
  - OTP is ready before r8169 (`NVMEM_ROCKCHIP_OTP=y`, r8169 =m).
- `of_net.force_unique_id=1` (extlinux label `otpforce`): `from unique-id (forced)`, same addresses, links up.
- RTL8125B MAC0_BKP (BAR2 + 0x19e0, read-only peek): `6e:34:31:63:50:5e` / `b6:8a:88:66:12:37`, same after reboot.
- extlinux: default still `sdbcd` (now the new kernel); `otpforce` label added.
  - `preotp` = old kernel in `/boot/bak-preotp-20261204/`; conf backup `extlinux.conf.bak-20261204-preotp`.

## Meko R58X-Pro and reComputer RK3576

- The user swapped the Edge 2 for the reComputer, to give a proper Tested-by on Charkov's own RK3576 patches.
- Meko: 192.168.66.174 (end1/gmac1), .175 (end0/gmac0). U-Boot mainline v2026.10.
  - CPU ID `413238564b00000000000000000b0417`: ethernet0 `0e:04:b6:19:df:47`, ethernet1 `…:46`.
- reComputer: 192.168.66.176 (end0/gmac0), .177 (end1/gmac1). U-Boot mainline v2026.07.
  - CPU ID `4e593634370000000000000000120e20`: ethernet0 `66:48:47:3e:83:52`, ethernet1 `…:53`.
- All 4 GMACs: userspace derivation == U-Boot; normal boot `(match)`; forced boot `from unique-id (forced)`.
  - Same MACs, 1 Gbps link up, gateway reachable (arping on Meko, ping on reComputer).
- The Meko's `ping -I end1` fails with two default routes on one subnet. arping works: routing, not the NIC.
- The debug patch also logs `no MAC … -2` for nodes without a `unique-id` cell (eg. the Meko's wifi@0,0): harmless.
- Installed with [`otp-install.sh`](otp-install.sh) (rc4 → rc5).
- extlinux on both: default `edge` (now rc5), `otpforce` (+`of_net.force_unique_id=1`), `pre-otp`.
  - `pre-otp` = rc4 from `/boot/bak-pre-otp-20261204/`; conf backup `extlinux.conf.bak-20261204-pre-otp`.

## Mixtile Edge 2 (RK3568)

- 192.168.66.14 (end0 = gmac1 `fe010000`, alias ethernet0, the only GbE), .15 (wlan0).
- eMMC; boots `boot.scr` + `armbianEnv.txt` (no extlinux). U-Boot mainline v2026.10 (Armbian).
- Was on 7.3.1 edge. P150d image + dtb debs installed by hand (`otp-install.sh` is extlinux-only).
  - 7.3.1 backup in `/boot/bak-pre-otp-20261204/`; env backup `/boot/armbianEnv.txt.bak-20261204-pre-otp`.
  - Rollback: repoint `/boot/{Image,uInitrd,dtb}` at the backup files.
- CPU ID (otp id@a) `54463756303100000000000000111113` → ethernet0 `ee:76:24:ac:78:a2`, same as `local-mac-address`.
- Normal boot: `from local-mac-address`, `unique-id would give … (match)`.
- Forced (`extraargs=of_net.force_unique_id=1` in armbianEnv, removed again afterwards):
  - `from unique-id (forced)`, same MAC, 1 Gbps link, gateway ping OK.
- OTP and dwmac are both built in; no -EPROBE_DEFER.
- The wifi node (`/mmc@fe000000/wifi@1`) logs the harmless `no MAC … -2`.
