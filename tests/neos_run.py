"""A NeOS program (build/prog/<name>.bin) as a process of the machine the tests run on: its own bytes, unchanged. Where it
asks the kernel (int 0x80) it stops, Linux does nothing, and this file answers. So a program's window can be tested in seconds, without a virtual machine: a
test plays the desktop. It sends keys, clicks and time, looks at what the program draws, and gives the answers of the desktop's calls it cares for;
the others get 0. What it shows nothing about is the kernel and the desktop themselves: that is what the tests that boot NeOS are for.

  p = Program('browser', w=900, h=700); p.calls['page_ask'] = lambda a, data, room: 1
  p.key(13); p.click(5, x, y); p.tick(10); p.texts(); p.hits(); p.close()"""
import ctypes, os, re, resource, signal, struct, sys, tempfile, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
PT_TRACEME, PT_SYSEMU, PT_GETREGS, PT_SETREGS, PT_SETOPTIONS, PT_STEP = 0, 31, 12, 13, 0x4200, 9
REGS = 'r15 r14 r13 r12 rbp rbx r11 r10 r9 r8 rax rcx rdx rsi rdi orig_rax rip cs eflags rsp ss fs_base gs_base ds es fs gs'.split()
libc = ctypes.CDLL(None, use_errno=True)
libc.ptrace.argtypes = [ctypes.c_long, ctypes.c_long, ctypes.c_void_p, ctypes.c_void_p]; libc.ptrace.restype = ctypes.c_long
class Died(Exception): pass

def calls():
    """the desktop's calls by number: 0 the state, then those of prog/desk.txt in their order"""
    import gendesk
    return {o[0]: i for i, o in enumerate(gendesk.ops, 1)}

