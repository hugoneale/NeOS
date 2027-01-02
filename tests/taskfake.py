"""A desktop for the Task Manager as a program (tests/neos_run.py): files, windows, services and a performance monitor with made-up readings,
always the same ones. What it answers is what docs/APPS.md says under "What the Task Manager reads"."""
import math, os, struct, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(ROOT, 'tests'), os.path.join(ROOT, 'tools')]
import neos_run
A = dict(CALC=7, BROWSER=8, TASK=9)
Q = lambda v: struct.pack('<%dq' % len(v), *v)
NONE = -1
import re
APPS = {m[1]: int(m[2]) for f in ('apps/sdk.p', 'build/appreg.p') for m in re.finditer(r'^const (A_\w+) (\d+)', open(os.path.join(ROOT, f)).read(), re.M)}
WORDS = {}
NAMES = {APPS[k]: v for k, v in dict(A_BROWSER='Browser', A_TASK='Task Manager', A_FILES='Files', A_EDIT='Text Editor', A_TERM='Terminal', A_IMG='Image Viewer', A_VEGA='VEGA').items() if k in APPS}
AGENTS = ['Gremlin', 'Wrench', 'Quack', 'Sentry', 'Scout']

class Files:
    """the few files the program sees: numbers 1 and up, as apps/vfs.p numbers them"""
    def __init__(s):
        s.n = {}; s.v = 1; s.next = 1; s.part = b''
        s.make(0, '', 2); s.make(1, 'home', 2); s.make(2, 'neo', 2); s.docs = s.make(3, 'Documents', 2)
    def make(s, d, name, kind):
        i = s.next; s.next += 1; s.n[i] = [kind, d, name, b'']; s.v += 1; return i
    def find(s, name): return next((i for i, f in s.n.items() if f[2] == name), 0)
    def rows(s, w, d, room):
        ids = [i for i in sorted(s.n) if i >= max(w[0], 1)]; o = []
        for i in ids[:35]:
            k, p, nm, b = s.n[i]; x = nm.encode()[:32]
            o += [i, k, p, 0, len(b), len(b), 0, len(x)] + list(struct.unpack('<4q', x.ljust(32, b'\0'))) + [1, 0]
        return (ids[35] if len(ids) > 35 else 0), Q([min(len(ids), 35)] + o)
    def read(s, w, d, room): b = s.n[w[0]][3][w[1]:w[1] + min(room, w[2])] if w[0] in s.n else b''; return len(b), b
    def put(s, i, b): s.n[i][3] = b; s.v += 1; return 1
    def remove(s, w, d, room): s.v += 1; return 1 if s.n.pop(w[0], None) else 0

def wave(i, a, b, seed=0): return int(a + b * (0.5 + 0.3 * math.sin(i / 3.1 + seed) + 0.2 * math.sin(i / 1.3 + seed * 2)))

