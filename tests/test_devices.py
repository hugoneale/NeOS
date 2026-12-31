#!/usr/bin/env python3
"""Paired devices (apps/link.p, boot/link.p).
peer: one NeOS and a second implementation of the protocol in Python (devices_peer.py), which also cheats.
two:  two NeOS joined by a cable, without a router: they find each other, the digits are the same, both say yes, they exchange status, text
      and a look, an agent answers only when it may, and after a restart they still know each other.
Run: tests/test_devices.py [--built] [peer|two]   (about 3 minutes; QEMU, numpy, Pillow and cryptography needed)"""
import os, re, socket, subprocess, sys, threading, time
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
from devices_peer import Peer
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
def until(q, mark, n=1, t=40):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def free_port():
    s = socket.socket(); s.bind(('127.0.0.1', 0)); p = s.getsockname()[1]; s.close(); return p
class Vm(Q):
    """each with its own monitor socket and debug log, so that two run in one test"""
    def __init__(self, name, extra, new=True):
        self.disk = 'build/dev-%s-test.img' % name
        if new: subprocess.run([sys.executable, 'tools/mkdisk.py', self.disk], check=True, stdout=subprocess.DEVNULL)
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
        self.sign_in(ACC); self.terminal()
def digits(q):
    m = re.findall(r'd3(\d{6})', q.dbg()); return int(m[-1]) if m else None

def peer():
    port = free_port()
    q = Vm('p', ['-device', 'virtio-net-pci,netdev=n0', '-netdev', 'user,id=n0,hostfwd=tcp:127.0.0.1:%d-:5870' % port])
    try:
        q.first(); p = Peer(port, b'python'); time.sleep(2)
        def refused():
            try:
                s = p.conn(); s.settimeout(4); s.sendall(b'P' + bytes(32)); return s.recv(1) == b''
            except OSError: return True
        check(refused(), 'nothing answers before the device is made visible')
        cmd(q, 'devices show'); check(until(q, 'd1'), 'visible')
        s, d = p.ask(cheat='commit')
        check(until(q, 'd6') and digits(q) is None, 'a third message that was not committed to is found out before any digits are shown'); s.close()
        cmd(q, 'devices show'); until(q, 'd1', 2); s, d = p.ask(); until(q, 'd3')
        check(digits(q) == d, 'both implementations show the same six digits (%06d)' % d); shot(q, 'dev-digits')
        p.yes(s, good=False); check(until(q, 'd6', 2), 'a wrong yes is refused'); s.close()
        cmd(q, 'devices show'); until(q, 'd1', 3); s, d = p.ask(); until(q, 'd3', 2)
        cmd(q, 'devices no'); check(p.rx(s, 1) == b'N' and 'd5' not in q.dbg(), 'no ends it on both sides'); s.close()
        cmd(q, 'devices show'); until(q, 'd1', 4); s, d = p.ask(); until(q, 'd3', 3)
        cmd(q, 'devices yes'); ok = p.their_yes(s); p.yes(s)
        check(ok and until(q, 'd5') and until(q, 'n1', 2), 'paired after a yes on both sides, and kept on the drive'); s.close(); time.sleep(1)
        # the guest calls the device with the larger key; with user networking it cannot call this one, so only we call
        import struct
        st = lambda: (1, struct.pack('<5Q', 12, 4096, 1000, 60, 0))
        out = p.talk([st(), (2, b'hello from python')])
        v = struct.unpack('<5Q', out[0][1][:40])
        check(out[0][0] == 1 and v[1] in range(400, 600) and 0 < v[2] < v[1], 'status comes back: %d of %d MiB, on for %d s' % (v[2], v[1], v[3]))
        def answer(word, t=40):
            """ask the agent, then look in until the answer with this word is there. A quick desktop
            answers while the question's own exchange still runs, a slow one some exchanges later"""
            out = p.talk([st(), (2, b'@quack what broke')]); end = time.time() + t
            while not any(k == 2 and word in m for k, m in out) and time.time() < end: time.sleep(1); out = out + p.talk([st()])
            return out
        time.sleep(2); out = answer(b'not allowed')
        check([m for k, m in out if k == 2 and b'not allowed' in m] != [], 'an agent does not answer another device at first')
        cmd(q, 'devices allow 1'); out = answer(b'panic')
        check([m for k, m in out if k == 2 and b'panic' in m] != [], 'with its user\'s leave it does: %r' % [m for k, m in out if k == 2])
        def dead(**kw):
            try: p.talk([st(), (2, b'EVIL')], **kw); return False
            except (OSError, EOFError): return True
        check(dead(kp=os.urandom(32)), 'without the shared key nothing is answered')
        check(dead(spoil=True), 'a changed frame ends the connection')
        cmd(q, 'devices send 1 good evening'); time.sleep(1); out = p.talk([st()])
        check((2, b'good evening') in out, 'a text typed there arrives here')
        cmd(q, 'devices'); cmd(q, 'cat Devices/python.txt', 3); shot(q, 'dev-peer')
        cmd(q, 'devices forget 1', 3); check(dead(), 'a forgotten device gets no answer')
        check(q.alive(), 'NeOS runs on')
    finally:
        open('build/dev-peer.log', 'w').write(q.dbg()); q.close()

