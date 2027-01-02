#!/usr/bin/env python3
"""A language model that NeOS can afford, slow down, do without and survive (ai/model.p, kernel/budget.p, docs/MEMORY.md).
The whole system in QEMU with a small random model inside (P-Type's mkmodel.py --tiny: the same file format and code path as the
real one, 67 KB, and what it answers means nothing). Five starts, each from a fresh drive in memory:
  1  the model is checked, fits and is loaded; VEGA's answer comes from a thread of its own while the desktop keeps drawing
  2  a pass reads past the model's end (mdltest1): the thread ends, the model is unloaded, NeOS and the desktop carry on
  3  AI's share of the memory is too small for the model (mdltest2): it is not loaded and its memory goes back
  4  memory is asked back in the middle of an answer (mdltest3): the answer is cut and the caches go back; the next question
     wakes the model and is answered; asked back twice more, the weights go too
  5  no switch: programs are opened until the memory of a 512 MB PC runs out, with a question under way
Run: tests/test_os_model.py [1 2 3 4 5]   (about 15 minutes; QEMU, numpy and Pillow needed)"""
import os, re, shutil, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
PL = os.environ.get('PTYPE', '../P-Language')
NEM, IMG = 'build/tiny.nem', 'build/neos-os-model.bin'
want = [int(a) for a in sys.argv[1:] if a.isdigit()] or [1, 2, 3, 4, 5]
if '--built' not in sys.argv:
    # the tiny model reads 64 tokens at once and has a token for every byte: VEGA's own line is longer than that. 512, as the real one
    sys.path.insert(0, PL + '/tools/aplm'); import mkmodel
    os.makedirs('build', exist_ok=True)      # a fresh copy of the sources has none yet
    w0 = mkmodel.write; mkmodel.write = lambda *a: w0(*a[:-1], 512); mkmodel.tiny(NEM)
    # the image with a model in it is another image: the one without is kept for the tests that come after this one
    keep = os.path.exists('build/neos-os.bin')
    if keep: shutil.copy('build/neos-os.bin', 'build/neos-os.keep')
    try:
        subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=dict(os.environ, AI_MODEL=NEM))
        subprocess.run([sys.executable, 'tools/mkdisk.py', 'build/disk-model.img', '2'], check=True, stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable, 'tools/mkiso_ai.py', 'build/neos-os.bin', 'build/disk-model.img', NEM, IMG], check=True, stdout=subprocess.DEVNULL)
    finally:
        if keep: shutil.move('build/neos-os.keep', 'build/neos-os.bin')
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def lines(q, tag):
    return re.findall(r'%s\b ?([\d ]*)$' % tag, q.dbg(), re.M)
def wait_line(q, tag, n=1, timeout=120):
    t = time.time()
    while time.time() - t < timeout:
        m = lines(q, tag)
        if len(m) >= n: return [int(v) for v in m[n - 1].split()]
        if not q.alive(): return None
        time.sleep(1)
    return None
def start(switch, mem='512M'):
    q = Q(None, kernel=IMG, mem=mem, extra=['-append', switch] if switch else [])
    q.wait_for('B', 1, 120); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 300); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, timeout=300)
    return q
def vega(q):
    q.key('ctrl', 'spc'); time.sleep(3); q.typ('vega'); time.sleep(3); q.press('ret', settle=1); time.sleep(5)
def ask(q, text='hello the'):
    q.typ(text); q.key('ret')
def frames(q):
    return q.count('.')          # one for every picture the desktop's loop shows (boot/main.p)
def run(n, switch, body, mem='512M'):
    if n not in want: return
    print('---- start %d%s' % (n, ' (%s)' % switch if switch else ''), flush=True)
    q = start(switch, mem)
    try:
        body(q)
        check(q.alive() and 'PANIC' not in q.dbg(), 'start %d: NeOS is still running and never stopped' % n)
    finally:
        open('build/os-model-%d.log' % n, 'w').write(q.dbg())
        q.close()

def fits(q):
    r = wait_line(q, 'mdl rdy', 1, 5)
    check(r is not None and r[0] > 0 and r[1] == 16384, 'the model is checked, fits and is loaded: %s frames of weights and 64 MiB of caches counted' % (r and r[0]))
    vega(q)
    f0 = frames(q); ask(q)
    v = wait_line(q, 'vlm', 1, 240)
    check(v is not None and v[0] > 0 and v[1] > 0, 'VEGA is answered by the model: %s tokens read, %s written' % ((v[0], v[1]) if v else ('no', 'none')))
    check(frames(q) - f0 > 10, 'the desktop went on drawing meanwhile (%d pictures)' % (frames(q) - f0))
    check(not lines(q, 'mdl stp') and not lines(q, 'mdl rst'), 'nothing stopped the model or took its caches')

