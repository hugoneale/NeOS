#!/usr/bin/env python3
"""One picture of the NeOS desktop, drawn in small steps by the real graphics chip of a laptop with a Ryzen 4000 or 5000 processor (Renoir, Lucienne),
under Linux. Seventh version. In the first two the chip stopped; from the third on it drew, but some things got lost at random. The fifth and sixth found out why: four
settings that belong together were written only in part. This one draws the picture with that put right, many times, and for comparison in the old way.

NeOS's own driver has only ever run on a stand-in. This takes the commands, tables, shaders and pictures the driver left in the stand-in's memory
(the file record.py makes), hands them to the chip through Linux's amdgpu driver, the way every game does, and compares what comes out. It starts
with an empty command and adds a little with every step. At the first step the chip does not finish it ends, and says which one that was.
It needs no administrator rights, installs nothing, changes no setting and writes two files next to itself. The report is on the disk before each
step begins, so it is there whatever happens.

    python3 replay.py --info              only asks Linux what the chip is
    python3 replay.py neos-frame.bin      asks first, then draws

What can go wrong: if the chip does not like a command it stops, and Linux restarts the graphics after about ten seconds. The screen may freeze or go
black for a moment and open programs may close, so save your work first. Nothing else on the disk is touched."""
import ctypes, errno, fcntl, glob, json, mmap, os, struct, sys, time, zlib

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

# what of the chip is still at work; Linux lets every program read these
WATCH = (('GRBM_STATUS', 0x2004), ('GRBM_STATUS2', 0x2002), ('GRBM_STATUS_SE0', 0x2005), ('CP_STAT', 0x21a0), ('CP_STALLED_STAT1', 0x219d), ('CP_STALLED_STAT2', 0x219e), ('CP_STALLED_STAT3', 0x219c),
         ('CP_CPF_STATUS', 0x2087), ('CP_CPF_BUSY_STAT', 0x2088), ('CP_CPF_STALLED_STAT1', 0x2089))
def watch(fd):
    r = []
    for n, at in WATCH:
        try: r.append('%s %08x' % (n, struct.unpack('<I', info(fd, 0x15, 4, at, 1, 0xffffffff))[0]))
        except OSError: pass
    return ', '.join(r)

