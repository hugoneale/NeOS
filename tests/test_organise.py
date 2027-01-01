#!/usr/bin/env python3
"""Which files belong together (apps/organise.p), as a Linux program built from the same source (tests/organise_host.p).
Run: python3 tests/test_organise.py"""
import os, random, struct, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT)
PL = os.environ.get('PTYPE', '../P-Language'); PC = os.environ.get('PC', PL + '/bootstrap/pc-x86_64')
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); fails += not ok
B = 'build/organise'; os.makedirs(B, exist_ok=True)
open(B + '/all.p', 'w').write(open('apps/organise.p').read() + open('tests/organise_host.p').read())
subprocess.run([sys.executable, PL + '/bin/p', 'op', B + '/all.p', '-o', B + '/core.p'], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/mark_os.py', B + '/core.p', B + '/os.p'], check=True, stdout=subprocess.DEVNULL)
with open(B + '/os.p') as i, open(B + '/organise', 'wb') as o: subprocess.run([PC], stdin=i, stdout=o, check=True)
os.chmod(B + '/organise', 0o755)
ABOUT, KIND, MONTH = 1, 2, 3
WORD, GKIND, GMONTH = 1, 2, 3
PIC, DOC, SND, VID, ZIP = 1, 2, 3, 4, 5
def run(how, files, place=()):
    """files: names, or (name, month) or (name, month, 1) for a folder. Back: the group of each (-1 stays), the groups"""
    d = bytes([how])
    for p in place: n = p[0].encode(); d += struct.pack('<BHB', 2 + p[1], 0, len(n)) + n
    for f in files:
        f = (f,) if isinstance(f, (str, bytes)) else f; n = f[0] if isinstance(f[0], bytes) else f[0].encode()
        d += struct.pack('<BHB', f[2] if len(f) > 2 else 0, f[1] if len(f) > 1 else 0, len(n)) + n
    p = subprocess.run([B + '/organise'], input=d, capture_output=True, timeout=60)
    assert p.returncode == 0, 'it stopped with %d' % p.returncode
    of, gs = [], []
    for l in p.stdout.split(b'\n'):
        if l[:2] == b'e ': of.append(int(l[2:]))
        elif l[:2] == b'g ': a = l.split(b' ', 5); gs.append((int(a[1]), int(a[2]), int(a[3]), int(a[4]), a[5].decode('utf-8', 'replace')))
    assert len(of) == min(len(files), 2048)
    for i, g in enumerate(gs): assert g[2] == of.count(i), 'a count is wrong'
    return of, gs
def folders(how, files, place=()):
    of, gs = run(how, files, place); r = {}
    for f, g in zip(files, of): r.setdefault('-' if g < 0 else gs[g][4] or gs[g][1], []).append(f if isinstance(f, str) else f[0])
    return r

# the example of the drawing
F = ['IMG_2041.jpg', 'Trip tickets.pdf', 'Garden plan.txt', 'Boiler invoice.pdf', 'IMG_2042.jpg', 'Song idea.wav', 'Hotel for trip.pdf', 'Screenshot 12.png',
     'Garden budget.xlsx', 'untitled.txt', 'Water invoice.pdf', 'IMG_2043.jpg', 'Trip packing.txt', 'Garden seeds.txt', 'notes-old.zip', 'IMG_1980.jpg']
r = folders(ABOUT, F)
check(r == {'Trip': [F[1], F[6], F[12]], 'Garden': [F[2], F[8], F[13]], 'Invoice': [F[3], F[10]], PIC: [F[0], F[4], F[7], F[11], F[15]], '-': [F[5], F[9], F[14]]}, 'the example: %s' % r)
r = folders(KIND, F); check({k: len(v) for k, v in r.items()} == {PIC: 5, DOC: 9, SND: 1, ZIP: 1}, 'the example by kind')
r = folders(MONTH, [('a.txt', 100), ('b.txt', 101), ('c.bin', 100), ('d', 0)]); check(r == {100: ['a.txt', 'c.bin'], 101: ['b.txt'], '-': ['d']}, 'by month; a file without a date stays')

mon = lambda n: next(iter(folders(MONTH, [n])))
ym = lambda y, m: y * 12 + m - 1
for n, w in {'IMG_20260314.jpg': ym(2026, 3), 'VID_20261231_235959.mp4': ym(2026, 12), '20260314120000.txt': ym(2026, 3), 'Report 2026-04.txt': ym(2026, 4), '2025_11_02 x': ym(2025, 11),
             'bill 14.03.2026.pdf': ym(2026, 3), '2026.07.pdf': ym(2026, 7), 'IMG_2041.jpg': '-', '20261314.jpg': '-', '20260332.jpg': '-', '2026-13.txt': '-', '2026-123.txt': '-', 'Trip 2026.txt': '-',
             '491512345678.txt': '-', '18660101.txt': '-', '1.2026': '-', '2026-': '-', '2026-0': '-', '.03.2026': '-', '99.03.2026x': ym(2026, 3), '': '-'}.items(): check(mon(n) == w, 'the month in %r' % n)

check(set(folders(ABOUT, ['invoice may.pdf', 'Invoices June.pdf', 'INVOICE_july.pdf'])) == {'Invoice'}, 'one and many, capitals and dashes are one word')
check(folders(ABOUT, ['Glass one.txt', 'glas two.txt']) == {'-': ['Glass one.txt', 'glas two.txt']}, 'glass is not glas')
check(set(folders(ABOUT, ['GardenPlan.txt', 'myGardenShed.txt'])) == {'Garden'}, 'words written together with capitals')
check(set(folders(ABOUT, ['übung eins.txt', 'ÜBUNG zwei.txt', 'Übungen.txt'])) == {'Übung', '-'}, 'letters with marks: ' + str(folders(ABOUT, ['übung eins.txt', 'ÜBUNG zwei.txt', 'Übungen.txt'])))
check(set(folders(ABOUT, ['отчёт май.txt', 'отчёт июнь.txt'])) == {'отчёт'}, 'another alphabet')
check(folders(ABOUT, ['final copy.txt', 'copy of the final.txt', 'new version 2.txt', 'version 3.txt']).keys() == {'-'}, 'words that say nothing make no folder')
check(folders(ABOUT, ['2024 01.txt', '2024 02.txt', 'ab 1.txt', 'ab 2.txt']).keys() == {'-'}, 'nor do numbers and two letters')
check(folders(ABOUT, ['one trip.pdf', 'plan.pdf']) == {'-': ['one trip.pdf', 'plan.pdf']}, 'one file alone gets no folder')
check(folders(ABOUT, ['cat.jpg']) == {'-': ['cat.jpg']} and set(folders(ABOUT, ['Rome 1.jpg', 'Rome 2.jpg', 'a.png', 'b.png'])) == {'Rome', PIC}, 'pictures go by their word first')
check(folders(ABOUT, ['trip trip trip.txt', 'other.txt']) == {'-': ['trip trip trip.txt', 'other.txt']}, 'a word twice in one name is one')
check(folders(ABOUT, [('Trip', 5, 1), 'Trip a.txt', 'Trip b.txt'])['-'] == ['Trip'], 'a folder never moves')
check(all(('-' in folders(h, [('Trip', 5, 1)])) for h in (KIND, MONTH)), 'nor by kind or month')
for place, want in (([('trip', 1)], 2), ([('TRIP', 0)], 1), ([('trips', 1)], 0), ([], 0)):
    check(run(ABOUT, ['Trip a.txt', 'Trip b.txt'], place)[1][0][3] == want, 'the name of the new folder in a place with %s' % (place or 'nothing'))
check(folders(KIND, ['x.JPG', '.hidden', 'noend', 'a.verylongending', 'b.', 'c.exe'])['-'] == ['.hidden', 'noend', 'a.verylongending', 'b.', 'c.exe'], 'endings that are none, or unknown, stay')

# many
R = random.Random(5); W = ['Alpha', 'Beton', 'Cedar', 'Delta', 'Ember', 'Fjord', 'Grove', 'Haven', 'Islet', 'Joker']
many = ['%s %d.txt' % (R.choice(W), i) for i in range(1000)]; t = time.time(); r = folders(ABOUT, many); t = time.time() - t
check(set(r) == set(W) and all(x.startswith(k) for k, v in r.items() for x in v), '1,000 files into ten folders in %d ms' % (t * 1000))
of, gs = run(ABOUT, ['wa%s%s x.txt' % (chr(97 + i % 26), chr(97 + i // 52)) for i in range(2048)]); check(len(gs) <= 24 and len(of) == 2048, '2,048 files, and never more than 24 folders')
t = time.time(); of, gs = run(ABOUT, [' '.join(''.join(R.choices('abcdefghijklmnop', k=5)) for _ in range(8)) + '.txt' for _ in range(2048)]); check(len(gs) <= 24, '2,048 long names of random words in %d ms' % ((time.time() - t) * 1000))
run(ABOUT, ['a.txt'] * 3000); check(True, '3,000 are more than it takes: the rest is left alone')

# whatever the names are, it ends, and the same files give the same folders
def odd(seed):
    r = random.Random(seed); fs = [(r.randbytes(r.randrange(1, 256)) if r.random() < .5 else bytes(r.choices(b'aB .\xc3\x9c\xbc_1s', k=r.randrange(1, 40))), r.randrange(65536), int(r.random() < .1)) for _ in range(r.randrange(1, 60))]
    return all(run(h, fs) == run(h, fs) for h in (1, 2, 3))
with ThreadPoolExecutor(4) as ex: good = sum(ex.map(odd, range(150)))
check(good == 150, 'names of any bytes: %d of 150' % good)
print('%d failed' % fails if fails else 'all passed'); sys.exit(fails > 0)
