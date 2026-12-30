#!/bin/bash
# seen.sh <run>: what the VM contacted: DNS names, and TCP/UDP destinations.
f=/opt/linuxdev/runs/online-lookups-vm/$1/net.pcap
echo "[$1] DNS names:"; tcpdump -nr $f 'udp dst port 53' 2>/dev/null | grep -oE '(A|AAAA|PTR|SRV|HTTPS|SOA)\? [^ ]+' | sort | uniq -c
echo "[$1] outgoing connections:"; tcpdump -nr $f '(tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn) or (udp and not port 53 and not port 67 and not port 5353 and not port 68 and src net 10.0.2.0/24)' 2>/dev/null | awk '{print $5}' | sort | uniq -c
tcpdump -nr $f 'ip6 and tcp' 2>/dev/null | awk '/Flags \[S\]/{print $5}' | sort | uniq -c
