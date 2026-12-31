#!/usr/bin/env python3
"""Files and settings shared between paired devices, and revoking one (shell/hive.p, docs/DEVICES.md).
two:  two NeOS on one cable. Nothing moves while only one of them shares. Then files and a setting cross. The cable is pulled, both
      are changed (the same file on both, a file deleted on one and changed on the other, new files, a setting on each), the cable
      goes back: both end up the same, with both versions of the file that was changed twice. After a restart they still are.
      Then one revokes the other, and the revoked one gets nothing that is new.
peer: one NeOS and a second implementation in Python (devices_peer.py). What it is told by a device it shares with is checked: a
      path that leads out of the folder, contents that are not what was promised. A device revoked by one it shares with is forgotten.
full: a small drive filled to the last block after sharing began. A deletion from the other device is still taken over and noted on
      the drive, and after switching off without warning the deleted file has not come back.
Run: tests/test_sharing.py [--built] [two|peer|full]   (about 20 minutes; QEMU, Pillow and cryptography needed)
     --reuse keeps the two paired drives in build/ and starts from them the next time, for working on the later steps"""
import os, re, shutil, socket, struct, subprocess, sys, threading, time
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name); Image.open('build/%s.ppm' % name).convert('RGB').save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
def cmd(q, s, wait=2): q.typ(s); q.press('ret', settle=wait)
def until(f, t=60):
    end = time.time() + t
    while time.time() < end:
        if f(): return True
        time.sleep(0.5)
    return False
def free_port():
    s = socket.socket(); s.bind(('127.0.0.1', 0)); p = s.getsockname()[1]; s.close(); return p

class Vm(Q):
    """each with its own monitor socket and debug log, so that two run in one test"""
    def __init__(self, name, extra, new=True, size=()):
        self.disk = 'build/hive-%s-test.img' % name; self.name = name
        if new: subprocess.run([sys.executable, 'tools/mkdisk.py', self.disk, *size], check=True, stdout=subprocess.DEVNULL)
        pid = os.getpid; os.getpid = lambda: pid() * 10 + ord(name[-1]) % 10
        try: super().__init__(self.disk, kernel='build/neos-os.bin', extra=extra)
        finally: os.getpid = pid
    def first(self):
        self.wait_for('B', 1, 90); time.sleep(1)
        self.typ(PW); self.press('ret'); time.sleep(1); self.typ(PW); self.press('ret'); self.wait_for('p1', 1, 120); time.sleep(12)
        self.press('ret', settle=1); self.typ('hugo'); self.press('ret', settle=1); self.typ(ACC); self.press('ret', settle=1)
        for _ in range(4): self.press('ret', settle=1)
        self.login()
    def again(self):
        self.wait_for('A', 1, 90); time.sleep(1); self.typ(PW); self.press('ret'); self.wait_for('p1', 1, 120); time.sleep(12); self.login()
    def login(self):
        self.sign_in(ACC); self.key('meta_l', 't'); time.sleep(3); self.press('esc', settle=1)
    def mark(self, m, n=1, t=60): return until(lambda: self.count(m) >= n, t)
    # what the hive last said on the debug console: the sum with the numbers of files and of deleted entries, and how far it is with the other
    def sum(self):
        m = re.findall(r'\{h([a-q]{16}:\d:\d)\}', self.dbg()); return m[-1] if m else None
    def state(self):
        m = re.findall(r'\{s\d(\d)\}', self.dbg()); return int(m[-1]) if m else 0
    def cable(self, on): self.cmd('human-monitor-command', **{'command-line': 'set_link nic0 ' + ('on' if on else 'off')})
    def lum(self):
        """how bright the screen is, 0 to 255: dark mode takes a good part of it away"""
        shot(self, 'hive-px-' + self.name); return Image.open('build/hive-px-%s.png' % self.name).convert('L').resize((1, 1), Image.BOX).getpixel((0, 0))

