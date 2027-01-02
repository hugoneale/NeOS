#!/usr/bin/env python3
"""One picture of the NeOS desktop, drawn by the real graphics chip of a laptop with a Ryzen 4000 or 5000 processor (Renoir, Lucienne), under Linux.

NeOS's own driver has only ever run on a stand-in. This takes the commands, tables, shaders and pictures the driver left in the stand-in's memory
(the file record.py makes), hands them to the chip through Linux's amdgpu driver, the way every game does, and compares what comes out.
It needs no administrator rights, installs nothing, changes no setting and writes two files next to itself.

    python3 replay.py --info              only asks Linux what the chip is
    python3 replay.py neos-frame.bin      asks first, then draws one picture

What can go wrong: if the chip does not like a command it stops, and Linux restarts the graphics after about ten seconds. The screen may go black
for a moment and open programs may close, so save your work first. Nothing on the disk is touched."""
import ctypes, fcntl, glob, json, mmap, os, struct, sys, time, zlib

GEM_CREATE, GEM_MMAP, CTX, CS, INFO, GEM_VA, WAIT_CS = 0xc0206440, 0xc0086441, 0xc0106442, 0xc0186444, 0x40206445, 0x40406448, 0xc0206449      # amdgpu_drm.h
CHIPS = {0x164c: 'Lucienne (Ryzen 5000)', 0x1636: 'Renoir (Ryzen 4000)'}

def info(fd, query, size, a=0, b=0, c=0, d=0):
    out = ctypes.create_string_buffer(size); fcntl.ioctl(fd, INFO, struct.pack('<QII4I', ctypes.addressof(out), size, query, a, b, c, d)); return out.raw

def describe(fd):
    """what Linux says about the chip; None when it is not one NeOS has commands for"""
    i = info(fd, 0x16, 448); u = lambda o: struct.unpack_from('<I', i, o)[0]
    r = {'device': '1002:%04x' % u(0), 'family': '%x' % u(16), 'revision': '%x %x %x' % (u(4), u(8), u(12)), 'shader engines': u(20), 'compute units': u(48), 'units': '%x %x' % (u(56), u(60)),
         'colour units': '%x of %d' % (u(120), u(124)), 'addresses': '%x to %x' % struct.unpack_from('<QQ', i, 144), 'memory bits': u(180)}
    m = struct.unpack_from('<12Q', info(fd, 0x19, 96)); r['own memory'] = '%d MiB' % (m[0] >> 20)
    for n, k in (('ME', 4), ('PFP', 5), ('CE', 6), ('RLC', 7), ('MEC', 8)):
        try: r['firmware ' + n] = '%d' % struct.unpack_from('<I', info(fd, 0x0e, 8, k))[0]
        except OSError: pass
    for n, at in (('GB_ADDR_CONFIG', 0x263e), ('GRBM_STATUS', 0x2004)):
        try: r[n] = '%08x' % struct.unpack('<I', info(fd, 0x15, 4, at, 1, 0xffffffff))
        except OSError: pass
    return r, u(0) in CHIPS

