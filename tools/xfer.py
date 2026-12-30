#!/usr/bin/env python3
"""A transfer drive: files on their way into NeOS and out of it (shell/xfer.p has the layout).
  xfer.py make DRIVE [--room MiB] FILE...   a new drive image with these files (at most 7) and room for more (default 8 MiB)
  xfer.py list DRIVE                        what is on it
  xfer.py get DRIVE NAME OUT                one file from it
In NeOS the Terminal's `import` brings the files into the folder you are in, and `export FILE` puts one on the drive.
With QEMU the image is a second drive: -drive file=DRIVE,format=raw,if=ide,index=1"""
import os, struct, sys
MAGIC, MAXF = b'NEOSXFR1', 7

def entries(img):
    assert img[:8] == MAGIC, 'not a transfer drive'
    n = struct.unpack_from('<Q', img, 8)[0]
    assert n <= MAXF
    o = []
    for e in range(n):
        b = img[64 + e * 64:128 + e * 64]
        size, lba = struct.unpack_from('<QQ', b, 40)
        o.append((b[:40].rstrip(b'\0').decode('ascii'), size, lba))
    return o

def make(out, files, room):
    assert len(files) <= MAXF, 'a transfer drive holds at most %d files' % MAXF
    head, body, lba = bytearray(512), bytearray(), 1
    head[:8] = MAGIC
    struct.pack_into('<Q', head, 8, len(files))
    for e, f in enumerate(files):
        d, name = open(f, 'rb').read(), os.path.basename(f).encode('ascii')
        assert 0 < len(name) <= 40, f
        head[64 + e * 64:64 + e * 64 + len(name)] = name
        struct.pack_into('<QQ', head, 64 + e * 64 + 40, len(d), lba)
        d += b'\0' * (-len(d) % 512)
        body += d; lba += len(d) // 512
    with open(out, 'wb') as f: f.write(bytes(head) + bytes(body) + b'\0' * (room << 20))

if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) >= 2 and a[0] == 'make':
        room = 8
        if '--room' in a: i = a.index('--room'); room = int(a[i + 1]); del a[i:i + 2]
        make(a[1], a[2:], room)
    elif len(a) == 2 and a[0] == 'list':
        for name, size, lba in entries(open(a[1], 'rb').read()): print('%10d  %s' % (size, name))
    elif len(a) == 4 and a[0] == 'get':
        img = open(a[1], 'rb').read()
        got = [(s, l) for n, s, l in entries(img) if n == a[2]]
        assert got, 'no file of that name on the drive'
        open(a[3], 'wb').write(img[got[0][1] * 512:got[0][1] * 512 + got[0][0]])
    else:
        sys.exit(__doc__)
