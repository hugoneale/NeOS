#!/usr/bin/env python3
"""Split a stream of P6 PPM frames (from build/neos-sim) into PNGs: ppm2png.py out_prefix < frames.ppm"""
import sys
from PIL import Image
data=sys.stdin.buffer.read(); i=0; n=0
while i<len(data):
    assert data[i:i+2]==b'P6'
    parts=data[i:i+20].split(b'\n',3)
    w,h=map(int,parts[1].split()); hl=len(parts[0])+len(parts[1])+len(parts[2])+3
    img=Image.frombytes('RGB',(w,h),data[i+hl:i+hl+w*h*3])
    img.save(f"{sys.argv[1]}{n}.png"); n+=1; i+=hl+w*h*3
print(n,"frames")
