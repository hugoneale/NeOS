#!/usr/bin/env python3
"""The search inside files in the booted system, where Files is a program and reads by way of the desktop: 24 text files, a Word
document, a spreadsheet, a text over 1 MiB and a photo come in from a USB stick, then a word that is in four of them is looked for in the home
folder. What was found is sent to the Recycle bin all at once, and the sealed drive says afterwards which files those were.
Run: python3 tests/test_os_seek.py [--built]   (about 4 minutes; needs dosfstools and exfatprogs)"""
import io, os, random, subprocess, sys, time, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tests')); os.chdir(ROOT)
import numpy as np
from PIL import Image
import exfat_make
from qemu_driver import Q, prog_mark
from nefs_ref import Drive
if '--built' not in sys.argv: subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL)
PW, ACC, D, S1 = 'NeOS-Quantum-2026', 'hugopass123', 'build/seek-test.img', 'build/seek-stick.img'
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
R = random.Random(9)
def packed(parts):
    b = io.BytesIO(); z = zipfile.ZipFile(b, 'w', zipfile.ZIP_DEFLATED)
    for k, v in parts.items(): z.writestr(k, v)
    z.close(); return b.getvalue()
long = b''.join(b'%06d nothing happened at the harbour today\n' % i for i in range(28000))
FILES = {'notes/note %02d.txt' % i: b'Note %d. ' % i + b'Buy bread and milk. ' * R.randrange(5, 200) for i in range(24)}
FILES['notes/note 17.txt'] += b'\nThe ship to Zanzibar leaves on Monday.\n'
FILES['trip.docx'] = packed({'word/document.xml': '<w:document><w:p><w:r><w:t>Our weeks in Zan</w:t></w:r><w:r><w:t>zibar, day by day</w:t></w:r></w:p></w:document>'})
FILES['costs.xlsx'] = packed({'xl/sharedStrings.xml': '<sst><si><t>Hotel</t></si><si><t>Zanzibar ferry</t></si></sst>', 'xl/worksheets/sheet1.xml': '<worksheet/>'})
FILES['log.txt'] = long[:-3000] + b'\nzanzibar at last\n' + long[-3000:]
FILES['photo.jpg'] = b'\xff\xd8\xff\xe0\0\x10JFIF\0' + R.randbytes(300000) + b'zanzibar'
FOUND = {'notes/note 17.txt', 'trip.docx', 'costs.xlsx', 'log.txt'}
with open(S1, 'wb') as f: f.truncate(32 << 20)
subprocess.run(['mkfs.exfat', '-q', '-c', '4K', S1], check=True); exfat_make.fill(S1, FILES)
def shot(q, name):
    q.shot('build/%s.ppm' % name); im = Image.open('build/%s.ppm' % name).convert('RGB'); os.remove('build/%s.ppm' % name)
    im.save('build/%s.png' % name); return np.asarray(im, dtype=np.int16)
def saved(q, quiet=12, limit=240):
    t = last = time.time(); n = q.count('S0'); any_ = 0
    while time.time() - last < (quiet if any_ else limit):
        time.sleep(0.5); c = q.count('S0')
        if c > n: n, any_, last = c, 1, time.time()
def start(q, app):
    q.terminal(); m = prog_mark({'usb': 'usbdrive'}.get(app, app)); n = q.count(m); q.typ('open ' + app); q.press('ret'); q.wait_for(m, n + 1, 60); time.sleep(8)
subprocess.run([sys.executable, 'tools/mkdisk.py', D, '128'], check=True, stdout=subprocess.DEVNULL)
q = Q(None, kernel='build/neos-os.bin', extra=['-smp', '2', '-cpu', 'max', '-nic', 'none', '-device', 'qemu-xhci,id=ux', '-drive', 'file=%s,format=raw,if=none,id=d0' % D, '-device', 'nvme,drive=d0,serial=neos0', '-serial', 'file:build/seek-serial.log'])
try:
    q.wait_for('B', 1, 180); time.sleep(1); q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 180); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1); q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.cmd('blockdev-add', driver='raw', **{'node-name': 'one', 'file': {'driver': 'file', 'filename': S1}}); q.cmd('device_add', driver='usb-storage', bus='ux.0', port='3', drive='one', id='dev-one')
    start(q, 'usb'); time.sleep(4); q.key('ctrl', 'a'); time.sleep(2); q.key('5'); time.sleep(2); q.key('ctrl', 'c')
    # until the list is back (as view() in tests/test_os_stick.py tells it)
    t = time.time(); listed = lambda: abs(shot(q, 'seek-copied')[684, 729:732].mean() - 221) < 4
    while listed() and time.time() - t < 60: time.sleep(1)
    while not listed() and time.time() - t < 400: time.sleep(2)
    print('copied after %.0f s' % (time.time() - t), flush=True); q.cmd('device_del', id='dev-one'); time.sleep(3)
    start(q, 'files'); q.key('ctrl', 'f'); time.sleep(1.5); a = shot(q, 'seek-before'); q.typ('zanzibar'); t = time.time()
    # the line at the foot of the window says that it is looking, until it is done
    looks = lambda: shot(q, 'seek-found')[790:806, 644:780].min() < 150
    while not looks() and time.time() - t < 60: time.sleep(0.5)
    still = 0
    while still < 3 and time.time() - t < 200: still = 0 if looks() else still + 1; time.sleep(1)
    print('looked through after %.0f s' % (time.time() - t), flush=True); check(still == 3, 'the search ends, and the window says so')
    q.press('ret', settle=2); q.key('ctrl', 'a'); time.sleep(2); shot(q, 'seek-all'); q.press('delete', settle=2); saved(q, quiet=8, limit=40); shot(q, 'seek-binned')
    s = open('build/seek-serial.log', errors='replace').read()
    check(q.alive() and 'NEOS-PANIC' not in s and 'user process fault' not in s, 'NeOS and Files run on')
finally:
    open('build/seek-debug.log', 'w').write(q.dbg()); q.close()
t = Drive(D, PW).tree()
here = {p[20:] for p in t if p.startswith('/home/neo/Downloads/')}
gone = set(FILES) - here
check(len(FILES) - len(here & set(FILES)) == 4 and gone == FOUND, 'found, by what is in them, are the four files and no others: %s' % ' '.join(sorted(gone)[:8]))
print('\n%d failed' % len(fails) if fails else '\nall passed')
sys.exit(1 if fails else 0)
