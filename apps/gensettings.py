#!/usr/bin/env python3
"""apps/settings.map -> build/setmap.p: the pages of Settings, packed, and a constant for every category, page and control.
A line of the map becomes 8 bytes and four texts (the last from tips/setrows.map: what a setting does, when the map does not say it), each ending in 0 (setpages.p, "the map"). The whole is packed by replacing the
pair of bytes that is found most often with one unused byte, again and again (byte pair encoding), and undone once at start-up.
usage: gensettings.py apps/settings.map build/setmap.p        gensettings.py apps/settings.map --count"""
import re, sys
from collections import Counter

EXTRA = '•·↑↓—…▶✓○●→»×÷−←'            # the letters above 127, as in apps/gentexts.py
ICONS = dict(acc=26, apps=22, bat=20, bell=15, bin=31, bolt=96, brain=97, bt=13, cam=98, check=99, chip=45, clip=30, clock=24, cloud=100,
    code=101, con=102, copy=29, desk=27, dock=104, down=55, drive=50, ear=105, eye=106, film=107, flag=32, flow=108, folder=1, game=109,
    globe=2, grid=111, hand=112, hex=35, history=113, home=33, info=25, kbd=114, key=115, laptop=116, link=118, lock=21, mail=119,
    mic=120, mouse=121, music=122, pad=123, palette=47, panel=76, pen=28, phone=124, pic=8, pin=125, plane=16, play=126, plug=127,
    print=128, pulse=44, restart=51, robot=43, search=19, share=130, shield=131, snap=132, snaps=133, spark=6, store=134, sun=12,
    sync=135, terminal=3, text=136, usb=138, user=23, users=139, vol=11, wave=141, wifi=10, windows=142, wrench=143)
COLOURS = dict(violet=0, blue=1, green=2, amber=3, rose=4, slate=5)
# where a setting works today, and the app that opens there (0: nothing to open)
PLACES = {'USB drive': 'A_USBDRIVE', 'Photos': 'A_PHOTOS', 'Program Check': 'A_CHECK', 'Backup': 'A_BACKUP', 'Fonts': 'A_FONTBOOK',
    'Recorder': 'A_RECORDER', 'Clock': 'A_CLOCK', 'Games': 'A_GAMES', 'Devices': 'A_DEV', 'Jepa and kernel': 'A_JEPA', 'Personalise': 'A_PERS', 'VEGA': 'A_VEGA', "VEGA's chat": 'A_VEGA',
    'the Audio Mixer': 'A_MIX', 'the Disk Utility': 'A_DISK', 'the Hive': 'A_HIVE', 'the System Monitor': 'A_RES',
    'the Task Manager': 'A_TASK', 'the Terminal': 'A_TERM', 'the NeOS-AI disc': 0, 'the boot menu': 0, 'the installer': 0,
    'the search field': 0, 'the start-up check': 0, 'the theme': 0, 'the top bar': 0, 'the updater': 0}
HEROES = dict(link=1, user=2, version=3, devices=4)
CTL = dict(sw=1, sl=2, dd=3, seg=4, btn=5, val=6, go=7, swatch=8)
CAT, PAGE, GROUP, ROW, SUB, HERO, WAIT, PLACE, THEMES, SCREENS, AGENTS = range(1, 12)
LIVE, ELSE, SOON, FIXED = 1, 2, 3, 4          # 0: it waits

def read(path):
    waits, cats, cat, page, group = {}, [], None, None, None
    for n, l in enumerate(open(path, encoding='utf-8').read().splitlines(), 1):
        def need(ok, what):
            if not ok: sys.exit('%s:%d: %s: %s' % (path, n, what, l))
        if not l.strip() or l[0] == ';': continue
        if l[0] == '@':
            k, t = l[1:].split('|'); waits[k] = t; continue
        if l.startswith('### '):
            p = l[4:].split('|')
            group = dict(name=p[0], wait=p[1][1:] if len(p) > 1 else page.get('wait'), rows=[]); page['groups'].append(group); continue
        if l.startswith('## '):
            p = l[3:].split('|'); need(p[1] in ICONS, 'no such icon')
            page = dict(id=p[0], icon=ICONS[p[1]], name=p[2], desc=p[3], groups=[], top=[])
            if len(p) > 4: page['wait'] = p[4][1:]
            cat['pages'].append(page); continue
        if l.startswith('# '):
            p = l[2:].split('|'); need(p[1] in ICONS and p[2] in COLOURS, 'no such icon or colour')
            cat = dict(id=p[0], icon=ICONS[p[1]], colour=COLOURS[p[2]], name=p[3], desc=p[4], pages=[], top=[]); page = None
            cats.append(cat); continue
        if l[0] == '!':
            (page or cat)['top'].append(l[1:].split('|')); continue
        mark = l[0] if l[0] in '=:~^-' else ''
        name, desc, ctl, last = ((l[1:] if mark else l).split('|') + ['', '', ''])[:4]
        need(re.fullmatch(r'sw:[01]|sl:\d+(:[^:]+:[^:]+)?|dd:.+|seg:.+\*.*|btn:.+|val:.*|go:.*|swatch', ctl), 'no such control')
        r = dict(name=name, desc=desc, ctl=ctl, state={'=': LIVE, ':': FIXED, '~': ELSE, '^': SOON}.get(mark, 0), sub=mark == '-', bind='', place='', wait='')
        if mark in ('=', ':') and mark: r['bind'] = last
        elif mark == '~': need(last in PLACES, 'no such place'); r['place'] = last
        elif mark != '^':
            r['wait'] = last[1:] if last else group['wait']
            need(r['wait'] in waits, 'it does not say what it waits for')
        group['rows'].append(r)
    return waits, cats

