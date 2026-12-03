# K6: rk35xx MAC addresses from OTP (on Alexey Charkov's unique-id series)

## Resume here

- 2026-12-04: worktree `kernel-rk35xx-otp-nvmem`, branch `mainline/rk35xx-otp-nvmem` (plain branch, not b4), base `v7.4-rc5`; backup `mainline/rk35xx-otp-nvmem-bak-20261204` (before the Blade 3 message reword).
- Checks: defconfig `of_net.o` W=1 clean; CHECK_DTBS clean (Blade 3, ROCK 5B, ROCK 5A, R5S, Quartz64-A, Sige5); dt-check-style: no new findings.
- Armbian `extensions`: 3 commits (rk35xx-6600 Charkov v5 dump + rk35xx-6601 RK3588/RK356x; Blade 3 dt; rk35xx-6602 DEBUG, to drop later). The user picked the 66xx range. Kernel build P150d OK (469/469; ours show up in the needs_rebase table, cosmetic).
- Board-tested on blade3c (see "Test results"). Tested-by draft for 3/5 in [`tested-by-pending.md`](tested-by-pending.md): the user reviews and sends.
- Next: the user sends the Tested-by; later, after v5 lands, decide whether to send RK3588/RK356x DT (b4 branch) and drop the DEBUG patch from Armbian.

## Next bench: GMACs (prepared 2026-12-04, waiting for the user)

- Boards: Mekotronics R58X-Pro (RK3588; ethernet0 = gmac0 in rk3588-extra, ethernet1 = gmac1 in rk3588-base) and Mixtile Edge2 (RK3568; ethernet0 = gmac1 in rk356x-base). Not covered: the RK3568 gmac0 ref (rk3568.dtsi).
- Kernel: the same Armbian P150d debs (`linux-image`/`linux-dtb-edge-rockchip64_…-P150d-…`). Edge2 (rk35xx family) and Meko both use LINUXFAMILY rockchip64. Both board dtbs in the deb carry `unique-id` on their GMACs. Install **only** the exact P150d files (a glob caught older rc5 debs once).
- Per board:
  1. Read-only check with the old kernel: `otp-mac-check.sh <ip> <rk3588|rk3568>` (session scratchpad), plus how it boots (extlinux vs boot.scr/armbianEnv).
  2. Back up the kernel/dtb and boot config; install; fix any pinned paths.
  3. Normal reboot → `unique-id would give … (match)` per GMAC; link up + ping.
  4. Forced run (`of_net.force_unique_id=1` via an extlinux label or armbianEnv `extraargs`) → `from unique-id (forced)`, same MACs, link up; then restore the boot config.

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
