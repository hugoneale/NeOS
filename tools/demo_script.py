#!/usr/bin/env python3
"""Generate the scripted shell demo (frames via S). Usage: demo_script.py > build/demo.txt"""
out=[]
def S(n=1):
    out.extend(["S"]*n)
def key(c,m=0,hold=2):
    out.append(f"K {c} {m}"); S(hold)
def typ(s,hold=3):
    for ch in s: key(ord(ch),0,hold)
def move(x0,y0,x1,y1,n=12):
    for i in range(1,n+1):
        out.append(f"M {x0+(x1-x0)*i//n} {y0+(y1-y0)*i//n}"); S(1)
S(10)
key(13,0,10)            # welcome -> name
typ("Neo"); key(13,0,8)  # name -> password
typ("neos"); key(13,0,10)
key(13,0,10)            # done -> login
typ("neos",4); key(13,0,12)   # login -> desktop
S(15)
key(255,0,10)           # Start + Spotlight
typ("fi",6); S(8); key(13,0,10)
# drag Files to the left edge: snap left
out.append("M 300 118"); S(2); out.append("D 300 118"); S(2)
move(300,118,2,400,16); S(6); out.append("U 2 400"); S(14)
# open Browser from the taskbar, snap right
out.append("M 890 1044"); S(3); out.append("D 890 1044"); out.append("U 890 1044"); S(12)
out.append("M 400 148"); S(2); out.append("D 400 148"); S(2)
move(400,148,1918,400,16); S(6); out.append("U 1918 400"); S(14)
# Super+Up on a window: maximise, then restore
key(202,1,14); key(203,1,12)
# terminals: Super+T four times, tiled automatically
for i in range(4):
    key(116,1,16)
S(25)
print("\n".join(out))
