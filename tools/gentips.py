#!/usr/bin/env python3
"""tips/*.txt and pkg/*/tips.txt -> build/tipgen.p: what every control of NeOS does, shown after the pointer has rested on it for two
seconds (shell/tip.p; docs/TIPS.md).
  gentips.py build            build/tipgen.p, from the texts and the numbers in build/apptexts.p, build/appreg.p, build/setmap.p
  gentips.py list             every entry as: app screen from to text
A file:
  ; a remark
  app A_CALC                  whose controls these are (a folder in pkg/ is its own app; tips/shell.txt and tips/menus.txt say `shell`, `menus`)
  about|What the app is for.  shown on its tile in the dock and All apps, and on its title bar
  == 3 converter              the entries that follow hold while the app shows screen 3 (tip_page in apps/sdk.p); `== all` for every screen
  20|What it does.            a control by its number, or by the name of a constant in the sources: CALC_MODE, CALC_MODE+2
  30-39,42|Name|What it does. several at once, and a name in front for a control that has no word on it
  ~4|What this shows.         something to read, registered with tip_area(4, ...); ~@AT_PN_FREE for tip_area(AT_PN_FREE % 400, ...)"""
import glob, os, re, sys
from collections import Counter
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'            # the letters above 127, as in apps/gentexts.py
MENU, MENUT, ABOUT, AREA = 300, 301, 302, 3584
STAGES = {'setup': 1, 'login': 2, 'desk': 3}
LONGEST = 240

def die(m): sys.exit('gentips: ' + m)

CONSTS = {}
def consts():
    fs = glob.glob('shell/*.p') + glob.glob('apps/*.p') + glob.glob('pkg/*/*.p') + ['prog/box.p', 'install/pic.p'] + [f for f in (
        'build/apptexts.p', 'build/appreg.p', 'build/setmap.p', 'build/insttext.p') if os.path.exists(f)]
    for f in fs:
        for m in re.finditer(r'^const (\w+) (\d+|0x[0-9a-fA-F]+)\b', open(f, encoding='utf-8', errors='replace').read(), re.M): CONSTS[m[1]] = int(m[2], 0)

def value(e, where):
    v = 0
    for t in e.split('+'):
        t = t.strip()
        if t.isdigit(): v += int(t)
        elif t in CONSTS: v += CONSTS[t]
        else: die('%s: no such number or constant: %s' % (where, t))
    return v

def read(f, app=None):
    """[(app, screen, [(from, to)], text)]"""
    out, page = [], 0
    for n, l in enumerate(open(f, encoding='utf-8').read().splitlines(), 1):
        w = '%s:%d' % (f, n)
        if not l.strip() or l[0] == ';': continue
        if l.startswith('app '):
            k = l[4:].strip(); page = 0
            app = {'shell': 0, 'menus': MENU}[k] if k in ('shell', 'menus') else value(k, w); continue
        if l.startswith('== '):
            k = l[3:].split()[0]; page = 0 if k == 'all' else STAGES[k] if app == 0 and k in STAGES else value(k, w); continue
        p = l.split('|')
        if len(p) not in (2, 3): die('%s: a line is `numbers|text` or `numbers|name|text`: %s' % (w, l))
        if app is None: die('%s: no `app` line before it' % w)
        text = '\n'.join(x.strip() for x in p[1:])
        odd = [c for c in text if c not in EXTRA and c != '\n' and not 32 <= ord(c) < 127]
        if odd: die('%s: no font has %s' % (w, odd))
        if not text or len(text) > LONGEST: die('%s: %d letters, at most %d' % (w, len(text), LONGEST))
        if p[0] == 'about': out.append((ABOUT, 0, [(app, app)], text)); continue
        by = {}
        for e in p[0].split(','):
            e = e.strip(); add = 0; dom = app
            if e[0] == '~': e, add = e[1:], AREA
            if app == MENU: dom = MENU if e.startswith('AT_') else MENUT
            a, _, b = e.partition('-')
            if a[0] == '@': r = (value(a[1:], w) % 400 + add,) * 2          # a reading known by its label: tip_area(k % 400, ...)
            else: r = (value(a, w) + add, value(b or a, w) + add)
            if not 0 <= r[0] <= r[1] < 4096: die('%s: %s is no control number' % (w, e))
            by.setdefault(dom, []).append(r)
        out += [(d, page, r, text) for d, r in by.items()]
    return out

