#!/usr/bin/env bash
# uart-log.sh <name> <serial-dev>: picocom in tmux session "uart-<name>",
# with a timestamped log in ~/uart-logs/. Run again to re-attach.
set -euo pipefail

if [[ "${1:-}" == "--stamp" ]]; then
	# stdin -> log; each line gets the arrival time of its first byte
	exec perl -MTime::HiRes=time -MPOSIX=strftime -e '
		$| = 1; my $bol = 1;
		while (sysread(STDIN, my $b, 4096)) {
			my $t = time; my $s = strftime("%H:%M:%S", localtime $t) . sprintf(".%03d ", ($t - int $t) * 1000);
			$b =~ s/\r//g;
			for my $l (split /(?<=\n)/, $b) { print $s if $bol; print $l; $bol = $l =~ /\n\z/; }
		}' >> "$2"
fi

name="${1:?name}" dev="${2:-}" session="uart-${1}"
if ! tmux has-session -t "=${session}" 2>/dev/null; then
	: "${dev:?serial device}"
	if [[ -e "$dev" ]] && fuser "$dev" 2>/dev/null; then echo "$dev is in use, quit that picocom first (C-a C-x)" >&2; exit 1; fi
	mkdir -p "$HOME/uart-logs"
	log="$HOME/uart-logs/${name}-$(date +%Y%m%d-%H%M%S).log"
	self="$(readlink -f "$0")"
	tmux new-session -d -s "$session" "${UART_CMD:-picocom -b 1500000} $(printf %q "$dev")"
	tmux pipe-pane -t "=${session}:" "$(printf %q "$self") --stamp $(printf %q "$log")"
	ln -sfn "$log" "$HOME/uart-logs/${name}.log"
	echo "log: $log"
fi
[[ -n "${NO_ATTACH:-}" ]] || exec tmux attach -t "=${session}"