def fault(q):
    check(wait_line(q, 'mdl rdy', 1, 5) is not None, 'the model is loaded')
    vega(q); ask(q)
    s = wait_line(q, 'mdl stp', 1, 120)
    check('guarded thread stopped by a fault' in q.dbg(), 'a read past the model\'s end ends the thread it happened in')
    check(s is not None and s[0] == 6, 'the model is stopped and unloaded (vector %s)' % (s and s[0]))
    f0 = frames(q); time.sleep(3)
    q.terminal()
    check(frames(q) > f0, 'the desktop draws on and the Terminal opens')
    ask(q, 'again'); time.sleep(5)
    check(len(lines(q, 'mdl stp')) == 1 and not lines(q, 'vlm'), 'a stopped model is not asked again')

def nofit(q):
    r = wait_line(q, 'mdl nof', 1, 5)
    check(r is not None, 'a model that is more than AI\'s share of the memory is not loaded')
    check(not lines(q, 'mdl rdy'), 'and nothing of it is counted as loaded')
    vega(q); f0 = frames(q); ask(q); time.sleep(6)
    check(not lines(q, 'vlm') and frames(q) > f0, 'VEGA says so instead of answering, and the desktop draws on')

def room(q):
    check(wait_line(q, 'mdl rdy', 1, 5) is not None, 'the model is loaded')
    vega(q); ask(q)
    check(wait_line(q, 'mdl cut', 1, 120) is not None, 'memory asked back in the middle of an answer cuts the answer')
    check(wait_line(q, 'mdl rst', 1, 10) is not None, 'and the caches go back at once')
    time.sleep(4); ask(q, 'hello again')
    check(wait_line(q, 'mdl wak', 1, 60) is not None, 'the next question takes the caches again')
    v = wait_line(q, 'vlm', 1, 240)
    check(v is not None and v[1] > 0, 'and is answered')
    check(wait_line(q, 'mdl asd', 1, 60) is not None, 'asked back twice more while idle, the weights go too')
    f0 = frames(q); ask(q, 'and now'); time.sleep(6)
    check(len(lines(q, 'vlm')) == 1 and frames(q) > f0, 'VEGA says the model was set aside, and the desktop draws on')

def full(q):
    check(wait_line(q, 'mdl rdy', 1, 5) is not None, 'the model is loaded on a PC with 512 MB')
    vega(q); ask(q); time.sleep(4)
    for name in ('browser', 'image viewer', 'studio', 'terminal', 'files', 'notes', 'browser', 'settings', 'browser'):
        n = q.count('u1')
        q.key('ctrl', 'spc'); time.sleep(3); q.typ(name); time.sleep(3); q.press('ret', settle=1); time.sleep(12)
        got = [t for t in ('rst', 'cut', 'asd') if lines(q, 'mdl ' + t)]
        print('     %-13s %s; the model so far: %s' % (name, 'started' if q.count('u1') > n else 'no new program', ' '.join(got) or 'kept'), flush=True)
        if not q.alive() or 'PANIC' in q.dbg(): break
    q.shot('/tmp/os-model-full.ppm')
    # the window of the last one says "Not enough memory to open this app" (apps/prog.p); the picture is build/os-model-full.ppm
    shutil.copy('/tmp/os-model-full.ppm', 'build/os-model-full.ppm')
    check(bool(lines(q, 'app nor')), 'an app that does not fit is refused for want of memory before it starts')
    check('user process fault' not in q.dbg(), 'and no app was started into too little memory and died of it')
    check(bool(lines(q, 'mdl rst')), 'the programs needed the room, and the model gave its caches back')
    f0 = frames(q); time.sleep(3); q.key('ctrl', 'spc'); time.sleep(4)
    check(q.alive() and frames(q) > f0, 'the desktop still draws and answers the keyboard')

run(1, '', fits, mem='1G')      # with 512 MB the caches go back after every answer (docs/MEMORY.md)
run(2, 'mdltest1', fault)
run(3, 'mdltest2', nofit)
run(4, 'mdltest3', room)
run(5, '', full)
print('all model tests passed' if not fails else '%d failed' % len(fails))
sys.exit(1 if fails else 0)