class Chip:
    """memory the chip and this program both see, and a place in Linux's queue"""
    def __init__(self, fd, head, body, kind=''):
        self.fd, self.head, self.body, self.size = fd, head, body, head['size']
        self.h = struct.unpack_from('<I', fcntl.ioctl(fd, GEM_CREATE, struct.pack('<4Q', self.size, 1 << 16, *{'': (2, 4), 'cached': (2, 0), 'own': (4, 1)}[kind])))[0]        # the PC's memory; or the same kept in the processor's cache; or the chip's own
        at = struct.unpack('<Q', fcntl.ioctl(fd, GEM_MMAP, struct.pack('<II', self.h, 0)))[0]
        self.mem = mmap.mmap(fd, self.size, mmap.MAP_SHARED, mmap.PROT_READ | mmap.PROT_WRITE, offset=at)
        fcntl.ioctl(fd, GEM_VA, struct.pack('<4I3Q24x', self.h, 0, 1, 2 | 4 | 8, head['base'], 0, self.size))                      # at the very addresses the commands name
        self.ctx = struct.unpack_from('<I', fcntl.ioctl(fd, CTX, struct.pack('<IIIi', 1, 0, 0, 0)))[0]
    def step(self, s, limit=30):
        """one step from a clean start: did it finish, what went wrong, milliseconds, the chip's state while it hung"""
        for o in range(0, self.size, 1 << 20): self.mem[o:o + (1 << 20)] = bytes(1 << 20) if o + (1 << 20) <= self.size else bytes(self.size - o)
        for o, d in self.body: self.mem[o:o + len(d)] = d
        if s.get('fill', -1) >= 0: self.mem[s['picture']:s['picture'] + s['pitch'] * s['height']] = bytes([s['fill']]) * (s['pitch'] * s['height'])
        return self.run(s, limit)
    def run(self, s, limit):
        ib = ctypes.create_string_buffer(struct.pack('<IIQIIII', 0, 0, s['commands'], s['words'] * 4, 0, 0, 0))
        use = ctypes.create_string_buffer(struct.pack('<II', self.h, 0)); bo = ctypes.create_string_buffer(struct.pack('<4IQ', 0, 0, 1, 8, ctypes.addressof(use)))
        chunks = [ctypes.create_string_buffer(struct.pack('<IIQ', k, n, ctypes.addressof(b))) for k, n, b in ((6, 6, bo), (1, 8, ib))]
        table = (ctypes.c_uint64 * 2)(*[ctypes.addressof(c) for c in chunks]); t, seen = time.time(), ''
        try:
            seq = struct.unpack_from('<Q', fcntl.ioctl(self.fd, CS, struct.pack('<4IQ', self.ctx, 0, 2, 0, ctypes.addressof(table))))[0]
            while True:
                till = time.clock_gettime_ns(time.CLOCK_MONOTONIC) + 2 * 10 ** 9
                if not struct.unpack_from('<Q', fcntl.ioctl(self.fd, WAIT_CS, struct.pack('<QQ4I', seq, till, 0, 0, 0, self.ctx)))[0]: why = ''; break
                seen = seen or watch(self.fd)                        # two seconds and not done: look at it before Linux restarts it
                if time.time() - t > limit: why = 'no answer'; break
        except OSError as e: why = errno.errorcode.get(e.errno, str(e.errno))
        ms = (time.time() - t) * 1000
        try: state = struct.unpack_from('<Q', fcntl.ioctl(self.fd, CTX, struct.pack('<IIIi', 4, 0, self.ctx, 0)))[0]
        except OSError: state = 0
        if state & 1 and not why: why = 'the graphics were restarted'
        return why, ms, state, seen
    def touched(self, s):
        """which pages the chip changed, as ranges"""
        was, r, blank = {}, [], bytes(4096)
        for o, d in self.body:
            for i in range(0, len(d), 4096): was[o + i] = d[i:i + 4096]
        if s.get('fill', -1) >= 0:
            a, n = s['picture'], s['pitch'] * s['height']; f = bytes([s['fill']]) * 4096
            for o in range(a, a + n, 4096): k = min(4096, a + n - o); was[o] = f[:k] + was.get(o, blank)[k:]
        for o in range(0, self.size, 4096):
            if self.mem[o:o + 4096] != was.get(o, blank):
                if r and r[-1][1] == o: r[-1][1] = o + 4096
                else: r.append([o, o + 4096])
        return r
    def word(self, k): return struct.unpack_from('<I', self.mem, self.head[k])[0]

def png(path, w, h, rgb):
    c = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress(b''.join(b'\0' + rgb[y * w * 3:(y + 1) * w * 3] for y in range(h)), 6)) + c(b'IEND', b''))

def colours(d, w, h, pitch):
    """blue green red nothing, line after line, to red green blue"""
    d = b''.join(d[y * pitch:y * pitch + w * 4] for y in range(h)); o = bytearray(w * h * 3); o[0::3], o[1::3], o[2::3] = d[2::4], d[1::4], d[0::4]; return bytes(o)

def load(path):
    d = open(path, 'rb').read(); n = struct.unpack_from('<I', d, 8)[0]; assert d[:8] == b'NEOSFRM2', 'this is not a recorded picture for this version'
    head = json.loads(d[12:12 + n]); raw = zlib.decompress(d[12 + n:]); body, at = [], 0
    for o, k in head['parts']: body.append((o, raw[at:at + k])); at += k
    return head, body, raw[at:]

def compare(a, b):
    n = [0] * 256; s = 0
    for x, y in zip(a, b): n[abs(x - y)] += 1
    return sum(i * k for i, k in enumerate(n)) / len(a), max(i for i, k in enumerate(n) if k), sum(n[9:]) / len(a) * 100