class Desk:
    def __init__(s, w=1280, h=840, monitor=True, cores=8, used=8, battery=True, files=None):
        s.fs, s.mon, s.cores, s.used, s.batt = files or Files(), monitor, cores, used, battery
        s.sec, s.seq, s.closed, s.raised, s.rec, s.stream, s.groups, s.hung, s.events = 2400, 1, [], [], 0, b'', 0, 0, []
        s.launched, s.did, s.recn = [], [], 0
        s.procs = [  # kind, pid, window, app, share, KiB, wakes, calls, files, start, ms, wait, draw, state
            (2, 3, 2, APPS['A_BROWSER'], 51, 312 * 1024, 41, 1383, 1258291, 60, 112000, 0, 1700, 1), (2, 4, 1, APPS['A_TASK'], 11, 63 * 1024, 2, 60, 0, 300, 9000, 0, 800, 1),
            (2, 5, 3, APPS['A_FILES'], 2, 18 * 1024, 1, 12, 0, 900, 1200, 0, 0, 0), (2, 6, 4, APPS['A_EDIT'], 1, 9 * 1024, 1, 8, 0, 1000, 700, 0, 0, 1),
            (1, -1, 5, APPS['A_IMG'], -1, 2048, -1, -1, -1, -1, -1, 0, 120, 1),
            (3, 8, 0, 2, 26, 41 * 1024, 12, 300, 300000, 1200, 30000, 0, -1, 1), (3, -1, 0, 0, 0, 6 * 1024, 0, 0, 0, -1, 0, 0, -1, 0),
            (0, 0, 0, 0, 31, 148 * 1024, 6, 0, 0, 0, 300000, 0, 4200, 1), (0, 9, 0, 1, 4, 6 * 1024, 33, 210, 0, 2, 9000, 0, -1, 1),
            (0, 10, 0, 2, 2, 9 * 1024, 8, 90, 0, 2, 4000, 0, -1, 1), (0, 11, 0, 3, 0, 4 * 1024, 86, 90, 0, 2, 1000, 0, -1, 1),
            (0, 12, 0, 4, 0, 3 * 1024, 4, 9, 0, 2, 100, 0, -1, 1), (0, -1, 0, 5, 1, 96 * 1024, 0, 0, 0, 0, 2000, 0, -1, 1)]
        for e in [(20, 1, 2, APPS['A_TASK'], 0), (660, 4, 2, APPS['A_BROWSER'], 19), (1500, 8, 3, 2, 0), (2100, 3, 0, 3, 200), (2372, 6, 2, APPS['A_BROWSER'], 0)]: s.event(*e)
        p = s.p = neos_run.Program.__new__(neos_run.Program)
        s.calls = dict(d_prf=s.prf, d_prf_do=s.do, app_name=s.name, agx_name=lambda w, d, r: s.say(AGENTS[w[0] % 5]), agx_have=lambda *a: 1, agx_count=lambda *a: 5,
            agx_state=lambda w, d, r: 2 if w[0] == 2 else 0, agx_mandate=lambda w, d, r: 1, d_wget=s.wget, d_wm_close=lambda w, d, r: s.closed.append(w[0]), wm_raise=lambda w, d, r: s.raised.append(w[0]),
            launch=lambda w, d, r: s.launched.append(w[0]) or 1, d_sysx=s.sysx, d_tasks=s.tasks, d_gget=lambda w, d, r: 1,
            d_vn_part=s.fs.rows, d_afs_read=s.fs.read, d_afs_put=lambda w, d, r: s.fs.put(w[0], d), vfs_make=lambda w, d, r: s.fs.make(w[0], d.decode('latin1'), w[1]),
            d_put_part=s.part, d_put_end=lambda w, d, r: s.fs.put(w[0], s.fs.part[:w[1]]), vfs_remove=s.fs.remove)
        s.calls = {k: (lambda f: lambda w, d, r: (lambda x: 0 if x is None else x)(f(w, d, r)))(f) for k, f in s.calls.items()}
        s.size = (w, h); env = neos_run.Program.env
        def envd():
            e = list(struct.unpack('<160q', env(p))); e[11], e[15] = 2 | 4 | 16 | 32 | 64 | 524288, s.fs.v; e[146] = APPS['A_TASK']; e[4] = p.ticks * 3 // 10
            for k, v in {0: 1, 1: 14, 2: 4000, 3: 753, 4: 120000000, 5: 84000000, 6: s.cores, 7: 86, 10: 1, 11: s.sec, 12: 1258291, 13: 104858, 14: 1200000, 15: 300000, 16: 2000,
                         27: 1, 28: 0, 30: 1 | 1 << 8, 31: 0}.items(): e[112 + k] = v
            return struct.pack('<160q', *e)
        s.envd = envd; p.env = envd
    def start(s, dark=False, dress=None):
        s.p.env = s.envd
        s.p.__init__('taskmgr', *s.size, desk=s.calls); s.shot = None
        import progshot
        s.shot = progshot.Shot(s.p, dark); s.p.key(0); return s
    def say(s, t): b = t.encode('latin1'); return len(b), b
    def name(s, w, d, r): return s.say(NAMES.get(w[0], 'App %d' % w[0]))
    def part(s, w, d, r): s.fs.part = (b'' if w[0] == 0 else s.fs.part) + d; return 1
    def wget(s, w, d, r): return {0: 1 if w[0] in [p[2] for p in s.procs] else 0, 6: 0, 8: 0}.get(w[1], 0)
    def sysx(s, w, d, r): return {34: 16 | 1 if s.batt else 0, 35: 250, 42: 1 | 1 << 8, 43: 1}.get(w[0], 0)
    def tasks(s, w, d, r):
        o, n = [], b''
        for k, pid, win, app, sh, kib, *_ in s.procs:
            t = {3: AGENTS[app % 5]}.get(k) or NAMES.get(app, 'App %d' % app)
            o += [k, sh, kib, 1, win, int(win > 0), app if k else 0, len(t)]; n += t.encode().ljust(32, b'\0')
        b = Q([len(s.procs), 1, 0, 0, 0, 0, 0, 0] + o) + n; return len(b), b
    def event(s, sec, kind, pk, app, val, x=0, y=0): s.events.append((len(s.events) + 1, sec, kind, pk, app, val, x, y))
    def prf(s, w, d, room):
        if not s.mon: return 0
        k, a = w[0], w[1]; o = b''
        if k == 0: o = Q([1, s.seq, s.sec, s.cores, s.used, 2000, 142, 2140, 1310, 4084, 18, 4 * 1048576 - 100000, 753 * 1024, 96 * 1024, 148 * 1024, 509 * 1024, -1,
                          1200000, 300000, 41, 850, 1258291, 104858, 3, 8100, 2900, 3800, 1400, 20, 1, 19000, 0])
        if k == 1: o = Q([([380, 220, 170, 120, 90, 70, 50, 40] * 8)[i] if i < s.used else -1 for i in range(s.cores)])
        if k == 2:
            r = []
            for i, p in enumerate(s.procs): r += [p[0], p[1], 1, p[2], p[3], *p[4:11], 9000 if s.hung == p[2] and p[2] else p[11], p[12], p[13], 0]
            o = Q([len(s.procs)] + r)
        if k == 3:
            which, rg = a & 255, a >> 8
            f = {0: lambda i: wave(i, 90, 80) + (230 if 17 < i < 23 else 0), 1: lambda i: 190 + i // 20, 2: lambda i: wave(i, 2e5, 9e5, 1), 3: lambda i: wave(i, 2e4, 1e5, 2), 4: lambda i: wave(i, 1e5, 2e6, 3), 5: lambda i: wave(i, 1e4, 5e5, 4),
                 6: lambda i: 3, 7: lambda i: wave(i, 6000, 3000)}.get(which, lambda i: wave(i, 400 / (which - 14), 300 / (which - 14), which))
            o = Q([int(f(i)) if rg == 0 or i > 20 else -1 for i in range(60)])
        if k == 4: o = Q([64] + sum(([wave(i, 2000, 1800) + (9000 if i == 20 else 0), wave(i, 3000, 1500, 1), wave(i, 1000, 600, 2), 2] for i in range(64)), []))
        if k == 5:
            e = [x for x in s.events if x[0] > a][:31]; o = Q([len(e), 0] + [v for x in e for v in x]) if e else b''
            if e: o = o.ljust(80, b'\0')
        if k == 6: o = Q([s.rec, s.recn, len(s.stream), 0, 2, 1, s.sec - s.recn, s.groups])
        if k == 7 and s.rec == 2: o = s.stream[a:a + min(room, 4032)]
        return len(o), o
    def do(s, w, d, room):
        s.did.append(tuple(w[:2])); op = w[0]
        if not s.mon: return -38
        if op == 1:
            if s.rec: return -16
            s.rec, s.groups, s.recn = 1, w[1], 0
        if op == 2 and s.rec == 1: s.rec = 2; s.stream = record(s.recn or 2160)
        if op == 4: s.rec, s.stream = 0, b''
        return 0
    def sees(s, t): return t in s.p.words().replace('\x85', '...')
    def at(s, t): return next((x, y) for x, y, v in s.p.texts() if v == t)
    def push(s, hit):
        """the control with this number, in its middle"""
        for i, x, y, w, h in s.p.hits():
            if i == hit: s.p.click(hit, x + w // 2, y + h // 2); return s
        for k, a, x, y, w, h, c, t in s.p.draw():
            if k in (5, 7) and a & 1023 == hit: s.p.click(hit, x + w // 2, y + 18); return s
        raise KeyError('no control %d; there are %s' % (hit, sorted({i for i, *_ in s.p.hits()})))
    def next(s, n=1):
        """n more seconds"""
        for _ in range(n): s.sec += 1; s.seq += 1; s.recn += s.rec == 1; s.p.tick(1, 1000)
        return s
    def read(s):
        """time enough to read a finished record"""
        for _ in range(4000):
            s.p.send(0)
            if s.rec != 2: return s
        raise AssertionError('the record was not read')

def record(n, late=(540, 55), job=(1080, 240), svc=1740):
    """a record as the kernel keeps it: Browser slows the pictures for 55 seconds, an agent works for four minutes, the sound service begins again"""
    B, T = APPS['A_BROWSER'], APPS['A_TASK']; W = lambda *v: struct.pack('<%dI' % len(v), *[int(x) & 0xffffffff for x in v])
    o = [W(0x50524631, 1, 127, n, 240, 8, 4 * 1048576 - 100000, 1, 0, *[0] * 7)]; piece = lambda t, *v: o.append(W(t | len(v) << 8, *v))
    for i in range(n):
        hot, ag = late[0] <= i < sum(late), job[0] <= i < sum(job)
        rows = [(2 | B << 8 | 3 << 16, 520 if hot else 30 + i % 5, 312000, 41, 1383, 100000, 31000 if hot else 1700), (0 | 0 << 8, 90 if hot else 30, 148000, 6, 0, 0, 4200), (2 | T << 8 | 4 << 16, 4, 63000, 2, 60, 0, 800), (0 | 1 << 8 | 9 << 16, 25 if hot else 4, 6000, 33, 210, 0, 0)]
        if ag: rows.append((3 | 2 << 8 | 8 << 16, 170, 41000, 12, 300, 300000, 0))
        piece(1, i, sum(r[1] for r in rows), 812000 if hot else 753000, 100000, 20000, 6200000 if hot and i < late[0] + 4 else 1000, 500, 30 if hot else 3, 34000 if hot else 8100, 16 if hot else 0, 2100, 1300, 4000, 18)
        for r in rows: piece(2, *r)
        if i == late[0] - 3: piece(3, i, 5, 2, B, 0, 0, 0)
        if i == late[0] + 1: piece(3, i, 4, 2, B, 34, 31000, 3000)
        if i == job[0]: piece(3, i, 8, 3, 2, 0, 0, 0)
        if i == sum(job): piece(3, i, 9, 3, 2, 0, 0, 0)
        if i == svc: piece(3, i, 3, 0, 3, 200, 0, 0)
    return b''.join(o)
