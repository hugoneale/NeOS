#!/usr/bin/env python3
"""Apps in folders of their own (pkg/<name>, tools/genapps.py), and the room for many of them.
  the checks of the generator: a number or a prefix used twice, a name outside the app's prefix and a missing handler are refused
  the simulator with 100 generated apps next to the real ones: the last one opens by its name, the drawer turns its pages and
  opens an app from a later page, Settings lists them in pages, the real apps still work
  --image   the NeOS image with the same 100 apps as programs: it builds within its room, and in the booted system one of the
            last starts from /apps as a program of its own (QEMU; about 15 minutes without KVM)
Run: python3 tests/test_pkg.py [--image]"""
import os, shutil, subprocess, sys, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools')); sys.path.insert(0, os.path.join(ROOT, 'tests'))
os.chdir(ROOT)
from shotlib import Sc
import shot, genapps
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

N = 100
MANY = os.path.join(ROOT, 'build', 'pkgtest')
def make(d, name, i, prefix, body=None, strings=None, opens=''):
    p = os.path.join(d, name); os.makedirs(p)
    P = prefix.upper()
    open(os.path.join(p, 'app.txt'), 'w').write('id %d\nname Sample %s\nshort S %s\nsize 520 360\nicon %d %s\nprefix %s\nrights -\nfolder -\ntick 0\n'
        % (i, name[-3:], name[-3:], 60 + i % 8, genapps.PURPOSE[i % 8], prefix) + opens)
    # cell 0: its own number when it opens, one more for each Enter
    open(os.path.join(p, name + '.p'), 'w').write(body or '''fn %(p)s_init win:i64
  as_set(win, 0, %(i)d)
endfn
fn %(p)s_draw win:i64 x:i64 y:i64 w:i64 h:i64
  dk(F_H2, x + 32, y + 60, AT_%(P)s_HELLO, th_ink())
  nw = dnum(F_H1, x + 32, y + 120, as_get(win, 0), th_ink())
endfn
fn %(p)s_click win:i64 hit:i64 x:i64 y:i64
endfn
fn %(p)s_key win:i64 c:i64 mods:i64
  if c == 13
    as_set(win, 0, as_get(win, 0) + 1)
  end
endfn
''' % {'p': prefix, 'P': P, 'i': i})
    open(os.path.join(p, 'strings.txt'), 'w').write(strings or '%s_HELLO|I am sample %s\n' % (P, name[-3:]))

def refused(what, **kw):
    """a folder with two apps, the second made wrong: genapps must stop and say why"""
    d = os.path.join(ROOT, 'build', 'pkgbad'); shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
    make(d, 'one001', 40, 'onea')
    a = dict(name='two002', i=41, prefix='twob'); a.update(kw); make(d, **a)
    r = subprocess.run([sys.executable, 'tools/genapps.py', 'check'], env=dict(os.environ, NEOS_PKG=d), capture_output=True, text=True)
    check(r.returncode != 0 and 'genapps:' in r.stderr, what + (': ' + r.stderr.strip()[9:90] if r.returncode else ''))
    shutil.rmtree(d)

refused('two apps with one number are refused', i=40)
refused('two apps with one prefix are refused', prefix='onea')
refused('a prefix the desktop uses is refused', prefix='files')
refused('a number below 32 is refused', i=7)
refused('a function outside the app\'s prefix is refused', body='fn twob_init win:i64\nendfn\nfn twob_draw win:i64 x:i64 y:i64 w:i64 h:i64\nendfn\nfn twob_click win:i64 hit:i64 x:i64 y:i64\nendfn\nfn twob_key win:i64 c:i64 mods:i64\nendfn\nfn helper a:i64\nendfn\n')
refused('an app without a draw handler is refused', body='fn twob_init win:i64\nendfn\nfn twob_click win:i64 hit:i64 x:i64 y:i64\nendfn\nfn twob_key win:i64 c:i64 mods:i64\nendfn\n')
OPENER = ''.join('fn twob_%s\nendfn\n' % h for h in ('init win:i64', 'draw win:i64 x:i64 y:i64 w:i64 h:i64', 'click win:i64 hit:i64 x:i64 y:i64', 'key win:i64 c:i64 mods:i64', 'open win:i64 ino:i64'))
refused('two apps for one kind of file are refused', opens='opens png\n', body=OPENER)
refused('an app that opens files and has no open handler is refused', opens='opens zzz\n')
refused('a string outside the app\'s prefix is refused', strings='HELLO|Hello\n')
check(subprocess.run([sys.executable, 'tools/genapps.py', 'check']).returncode == 0, 'the apps in pkg/ pass the checks')

