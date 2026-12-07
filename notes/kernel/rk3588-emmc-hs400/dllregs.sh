# run on the board: dump the RK3588 eMMC DLL registers (sdhci @ 0xfe2e0000)
uname -r; grep -E "timing|actual" /sys/kernel/debug/mmc0/ios
for r in CTRL:0x800 RXCLK:0x804 TXCLK:0x808 STRBIN:0x80c CMDOUT:0x810 MISC_CON:0x81c STATUS0:0x840 STATUS1:0x844; do
	printf "%-8s %s\n" "${r%%:*}" "$(busybox devmem $((0xfe2e0000 + ${r##*:})) 32)"
done
