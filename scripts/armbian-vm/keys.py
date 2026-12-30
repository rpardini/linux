#!/usr/bin/env python3
# keys.py <run> <word|{key}|@shot.png|+seconds>...: type into the VM's virtual keyboard, take screenshots.
import socket,sys,time
run=sys.argv[1]; d=f"/opt/linuxdev/runs/online-lookups-vm/{run}/"
s=socket.socket(socket.AF_UNIX); s.connect(d+"mon.sock"); s.settimeout(.2)
def cmd(c):
    s.sendall((c+"\n").encode()); time.sleep(.12)
    try: s.recv(65536)
    except TimeoutError: pass
for a in sys.argv[2:]:
    if a[0]=="{": cmd("sendkey "+a[1:-1]); time.sleep(1.5)
    elif a[0]=="+": time.sleep(float(a[1:]))
    elif a[0]=="@": cmd(f"screendump {d}{a[1:]} -f png"); time.sleep(.5)
    else:
        for c in a: cmd("sendkey "+c)
