#!/usr/bin/env python3
"""The PDF reader's file side (pkg/pdf) as a Linux program, against files that other programs made (tests/pdf: reportlab,
LibreOffice, and both packed again with object streams). What the words must be was written down with pdftotext.
  python3 tests/test_pdf.py"""
import os, random, re, struct, subprocess, sys, zlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
subprocess.run(['tools/build_pdfhost.sh'], check=True, stdout=subprocess.DEVNULL)
TTF = open('assets/fonts/doc/NeOSSerif-Italic.ttf', 'rb').read()
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def host(d, what=0, a=0, b=0, c=0, name=b''):
    p = subprocess.run(['build/pdf-host'], input=struct.pack('<6I', len(TTF), len(d), what, a, b, c) + TTF + d + name, capture_output=True, timeout=30)
    return p.returncode, p.stdout
def pages(out):
    """[(numbers of the PAGE line, words)]"""
    r = []
    for m in re.finditer(rb'PAGE ([\d ]+)\n(.*?)\n(?=PAGE |\Z)', out, re.S): r.append(([int(x) for x in m[1].split()], m[2].decode('cp1252').split()))
    return r
def rd(n): return open('tests/pdf/' + n, 'rb').read()

for f, want in (('plain', 'packed'), ('packed', 'packed'), ('streams', 'packed'), ('office', 'office')):
    rc, out = host(rd(f + '.pdf')); ps = pages(out)
    words = [w for p in ps for w in p[1]]; ref = open('tests/pdf/%s.txt' % want).read().split()
    check(rc == 0 and len(ps) == 2 and words == ref, '%s.pdf: 2 pages and the same %d words in the same order as another reader finds' % (f, len(ref)))

for f in ('plain', 'packed', 'streams', 'office'):
    d = rd(f + '.pdf'); rc, s = host(d, 1, 1, 200, 300, b'Ada Lovelace')
    ok = rc == 0 and s.startswith(d) and s.rstrip().endswith(b'%%EOF')
    check(ok, '%s.pdf signed: the file is untouched and the signature stands behind it (+%d bytes)' % (f, len(s) - len(d)))
    before, (rc2, out2) = pages(host(d)[1]), host(s); after = pages(out2)
    check(rc2 == 0 and [p[1] for p in after] == [p[1] for p in before] and after[0][0] == before[0][0] and after[1][0][4] > before[1][0][4] + 100, '%s.pdf signed: opens again, same words, page 2 alone has new shapes' % f)
    rc3, s3 = host(s, 1, 0, 50, 60, b'Bea'); check(rc3 == 0 and host(s3)[0] == 0 and pages(host(s3)[1])[0][0][4] > after[0][0][4], '%s.pdf: a second signature on top of the first' % f)
try:
    import io, pypdf
    for f in ('plain', 'office'):
        r = pypdf.PdfReader(io.BytesIO(host(rd(f + '.pdf'), 1, 0, 200, 300, b'Ada')[1]), strict=True)
        check(len(r.pages) == 2 and len(r.pages[0].extract_text()) > 500, '%s.pdf signed: pypdf reads it, strictly' % f)
except ImportError: print('     (pypdf is not here: no second reader for the signed files)')

# small files made here: fonts and packings the ones above do not have
def make(objs, extra=b''):
    out, off = b'%PDF-1.4\n', []
    for i, o in enumerate(objs): off.append(len(out)); out += b'%d 0 obj\n' % (i + 1) + o + b'\nendobj\n'
    x = len(out); out += b'xref\n0 %d\n0000000000 65535 f \n' % (len(objs) + 1) + b''.join(b'%010d 00000 n \n' % o for o in off)
    return out + b'trailer\n<< /Size %d /Root 1 0 R %s>>\nstartxref\n%d\n%%%%EOF\n' % (len(objs) + 1, extra, x)
