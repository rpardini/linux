# K6: rk35xx MAC addresses from OTP (on Alexey Charkov's unique-id series)

## Resume here

- **2026-12-04 12:50: Alexey answered:** "I believe it would be better if you send them directly, given that you have the hardware for tests, while I don't :)" (<https://lore.kernel.org/all/CAKTNdwELt+WfahUyM9sc6CsAdynvC+wfVWciS877e=d5HQcGaQ@mail.gmail.com/>). So the RK3588/RK356x DT patches are ours to send once v5 (or v6) lands. Same thread: David Laight objects to the derivation (SHA-256 overkill, locally administered bit doesn't help uniqueness); Alexey keeps U-Boot's derivation so the addresses match. If that changes, the derived MACs change too, our DT doesn't. b4 branch not made yet (to ask the user when).
- **2026-12-04: RK3568 tested on the Mixtile Edge 2** (see "RK3568 bench"); Draft C updated with it. All boards done. Not covered: RK3568 gmac0 (rk3568.dtsi; the Edge 2 only uses gmac1).
- **2026-12-04 03:18: the user sent the Tested-by** (Draft C, reworded) to the v5 cover: https://lore.kernel.org/all/7fcf8e87-fe69-469a-a116-2eede651f843@pardini.net/. It offers our RK3588/RK356x DT patches (+ per-board RTL8125) once v5 lands, unless Alexey wants to carry them. Next: watch for Alexey's answer and v6 / merge; then turn this into a b4 branch (DT patches only) and drop the DEBUG patch from Armbian.
- 2026-12-04: worktree `kernel-rk35xx-otp-nvmem`, branch `mainline/rk35xx-otp-nvmem` (plain branch, not b4), base `v7.4-rc5`; backup `mainline/rk35xx-otp-nvmem-bak-20261204` (before the Blade 3 message reword).
- Checks: defconfig `of_net.o` W=1 clean; CHECK_DTBS clean (Blade 3, ROCK 5B, ROCK 5A, R5S, Quartz64-A, Sige5); dt-check-style: no new findings.
- Armbian `extensions`: 3 commits (rk35xx-6600 Charkov v5 dump + rk35xx-6601 RK3588/RK356x; Blade 3 dt; rk35xx-6602 DEBUG, to drop later). The user picked the 66xx range. Kernel build P150d OK (469/469; ours show up in the needs_rebase table, cosmetic).
- Board-tested on blade3c (see "Test results"). Tested-by draft for 3/5 in [`tested-by-pending.md`](tested-by-pending.md): the user reviews and sends.
- 2026-12-04 later: GMACs tested on Meko R58X-Pro (RK3588) + reComputer RK3576 (see "GMAC bench"); Draft C is the one to send.
- Next: the user sends the Tested-by; later, after v5 lands, decide whether to send RK3588/RK356x DT (b4 branch) and drop the DEBUG patch from Armbian.

## RK3568 bench (2026-12-04): Mixtile Edge 2

- 192.168.66.14 (end0 = gmac1 `fe010000`, alias ethernet0, the only GbE) / .15 (wlan0). eMMC, boots `boot.scr` + `armbianEnv.txt` (no extlinux), U-Boot mainline v2026.10 (Armbian).
- Was on 7.3.1 edge. Installed the P150d image + dtb debs by hand (`otp-install.sh` is extlinux-only). 7.3.1 backup in `/boot/bak-pre-otp-20261204/`, env backup `/boot/armbianEnv.txt.bak-20261204-pre-otp`. Rollback: repoint `/boot/{Image,uInitrd,dtb}` at the backup files.
- CPU ID (otp id@a) `54463756303100000000000000111113` → ethernet0 `ee:76:24:ac:78:a2`, same as U-Boot's `local-mac-address`.
- Normal boot: `from local-mac-address`, `unique-id would give … (match)`. Forced (`extraargs=of_net.force_unique_id=1` in armbianEnv, removed again afterwards): `from unique-id (forced)`, same MAC, 1 Gbps link, gateway ping OK. OTP and dwmac are both built in; no -EPROBE_DEFER.
- The wifi node (`/mmc@fe000000/wifi@1`) logs the harmless `no MAC … -2`.

## GMAC bench (2026-12-04): Meko R58X-Pro (RK3588) + reComputer RK3576 Dev Kit

- The user swapped the Edge2 (RK3568) for the reComputer RK3576, to give a proper Tested-by on Alexey's own RK3576 patches. RK356x stays build-only.
- Same Armbian P150d debs, installed with scratchpad `otp-install.sh` (rc4 → rc5). extlinux on both: `edge` now rc5, `otpforce` (+`of_net.force_unique_id=1`), `pre-otp` = rc4 from `/boot/bak-pre-otp-20261204/` (conf backup `extlinux.conf.bak-20261204-pre-otp`). Default is back to `edge`.
- Meko 192.168.66.174 (end1/gmac1) / .175 (end0/gmac0), U-Boot mainline v2026.10, CPU ID `413238564b00000000000000000b0417`: ethernet0 `0e:04:b6:19:df:47`, ethernet1 `…:46`.
- reComputer 192.168.66.176 (end0/gmac0) / .177 (end1/gmac1), U-Boot mainline v2026.07, CPU ID `4e593634370000000000000000120e20`: ethernet0 `66:48:47:3e:83:52`, ethernet1 `…:53`.
- Both boards, all 4 GMACs: userspace derivation == U-Boot; normal boot `(match)`; forced boot `from unique-id (forced)`, same MACs, 1 Gbps link up, gateway reachable (arping on Meko, ping on reComputer).
- The Meko's `ping -I end1` fails with two default routes on one subnet. arping on end1 works, so it's routing, not the NIC.
- The debug patch also logs `no MAC … -2` for nodes without a unique-id cell (e.g. the Meko's wifi@0,0): harmless.
- Tested-by Draft C (cover letter, # RK3576 reComputer) in [`tested-by-pending.md`](tested-by-pending.md).

## Test results (blade3c, 2026-12-04)

- U-Boot: mainline v2026.10 (Armbian). OTP id@7 (RK3588 CPU ID) = `41323446560000000000000000170c1e`.
- The userspace sha256 of the hex string gives `52:7a:b6:3d:45:db` (index 0) / `…:da` (index 1), the same as U-Boot's `local-mac-address`.
- Normal boot: `MAC … from local-mac-address`, `unique-id would give … (match)` for both RTL8125B. OTP ready before r8169 (`NVMEM_ROCKCHIP_OTP=y`, r8169 =m).
- `of_net.force_unique_id=1` (extlinux label `otpforce`): `from unique-id (forced)`, same addresses, links up.
- RTL8125B MAC0_BKP (BAR2 + 0x19e0, read-only peek): `6e:34:31:63:50:5e` / `b6:8a:88:66:12:37`, same after reboot: the NICs carry their own LAA addresses. r8169 asks the DT first, so unique-id overrides them, as U-Boot does. The Blade 3 commit message was reworded to say so.
- blade3c extlinux: default still `sdbcd` (now the new kernel); `otpforce` label; `preotp` = old kernel in `/boot/bak-preotp-20261204/` (backup `extlinux.conf.bak-20261204-preotp`).

## Upstream series (dependency)

- Alexey Charkov, "net: Derive stable MAC addresses from a unique device ID" v5, 2026-11-25:
  `20261125-rk3576-otp-cpuid-mac-v5-0-b3125c9a5fc8@flipper.net` (base-commit 3dd8c790a7b7, not in our remotes; applies cleanly on v7.4-rc5).
  - 1/5 fixed-cell binding: `rockchip,cpuid`; 2/5 ethernet-controller: `unique-id` NVMEM cell; 3/5 of_net: derive (R-b Andrew Lunn); 4/5 RK3576 OTP → fixed layout; 5/5 RK3576 GMAC refs.
  - Derivation = U-Boot `rockchip_setup_macaddr()`: sha256 of the lowercase-hex CPU ID, octet 0 `&0xfe |0x02`, `addr[5] ^= alias index`.
  - Last resort in `of_get_mac_address()`: after `mac-address`, `local-mac-address`, `address`, nvmem `mac-address`.
  - Only nodes with an `ethernetN` alias get an address.

## Branch layout

1. Charkov v5 (5 patches, `b4 am`)
2. K12 Blade 3 (4 patches cherry-picked from `b4/rk3588-mixtile-blade3`, without the cover; K12 itself untouched)
3. ours:
   - RK3588: OTP cells → fixed layout (only re-indent + `nvmem-layout`)
   - RK3588: `rockchip,cpuid` on `otp_id` (id@7) + gmac0 (rk3588-extra) / gmac1 (rk3588-base) refs
   - RK356x: already a fixed layout; `rockchip,cpuid` on `otp_id` (id@a) + gmac0 (rk3568.dtsi) / gmac1 (rk356x-base) refs
   - Blade 3: `unique-id` refs on both RTL8125 nodes (`rtl_eth0`/`rtl_eth1` = ethernet0/1)
   - DEBUG (local only): of_net pr_info of the MAC source; derives from unique-id anyway and logs match/DIFFERS; logs the raw CPU ID; `of_net.force_unique_id=1` skips the DT/nvmem sources
- Alexey's "as the thermal sensors already do" note doesn't hold on RK3588/RK356x: no other node consumes OTP cells there. Our commits say so instead.

## Things to check on the board

- r8169: `eth_platform_get_mac_address()` → `of_get_mac_address()` runs **before** the NIC's own MAC registers. So the DT-derived address wins even if the NIC has a MAC.
  - The Blade 3 commit message claims the RTL8125s have no MAC programmed: verify (boot with the debug patch and no unique-id, or `ethtool -e`).
- The OTP driver must probe before r8169: if it defers, r8169 falls back silently (no -EPROBE_DEFER handling). Look for `no MAC, last tried unique-id: -517` in dmesg. Check the Armbian config: `CONFIG_NVMEM_ROCKCHIP_OTP` =y or =m.
- Normal boot: U-Boot's `local-mac-address` wins. The debug line should say `match`. Mainline U-Boot only sets ethaddr/eth1addr.
- Forced (`of_net.force_unique_id=1`): the same addresses must come from unique-id.