def look(q, what, darker):
    """a look is on trial for 20 seconds and has to be kept within them, which a slow machine can miss: until it stays"""
    was = q.lum()
    for _ in range(3):
        # "look keep" is typed ahead and only its Enter waits until the look shows: on a slow machine typing it takes most of the time
        done = lambda: (q.lum() < was * 0.85) if darker else (q.lum() > was * 1.1)
        cmd(q, 'look ' + what, 0); q.typ('look keep'); until(done, 30); q.press('ret', settle=1); time.sleep(24)
        if done(): return
def same(a, b): return a.sum() is not None and a.sum() == b.sum() and a.state() == 3 and b.state() == 3
def settle(a, b, t=240):
    """both say they are in step and have the same sum, and the sums stay the same. On a slow machine one may take the other for away
    for a few seconds just then: it has to say again that they are in step"""
    ok = until(lambda: same(a, b), t)
    time.sleep(6)
    return ok and a.sum() == b.sum() and until(lambda: same(a, b), 60)

def two():
    port = free_port()
    net = lambda i, how: ['-device', 'virtio-net-pci,netdev=n0,id=nic0,mac=52:54:00:12:34:%02x' % (0x70 + i), '-netdev', 'socket,id=n0,%s=127.0.0.1:%d' % (how, port)]
    reuse = '--reuse' in sys.argv and all(os.path.exists('build/hive-%s-paired.img' % n) for n in 'ab')
    def both(fa, fb=None):
        t = threading.Thread(target=fa, args=(a,)); u = threading.Thread(target=fb or fa, args=(b,)); t.start(); u.start(); t.join(); u.join()
    def start(new):
        x = Vm('a', net(1, 'listen'), new=new); time.sleep(1); return x, Vm('b', net(2, 'connect'), new=new)
    if reuse:
        for n in 'ab': shutil.copy('build/hive-%s-paired.img' % n, 'build/hive-%s-test.img' % n)
        a, b = start(False)
    else:
        a, b = start(True)
    try:
        if reuse:
            both(lambda q: q.again()); a.mark('t1', t=120); b.mark('t1', t=120)
        else:
            both(lambda q: q.first()); time.sleep(8)
            cmd(a, 'devices show'); a.mark('d1'); cmd(b, 'devices find'); b.mark('f1', t=55); cmd(a, 'devices show')
            cmd(b, 'devices pair 1'); a.mark('d3', t=90); b.mark('d3')
            cmd(a, 'devices yes'); cmd(b, 'devices yes'); check(a.mark('d5', t=90) and b.mark('d5'), 'two NeOS are paired')
            a.mark('t1', t=90); b.mark('t1', t=90)
            if '--reuse' in sys.argv:
                time.sleep(5); both(lambda q: q.close())
                for n in 'ab': shutil.copy('build/hive-%s-test.img' % n, 'build/hive-%s-paired.img' % n)
                a, b = start(False); both(lambda q: q.again()); a.mark('t1', t=120); b.mark('t1', t=120)
        # ---- only one side shares: nothing moves
        cmd(a, 'devices share 1'); cmd(a, 'echo one > Shared/a.txt'); cmd(a, 'echo two > Shared/gone.txt'); cmd(a, 'echo three > Shared/kept.txt')
        until(lambda: (a.sum() or '').endswith(':3:0'), 30); time.sleep(15)
        check((a.sum() or '').endswith(':3:0') and b.sum() is None, 'while only one of them shares, the other gets nothing: %s, %s' % (a.sum(), b.sum()))
        # ---- both share: the files cross
        cmd(b, 'devices share 1')
        check(settle(a, b) and a.sum().endswith(':3:0'), 'when both share, the three files are on both: %s, %s' % (a.sum(), b.sum()))
        cmd(b, 'ls Shared'); cmd(b, 'cat Shared/kept.txt'); shot(b, 'hive-first')
        # ---- a setting crosses
        la, lb = a.lum(), b.lum(); look(a, 'dark 1', True)
        ok = settle(a, b); da, db = a.lum(), b.lum()
        check(ok and da < la * 0.85 and db < lb * 0.85, 'dark mode chosen on one is on both: brightness %d to %d, and %d to %d' % (la, da, lb, db))
        # ---- apart
        both(lambda q: q.cable(False))
        check(until(lambda: a.state() == 1 and b.state() == 1, 60), 'with the cable out each says the other is away')
        cmd(a, 'echo from a > Shared/a.txt'); cmd(a, 'echo only a > Shared/onlya.txt'); cmd(a, 'rm Shared/gone.txt'); cmd(a, 'rm Shared/kept.txt')
        cmd(b, 'echo from b and longer > Shared/a.txt'); cmd(b, 'cd Shared'); cmd(b, 'mkdir sub'); cmd(b, 'cd sub'); cmd(b, 'echo only b > onlyb.txt')
        cmd(b, 'cd /home/neo'); cmd(b, 'echo three and more > Shared/kept.txt')
        look(a, 'dark 0', False)
        time.sleep(8); sa, sb = a.sum(), b.sum()
        check(sa != sb and sa.endswith(':2:2') and sb.endswith(':4:0'), 'apart, each has its own changes: %s, %s' % (sa, sb))
        both(lambda q: q.cable(True))
        ok = settle(a, b, 400)
        check(ok, 'together again they end up the same: %s, %s' % (a.sum(), b.sum()))
        # a.txt and the other version of it, onlya.txt, sub/onlyb.txt, kept.txt (changed beats deleted); gone.txt stays deleted
        check(ok and a.sum().endswith(':5:1'), 'both versions of the file changed on both are kept, the changed file outlives its deletion, the deleted one stays deleted')
        ea, eb = a.lum(), b.lum()
        check(ea > da * 1.1 and eb > db * 1.1, 'the setting changed on one while apart is on both: brightness %d and %d' % (ea, eb))
        both(lambda q: (cmd(q, 'clear'), cmd(q, 'ls Shared'), cmd(q, 'cat Shared/a.txt'), cmd(q, 'devices', 3)))
        shot(a, 'hive-merged-a'); shot(b, 'hive-merged-b')
        merged = a.sum()
        # ---- a restart
        time.sleep(4); both(lambda q: q.close()); open('build/hive-a1.log', 'w').write(a.dbg()); open('build/hive-b1.log', 'w').write(b.dbg())
        a, b = start(False); both(lambda q: q.again())
        ok = settle(a, b)
        check(ok and a.sum() == merged, 'after a restart both still have it all, and nothing is sent again: %s' % a.sum())
        # ---- revoked
        n = a.count('n1'); cmd(a, 'devices revoke 1', 3)
        check(a.mark('n1', n + 1, 30), 'the revoked device is forgotten at once')
        cmd(a, 'echo not for b > Shared/secret.txt'); cmd(b, 'echo from the lost one > Shared/lost.txt')
        until(lambda: b.state() == 1, 60); time.sleep(45)
        sa, sb = a.sum(), b.sum()
        # the one that revoked shares with nobody now, so its folder is only a folder: the new file in it is not even listed
        check(sa.endswith(':5:1') and sb.endswith(':6:1') and b.state() == 1,
              'a revoked device gets nothing new, and nothing is taken from it: %s, %s' % (sa, sb))
        cmd(a, 'devices', 3); cmd(b, 'devices', 3); cmd(b, 'ls Shared'); shot(a, 'hive-revoked-a'); shot(b, 'hive-revoked-b')
        check(a.alive() and b.alive(), 'both run on')
    finally:
        open('build/hive-a.log', 'w').write(a.dbg()); open('build/hive-b.log', 'w').write(b.dbg())
        if fails:
            for q in (a, b): print(re.findall(r'\{[hsvx][^}]*\}', q.dbg())[-40:])
        a.close(); b.close()

