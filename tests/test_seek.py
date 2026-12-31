#!/usr/bin/env python3
"""The search inside files (apps/seek.p). First the reader alone, as a Linux program built from the app's own source (tests/seek_host.p):
text files in every form, against the same search done in Python; documents made by Word's, Excel's and PowerPoint's formats in Python
libraries and by LibreOffice; damaged ones. Then the search field of Files in the simulator.
Run: python3 tests/test_seek.py [--quick]   (python-docx, openpyxl, python-pptx and LibreOffice make documents when they are there)"""
import io, os, random, re, shutil, subprocess, sys, tempfile, unicodedata, zipfile
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0, 'tools')
PL = os.environ.get('PTYPE', '../P-Language'); PC = os.environ.get('PC', PL + '/bootstrap/pc-x86_64')
quick = '--quick' in sys.argv
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what, flush=True); fails += not ok

os.makedirs('build/seekhost', exist_ok=True)
S = open('apps/strings.txt').read(); plain = re.search(r'^SEEK_PLAIN\|(.*)$', S, re.M)[1]; assert len(plain) == 64
src = open('apps/seek.p').read(); src = src[:src.index('; ---------------------------------------------------------------- all files of a folder')]
table = 'const AT_SEEK_PLAIN 1\nfn atext k:i64 -> i64\n  b = static ATB\n' + ''.join('  b[%d] = %d\n' % (i, ord(c)) for i, c in enumerate(plain)) + '  ret 64\nendfn\n'
open('build/seekhost/all.p', 'w').write(open('pkg/zip/a_unpack.p').read() + src + table + open('tests/seek_host.p').read())
subprocess.run([sys.executable, PL + '/bin/p', 'op', 'build/seekhost/all.p', '-o', 'build/seekhost/core.p'], check=True, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/mark_os.py', 'build/seekhost/core.p', 'build/seekhost/os.p'], check=True, stdout=subprocess.DEVNULL)
with open('build/seekhost/os.p') as i, open('build/seekhost/seek', 'wb') as o: subprocess.run([PC], stdin=i, stdout=o, check=True)
os.chmod('build/seekhost/seek', 0o755)
def host(q, data):
    """the line found, and the words in it; None when they are not in the file"""
    q = q.encode(); p = subprocess.run(['build/seekhost/seek'], input=bytes([len(q)]) + q.ljust(24, b'\0') + data, capture_output=True, timeout=60)
    assert p.returncode == 0, 'it stopped with %d' % p.returncode
    if not p.stdout: return None
    o = p.stdout; line = o[3:3 + o[0]].decode('ascii'); return line, line[o[1]:o[1] + o[2]]

# ---------------------------------------------------------------- text, against Python
def fold(t):
    out = []
    for ch in t:
        v = ord(ch)
        if v in (0xad, 0x200b, 0xfeff): continue
        if ch in '\r\n\u2028': c = '\n'
        elif v < 32 or v in (127, 0xa0, 0x202f): c = ' '
        elif v < 127: c = ch
        elif 0xc0 <= v <= 0xff: c = plain[v - 0xc0]
        elif 0x2010 <= v <= 0x2015: c = '-'
        elif 0x2018 <= v <= 0x201b: c = "'"
        elif 0x201c <= v <= 0x201f: c = '"'
        elif v == 0x2026: c = '.'
        else: c = '?'
        if v > 0xffff and wide: c = '??'
        out.append(c)
    return re.sub(r'[ \n]+', lambda m: '\n' if '\n' in m[0] else ' ', ''.join(out))
wide = False
def ref(q, t): return q.lower().replace('\n', ' ') in t.lower().replace('\n', ' ')
R = random.Random(5)
WORDS = 'the quick brown Fox caf\u00e9 na\u00efve \u00dcber stra\u00dfe \u201cquoted\u201d it\u2019s 12.50 \u20ac \u4f60\u597d emoji\U0001f600 a-b\u2014c x\u00adsoft'.split(' ')
def words(n, r): return ''.join(r.choice(WORDS) + r.choice([' ', ' ', '  ', '\n', '\r\n', '\t', ' \n ']) for _ in range(n))
def one(seed):
    r = random.Random(seed); t = words(r.choice((3, 40, 900, 60000 if seed % 40 == 0 else 3000)), r); f = fold(t); bad = []
    for _ in range(4):
        n = r.randrange(2, 24); a = r.randrange(max(1, len(f) - n)); q = f[a:a + n].replace('\n', ' ').strip()
        if len(q) < 2: continue
        if r.random() < .3: q = q[:-1] + r.choice('zq#')
        if r.random() < .5: q = q.swapcase()
        got = host(q, t.encode()); want = ref(q, f)
        if (got is not None) != want or (got and got[1].lower() != q.lower()) or (got and got[0].strip().lower() not in f.lower().replace('\n', ' ')): bad.append((seed, q, got, want))
    return bad
with ThreadPoolExecutor(4) as ex: bad = sum(ex.map(one, range(60 if quick else 400)), [])
check(not bad, 'texts of every length, words that are there and words that are not: as Python finds them %s' % (bad[:2] or ''))
line = b''.join(b'line %d of a long file\n' % i for i in range(60000))
bad = [at for at in (0, 4020, 4032, 4040, 65536, 131050, 135100, 135104, 135110, 266170, len(line)) if host('needle in hay', line[:at] + b'Needle\tin HAY' + line[at:]) is None]
check(not bad, 'words that lie across the end of a piece are found %s' % (bad or ''))
check(host('needle', line) is None and host('line 59999 of', line)[0] == 'line 59999 of a long file', 'the last line of a long file, whole and alone')
check(host('cafe', 'Un caf\u00e9'.encode('latin-1')) == ('Un cafe', 'cafe') and host('cafe', 'Un caf\u00e9 noir'.encode()) == ('Un cafe noir', 'cafe'), 'accents, in UTF-8 and in the old one-byte letters')
check(host('windows', '\ufeffNotes from Windows\r\nmore'.encode('utf-16-le')) == ('Notes from Windows', 'Windows'), 'the text files of Windows with two bytes a letter')
check(host('ab', b'\0\1\2ab') is None and host('ab', b'%PDF-1.7 ab') is None and host('ab', b'') is None and host('ab', b'ab')[1] == 'ab' and host('ab', b'a') is None, 'no text is looked for in pictures and programs; files of nothing and of two letters')
long = 'word ' * 200 + 'treasure ' + 'after ' * 200
l, w = host('treasure', long.encode()); check(len(l) <= 144 and w == 'treasure' and l.startswith('word '), 'of a line without end only the part around the words: %r' % l[:50])

# ---------------------------------------------------------------- documents
def zipped(**parts):
    b = io.BytesIO(); z = zipfile.ZipFile(b, 'w', zipfile.ZIP_DEFLATED)
    for k, v in parts.items(): z.writestr(k.replace('__', '/').replace('_x', '.x').replace('_h', '.h'), v)
    z.close(); return b.getvalue()
split = zipped(word__document_xml='<?xml version="1.0"?><w:document><w:p><w:r><w:t>Hel</w:t></w:r><w:r><w:t>lo &amp; good</w:t></w:r><w:r><w:t xml:space="preserve"> day</w:t></w:r></w:p><w:p><w:r><w:t>Second&#8217;s</w:t><w:tab/><w:t>tab</w:t></w:r></w:p></w:document>')
check(host('hello & good day', split) == ('Hello & good day', 'Hello & good day'), 'a word that Word keeps in pieces is one word')
check(host("second's tab", split) == ("Second's tab", "Second's tab") and host('document', split) is None and host('xml', split) is None, 'a new paragraph is a new line, and tags are no words')
sheet = zipped(xl__sharedStrings_xml='<sst><si><t>Rent</t></si><si><t>Electricity</t></si></sst>', xl__worksheets__sheet1_xml='<worksheet><row r="1"><c r="A1" t="s"><v>77</v></c><c r="B1"><v>1250.5</v></c><c r="C1"><f>SUM(B1:B9)</f><v>9000</v></c></row></worksheet>')
check(host('electricity', sheet) and host('1250.5', sheet) == ('1250.5 9000', '1250.5') and host('77', sheet) is None and host('sum', sheet) is None, 'a spreadsheet: its words and its numbers, not the numbers of its words')
docs = {}
SAID = 'The harbour lights went out at midnight'
try:
    import docx; d = docx.Document(); d.add_heading('Report'); p = d.add_paragraph('The harbour '); p.add_run('lights').bold = True; p.add_run(' went out at midnight'); t = d.add_table(1, 2); t.cell(0, 0).text = 'left'; t.cell(0, 1).text = 'right'
    d.sections[0].header.paragraphs[0].text = 'confidential header'; b = io.BytesIO(); d.save(b); docs['docx'] = b.getvalue()
except ImportError: print('note: no python-docx')
try:
    import openpyxl; w = openpyxl.Workbook(); w.active['A1'] = SAID; w.active['B7'] = 4711.25; b = io.BytesIO(); w.save(b); docs['xlsx'] = b.getvalue()
except ImportError: print('note: no openpyxl')
try:
    import pptx; p = pptx.Presentation(); s = p.slides.add_slide(p.slide_layouts[1]); s.shapes.title.text = 'Lights'; s.placeholders[1].text = SAID; s.notes_slide.notes_text_frame.text = 'say it slowly'; b = io.BytesIO(); p.save(b); docs['pptx'] = b.getvalue()
except ImportError: print('note: no python-pptx')
for k, d in docs.items(): check((host('harbour lights went', d) or ('', ''))[1] == 'harbour lights went' and host('harbour lights stay', d) is None, 'a .%s of %d bytes made with its library' % (k, len(d)))
if 'docx' in docs: check(host('confidential', docs['docx']) and host('left', docs['docx']), 'also in the header and in a table')
if 'xlsx' in docs: check(host('4711.25', docs['xlsx']) is not None, 'also a number')
if 'pptx' in docs: check(host('say it slowly', docs['pptx']) is not None, 'also the notes under a slide')
office = shutil.which('soffice')
if office and docs and not quick:
    with tempfile.TemporaryDirectory() as t:
        for k, to in (('docx', 'odt'), ('xlsx', 'ods'), ('pptx', 'odp'), ('docx', 'epub'), ('docx', 'docx')):
            if k not in docs: continue
            os.makedirs(t + '/in', exist_ok=True); open(f'{t}/in/a.{k}', 'wb').write(docs[k])
            subprocess.run([office, '-env:UserInstallation=file://' + t + '/profile', '--headless', '--convert-to', to, '--outdir', t + '/out', f'{t}/in/a.{k}'], capture_output=True, timeout=180)
            try: d = open(f'{t}/out/a.{to}', 'rb').read()
            except OSError: print('note: LibreOffice made no .' + to); continue
            check((host('harbour lights went', d) or ('', ''))[1] == 'harbour lights went', 'a .%s of %d bytes made by LibreOffice' % (to, len(d)))
def hurt(seed):
    r = random.Random(seed); d = bytearray(r.choice([split, sheet] + list(docs.values()))); kind = r.randrange(4)
    if kind == 0: d = d[:r.randrange(len(d))]
    elif kind == 1: a = r.randrange(len(d)); d[a:a + r.randrange(200)] = r.randbytes(r.randrange(200))
    elif kind == 2:                                      # the list at the end, where the lengths are
        for _ in range(6): d[-r.randrange(1, min(len(d), 400))] = r.choice((0, 255, r.randrange(256)))
    else:
        for _ in range(8): d[r.randrange(len(d))] ^= 1 << r.randrange(8)
    host('zebra crossing', bytes(d)); return 1
n = 80 if quick else 600
with ThreadPoolExecutor(4) as ex: good = sum(ex.map(hurt, range(n)))
check(good == n, 'damaged documents: %d of %d end by themselves' % (good, n))

# ---------------------------------------------------------------- Files, in the simulator
from shotlib import Sc
import shot
subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
Sc.r = lambda s: (s.c.append('R'), s)[1]
def sim(name, s):
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True); check(p.returncode == 0, name + ('' if p.returncode == 0 else ' ' + p.stderr[-80:].decode(errors='replace')))
W = 2 * 128            # Files is window 2: cell 0 the folder, 1 the row chosen, 3 how many are listed
def home(): return Sc().app('files').t(20).click(255, 239, 4)         # Documents
def find(s, q): return s.key(102, 4).typ(q).t(12)
# a word of welcome.txt that todo.txt has not
text = {k: re.search(r'^C_%s\|(.*)$' % k, S, re.M)[1] for k in ('WELCOME', 'TODO')}
word = next(w for w in re.findall(r'[A-Za-z]{6,}', text['WELCOME']) if w.lower() not in text['TODO'].lower() + 'welcome')
sim('a word that is in one file of Documents and in no name: that file', find(home(), word.lower()).check(11, W + 3, 1))
sim('Enter opens it in the Editor', find(home(), word.lower()).key(13).key(13, 0, 20).check(6, 3, 1).check(11, 3 * 128 + 2, len(text['WELCOME'].replace('\\n', '\n'))))
sim('names come first and need no waiting', find(home(), 'welcome').check(12, 10, len(text['WELCOME'].replace('\\n', '\n'))).key(13).key(13, 0, 20).check(6, 3, 1))
sim('one letter is looked for in names alone, nothing is found twice', find(home(), 'zq').check(11, W + 3, 0).key(27).check(11, W + 12, 0))
sim('what is in the bin is not found, and is again when it was put back', find(home(), word.lower()).key(13).key(127, 0, 6).r().check(11, W + 3, 0).key(122, 4, 6).r().check(11, W + 3, 1))
print('seek: all passed' if not fails else f'seek: {fails} failed'); sys.exit(1 if fails else 0)