def everything():
    consts()
    out = []
    for f in sorted(glob.glob('tips/*.txt')): out += read(f)
    pk = os.environ.get('NEOS_PKG', 'pkg')
    for f in sorted(glob.glob(pk + '/*/tips.txt')):
        out += read(f, CONSTS['A_' + os.path.basename(os.path.dirname(f)).upper()])
    # the same number twice on one screen is a mistake
    seen = {}
    for d, p, rs, t in out:
        for a, b in rs:
            for i in range(a, b + 1):
                if (d, p, i) in seen: die('app %d screen %d: control %d is described twice: "%s" and "%s"' % (d, p, i, seen[d, p, i], t))
                seen[d, p, i] = t
    return out

def pack(raw):
    """byte pairs: a code nobody uses stands for two others (as apps/gensettings.py)"""
    data, free, table = list(raw), [c for c in range(255, 3, -1) if c not in set(raw)], []
    for c in free:
        (pair, times), = Counter(zip(data, data[1:])).most_common(1)
        if times < 5: break
        new, i = [], 0
        while i < len(data):
            if i + 1 < len(data) and (data[i], data[i + 1]) == pair: new.append(c); i += 2
            else: new.append(data[i]); i += 1
        data = new; table.append((c, *pair))
    return table, data

def build():
    es = everything()
    num = lambda v: bytes([33 + (v >> 6), 33 + (v & 63)])
    enc = lambda s: bytes(128 + EXTRA.index(c) if c in EXTRA else ord(c) for c in s)
    raw, last = b'', None
    # what holds for every screen first: what one screen says itself ends the search
    for d, p, rs, t in sorted(es, key=lambda e: e[:2]):
        if (d, p) != last: raw += b'\1' + num(d) + bytes([33 + p]); last = d, p
        for a, b in rs: raw += b'\2' + num(a) if a == b else b'\3' + num(a) + num(b)
        raw += enc(t)
    raw += b'\0'
    table, data = pack(raw)
    o = ['; generated by tools/gentips.py from tips/ and pkg/*/tips.txt. Do not edit.', 'const TIP_PACK %d' % len(data),
         'static TPK %d' % ((len(data) + 7) // 8 * 8), 'static TPP 2048', '; 0 how far it has been read, 1 how many letters wait in TPW, 2 it is in place', 'static TPR 24', 'static TPW 2048',
         'fn tip_open', '  r = static TPR', '  st64 r 0 0', '  st64 r 1 0', '  v = ld64 r 2', '  if ne v 0', '    ret', '  end', '  st64 r 2 1', '  b = static TPK']
    for i in range(0, len(data), 8): o.append('  st64 b %d 0x%x' % (i // 8, int.from_bytes(bytes(data[i:i + 8]), 'little')))
    o.append('  p = static TPP')
    for c, a, b in table: o.append('  st64 p %d %d' % (c, 65536 | a << 8 | b))
    o += ['endfn', '; the next letter of the run', 'fn tip_next -> i64', '  r = static TPR', '  w = static TPW', '  p = static TPP', '  n = ld64 r 1', '  c = 0',
          '  if eq n 0', '    i = ld64 r 0', '    if uge i TIP_PACK', '      ret 0', '    end', '    b = static TPK', '    c = ld8 b i', '    i = add i 1', '    st64 r 0 i',
          '  else', '    n = sub n 1', '    c = ld64 w n', '  end', '  loop', '    v = ld64 p c', '    if eq v 0', '      break', '    end',
          '    x = and v 255', '    st64 w n x', '    n = add n 1', '    c = shr v 8', '    c = and c 255', '  end', '  st64 r 1 n', '  ret c', 'endfn']
    open('build/tipgen.p', 'w').write('\n'.join(o) + '\n')
    print('tips: %d entries for %d controls, %d bytes packed into %d' % (len(es), sum(b - a + 1 for e in es for a, b in e[2]), len(raw), len(data) + 3 * len(table)))

if __name__ == '__main__':
    if sys.argv[1:] == ['build']: build()
    elif sys.argv[1:] == ['list']:
        for d, p, rs, t in everything():
            for a, b in rs: print(d, p, a, b, t.replace('\n', '|'))
    else: sys.exit(__doc__)