# ---- the second implementation: what goes over the wire, written again in Python
M = 2**64 - 1
def cid(data):
    """what is in a file as two numbers (shr_hash in shell/hive.p)"""
    a, b = 0xcbf29ce484222325, 0x9e3779b97f4a7c15
    for x in data:
        a = ((a ^ x) * 0x100000001b3) & M; b = ((b ^ x) * 0xff51afd7ed558ccd) & M; b ^= b >> 31
    a = ((a ^ len(data)) * 0x100000001b3) & M; b = ((b ^ len(data)) * 0xff51afd7ed558ccd) & M; b ^= b >> 29
    return a or 1, b
STATUS = (1, struct.pack('<6Q', 12, 4096, 1000, 60, 0, 0))
def head(sm=(1, 2)): return (4, struct.pack('<4Q', 1, sm[0], sm[1], 0) + bytes(768))
def entry(path, data, t=20270101000000, dev=77, gone=False, size=None, ident=None, was=0):
    """was: the first number of the version this one came from"""
    i = ident or cid(data)
    return (4, struct.pack('<14Q', 3, 2 | 1 if gone else 1, t, dev, len(data) if size is None else size, i[0], i[1], was, 0, 0, 0, 0, 0, len(path)) + path)
def data(ident, off, total, chunk): return (4, struct.pack('<6Q', 6, ident[0], ident[1], off, total, len(chunk)) + chunk)
def revoked(key, n=1): return (4, struct.pack('<Q', 2) + key + struct.pack('<Q', n) + bytes(40 * 15))
def records(out):
    """the shared records in what a device said: (type, words, bytes)"""
    return [(struct.unpack('<Q', m[:8])[0], m) for k, m in out if k == 4]

