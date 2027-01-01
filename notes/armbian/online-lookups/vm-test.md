# Online lookups: VM test (2026-12-30)

uefi-arm64 `cloud` trixie, nested KVM: first boot, first login, second login, daily feed job, all traffic captured.

## Results

- `yes`, wizard 0.1.39: DNS for `ipinfo.io`, `ipwhois.app`, `ipv4`/`ipv6.whatismyip.akamai.com`, `github.armbian.com`.
  - The motd shows the WAN address and a featured tip.
- `no` with `armbian-firstlogin`, and `no` with the wizard of #369: only NTP (`2.debian.pool.ntp.org`), no TCP connection at all.
  - motd with the LAN address only.
- Graphical wizard, same result: `no` with #369 only NTP and no TCP connection, `yes` with 0.1.39 looks up the location.
  - No desktop image or display manager tested.

## How to run it

- Scripts: `scripts/armbian-vm/` (work in `/opt/linuxdev/runs/online-lookups-vm/`).
- Needs `kvm-arm.vgic_v3_group1_trap=1` on this VM's kernel: without it guests hang, with it 10 of 10 boots were OK.
- Serial console = the tmux window; the cloud kernel has only `hvc0`. Root shell in the guest: `dbg.py <run> <command>`.
- Graphical wizard: on the CLI image with `CMDLINE=armbian.firstrun=graphical prep.sh ...` and `GUI=1 vm.sh ...`.
  - Keys and screenshots with `keys.py`.
  - One graphical VM at a time: two together slow each other down so much that the wizard seems to hang.
- The test images predate the `armbian-install` fix below, so `prep.sh` puts upstream's `armbian-install` in.

## The wizard hang on its last page

- With the images from `extensions`, a local commit had replaced `armbian-install` with the original one, without `--api`.
- Fixed 2026-12-30: the original is now `armbian-install-old`, and `armbian-install` is upstream's.
- Backup: `extensions-backup-pre-install-old-20261230`.
