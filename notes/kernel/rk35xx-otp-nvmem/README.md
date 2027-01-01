---
id: K6
title: rk35xx MAC addresses from OTP (on Charkov's unique-id series)
status: wip
next: watch for Charkov's v6 or merge, then make a b4 branch with our RK3588/RK356x DT patches
todo: watch
updated: 2026-12-16
---

# K6: rk35xx MAC addresses from OTP

Stable Ethernet MACs derived from the SoC's OTP CPU ID, on top of Alexey Charkov's `unique-id` series.
We add RK3588, RK356x and Mixtile Blade 3 RTL8125 DT, plus a local DEBUG patch.

## Resume here

- Our part is tested OK on all boards (2026-12-04, [`board-tests.md`](board-tests.md)). The Tested-by is sent.
- Charkov's core series is still in discussion: v5 is the latest, no v6 (checked 2026-12-16).
- The RK3588/RK356x DT patches are ours to send, once v5 (or v6) lands.
  - Charkov, 2026-12-04: "I believe it would be better if you send them directly, given that you have the hardware"
    ([lore](https://lore.kernel.org/r/CAKTNdwELt+WfahUyM9sc6CsAdynvC+wfVWciS877e=d5HQcGaQ@mail.gmail.com)).
- Then:
  - Make a b4 branch with the DT patches only. Ask the user when.
  - Drop the DEBUG patch from Armbian.

## Upstream series (dependency)

- Alexey Charkov, "net: Derive stable MAC addresses from a unique device ID" v5, 2026-11-25.
  - Change-id/msgid: `20261125-rk3576-otp-cpuid-mac-v5-0-b3125c9a5fc8@flipper.net`.
  - base-commit `3dd8c790a7b7` is not in our remotes. Applies cleanly on v7.4-rc5.
  - 1/5 fixed-cell binding: `rockchip,cpuid`; 2/5 ethernet-controller: `unique-id` NVMEM cell.
  - 3/5 of_net derivation; 4/5 RK3576 OTP → fixed layout; 5/5 RK3576 GMAC refs.
- Tags, as of 2026-12-04: Andrew Lunn R-b on 3/5, Rob Herring R-b on 1/5 and 2/5.
  - Tested-by on 3/5: Ryan Leung (RK3528 NanoPi R28S). Ours went to the cover letter.
- David Laight objects to the derivation (SHA-256 is overkill, the locally administered bit doesn't help uniqueness).
  - Charkov keeps U-Boot's derivation so the addresses match.
  - If it changes, the derived MACs change too; our DT doesn't.
- Our Tested-by: [lore](https://lore.kernel.org/r/7fcf8e87-fe69-469a-a116-2eede651f843@pardini.net),
  recorded in [`tested-by-pending.md`](../tested-by-pending.md).
- Thread mbox: `lore/topics/K6/mbox/charkov-v5.mbx`.
  - K6 isn't a b4 branch, so `20-lore.sh` refuses it. Refresh by hand with `b4 mbox`.

## How it works

- Derivation = U-Boot `rockchip_setup_macaddr()`: sha256 of the lowercase-hex CPU ID.
  - octet 0 `&0xfe |0x02`, `addr[5] ^= alias index`.
- Last resort in `of_get_mac_address()`: after `mac-address`, `local-mac-address`, `address`, nvmem `mac-address`.
- Only nodes with an `ethernetN` alias get an address.
- r8169 asks the DT first (`eth_platform_get_mac_address()` → `of_get_mac_address()`), before the NIC's own registers.
  - The Blade 3's RTL8125Bs do carry their own locally administered MACs, so `unique-id` overrides them, as U-Boot does.
- The OTP driver must probe before r8169: if it defers, r8169 falls back silently (no -EPROBE_DEFER handling).
  - The symptom would be `no MAC, last tried unique-id: -517` in dmesg.
- Mainline U-Boot only sets `ethaddr`/`eth1addr`.

## Work tree

- Worktree `kernel-rk35xx-otp-nvmem`, branch `mainline/rk35xx-otp-nvmem`: plain branch, not b4.
- Base `v7.4-rc5`. Backup `mainline/rk35xx-otp-nvmem-bak-20261204` (before the Blade 3 message reword).
- Layers, bottom up:
  1. Charkov v5 (5 patches, `b4 am`).
  2. K12 Blade 3: 4 patches cherry-picked from `b4/rk3588-mixtile-blade3`, without the cover. K12 itself is untouched.
  3. Ours:
     - RK3588: OTP cells → fixed layout (only re-indent + `nvmem-layout`).
     - RK3588: `rockchip,cpuid` on `otp_id` (id@7) + gmac0 (rk3588-extra) / gmac1 (rk3588-base) refs.
     - RK356x (already a fixed layout): `rockchip,cpuid` on `otp_id` (id@a) + gmac0 (rk3568.dtsi) / gmac1 (rk356x-base) refs.
     - Blade 3: `unique-id` refs on both RTL8125 nodes (`rtl_eth0`/`rtl_eth1` = ethernet0/1).
     - DEBUG (local only): of_net logs the MAC source, the raw CPU ID and match/DIFFERS against `unique-id`.
       - `of_net.force_unique_id=1` skips the DT/nvmem sources.
- Charkov's "as the thermal sensors already do" doesn't hold on RK3588/RK356x: no other node consumes OTP cells there.
  - Our commit messages say so instead.
- Checks: defconfig `of_net.o` W=1 clean; dt-check-style has no new findings.
  - CHECK_DTBS clean: Blade 3, ROCK 5B, ROCK 5A, R5S, Quartz64-A, Sige5.
- The old v7.3 approach is superseded: fork branch `v7.3-rcX-rk35xx-MAC-from-OTP-plus-RTL-DT`.

## Armbian

- `armbian-build` branch `extensions`, `rockchip64-7.4`; the user picked the 66xx range ("a very separate thing for now").
  - `rk35xx-6600` (Charkov v5 dump) and `rk35xx-6601` (RK3588/RK356x): "rk35xx: stable MAC addresses from the OTP CPU ID (unique-id)".
  - `rk35xx-6602` (DEBUG, to drop later): "DEBUG: of_net: log the MAC address source (temporary)".
  - Blade 3 DT: "mixtile-blade3: RTL8125 MAC addresses from the OTP CPU ID".
- Kernel build P150d OK (469/469). Ours show up in the needs_rebase table: cosmetic.

## Files

- [`board-tests.md`](board-tests.md): boards, addresses, OTP IDs, results and how each board was left.
- [`otp-mac-check.sh`](otp-mac-check.sh): read-only check on a board.
- [`otp-install.sh`](otp-install.sh): installed the P150d kernel on an extlinux board, keeping rc4 as rollback.
- [`log.md`](log.md): history.