class Hung(Exception): pass
def many(say, chip, head, times):
    """each variation over and over: how often did the third and the fourth thing arrive?"""
    say('now %d ways, %d times each: how often the third and the fourth thing got lost' % (len(head['trials']), times)); mark = b'\x5a\xa5\x5a\xa5'
    for o, d in chip.body: chip.mem[o:o + len(d)] = d
    for t in head['trials']:
        lost, part, seen, total = [0, 0], 0, [], 0; say('trial: ' + t['name'], False)
        for k in range(times):
            for g in head['spots']:
                for o in g: chip.mem[o:o + 4] = mark
            chip.mem[head['mark']:head['mark'] + 4096] = bytes(4096)                  # the chip's notes from the last time would end every wait at once
            why, ms, state, hung = chip.run(t, 30); total += ms
            if why: raise Hung('%s in %s, the %d. time. While it hung: %s' % (why, t['name'], k + 1, hung))
            gone = [[chip.mem[o:o + 4] == mark for o in g] for g in head['spots']]; code = ''
            for i, g in enumerate(gone): lost[i] += all(g); part += any(g) and not all(g); code += 'x' if all(g) else '?' if any(g) else '.'
            if 'the counters' in t['name']: now = [struct.unpack('<11Q', chip.mem[head['counters'] + 128 * n:head['counters'] + 128 * n + 88]) for n in range(5)]; code += ' ' + ' | '.join(','.join('%d' % (b - a) for a, b in zip(*p)) for p in zip(now, now[1:]))
            if code not in seen and len(seen) < 8: seen.append(code)
        say('   %-40s third lost %3d, fourth lost %3d, in part %3d of %d, %.2f ms' % (t['name'], lost[0], lost[1], part, times, total / times))
        if 'the counters' in t['name']:
            for c in seen: say('      ' + c)
def whole(say, chip, head, want, times):
    """the whole picture over and over, each time from a clean start: how often is it right?"""
    s = head['steps'][-1]; w, h = s['width'], s['height']; exp = want[s['want']:s['want'] + w * h * 3]; known = {}; say('now the whole picture, %d ways, %d times each: how often it is right' % (len(head['wholes']), times))
    for t in head['wholes']:
        right, worst, total, other, new, all_ = 0, 0, 0, 0, 0, set(); say('whole: ' + t['name'], False)
        for k in range(times):
            why, ms, state, hung = chip.step(dict(s, commands=t['commands'], words=t['words'])); total += ms
            if why: raise Hung('%s in %s, the %d. time. While it hung: %s' % (why, t['name'], k + 1, hung))
            d = chip.mem[s['picture']:s['picture'] + s['pitch'] * h]; c = zlib.crc32(d)
            all_.add(c)
            if c not in known and new < 8: new += 1; known[c] = compare(colours(d, w, h, s['pitch']), exp)          # a comparison takes a second
            if c in known: right += known[c][2] < 0.01; worst = max(worst, known[c][2])
            else: other += 1
        say('   %-40s right %3d of %d, the worst %.3f%% of it off, %d different pictures%s, %.2f ms' % (t['name'], right, times, worst, len(all_), ', %d not looked at' % other if other else '', total / times))
