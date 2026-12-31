#!/usr/bin/env python3
"""Work traces in the booted OS (apps/traces.p, roadmap E.3), where the Text Editor is a program outside the kernel and tells the
desktop about a save through a desktop call (prog/desk.txt, d_tr_saved). In QEMU on a fresh sealed drive: before "notice my work" a
file is edited and saved and nothing is kept; after it the same steps are in /home/neo/Engram/work.txt, read from the drive with the
independent reference, with names and times and none of the words typed into the file.
Run: python3 tests/test_os_work.py [--built]   (about 6 minutes without hardware virtualisation)"""
import os, re, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
import nesecure_ref as ns
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PW, ACC, D = 'NeOS-Quantum-2026', 'hugopass123', 'build/work-test.img'
fails = []
def check(ok, what, why=''):
    print(('PASS ' if ok else 'FAIL ') + what + ('' if ok else '  ' + repr(why)), flush=True)
    if not ok: fails.append(what)

class Drive:
    """NeFS as kernel/nefs.p lays it out, read from the image (as in tests/test_files.py)"""
    def __init__(s, path):
        s.d = open(path, 'rb').read(); s.key = ns.unlock(s.d[:512], PW.encode()); s.sup = struct.unpack('<12Q', s.block(0)[:96])
    def block(s, b):
        e, p = ns.v2_places(b); t = ns.v2_open(s.key, b, s.d[e:e + 128], s.d[p:p + 4096])
        assert t is not None, 'block %d does not open' % b
        return t
    def inode(s, i): return struct.unpack('<16Q', s.block(s.sup[4] + i // 32)[i % 32 * 128:][:128])
    def data(s, i):
        n = s.inode(i); size = n[1]; ptr = list(n[3:13]); cnt = (size + 4095) // 4096
        if cnt > 10: ptr += struct.unpack('<512Q', s.block(n[13]))
        return b''.join(s.block(b) if b else bytes(4096) for b in ptr[:cnt])[:size]
    def files(s, i=1, at=''):
        out, d = {}, s.data(i)
        for o in range(0, len(d), 64):
            ino, t = struct.unpack('<2Q', d[o:o + 16])
            if not ino: continue
            p = at + '/' + d[o + 16:o + 16 + (t >> 8 & 255)].decode()
            if t & 255 == 2: out.update(s.files(ino, p))
            else: out[p] = s.data(ino)
        return out

def saved(q):
    """wait until everything so far is on the drive: no further save for ten seconds after the last one"""
    last = time.time(); n = q.dbg().count('S0'); done = 0
    while time.time() - last < (10 if done else 120):
        time.sleep(0.5); c = q.dbg().count('S0')
        if c > n: n, done, last = c, 1, time.time()
def line(q, text): q.typ(text); q.press('ret', settle=1.5)
def edit(q, name, words):
    """from the Terminal: open the file in the Editor, type, save, close the Editor"""
    line(q, 'edit ' + name); time.sleep(6); q.typ(words); time.sleep(1); q.key('ctrl', 's'); time.sleep(3); q.key('alt', 'f4'); time.sleep(3)

SECRET = 'the words in the file'
subprocess.run([sys.executable, 'tools/mkdisk.py', D], check=True, stdout=subprocess.DEVNULL)
q = Q(D, kernel='build/neos-os.bin')
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC); q.key('meta_l', 't'); time.sleep(3); q.press('esc', settle=1)
    edit(q, 'before.txt', SECRET)
    saved(q); q.cmd('stop'); time.sleep(1); os.sync()
    before = Drive(D).files()
    q.cmd('cont')
    line(q, 'chat vega notice my work')
    edit(q, 'plan.txt', SECRET)
    edit(q, 'plan.txt', ' and more')
    saved(q); q.shot('build/work-os.ppm')
finally: open('build/work-os.log', 'w').write(q.dbg()); q.close()
after = Drive(D).files()
W = '/home/neo/Engram/work.txt'
check(before.get('/home/neo/before.txt') == SECRET.encode() and not any('Engram' in p for p in before), 'before it is asked for, a file is edited and saved and nothing is noticed: there is no work file on the drive', sorted(p for p in before if p.startswith('/home/neo/')))
work = after.get(W, b'').decode(errors='replace')
head = re.search(r'^TR_HEAD\|(.*)$', open('apps/strings.txt').read(), re.M).group(1).replace('\\n', '\n')
step = 'file 5 Editor | plan.txt\nsave 5 Editor | plan.txt\n'
m = re.fullmatch(re.escape(head) + r'guesses (\d+) right (\d+) habit (\d+) mostused (\d+)\ntask \d{4}-\d\d-\d\d \d{4}\n' + re.escape(step + step), work)
check(m is not None, 'after "notice my work", opening a file and saving it from the Editor program are steps in the work file on the sealed drive, with the day and the time', work)
check(m is not None and m.group(1) == '3', 'each step after the first checked a guess (3 guesses)', work)
check(after.get('/home/neo/plan.txt') == (' and more' + SECRET).encode() and SECRET not in work and 'more' not in work, 'the words typed into the file are in the file and nowhere in the work file', (after.get('/home/neo/plan.txt'), work))
print('%d failed' % len(fails) if fails else 'all work tests in the booted OS passed')
sys.exit(1 if fails else 0)