def draw(fd, head, body):
    """the whole of it: memory, commands, wait. Gives the memory back to look at"""
    size = (head['size'] + 0xffff) & ~0xffff
    h = struct.unpack_from('<I', fcntl.ioctl(fd, GEM_CREATE, struct.pack('<4Q', size, 4096, 2, 4)))[0]                        # the PC's memory, as the driver has it too
    at = struct.unpack('<Q', fcntl.ioctl(fd, GEM_MMAP, struct.pack('<II', h, 0)))[0]
    mem = mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ | mmap.PROT_WRITE, offset=at)
    for o, d in body: mem[o:o + len(d)] = d
    fcntl.ioctl(fd, GEM_VA, struct.pack('<4I3Q24x', h, 0, 1, 2 | 4 | 8, head['base'], 0, size))                          # at the very addresses the commands name
    ctx = struct.unpack_from('<I', fcntl.ioctl(fd, CTX, struct.pack('<IIIi', 1, 0, 0, 0)))[0]
    ib = ctypes.create_string_buffer(struct.pack('<IIQIIII', 0, 0, head['commands'], head['words'] * 4, 0, 0, 0))
    use = ctypes.create_string_buffer(struct.pack('<II', h, 0)); bo = ctypes.create_string_buffer(struct.pack('<4IQ', 0, 0, 1, 8, ctypes.addressof(use)))
    chunks = [ctypes.create_string_buffer(struct.pack('<IIQ', k, n, ctypes.addressof(b))) for k, n, b in ((6, 6, bo), (1, 8, ib))]
    table = (ctypes.c_uint64 * 2)(*[ctypes.addressof(c) for c in chunks]); t = time.time()
    seq = struct.unpack_from('<Q', fcntl.ioctl(fd, CS, struct.pack('<4IQ', ctx, 0, 2, 0, ctypes.addressof(table))))[0]
    till = time.clock_gettime_ns(time.CLOCK_MONOTONIC) + 15 * 10 ** 9
    busy = struct.unpack_from('<Q', fcntl.ioctl(fd, WAIT_CS, struct.pack('<QQ4I', seq, till, 0, 0, 0, ctx)))[0]; ms = (time.time() - t) * 1000
    state = struct.unpack_from('<Q', fcntl.ioctl(fd, CTX, struct.pack('<IIIi', 4, 0, ctx, 0)))[0]
    return mem, busy, state, ms

def png(path, w, h, rgb):
    c = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress(b''.join(b'\0' + rgb[y * w * 3:(y + 1) * w * 3] for y in range(h)), 6)) + c(b'IEND', b''))

def colours(d, w, h, pitch):
    """blue green red nothing, line after line, to red green blue"""
    d = b''.join(d[y * pitch:y * pitch + w * 4] for y in range(h)); o = bytearray(w * h * 3); o[0::3], o[1::3], o[2::3] = d[2::4], d[1::4], d[0::4]; return bytes(o)

def load(path):
    d = open(path, 'rb').read(); n = struct.unpack_from('<I', d, 8)[0]; assert d[:8] == b'NEOSFRM1', 'this is not a recorded picture'
    head = json.loads(d[12:12 + n]); raw = zlib.decompress(d[12 + n:]); body, at = [], 0
    for o, k in head['parts']: body.append((o, raw[at:at + k])); at += k
    return head, body, raw[at:]

def compare(a, b):
    n = [0] * 256; s = 0
    for x, y in zip(a, b): n[abs(x - y)] += 1
    return sum(i * k for i, k in enumerate(n)) / len(a), max(i for i, k in enumerate(n) if k), sum(n[9:]) / len(a) * 100

def main(args, ask=input, cards=None):
    here = os.path.dirname(os.path.abspath(__file__)); lines = []
    def say(s): print(s, flush=True); lines.append(s)
    for card in cards or sorted(glob.glob('/dev/dri/renderD*')):
        fd = os.open(card, os.O_RDWR | os.O_CLOEXEC)
        try: r, ours = describe(fd)
        except OSError: os.close(fd); continue
        for k, v in r.items(): say('%-16s %s' % (k, v))
        if ours: break
        os.close(fd)
    else: say('No Renoir or Lucienne graphics chip with the amdgpu driver here.'); return 1
    if args and args[0] != '--info':
        head, body, want = load(args[0]); w, h = head['width'], head['height']
        if ask('Draw one NeOS picture on this chip now? Save your work first. [y/N] ').strip().lower() not in ('y', 'yes'): print('Nothing was drawn.'); return 0
        mem, busy, state, ms = draw(fd, head, body); got = colours(mem[head['picture']:head['picture'] + head['pitch'] * h], w, h, head['pitch'])
        say('finished         %s, %.1f ms' % ('no: the chip did not answer in time' if busy else 'yes', ms)); say('restarts         %x' % state)
        mean, most, far = compare(got, want); say('difference       mean %.3f of 255, at most %d, %.3f%% further than 8 off' % (mean, most, far))
        say('result           ' + ('THE SAME PICTURE' if not busy and not state & 1 and mean < 1 and far < 1 else 'NOT THE SAME')); png(os.path.join(here, 'neos-picture.png'), w, h, got)
    open(os.path.join(here, 'neos-report.txt'), 'w').write('\n'.join(lines) + '\n'); print('Written: neos-report.txt' + (' and neos-picture.png' if len(args) and args[0] != '--info' else '')); return 0
if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
