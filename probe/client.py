import sys, time
from vnc import VNC
pw, out = sys.argv[1:]
v = VNC(5900, "skydive", pw); print(time.strftime("%T"), "in")
for i in range(5):
    v.frame(f"{out}/view-{i}.png"); print(time.strftime("%T"), i)
    if i == 1: v.type(pw); v.key(0xff0d)
    time.sleep(9)