def peer():
    from devices_peer import Peer
    port = free_port()
    q = Vm('p', ['-device', 'virtio-net-pci,netdev=n0,id=nic0', '-netdev', 'user,id=n0,hostfwd=tcp:127.0.0.1:%d-:5870' % port])
    try:
        q.first(); time.sleep(2)
        lost, mine = Peer(port, b'lost'), Peer(port, b'mine')
        # the device with the smaller key makes the connections, and NeOS cannot reach this side through QEMU's user network: it would
        # take the Python device for gone each time it tried. Keys that start with a zero byte make this side the caller
        from devices_peer import X25519PrivateKey, raw
        for p in (lost, mine):
            while p.pub[0] != 0: p.key = X25519PrivateKey.generate(); p.pub = raw(p.key.public_key())
        for i, p in enumerate((lost, mine)):
            cmd(q, 'devices show'); q.mark('d1', i + 1); s, d = p.ask(); q.mark('d3', i + 1)
            cmd(q, 'devices yes'); ok = p.their_yes(s); p.yes(s); q.mark('d5', i + 1); s.close(); time.sleep(1)
        check(q.count('d5') == 2, 'two devices written in Python are paired')
        def talk(p, msgs=()):
            out = p.talk([STATUS, *msgs]); time.sleep(1.5); return records(out)
        def dead(p):
            try: p.talk([STATUS]); return False
            except (OSError, EOFError): return True
        good = b'from python\n'; gid = cid(good)
        check(talk(mine, [head(), entry(b'early.txt', good)]) == [] and talk(mine) == [], 'a paired device that is not shared with is told nothing and nothing is taken from it')
        cmd(q, 'devices share 2'); time.sleep(2)
        # ---- a file from the Python side: offered, asked for, sent
        got = []
        def give(ents, files, rounds=8):
            """offer entries and answer what is asked for from files (by contents number); what the device said meanwhile goes to got"""
            for _ in range(rounds):
                rs = talk(mine, [head(), *ents]); got.extend(rs)
                for t, m in rs:
                    if t == 5:
                        i0, i1, off = struct.unpack('<3Q', m[8:32])
                        if (i0, i1) in files:
                            body = files[(i0, i1)]; rs2 = talk(mine, [data((i0, i1), off, len(body), body[off:off + 1000])]); got.extend(rs2)
        give([entry(b'hello.txt', good)], {gid: good})
        check(q.sum() is not None and q.sum().endswith(':1:0'), 'a file offered by the Python device is asked for and taken: %s' % q.sum())
        check(any(t == 1 for t, m in got) and any(t == 5 for t, m in got), 'the device says how things are with it, and asks for the contents')
        # ---- what must not be taken
        evil = b'not wanted\n'; eid = cid(evil); got.clear()
        bad = [entry(b'../../etc/evil.txt', evil), entry(b'/etc/evil.txt', evil), entry(b'sub/../../evil.txt', evil), entry(b'a//b.txt', evil), entry(b'./x.txt', evil),
               entry(b'n' * 40 + b'.txt', evil), entry(b'big.bin', evil, size=3 << 20), entry(b'ctl\x07.txt', evil)]
        give(bad, {eid: evil}, rounds=4)
        check(not any(t == 5 for t, m in got) and q.sum().endswith(':1:0'), 'paths that leave the folder, names it cannot hold and a file over the limit are not asked for')
        got.clear(); give([entry(b'liar.txt', good, ident=eid, size=len(good))], {eid: good}, rounds=5)
        check(any(t == 5 for t, m in got) and q.sum().endswith(':1:0'), 'contents that are not what the entry promised are thrown away')
        st = struct.pack('<Q', 1) + struct.pack('<3Q', 1, 2, 0) + struct.pack('<3Q', 99, 20270101000000, 77) * 32     # every setting 99
        talk(mine, [(4, st)]); time.sleep(2)
        check(q.alive(), 'setting values it does not know are not taken')
        # ---- a file from the NeOS side
        cmd(q, 'echo made in neos > Shared/vm.txt'); q.mark(':2:0}', t=30); got.clear()
        for _ in range(6): got.extend(talk(mine, [head()]))
        ents = {m[112:112 + struct.unpack('<Q', m[104:112])[0]]: struct.unpack('<12Q', m[8:104]) for t, m in got if t == 3}
        check(b'vm.txt' in ents and b'hello.txt' in ents, 'the device lists its files: %s' % sorted(ents))
        body = b''
        if b'vm.txt' in ents:
            e = ents[b'vm.txt']; rs = talk(mine, [(4, struct.pack('<4Q', 5, e[4], e[5], 0))]); rs += talk(mine)
            for t, m in rs:
                if t == 6: body = m[48:48 + struct.unpack('<Q', m[40:48])[0]]
            check(body == b'made in neos' and cid(body) == (e[4], e[5]), 'its contents come when asked for, and both implementations work out the same number for them: %r' % body)
        cmd(q, 'clear'); cmd(q, 'ls Shared'); cmd(q, 'cat Shared/hello.txt'); cmd(q, 'devices', 3); shot(q, 'hive-peer')
        # ---- revoked by a device it shares with
        check(not dead(lost), 'the other paired device still gets an answer')
        talk(mine, [head(), revoked(lost.other and lost.pub)]); q.mark('{x0}', t=20); time.sleep(3)
        check('{x0}' in q.dbg() and dead(lost), 'a device revoked on one device is forgotten by the one that shares with it')
        check(not dead(mine), 'the one that said so is still paired')
        cmd(q, 'devices revoke 1', 4)
        check(dead(mine), 'revoked here, it gets no answer either')
        # ---- a device that hangs up the moment it has said yes: its yes and the end of the connection reach NeOS together, and NeOS,
        # which said yes first, must still take the yes (boot/link.p ln_compare asked "any bytes?" and then "still connected?")
        quick = 0
        for i in range(8):
            p = Peer(port, b'quick%d' % i)
            while p.pub[0] != 0: p.key = X25519PrivateKey.generate(); p.pub = raw(p.key.public_key())
            d1, d3, d5, d6 = (q.count(m) for m in ('d1', 'd3', 'd5', 'd6'))
            cmd(q, 'devices show', 1); q.mark('d1', d1 + 1, 30); s, d = p.ask(); q.mark('d3', d3 + 1, 30)
            cmd(q, 'devices yes', 0.3); p.their_yes(s); p.yes(s); s.close()
            until(lambda: q.count('d5') > d5 or q.count('d6') > d6, 30)
            if q.count('d5') > d5: quick += 1; cmd(q, 'devices forget 1', 1)
            time.sleep(1.5)
        check(quick == 8, 'a device that hangs up the moment it has said yes is paired all the same: %d of 8 times' % quick)
        check(q.alive(), 'NeOS runs on')
    finally:
        open('build/hive-peer.log', 'w').write(q.dbg()); q.close()

