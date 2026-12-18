# apt.armbian.com / beta.armbian.com: trixie inconsistencies (2026-12-18)

A list for Igor. Method: the `Packages` indexes of apt.armbian.com and beta.armbian.com (`trixie`: `main`, `trixie-utils`,
`trixie-desktop`; arm64 + amd64), compared with Debian trixie (main/contrib/non-free/non-free-firmware, `-updates`,
`-security`, `-backports`) using `dpkg --compare-versions`. Neither the repo nor the BSP pins the Armbian origin (no
`Pin-Priority`), so the higher version wins. "Overrides" = Armbian version > Debian's, so it replaces the Debian package
on every board that has the repo. Snapshot of 2026-12-18; versions change daily.

## 1. Raspberry Pi packages in `trixie-utils`, for every board (and amd64)

`trixie-utils` is enabled on every Armbian image, but it carries RPi Foundation (`+rpt`) builds that override Debian:

| Package | stable | beta | Debian trixie | Arches |
|---|---|---|---|---|
| `bluez` | `5.82-1.1+rpt2` | `5.82-1.1+rpt3` | `5.82-1.1` | arm64 |
| `bluez-firmware` | `1.2-13+rpt3` | same | `1.2-13` | arm64, **amd64** |
| `firmware-brcm80211` | `1:20260519-1~bpo13+1+rpt4` | same | `20261019-1~bpo13+1` (bpo) | arm64, **amd64** |
| `raspi-firmware` | `1:1.20260915-1` | same | `1.20240424+ds-6` | arm64, **amd64** |
| `libcamera0.7`, `libcamera-ipa`, `python3-libcamera` | `0.7.2+rpt…`, `0.8.0+rpt…` | same | `0.7.1-1~bpo13+1` | arm64 |
| `libpisp1`, `libpisp-common` | `1.8.0-1` | same | `1.2.1-2` | arm64 (+amd64 common) |

- The `firmware-brcm80211` epoch (`1:`) makes RPi's older-dated firmware win over Debian's newer backport (20260519 vs 20261019) on every Broadcom Wi-Fi board.
- Also RPi-only packages with no Debian counterpart: `raspi-config`, `raspberrypi-sys-mods`, `pi-bluetooth`, `rpi-eeprom*`, `raspi-utils*`, `raspi-gpio`, `libraspberrypi0`/`-bin`, even their `-dbgsym` packages (`libraspberrypi0-dbgsym`, `libraspberrypi-bin-dbgsym`, `python3-libcamera-dbgsym`; stable only).
- `bluez` is in the Armbian desktop rootfs (seen in the gnome minimal build, from `trixie-utils`).

## 2. `software-properties-common`: Debian dropped it, Armbian ships it, the build removes it