class Program:
    def __init__(self, name, w=900, h=700, stack=4 << 20, desk=None):
        d = bytearray(open(os.path.join(ROOT, 'build', 'prog', name + '.bin'), 'rb').read())
        magic, one, code, data, cb, db = struct.unpack_from('<4I2Q', d)
        assert magic == 0x5253554e
        # the data the program has when it starts; the rest of it is there only once it asked for it (system call 4096), as in NeOS
        self.prog, self.db, self.at = name, db, None
        self.top = db + data + 4095 & -4096; self.have = set()
        head = struct.pack('<4sBBBB8xHHIQQQIHHHHHH', b'\x7fELF', 2, 1, 1, 0, 2, 62, 1, cb + 32, 64, 0, 0, 64, 56, 2, 0, 0, 0)
        ph = struct.pack('<IIQQQQQQ', 1, 5, 4096, cb, cb, len(d), len(d), 4096) + struct.pack('<IIQQQQQQ', 1, 6, 0, db, db, 0, data, 4096)
        self.dir = tempfile.mkdtemp(); f = os.path.join(self.dir, name)
        open(f, 'wb').write((head + ph).ljust(4096, b'\0') + d); os.chmod(f, 0o755)
        self.w, self.h, self.ticks, self.t0 = w, h, 100, 0
        self.hm, self.day, self.mouse, self.clip = 9 * 100 + 41 + 1, 20000, 0, b''
        self.clip, self.clips = b'', 0
        self.list, self.log, self.said, self.calls, self.dead, self.draws, self.asks = b'', [], b'', dict(desk or {}), None, 0, 0
        self.num = calls(); self.name = {v: k for k, v in self.num.items()}
        self.pid = os.fork()
        if not self.pid:
            resource.setrlimit(resource.RLIMIT_STACK, (stack + 65536, stack + 65536)); libc.ptrace(PT_TRACEME, 0, None, None); os.execve(f, [f], {})
        os.waitpid(self.pid, 0)
        libc.ptrace(PT_SETOPTIONS, self.pid, None, 0x100000)      # it ends when the test does
        self.mem = os.open('/proc/%d/mem' % self.pid, os.O_RDWR)
        self.regs = (ctypes.c_uint64 * len(REGS))()
        self.run(None)
    # ---- the process
    def get(self, a, n): return os.pread(self.mem, n, a)
    def put(self, a, b): os.pwrite(self.mem, b, a)
    def reg(self, k, v=None):
        i = REGS.index(k)
        if v is not None: self.regs[i] = v & (2 ** 64 - 1)
        return self.regs[i]
    def run(self, r):
        """on from the call that waits, with the answer r, to the next that waits for the desktop (system call 10 that may sleep)"""
        while True:
            if r is not None:
                self.reg('rax', r); libc.ptrace(PT_SETREGS, self.pid, None, ctypes.addressof(self.regs))
            libc.ptrace(PT_SYSEMU, self.pid, None, None)
            _, st = os.waitpid(self.pid, 0)
            if os.WIFEXITED(st) or os.WIFSIGNALED(st): self.dead = 'ended (%d)' % st; raise Died(self.dead)
            libc.ptrace(PT_GETREGS, self.pid, None, ctypes.addressof(self.regs))
            if os.WSTOPSIG(st) != signal.SIGTRAP: raise Died(self.why(os.WSTOPSIG(st)))
            nr, a1, a2, a3 = (self.reg(k) for k in ('orig_rax', 'rdi', 'rsi', 'rdx'))
            self.asks += 1; r = 0
            if nr == 0: self.dead = 'exit %d' % a1; os.kill(self.pid, 9); os.waitpid(self.pid, 0); raise Died(self.dead)
            elif nr == 1: self.said += self.get(a2, a3); r = a3
            elif nr == 6: self.ticks += 0 if self.t0 else 1; r = int(time.time() * 100) - self.t0 if self.t0 else self.ticks
            elif nr == 8: r = 0
            elif nr == 9: self.list = self.get(a1, a2); self.draws += 1
            elif nr == 11: r = self.textw(a1, self.get(a2, a3))
            elif nr == 21: r = self.desk(a1, a2, a3)
            elif nr == 4096: self.room(a1, a3)
            elif nr == 54 and 'pix_rows' in self.calls: r = self.calls['pix_rows'](a1, a2, a3, self.reg('r10'))      # a picture's rows, taken by the kernel (kernel/game.p)
            elif nr == 10:
                if a3 == 1 or a2 == 1: self.slot = a1; return
            else: r = -38
    def room(self, a, e):
        """the pages from a to e that are not there yet: the program makes the system call for them itself, Linux's own (mmap)"""
        old = list(self.regs); a = max(a & -4096, self.top); e = e + 4095 & -4096
        here = old[REGS.index('rip')] - 2; was = self.get(here, 2); self.put(here, b'\x0f\x05')      # NeOS is asked with int 0x80, which on Linux knows no addresses this high
        while a < e:
            z = a
            while z < e and z not in self.have: z += 4096
            if z > a:
                self.have.update(range(a, z, 4096))
                for k, v in (('rip', here), ('rax', 9), ('orig_rax', -1), ('rdi', a), ('rsi', z - a), ('rdx', 3), ('r10', 0x32), ('r8', -1), ('r9', 0)): self.reg(k, v)
                libc.ptrace(PT_SETREGS, self.pid, None, ctypes.addressof(self.regs))
                for _ in range(2): libc.ptrace(PT_STEP, self.pid, None, None); os.waitpid(self.pid, 0)      # out of the call it stands in, and then its own
                libc.ptrace(PT_GETREGS, self.pid, None, ctypes.addressof(self.regs)); assert self.reg('rax') == a, 'mmap: %#x' % self.reg('rax')
            a = z + 4096
        self.put(here, was)
        for i, v in enumerate(old): self.regs[i] = v
    def why(self, sig):
        rip = self.reg('rip'); s = 'signal %d at %#x, stack %#x' % (sig, rip, self.reg('rsp'))
        f, bp = [], self.reg('rbp')
        for _ in range(30):
            b = self.get(bp, 16) if bp else b''
            if len(b) < 16: break
            bp, ra = struct.unpack('<2Q', b); f.append(ra)
        self.dead = s; self.frames = [rip] + f
        os.kill(self.pid, 9); os.waitpid(self.pid, 0)
        return s + ' called from ' + ' '.join('%#x' % x for x in f)
    def textw(self, font, s): return 8 * len(s)
    def static(self, name):
        """where a static of the program lies: they follow each other in the order of its source, build/prog/<name>.p"""
        if self.at is None:
            self.at, x = {}, self.db + 16
            for n, k in re.findall(r'^static (\w+) (\w+)', open(os.path.join(ROOT, 'build', 'prog', self.prog + '.p')).read(), re.M): self.at[n] = x; x += (int(k, 0) + 15) & -16
        return self.at[name]
    def console(self):
        """what the page's scripts said, and what stopped them (apps/webwin.p, WWL)"""
        return self.get(self.static("WWL") + 8, self.word("WWL", 0)).decode("latin1")
    def word(self, name, i): return struct.unpack('<q', self.get(self.static(name) + 8 * i, 8))[0]
    # ---- the desktop
    def desk(self, op, a, n):
        name = self.name.get(op, '?'); b = self.get(a, 64); w = struct.unpack('<8q', b)
        if op == 0: self.put(a, self.env()); return 1
        if name == 'd_clip_get': o = self.clip[w[0]:w[0] + w[6]]; self.put(a + 64, o); return len(self.clip)
        data = self.get(a + 64, w[7]) if 0 < w[7] <= 4096 else b''
        if name == 'd_clip_set': self.clip = self.clip[:w[0]] + data; self.clips += 1; return 1
        f = self.calls.get(name); self.log.append(name)
        if f is None: return 0
        r = f(w[:6], data, w[6])
        if isinstance(r, tuple): r, out = r; self.put(a + 64, out[:w[6]])
        return r
    def env(self):
        e = [0] * 160
        e[:9] = [1, self.w, self.h, 1, self.ticks // 3, self.hm, self.day, 1920, 1080]      # shell/deskcalls.p, ud_env
        e[14], e[144], e[147] = 24, self.clips, self.mouse
        for i in range(32): e[80 + i] = -1
        return struct.pack('<160q', *e)
    def send(self, *e):
        """an event, and what the program does with it, to where it waits again"""
        self.put(self.slot, struct.pack('<4q', *(list(e) + [0] * (4 - len(e))))); self.run(1); return self
    def key(self, c, mods=0): return self.send(2, c, mods)
    def type(self, s):
        for c in s: self.key(ord(c))
        return self
    def click(self, hit, x, y): return self.send(3, hit, x, y)
    def tick(self, n=1, ms=70):
        for _ in range(n): self.ticks += ms // 10; self.send(5)
        return self
    def press(self, x, y):
        """a click at a place of the window, on whatever took it last in the picture"""
        k = 0
        for i, a, b, w, h in self.hits():
            if a <= x < a + w and b <= y < b + h: k = i
        return self.click(k, x, y)
    # ---- what it draws
    def draw(self):
        """the entries of the drawing list: (what, its number, x, y, w, h, the last word, text)"""
        o, i, l = [], 0, self.list
        while i + 40 <= len(l):
            v, x, y, d, c = struct.unpack_from('<Q2qQQ', l, i); i += 40
            n = (v >> 16) & 65535 if v & 255 in (3, 5, 26) or (v >> 16) & 65535 else 0
            t = l[i:i + n].decode('latin1'); i += (n + 7) // 8 * 8
            o.append((v & 255, v >> 32, x, y, d >> 16 & 65535, d & 65535, c, t))
        return o
    def raw(self, t): return t.encode('latin1')
    def texts(self): return [(x, y, t) for k, a, x, y, w, h, c, t in self.draw() if t and k != 26]
    def console(self):
        """what the page's scripts said, and what stopped them (apps/webwin.p, WWL)"""
        return self.get(self.static("WWL") + 8, self.word("WWL", 0)).decode("latin1")
    def words(self): return ' '.join(t for _, _, t in sorted(((y, x, t) for x, y, t in self.texts())))
    def hits(self): return [(a, x, y, w, h) for k, a, x, y, w, h, c, t in self.draw() if k == 6]
    def boxes(self, rgb): return [(x, y, w, h) for k, a, x, y, w, h, c, t in self.draw() if k == 2 and c & 0xffffff == rgb]
    def close(self):
        if not self.dead:
            os.kill(self.pid, 9); os.waitpid(self.pid, 0); self.dead = 'closed'
        os.close(self.mem)
        for f in os.listdir(self.dir): os.remove(os.path.join(self.dir, f))
        os.rmdir(self.dir)

class Net:
    """the network behind page_ask, page_state and the others, from a function: serve(method, url, headers, body) -> (status, headers, body)"""
    def __init__(self, p, serve):
        self.serve, self.with_, self.got, self.ans, self.shelf_, self.new = serve, {}, [], b'', {0: b'', 1: b''}, b''
        self.jar, self.jarnew = b'', b''
        for k in 'ask state size part add shelf shelve shelved random first keep save sites site'.split(): p.calls['page_' + k] = getattr(self, k)
    def add(self, w, d, room):
        k = w[0]
        if k == 0: self.with_ = {'lines': []}
        elif k == 5: self.with_['lines'].append(d.decode('latin1'))
        else: self.with_[k] = self.with_.get(k, b'') + d
        return 1
    def ask(self, w, d, room):
        x = self.with_; h = {}
        for l in x.get('lines', []): a, _, b = l.partition(':'); h[a.strip().lower()] = b.strip()
        if x.get(1): h['cookie'] = x[1].decode()
        if x.get(2): h['origin'] = x[2].decode()
        body = x.get(6, x.get(3, b'')); m = x.get(4, b'POST' if x.get(2) and not x.get(4) else b'GET').decode()
        self.got.append((m, d.decode(), h, body))
        st, hs, b = self.serve(m, d.decode(), h, body)
        self.ans = ('HTTP/1.1 %d OK\r\n' % st + ''.join('%s: %s\r\n' % kv for kv in hs) + '\r\n').encode() + b
        return 1
    def state(self, w, d, room): return 10
    def size(self, w, d, room): return len(self.ans)
    def part(self, w, d, room): o = self.ans[w[0]:w[0] + room]; return len(o), o
    def sites(self, w, d, room): o = self.jar[w[0]:w[0] + room]; return len(o), o
    def site(self, w, d, room):
        if w[0] == -1: self.jarnew = b''
        elif w[0] == -2: self.jar = self.jarnew
        else: self.jarnew += d
        return 1
    def shelf(self, w, d, room): o = self.shelf_[w[0]][w[1]:w[1] + room]; return len(o), o
    def shelve(self, w, d, room):
        if w[1] < 0: self.new = b''
        else: self.new += d
        return 1
    def shelved(self, w, d, room): self.shelf_[w[0]] = self.new; return 1
    def random(self, w, d, room): return room, os.urandom(room)
    def first(self, w, d, room): return 0
    def keep(self, w, d, room): return 1
    def save(self, w, d, room): return 1