# the real apps in pkg/, and N generated ones on numbers from 40 on (with gaps)
shutil.rmtree(MANY, ignore_errors=True); os.makedirs(MANY)
real = [a['dir'] for a in genapps.load()]
for r in real: shutil.copytree(os.path.join(ROOT, 'pkg', r), os.path.join(MANY, r))
# numbers the real apps do not have, with a gap after every seventh
taken = {a['id'] for a in genapps.load()}
free = [i for i in range(40, 256) if i not in taken]
ids = [i for k, i in enumerate(free) if k % 8 != 7][:N]
assert len(ids) == N, 'not enough free app numbers for %d generated apps' % N
for k, i in enumerate(ids): make(MANY, 'sample%03d' % k, i, 'sm%03d' % k)
# two of them share a source outside their folders and a table that a command makes: cell 1 is 14 when both are built in, once
os.makedirs('build/pkgtest-lib', exist_ok=True)
open('build/pkgtest-lib/twice.p', 'w').write('fn smlib_twice a:i64 -> i64\n  ret a * 2\nendfn\n')
for k in (0, 1):
    d = os.path.join(MANY, 'sample%03d' % k)
    open(os.path.join(d, 'app.txt'), 'a').write('uses build/pkgtest-lib/twice.p\nraw build/pkgtest-tab.p\n'
        'gen printf "fn smtab_seven -> i64\\n  ret 7\\nendfn\\n" > build/pkgtest-tab.p\n')
    f = os.path.join(d, 'sample%03d.p' % k); t = open(f).read()
    open(f, 'w').write(t.replace('  as_set(win, 0, %d)\n' % ids[k], '  as_set(win, 0, %d)\n  as_set(win, 1, smlib_twice(smtab_seven()))\n' % ids[k]))
env = dict(os.environ, NEOS_PKG=MANY)
LAST, LASTID = N - 1, ids[-1]

def sim(name, sc):
    lines = shot.login() + sc.c
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(lines) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    check(p.returncode == 0, name + ('' if p.returncode == 0 else '  ' + p.stderr.decode().strip()[-200:]))
    return p.stdout