def said(cats, path='tips/setrows.map'):
    """every setting says what it does: on its row, or here, for whoever rests on it (docs/TIPS.md)"""
    tips, page, used = {}, '', set()
    for n, l in enumerate(open(path, encoding='utf-8').read().splitlines(), 1):
        if not l.strip() or l[0] == ';': continue
        if l.startswith('## '): page = l[3:]; continue
        k, _, t = l.partition('|')
        if not t or (page, k) in tips: sys.exit('%s:%d: no words, or said twice: %s' % (path, n, l))
        tips[page, k] = t
    for c in cats:
        for p in c['pages']:
            for r in rows(p):
                k = p['name'], r['name']; r['tip'] = ''
                if r['desc']: continue
                if k not in tips: sys.exit('%s: under "## %s", say in a line what this setting does: %s|...' % (path, *k))
                r['tip'] = tips[k]; used.add(k)
    left = sorted(set(tips) - used)
    if left: sys.exit('%s: no such setting, or its row says it already: %s' % (path, left))

def rows(p): return [r for g in p['groups'] for r in g['rows']]

def main(path, out):
    waits, cats = read(path)
    said(cats)
    every = [r for c in cats for p in c['pages'] for r in rows(p)]
    n = Counter(r['state'] for r in every)
    if out == '--count':
        print('%d categories, %d pages, %d settings: %d work here, %d are fixed, %d work elsewhere, %d come soon, %d wait' % (
            len(cats) - 1, sum(len(c['pages']) for c in cats), len(every), n[LIVE], n[FIXED], n[ELSE], n[SOON], n[0]))
        return
    wl, pl = list(waits), list(PLACES)
    unused = set(wl) - {r['wait'] for r in every}
    if unused: sys.exit('%s: nothing waits for %s' % (path, ', '.join(sorted(unused))))
    binds = []
    for r in every:
        if r['bind'] and r['bind'] not in binds: binds.append(r['bind'])
    nodes = []
    def text(s):
        # the fonts have no other letters
        odd = [c for c in s if c not in EXTRA and not (32 <= ord(c) < 127 or c == '\1')]
        if odd: sys.exit('%s: no font has %s: %s' % (path, odd, s))
        return bytes(128 + EXTRA.index(c) if c in EXTRA else ord(c) for c in s)
    def node(t, a=0, b=0, c=0, d=0, e=0, f=0, g=0, name='', desc='', extra='', tip=''):
        nodes.append(bytes([t, a, b, c, d, e, f, g]) + b''.join(text(s) + b'\0' for s in (name, desc, extra, tip)))
    def tops(p):
        for h in p['top']:
            if h[0] == 'hero':
                glyph = int(h[1].split('-')[0])
                node(HERO, HEROES.get(h[5] if len(h) > 5 else '', 0), g=glyph, name=h[2], desc=h[3], extra=h[4])
            else: node({'themes': THEMES, 'screens': SCREENS, 'agents': AGENTS}[h[0]])
    def shared(rs):
        """what all of these wait for, or where all of them work, when that is one thing: said once, above them"""
        s = {('w', r['wait']) if not r['state'] else ('p', r['place']) if r['state'] == ELSE else ('x', id(r)) for r in rs}
        k, v = s.pop() if len(s) == 1 else ('x', 0)
        return 0 if k == 'x' else wl.index(v) + 1 if k == 'w' else 128 + pl.index(v)
    pageno = 0
    names = []
    first = 0
    for ci, c in enumerate(cats):
        node(CAT, a=len(c['pages']), b=first, c=c['colour'], g=c['icon'], name=c['name'], desc=c['desc'])
        first += len(c['pages'])
        names.append('const SC_%s %d' % (c['id'].upper(), ci))
        tops(c)
    for ci, c in enumerate(cats):
        for p in c['pages']:
            k = Counter(r['state'] for r in rows(p))
            whole = shared(rows(p))
            if whole >= 128 or len(p['groups']) == 0: whole = 0
            node(PAGE, a=whole, b=len(rows(p)) | (128 if k[FIXED] else 0), c=ci, d=k[LIVE], e=k[ELSE], f=k[SOON], g=p['icon'], name=p['name'], desc=p['desc'])
            names.append('const SP_%s %d' % (re.sub(r'\W', '', p['id']).upper(), 16 + pageno)); pageno += 1
            tops(p)
            for g in p['groups']:
                one = 0 if whole else shared(g['rows'])
                node(GROUP, a=one, name=g['name'])
                for i, r in enumerate(g['rows']):
                    kind, _, val = r['ctl'].partition(':')
                    v = 0
                    if kind in ('sw', 'sl'):
                        q = val.split(':'); v = int(q[0]); val = '\1'.join(q[1:])
                    if kind == 'seg':
                        q = val.split(','); v = next(i for i, x in enumerate(q) if x.endswith('*')); val = '\1'.join(q).replace('*', '')
                    if r['state'] in (LIVE, FIXED): arg = binds.index(r['bind']) + 1 if r['bind'] else 0
                    elif r['state'] == ELSE: arg = 128 + pl.index(r['place'])
                    elif r['state'] == SOON: arg = 0
                    else: arg = wl.index(r['wait']) + 1
                    # e: 1 when the reason stands above already, 2 when settings hang under this one
                    e = (1 if (whole or one) else 0) | (2 if i + 1 < len(g['rows']) and g['rows'][i + 1]['sub'] and not r['sub'] else 0)
                    node(SUB if r['sub'] else ROW, a=r['state'], b=CTL[kind], c=arg, d=v, e=e, name=r['name'], desc=r['desc'], extra=val, tip=r['tip'])
    for w in wl: node(WAIT, name=waits[w])
    for p in pl: node(PLACE, name=p)
    raw = b''.join(nodes)
    # byte pairs: a code that the map does not use stands for two others
    data, free = list(raw), [c for c in range(255, 1, -1) if c not in set(raw)]
    table = []
    for c in free:
        (pair, times), = Counter(zip(data, data[1:])).most_common(1)
        if times < 5: break
        new, i = [], 0
        while i < len(data):
            if i + 1 < len(data) and (data[i], data[i + 1]) == pair: new.append(c); i += 2
            else: new.append(data[i]); i += 1
        data = new; table.append((c, *pair))
    pack = bytes(x for t in table for x in t) + bytes(data)
    def undo(b, t):
        d = {c: (x, y) for c, x, y in t}; o, st = bytearray(), []
        for v in b:
            st.append(v)
            while st:
                v = st.pop()
                if v in d: st += [d[v][1], d[v][0]]
                else: o.append(v)
        return bytes(o)
    assert undo(data, table) == raw
    o = ['; generated by apps/gensettings.py from apps/settings.map. Do not edit; edit the map.'] + names
    o += ['const SB_%s %d' % (b.upper(), i + 1) for i, b in enumerate(binds)]
    o += ['const SM_CATS %d' % len(cats), 'const SM_PAGES %d' % pageno, 'const SM_NODES %d' % len(nodes), 'const SM_WAITS %d' % len(wl),
          'const SM_ALL %d' % len(every), 'const SM_LIVE %d' % n[LIVE], 'const SM_LEN %d' % len(raw), 'const SM_PACK %d' % len(pack), 'const SM_PAIRS %d' % len(table)]
    o += ['static SMPK %d' % ((len(pack) + 15) // 8 * 8), 'fn sm_packed', '  b = static SMPK']
    for i in range(0, len(pack), 8): o.append('  st64 b %d 0x%x' % (i // 8, int.from_bytes(pack[i:i + 8], 'little')))
    o += ['endfn', '; the app that opens where a setting works', 'fn sm_app i:i64 -> i64']
    for i, p in enumerate(pl):
        if PLACES[p]: o += ['  if eq i %d' % i, '    ret %s' % PLACES[p], '  end']
    o += ['  ret 0', 'endfn']
    open(out, 'w').write('\n'.join(o) + '\n')
    print('settings: %d pages, %d settings, %d bytes packed into %d' % (pageno, len(every), len(raw), len(pack)))
main(*sys.argv[1:3])