def pair(q, port, names):
    """Python devices paired with q. They take keys that start with a zero byte: the device with the smaller key makes the
    connections, and NeOS cannot reach this side through QEMU's user network, so it would take a Python device for gone"""
    from devices_peer import Peer, X25519PrivateKey, raw
    ps = [Peer(port, n) for n in names]
    for i, p in enumerate(ps):
        while p.pub[0] != 0: p.key = X25519PrivateKey.generate(); p.pub = raw(p.key.public_key())
        cmd(q, 'devices show'); q.mark('d1', i + 1); s, d = p.ask(); q.mark('d3', i + 1)
        cmd(q, 'devices yes'); p.their_yes(s); p.yes(s); q.mark('d5', i + 1); s.close(); time.sleep(1)
    return ps

def full():
    """a drive that fills up after sharing began: what is shared is still noted on it, and a deleted file does not come back"""
    port = free_port()
    net = ['-device', 'virtio-net-pci,netdev=n0,id=nic0', '-netdev', 'user,id=n0,hostfwd=tcp:127.0.0.1:%d-:5870' % port]
    q = Vm('f', net, size=['room=800'])
    last_w = lambda: (re.findall(r'W(\d)', q.dbg()) or ['0'])[-1]
    try:
        q.first(); time.sleep(2); mine, = pair(q, port, [b'mine'])
        cmd(q, 'devices share 1'); time.sleep(2)
        one, two = b'stays\n', b'goes\n'; files = {cid(one): one, cid(two): two}
        def say(ents, rounds=8):
            for _ in range(rounds):
                rs = records(mine.talk([STATUS, head(), *ents])); time.sleep(1.5)
                for t, m in rs:
                    if t == 5:
                        i0, i1, off = struct.unpack('<3Q', m[8:32]); body = files[(i0, i1)]
                        mine.talk([STATUS, data((i0, i1), off, len(body), body[off:off + 1000])]); time.sleep(1.5)
        say([entry(b'stays.txt', one), entry(b'goes.txt', two)])
        check((q.sum() or '').endswith(':2:0'), 'two files are shared: %s' % q.sum())
        # copies of a picture until one no longer fits ('W5': files are not saved and the drive is full)
        for i in range(60):
            cmd(q, 'cp Pictures/photo.bmp fill%d' % i, 1)
            if i % 3 == 2 and until(lambda: last_w() == '5', 12): break
        check(until(lambda: last_w() == '5', 120), 'the drive is full')
        n = q.count('{v1}')
        say([entry(b'goes.txt', b'', t=20270102000000, gone=True, ident=(12345, 0), was=cid(two)[0]), entry(b'stays.txt', one)], rounds=4)
        check((q.sum() or '').endswith(':1:1'), 'a deletion is taken over on the full drive: %s' % q.sum())
        check(q.mark('{v1}', n + 1, 30) and q.dbg().rfind('{v0}') < q.dbg().rfind('{v1}'), 'and the list of what is shared is still written to the drive')
        was = q.sum(); cmd(q, 'devices', 3); shot(q, 'hive-full'); time.sleep(8); q.close()      # switched off without warning
        q = Vm('f', net, new=False); q.again()
        check(until(lambda: q.sum() == was, 60), 'after a restart the deleted file has not come back: %s, before %s' % (q.sum(), was))
        cmd(q, 'ls Shared'); shot(q, 'hive-full-again')
    finally:
        open('build/hive-full.log', 'w').write(q.dbg()); q.close()

which = [w for w in sys.argv[1:] if w in ('peer', 'two', 'full')] or ['two', 'peer', 'full']
for w in which: globals()[w]()
print('%d failed' % len(fails) if fails else 'all hive tests passed')
sys.exit(1 if fails else 0)