if '--image' not in sys.argv:
    try:
        subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env=env)
        total = 22 + len(real) + N                       # apps 1 to 22 are the desktop's own
        # the drawer at 1920 x 1080 (shell/find.p): headings and rows of eight go down from y 206, on the first page from 328 under the
        # cards, and a row that would end below 966 begins the next page. Which apps begin each page follows from that
        first = lambda g: [a for a in range(1, 23) if (1 if a in (1, 2, 7, 16, 17) else 2 if a == 5 else 3 if a in (3, 8, 20) else 5) == g]
        own = [(a['id'], genapps.GROUPS.index(a['group']) + 1) for a in genapps.load()] + [(i, 1) for i in ids]
        begins, y = [None], 142 + 64 + 122
        for g in range(1, 6):
            row = first(g) + sorted(i for i, k in own if k == g)
            if not row: continue
            if y + 124 > 966: begins.append(None); y = 222
            y += 32
            for k in range(0, len(row), 8):
                if y + 92 > 966: begins.append(row[k]); y = 222
                y += 94
        pages = len(begins)
        check(pages >= 3, '%d apps make %d pages in the drawer' % (total, pages))
        s = Sc().app('sample %03d' % LAST).t(6).check(6, 2, 1).check(11, 2 * 128, LASTID)
        s.key(13, 0, 2).key(13, 0, 2).check(11, 2 * 128, LASTID + 2)
        sim('the last of %d generated apps opens by its name and takes keys' % N, s)
        s = Sc().app('sample 001').t(6).check(11, 2 * 128, ids[1]).check(11, 2 * 128 + 1, 14)
        sim('an app uses a source shared with another app and a table a command makes', s)
        # G_DPAGE is word 54: right turns the page, and it stops at the last one; left goes back
        s = Sc().key(255, 0, 14).check(18, 54, 0).key(201, 0, 2).key(203, 0, 2).check(18, 54, 2)
        for _ in range(pages + 3): s.key(201, 0, 1)
        s.check(18, 54, pages - 1).key(200, 0, 2).check(18, 54, pages - 2)
        sim('the drawer turns its pages with the arrow keys and stops at the last', s)
        s = Sc().key(255, 0, 14).key(201, 0, 2).click(672, 250, 20).check(6, 2, 1).check(11, 2 * 128, begins[1])
        sim('a click on the first tile of the second page opens that app', s)
        # a dot under the grid goes straight to its page
        s = Sc().key(255, 0, 14)
        s.click(616 + 450 - pages * 16 + 2 * 32 + 16, 998 - 16, 3).check(18, 54, 2)
        sim('a dot under the grid goes to its page', s)
        # Settings > Apps: page 0 at first, More turns it
        installed = next(l.split()[2] for l in open('build/setmap.p') if l.startswith('const SP_INSTALLED '))
        s = Sc().app('settings').t(10).key(27, 0, 4); s.c += ['o ' + installed] + ['T', 'R'] * 3
        s.click(1212, 282, 6).check(11, 2 * 128 + 16, 0)
        s.click(1234, 728, 4).click(1234, 728, 4).check(11, 2 * 128 + 16, 2)
        for _ in range(8): s.click(1234, 728, 2)
        s.check(11, 2 * 128 + 16, (total + 19) // 20 - 1).click(470, 728, 4).check(11, 2 * 128 + 16, (total + 19) // 20 - 2)
        sim('Settings lists the apps twenty to a page: More and Earlier turn it, and it stops at the last', s)
        s = Sc().app('calc').t(10)
        for ch in '12*3.5+7=': s.key(ord(ch), 0, 1)
        s.check(11, 2 * 128 + 1, 490000)
        sim('the Calculator still works beside them', s)
        s = Sc().app('term').t(8).typ('open %03d' % LAST, 1).key(13, 0, 12).check(6, 3, 1).check(11, 3 * 128, LASTID)
        sim('the Terminal opens one by its name', s)
    finally:
        # leave the simulator as tools/build_sim.sh makes it, for the tests that follow
        subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
    # Clock's cells: 0 running, 2 ticks counted, 3 laps. Enter starts it, L notes a lap, Enter stops it, R sets it back
    s = Sc().app('clock').t(10).check(6, 2, 1).check(11, 2 * 128, 0)
    s.key(13, 0, 20).check(11, 2 * 128, 1).key(108, 0, 4).key(108, 0, 4).check(11, 2 * 128 + 3, 2)
    s.key(13, 0, 4).check(11, 2 * 128, 0).key(108, 0, 2).check(11, 2 * 128 + 3, 2).key(114, 0, 2).check(11, 2 * 128 + 3, 0).check(11, 2 * 128 + 2, 0)
    sim('Clock, the first app in pkg/, opens in the ordinary build; its stopwatch starts, takes two laps, stops and goes back to zero', s)
else:
    from qemu_driver import Q, prog_mark
    try:
        t0 = time.time()
        r = subprocess.run(['tools/build-os.sh'], env=env, capture_output=True, text=True)
        check(r.returncode == 0, 'the image builds with %d more programs (%d s)%s' % (N, time.time() - t0, '' if r.returncode == 0 else ': ' + r.stderr[-300:]))
        print([l for l in r.stdout.splitlines() if 'room left' in l][-1:])
        if r.returncode == 0:
            os.environ['NEOS_PKG'] = MANY      # prog_mark counts the same list
            DISK = 'build/pkg-test.img'
            subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
            PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
            q = Q(DISK, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max'])
            try:
                q.wait_for('B', 1, 180); time.sleep(1)
                q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
                ok = True
                try: q.wait_for('p1', 1, 600)
                except TimeoutError: ok = False
                check(ok, 'all of them are written to /apps on the drive')
                time.sleep(12)
                q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
                q.typ(ACC); q.press('ret', settle=1)
                for _ in range(4): q.press('ret', settle=1)
                q.sign_in(ACC)
                q.terminal()
                name = 'sample%03d' % LAST
                q.typ('open %03d' % LAST); q.press('ret', settle=10)
                check(q.count(prog_mark(name)) == 1 and q.alive(), 'the last one starts as a program of its own (%s)' % prog_mark(name))
                q.terminal(); q.typ('open 001'); q.press('ret', settle=8)
                check(q.count(prog_mark('sample001')) == 1 and q.alive(), 'one that uses a shared source and a made table starts too')
                q.terminal()       # the new window has the keys: back to the Terminal
                q.typ('open clock'); q.press('ret', settle=8)
                check(q.count(prog_mark('clock')) == 1 and q.alive(), 'Clock starts as a program of its own')
                q.shot('build/pkg-image.ppm')
            finally:
                open('build/pkg-boot.log', 'w').write(q.dbg()); q.close()
    finally:
        os.environ.pop('NEOS_PKG', None)
        subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
print('pkg: ' + ('all passed' if not fails else '%d FAILED' % len(fails)))
sys.exit(1 if fails else 0)
