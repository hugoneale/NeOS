#!/usr/bin/env python3
"""Drive the simulator and keep only the frames you name.
  shot.py SCRIPT OUT_PREFIX   SCRIPT is plain sim commands; every line "S" emits a frame, so use "T" (tick) to wait.
Prelude (setup, login) is added by --login. Frames land as OUT_PREFIX<n>.png."""
import subprocess, sys, io
from PIL import Image
def login():
    o=[]
    def key(c,m=0,h=2): o.append(f"K {c} {m}"); o.extend(["T"]*h)
    # setup: welcome, name, password step, wipe preference and personalise (all skipped with Enter), then log in
    o.extend(["T"]*6); key(13,0,6); key(13,0,6)
    for ch in "Neo": key(ord(ch))
    key(13,0,6); key(13,0,6); key(13,0,6); key(13,0,8)
    for ch in "Neo": key(ord(ch))
    key(13,0,40)
    return o
def run(script, prefix, sim='build/neos-sim', assets='build/assets.bin', do_login=True):
    lines=(login() if do_login else [])+script
    data=open(assets,'rb').read()+("\n".join(lines)+"\n").encode()
    p=subprocess.run([sim],input=data,capture_output=True)
    out=p.stdout; i=0; n=0
    while i<len(out):
        parts=out[i:i+20].split(b'\n',3); w,h=map(int,parts[1].split()); hl=len(parts[0])+len(parts[1])+len(parts[2])+3
        Image.frombytes('RGB',(w,h),out[i+hl:i+hl+w*h*3]).save(f"{prefix}{n}.png"); n+=1; i+=hl+w*h*3
    if p.stderr: print(p.stderr.decode(),file=sys.stderr)
    print(n,"frames, exit",p.returncode)
    return p.returncode
if __name__=='__main__':
    run(open(sys.argv[1]).read().split('\n'),sys.argv[2])
