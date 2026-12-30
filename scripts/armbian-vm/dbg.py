#!/usr/bin/env python3
# dbg.py <run> <shell command>: run it in the VM's root debug shell (hvc1).
import socket,sys,time,re
s=socket.socket(socket.AF_UNIX); s.connect(f"/opt/linuxdev/runs/online-lookups-vm/{sys.argv[1]}/dbg.sock"); s.settimeout(1)
s.sendall(("\nstty -echo cols 200; "+sys.argv[2]+"; echo FIN$((1+1))\n").encode()); b=b""; t=time.time()
while time.time()-t<20 and b"FIN2" not in b:
    try: b+=s.recv(65536)
    except TimeoutError: pass
print(re.sub(r"\x1b\[[0-9;?]*[a-zA-Z]|\x1b\][^\a\x1b]*(\a|\x1b\\)|\r","",b.decode(errors="replace")))