def main(args, ask=input, cards=None, times=100):
    here = os.path.dirname(os.path.abspath(__file__)); lines, path = [], os.path.join(here, 'neos-report.txt')
    def say(s, show=True):
        """on the screen, and on the disk before anything else happens"""
        if show: print(s, flush=True)
        lines.append(s)
        with open(path, 'w') as f: f.write('\n'.join(lines) + '\n'); f.flush(); os.fsync(f.fileno())
    for card in cards or sorted(glob.glob('/dev/dri/renderD*')):
        fd = os.open(card, os.O_RDWR | os.O_CLOEXEC)
        try: r, ours = describe(fd)
        except OSError: os.close(fd); continue
        for k, v in r.items(): say('%-16s %s' % (k, v))
        if ours: break
        os.close(fd)
    else: say('No Renoir or Lucienne graphics chip with the amdgpu driver here.'); return 1
    if not args or args[0] == '--info': print('Written: neos-report.txt'); return 0
    head, body, want = load(args[0]); n = len(head['steps']); same = drawn = 0; stopped = False
    if ask('Draw NeOS pictures on this chip now, in %d steps, and then many times over? Save your work first. [y/N] ' % n).strip().lower() not in ('y', 'yes'): print('Nothing was drawn.'); return 0
    try:
        chips = {'': Chip(fd, head, body)}; say('ready            ' + watch(fd), False)
        for i, s in enumerate(head['steps'], 1):
            say('step %d of %d: %s' % (i, n, s['name'])); kind = s.get('memory', '')
            if kind not in chips:
                try: chips[kind] = Chip(os.open(card, os.O_RDWR | os.O_CLOEXEC), head, body, kind)
                except OSError as e: chips[kind] = None; say('   Linux has no such memory for us: %s' % e)
            chip = chips[kind]
            if not chip: continue
            why, ms, state, seen = chip.step(s); marks = [chip.word('progress'), chip.word('done')]
            if why or marks != s['after']: say('   commands read up to thing %d of %d, "finished" is %x and should be %x' % (marks[0], s['things'], marks[1], s['after'][1]))
            if why:
                stopped = True; say('   DID NOT FINISH: %s after %.0f ms, state %x' % (why, ms, state)); say('   while it hung: ' + (seen or 'not seen')); break
            say('   finished in %.1f ms' % ms)
            if 'picture' in s:
                w, h = s['width'], s['height']; drawn += 1; exp = want[s['want']:s['want'] + w * h * 3]; got = colours(chip.mem[s['picture']:s['picture'] + s['pitch'] * h], w, h, s['pitch']); mean, most, far = compare(got, exp); ok = mean < 1 and far < 1 and mean * 2 < s['moved']; same += ok
                say('   %s: mean difference %.3f of 255, at most %d, %.3f%% further than 8 off; untouched it would be %.3f' % ('the same picture' if ok else 'NOT THE SAME', mean, most, far, s['moved']))
                if not ok:
                    wrong = [k // 3 for k in range(0, len(got), 3) if abs(got[k] - exp[k]) > 8 or abs(got[k + 1] - exp[k + 1]) > 8 or abs(got[k + 2] - exp[k + 2]) > 8] or [0]
                    say('   wrong: %d pixels, from line %d to %d, column %d to %d' % (len(wrong), wrong[0] // w, wrong[-1] // w, min(k % w for k in wrong), max(k % w for k in wrong)))
                if not ok or 'things' in s['name'] or s.get('look') and i == n:
                    hexes = lambda r: ' '.join('%x-%x' % tuple(x) for x in r[:40]); t = chip.touched(s)
                    if not ok or t != s['pages']: say('   memory changed: %s' % hexes(t)); say('   should be:      %s' % hexes(s['pages']))
                if not ok and not s.get('look') or i == n: png(os.path.join(here, 'neos-picture.png' if i == n else 'neos-picture-%d.png' % i), w, h, got)
        if 'trials' in head and not stopped: many(say, chips[''], head, times); whole(say, chips[''], head, want, max(2, times // 2))
    except Hung as e: stopped = True; say('   DID NOT FINISH: %s' % e)
    except Exception as e: stopped = True; say('   the test itself failed: %s: %s' % (type(e).__name__, e))
    say('result           ' + ('THE CHIP STOPPED, see the last step' if stopped else 'THE SAME PICTURE' if same == drawn else 'finished, %d of %d pictures not the same' % (drawn - same, drawn)))
    if stopped:
        for d in glob.glob('/sys/class/drm/card*/device/devcoredump/data'): print('Linux kept its own note for a few minutes. It helps a lot:\n    sudo cp %s %s/neos-gpu-dump.txt' % (d, here)); break
    print('Written in %s: neos-report.txt%s' % (here, '' if stopped else ' and neos-picture.png')); return 0
if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