def stream(d, more=b''): return b'<< /Length %d %s>>\nstream\n' % (len(d), more) + d + b'\nendstream'
def one(content, font=b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>', more=(), cmore=b'', extra=b''):
    return make([b'<< /Type /Catalog /Pages 2 0 R >>', b'<< /Type /Pages /Kids [3 0 R] /Count 1 /MediaBox [0 0 300 200] /Resources << /Font << /F1 4 0 R >> >> >>',
                 b'<< /Type /Page /Parent 2 0 R /Contents 5 0 R >>', font, stream(content, cmore)] + list(more), extra)
def words(d): rc, o = host(d); return pages(o)[0][1] if rc == 0 else rc
T = b'BT /F1 12 Tf 20 100 Td (Hello (nested) \\101\\102C) Tj ET'
check(words(one(T)) == ['Hello', '(nested)', 'ABC'], 'brackets in brackets and letters by number')
check(words(one(b'BT /F1 12 Tf 20 100 Td [(Ker) 40 (ning) -300 (gap)] TJ T* <48692074686572 65> Tj ET')) == ['Kerning', 'gap', 'Hi', 'there'], 'kerning keeps a word whole, a wide gap parts words, hexadecimal text')
import base64
z = zlib.compress(T)
check(words(one(base64.a85encode(z) + b'~>', cmore=b'/Filter [/ASCII85Decode /FlateDecode] ')) == ['Hello', '(nested)', 'ABC'], 'packed and then written as text')
check(words(one(z.hex().encode() + b'>', cmore=b'/Filter [/ASCIIHexDecode /FlateDecode] ')) == ['Hello', '(nested)', 'ABC'], 'packed and then written as hexadecimal')
check(words(one(zlib.compress(T, 0), cmore=b'/Filter /FlateDecode ')) == ['Hello', '(nested)', 'ABC'], 'a stream that says it is packed and is stored')
check(words(one(b'BT /F1 12 Tf 20 100 Td (\x01\x02\x03) Tj ET', b'<< /Type /Font /Subtype /Type1 /BaseFont /X /Encoding << /Differences [1 /eacute /fi /Euro] >> >>')) == ['\xe9fi\u20ac'], 'letters by the names of their glyphs')
cm = b'1 begincodespacerange <0000> <ffff> endcodespacerange 1 beginbfchar <0005> <0041> endbfchar 2 beginbfrange <0010> <0013> <0061> <0020> <0021> [<0058> <0059>] endbfrange'
check(words(one(b'BT /F1 12 Tf 20 100 Td <000500100011001300200021> Tj ET', b'<< /Type /Font /Subtype /Type0 /BaseFont /X /Encoding /Identity-H /ToUnicode 6 0 R /DescendantFonts [7 0 R] >>',
      [stream(cm), b'<< /Type /Font /Subtype /CIDFontType2 /BaseFont /X /DW 500 /W [5 [600] 16 19 550] >>'])) == ['AabdXY'], 'two bytes a letter with the file\'s own table')
lost = one(T); lost = lost[:lost.rindex(b'xref\n0')]
check(words(lost) == ['Hello', '(nested)', 'ABC'], 'a file whose table is lost: the objects are found by looking')
rc = host(one(T, extra=b'/Encrypt << /Filter /Standard >> '))[0]; check(rc == 6, 'a locked file is said to be locked')
check(host(b'This is not a PDF file at all.')[0] == 5, 'what is not a PDF file is refused')

# damaged files: whatever happens, it ends, and not with a crash
random.seed(7); bad = []; n = 0
for f in ('packed', 'plain', 'streams', 'office'):
    d = rd(f + '.pdf')
    for k in range(60):
        b = bytearray(d)
        if k % 3 == 0: b = b[:random.randrange(len(b))]
        else:
            for _ in range(random.choice((1, 5, 40))): b[random.randrange(len(b))] = random.randrange(256)
        n += 1
        try:
            rc = host(bytes(b))[0]
            if rc < 0: bad.append((f, k, rc))
            rc = host(bytes(b), 1, 0, 100, 100, b'Ada')[0]
            if rc < 0: bad.append((f, k, 'sign', rc))
        except subprocess.TimeoutExpired: bad.append((f, k, 'too long'))
check(not bad, '%d damaged files, read and signed: no crash, none without an end %s' % (n, bad[:6]))
print('pdf: all passed' if not fails else 'pdf: %d FAILED' % len(fails)); sys.exit(1 if fails else 0)