- Debian trixie has no `software-properties-common` (madison: only oldoldstable/oldstable and unstable `0.111-1`).
- Armbian `trixie-desktop` ships `software-properties-common`, `software-properties-gtk`, `-qt`, `python3-software-properties` `0.120.2+armbian2~trixie` (Ubuntu's version line).
- The build's `fix_userspace_packages_release_and_distro` (`lib/functions/main/config-prepare.sh`) removes it for every Debian build with a warning, but the desktop install (`armbian-config module_desktops`) installs it again from `trixie-desktop`.

## 3. armbian-config: three sources, three versions

| Source | Version (2026-12-18) |
|---|---|
| `github.armbian.com/configng` (suite `stable`), always added by `extensions/armbian-config.sh` | `26.8.0-trunk.426.1218.065855` (daily) |
| apt.armbian.com `main` | `26.8.0-trunk.426.1215.122921` |
| beta.armbian.com | **absent** |

- The configng repo is added to every rootfs and image, also with `SKIP_ARMBIAN_REPO=yes` (then armbian-config isn't even installed: the install hook only runs with the Armbian repo).
- Desktop rootfs get the configng build (newest), so the desktop rootfs depends on a repo outside apt.armbian.com.
- The armbian-config .deb itself ships `/etc/apt/sources.list.d/armbian-config.sources` (`https://github.armbian.com/configng`,
  `Signed-By: /usr/share/keyrings/armbian.gpg`), both the configng and the apt.armbian.com builds, and not as a conffile.
  - Installing armbian-config from apt.armbian.com adds the configng repo, and every upgrade restores it: a user can't drop it.
  - The build's extension writes the same file with `http://` and `Signed-By: ${APT_SIGNING_KEY_FILE}`; the package overwrites it with `https://`.

## 4. beta.armbian.com is *older* than stable

- Beta `main` versions are `26.11.0-trunk.NNN` (eg. `armbian-firmware`, `armbian-bsp-cli-rock-5b` `26.11.0-trunk.173`, `armbian-zsh` `26.11.0-trunk.163`).
- Stable has `26.11.6` / `26.11.9`. `26.11.0-trunk.173 < 26.11.9` for dpkg: moving a system from stable to beta never upgrades anything; beta images ship lower versions than stable.
- Same for `base-files`: beta `26.11.0-trunk.173-13.8+deb13u8-trixie` < stable `26.11.9-13.8+deb13u8-trixie`.

## 5. beta and stable carry different package sets

- Only in beta (utils/desktop): a mesa git snapshot `27.0.0~git202610251245.e737139f66-2+armbian1~trixie` (overrides Debian bpo `26.1.6`), `libdrm 2.4.134-3+armbian1` (overrides `2.4.124-2`), `llvm-spirv-22`, `cbindgen`, `directx-headers-dev`; arm64 also `rk3588-rkvenc-dkms`, `rk3588-vepu580-mpp-tools`.
  - So a beta desktop runs a mesa git snapshot, a stable desktop Debian's mesa. Same target, different GPU stack depending on BETA.
- Only in stable: `armbian-trixie-desktop-{cinnamon,gnome,xfce}` metapackages, `howdy`, `pacstall`, `anubis`, `mkbootimg`, `fonts-kacst*`, `libmali-mtk-8195`, `spice-vdagent`, `libzfs6linux`/`libzpool6linux`.
- `fastfetch`: stable `2.71.0-1+armbian2.1~trixie`, beta `2.72.0-1+armbian2~trixie`; `gh` stable `2.107.0`, beta `2.108.0` (fine, but shows the two repos aren't built from the same set).

## 6. Stale shadows (Armbian older than Debian; inert without pinning, but junk)

| Package | Armbian | Debian | Where |
|---|---|---|---|
| `spice-vdagent` | `0.22.1-3+b2` | `0.22.1-4.1+deb13u1` (security) | stable `trixie-utils` |
| `libzfs6linux`, `libzpool6linux` | `2.3.5-2~bpo13+1` | `2.3.9-0+deb13u1` | stable `trixie-utils` |
| `gnome-packagekit`, `-common` | `43.0-1` | `43.0-4` | `trixie-desktop` (both) |
| `hello` | `1.0` | `2.10-5` | every component, both repos (a test package?) |

## 7. Overrides of Debian packages for every board, not desktop-specific

- **NVIDIA `620.70.10-1`** (~40 packages: `nvidia-driver`, `libcuda1`, `libnvidia-*`, `xserver-xorg-video-nvidia`, `firmware-nvidia-gsp`, ...) in `trixie-utils`, arm64 and amd64, override Debian's `550.163.01` (bpo). `libxnvctrl0`, `nvidia-modprobe`, `nvidia-settings`, `nvidia-persistenced` too.
- **ZFS `2.4.5-1`** (`zfsutils-linux`, `zfs-dkms`, `zfs-zed`, `libzfs7linux`, ...) overrides Debian bpo `2.4.5-1~bpo13+1` (same upstream, different packaging).
- `nala 0.18.6` (Debian `0.16.0`), `fastfetch 2.71/2.72` (Debian `2.40.4`), `gh 2.107` (Debian `2.46`), `winetricks`, `libnvidia-egl-gbm1`.
- `linux-image-cloud-arm64` / `linux-headers-cloud-arm64` `26.11.9` (beta `26.11.0-trunk.173`) in `main`: **same names as Debian's cloud kernel metapackages** (`7.3.4-1~bpo13+1`), and they win, so a Debian cloud image with the Armbian repo gets Armbian's kernel.

## 8. Third-party apps in `trixie-utils` (on every image's sources)

`claude-code`, `claude-desktop`, `codex`, `cursor`, `code`, `codium`, `zed`, `sublime-text`, `google-chrome-stable`, `brave-browser`,
`1password-cli`, `bitwarden-cli`, `nordvpn`, `notion-desktop`, `perplexity`, `grok-cli`, `opencode`, `homeassistant-supervised`, ...
Not wrong as such, but `trixie-utils` mixes system packages that override Debian (above) with app repackaging, in one component that can't be enabled separately.

## Asks

1. RPi `+rpt` packages out of `trixie-utils` (or into an RPi-only component): `bluez`, `bluez-firmware`, `firmware-brcm80211`, `raspi-firmware` must not override Debian on non-RPi boards, and nothing RPi on amd64.
2. One armbian-config source: drop the separate configng repo from images, or at least honor `SKIP_ARMBIAN_REPO` (the fork now has `SKIP_ARMBIAN_CONFIG`: no armbian-config and no repo); the armbian-config package must not ship an apt source (or at least as a conffile); put armbian-config into beta.
3. Beta versioning must sort above stable.
4. Same package set in beta and stable; mesa/libdrm snapshots only in an opt-in component.
5. Drop the stale shadows and `hello`.
6. Don't reuse Debian package names (`linux-image-cloud-arm64`).
7. `software-properties-common`: either the build stops removing it on Debian or `trixie-desktop` stops shipping it.
