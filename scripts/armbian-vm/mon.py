#!/usr/bin/env python3
# mon.py <run> <qemu monitor command...>
import socket,sys,time
s=socket.socket(socket.AF_UNIX); s.connect(f"/opt/linuxdev/runs/online-lookups-vm/{sys.argv[1]}/mon.sock"); s.settimeout(1)
time.sleep(.2); s.recv(4096); s.sendall((" ".join(sys.argv[2:])+"\n").encode()); time.sleep(.5)
try: print(s.recv(65536).decode(errors="replace"))
except TimeoutError: pass
