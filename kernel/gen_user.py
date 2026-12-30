#!/usr/bin/env python3
"""Writes build/usergen.p from the user images in build/user/*.bin (compiled from user/*.p by `pc`, target user):
one constant UI_<NAME> per program and `uimg_load id w`, which copies the image into a buffer and returns its size."""
import glob, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
files = sorted(glob.glob(os.path.join(root, 'build', 'user', '*.bin')))  # user/*.p, and wintest (tools/build_box.sh)
o = []
for i, f in enumerate(files):
    o.append("const UI_%s %d" % (os.path.basename(f)[:-4].upper(), i))
o.append("const UI_COUNT %d" % len(files))
o.append("fn uimg_load id:i64 w:buf -> i64 !hw")
for i, f in enumerate(files):
    d = open(f, 'rb').read()
    assert len(d) <= 262144, f
    d += b'\0' * (-len(d) % 8)
    o.append("  if eq id %d" % i)
    for j in range(0, len(d), 8):
        v = int.from_bytes(d[j:j+8], 'little')
        if v: o.append("    st64 w %d 0x%x" % (j // 8, v))
    o.append("    ret %d" % len(open(f, 'rb').read()))
    o.append("  end")
o.append("  ret 0")
o.append("endfn")
print("\n".join(o))