def two():
    port = free_port()
    net = lambda i, how: ['-device', 'virtio-net-pci,netdev=n0,mac=52:54:00:12:34:%02x' % (0x60 + i), '-netdev', 'socket,id=n0,%s=127.0.0.1:%d' % (how, port)]
    a = Vm('a', net(1, 'listen')); time.sleep(1); b = Vm('b', net(2, 'connect'))
    def both(fa, fb=None):
        t = threading.Thread(target=fa, args=(a,)); u = threading.Thread(target=fb or fa, args=(b,)); t.start(); u.start(); t.join(); u.join()
    try:
        both(lambda q: q.first())
        time.sleep(8)                                          # four tries for a lease, then an address of its own
        cmd(a, 'devices show'); until(a, 'd1'); cmd(b, 'devices find'); check(until(b, 'f1', t=55), 'the searching one finds the visible one'); cmd(b, 'devices', 2); shot(b, 'dev-found')
        cmd(a, 'devices show')                                 # visible for two minutes from now on: a slow machine needs them
        cmd(b, 'devices pair 1'); ok = until(a, 'd3', t=90) and until(b, 'd3')
        check(ok and digits(a) == digits(b), 'two NeOS on one cable find each other and show the same digits: %s %s' % (digits(a), digits(b)))
        cmd(a, 'devices yes'); check('d5' not in a.dbg() + b.dbg(), 'one yes is not enough')
        cmd(b, 'devices yes'); check(until(a, 'd5', t=90) and until(b, 'd5'), 'paired after both')
        until(a, 't1', t=90); until(b, 't1', t=90); cmd(a, 'devices send 1 hello neighbour'); cmd(b, 'devices send 1 hello yourself'); time.sleep(8)
        both(lambda q: (cmd(q, 'ls Devices'), cmd(q, 'devices')))
        # the top bar has the tint of the look, and nothing is written in its middle while a window is not maximised: (248, 237, 237)
        # as NeOS comes, (237, 240, 249) in the look the agent makes. The dock no longer serves: its middle holds the apps' pictures
        px = lambda n: Image.open('build/dev-%s.png' % n).getpixel((1000, 20))
        near = lambda p, q: max(abs(i - j) for i, j in zip(p, q)) < 8                # it is glass: what lies behind moves it a little
        # A look that is tried goes back by itself after 20 seconds, and on a slow machine a typed line takes about as long. So nothing
        # is typed while a trial runs: "look keep" is typed ahead and only its Enter waits until the agent's look shows, and on the
        # other device the trial is watched instead of asking for it again
        shot(a, 'dev-before'); cmd(a, 'chat quack make it look like windows xp', 0); a.type('look keep')
        for i in range(30):
            shot(a, 'dev-two')
            if not near(px('two'), px('before')): break
            time.sleep(1)
        a.press('ret', settle=2); cmd(a, 'devices look 1'); time.sleep(8)
        cmd(b, 'devices'); shot(b, 'dev-offer'); shot(a, 'dev-two')
        took = False
        for i in range(6):                                     # the offer takes a while on a slow machine
            cmd(b, 'devices take', 0)
            for j in range(12):
                shot(b, 'dev-taken'); took = near(px('taken'), px('two'))
                if took: break
                time.sleep(1)
            if took: break
        check(took and not near(px('offer'), px('two')), 'an agent changed the look when asked, and the other device tries it: %s, %s, %s' % (px('offer'), px('two'), px('taken')))
        time.sleep(3); both(lambda q: q.close()); open('build/dev-a.log', 'w').write(a.dbg()); open('build/dev-b.log', 'w').write(b.dbg())
        a = Vm('a', net(1, 'listen'), new=False); time.sleep(1); b = Vm('b', net(2, 'connect'), new=False)
        both(lambda q: q.again()); until(a, 't1', t=90); until(b, 't1', t=90)
        both(lambda q: cmd(q, 'devices', 3)); shot(a, 'dev-again-a'); shot(b, 'dev-again-b')
        check('t1' in a.dbg() and 't1' in b.dbg(), 'after a restart they find each other again')
    finally:
        if fails:
            for q in (a, b): print(q.dbg()[-1500:])
        a.close(); b.close()

which = [w for w in sys.argv[1:] if w in ('peer', 'two')] or ['peer', 'two']
for w in which: globals()[w]()
print('%d failed' % len(fails) if fails else 'all device tests passed')
sys.exit(1 if fails else 0)
