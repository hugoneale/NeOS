#!/usr/bin/env python3
"""The search by meaning in Start, worked out ahead of time (shell/smart.p does the asking).

  tools/gensmart.py VECTORS          makes apps/smart.tab from apps/smart.txt, apps/settings.map and a file of word vectors

tools/mkassets.py puts the table into the asset pack (blob below) at every build and needs no vectors for it.

A word of English is a point in space and words of like meaning are near each other. What Start can find by meaning is known when
NeOS is built (its apps, the pages of Settings), so the distances are worked out here and only the near ones are kept: for each common
word up to KEEP things it points at and how strongly, 1 to 15. NeOS adds up small numbers and holds no vectors.

VECTORS is the unpacked npm package wink-embeddings-sg-100d 1.1.0 (MIT licence, made from GloVe, public domain dedication)."""
import json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEEP, VOCAB, NEAR = 6, 30000, 0.50
STOP = set('''a an the my your his her our their its i me you he she it we they this that these those is are was were be been am do does
did done to of in on at by for from with as and or but if so not no can could will would should shall may might must have has had how
what where when which who whom whose why there here any some all every each more most very too just only also than then please want
wants need needs let lets get gets got make makes made go goes us them one im id ill dont into onto out up down off over about like
something thing things someone somebody stuff way app apps application program programs computer'''.split())
SAME = {'colour': 'color', 'colours': 'colors', 'coloured': 'colored', 'todo': 'tasks', 'wifi': 'wireless', 'personalise': 'customize',
        'maths': 'math', 'customise': 'customize', 'equaliser': 'equalizer', 'programme': 'program', 'favourite': 'favorite'}

def words(s): return re.findall(r'[a-z0-9]+', s.lower().replace("'", ''))
def stem(w):
    """the same few endings shell/smart.p takes off (iq_stem)"""
    if len(w) > 4 and w.endswith('ies'): return w[:-3] + 'y'
    if len(w) > 3 and w.endswith('s') and not w.endswith('ss'): return w[:-1]
    return w

def targets():
    """[(kind, name, words)]: kind 1 an app by its name, 2 a page of Settings by its id"""
    pages = {}
    for l in open(os.path.join(ROOT, 'apps/settings.map')):
        m = re.match(r'## (\w+)\|[^|]*\|([^|]*)\|([^|\n]*)', l)
        if m: pages[m[1].upper()] = (m[2], m[3])
    out = []
    for l in open(os.path.join(ROOT, 'apps/smart.txt')):
        l = l.strip()
        if not l or l[0] == ';': continue
        n, d = l.split('|')
        if n[0] == '@':
            if n[1:] not in pages: sys.exit(f'apps/smart.txt: no page {n}')
            out.append((2, n[1:], words(pages[n[1:]][0]), words(pages[n[1:]][1]) + words(d)))
        else: out.append((1, n, words(n), words(d)))
    miss = set(pages) - {n for k, n, *_ in out if k == 2}
    if miss: sys.exit(f'apps/smart.txt: nothing about {sorted(miss)}')
    return out

def learn(path):
    import numpy as np
    d = json.load(open(path)) if path.endswith('.json') else None
    ws = d['words']; vec = d['vectors']
    ids = {w: i for i, w in enumerate(ws)}
    A = np.array([vec[w][:100] for w in ws[:VOCAB]], np.float32)
    mean = A[:VOCAB].mean(0)
    def unit(m): m = m - mean; return m / (np.linalg.norm(m, axis=-1, keepdims=True) + 1e-9)
    T = targets()
    tab = {}
    use = [w for w in ws[:VOCAB] if re.fullmatch(r'[a-z0-9]{2,}', w) and w not in STOP]
    for _, _, n, ds in T: use += [w for w in n + ds if w not in STOP]
    use = sorted({SAME.get(w, w) for w in use} | set(use))
    known = [w for w in use if SAME.get(w, w) in ids]
    U = unit(np.array([vec[SAME.get(w, w)][:100] for w in known], np.float32))
    # how many things a description word belongs to: one that many share says less
    share = {}
    for _, _, n, ds in T:
        for w in set(map(stem, n + ds)): share[w] = share.get(w, 0) + 1
    S = np.zeros((len(use), len(T)), np.float32); at = {w: i for i, w in enumerate(use)}
    for t, (_, _, n, ds) in enumerate(T):
        full = [(w, 1.0 if w in n else 0.92) for w in dict.fromkeys(n + ds) if w not in STOP]
        for w, g in full:
            for v in use:
                if stem(v) == stem(w): S[at[v], t] = max(S[at[v], t], g)
        k = [(w, g) for w, g in full if SAME.get(w, w) in ids]
        if not k: continue
        D = unit(np.array([vec[SAME.get(w, w)][:100] for w, _ in k], np.float32))
        sim = (U @ D.T)
        near = np.sort(sim, 1)[:, ::-1]
        # the nearest word counts most, the next two back it up: one chance neighbour is not a meaning
        s = near[:, 0] * .7 + near[:, 1:3].mean(1) * .3
        for i, w in enumerate(known): S[at[w], t] = max(S[at[w], t], s[i] * .9)
    # words that end up the same once their ending is off share one line: the stronger pull of each
    byst = {}
    for i, w in enumerate(use): byst.setdefault(stem(w), []).append(i)
    out = []
    for w, ii in sorted(byst.items()):
        r = S[ii].max(0); o = np.argsort(-r)[:KEEP]
        # a word near everything tells nothing apart
        spread = max(1.0, float((r > NEAR).sum()) / 5) ** .5
        l = [(int(t), int(round(min(max((r[t] - .35) / .65, 0) * 15 / spread, 15)))) for t in o if r[t] >= NEAR]
        l = [(t, v) for t, v in l if v > 0]
        if l: out.append((w, l))
    return T, out

def ask(q, tab, n):
    s = [0] * n; c = 0
    for w in words(q):
        if w in STOP: continue
        l = tab.get(stem(w))
        c += 1
        for t, v in l or []: s[t] += v
    return s, c
def plain(q, T):
    """the simple way to beat (docs/RULES.md, 8): how many of the words stand in the description, with the same endings taken off"""
    D = [set(map(stem, n + d)) for _, _, n, d in T]
    return [sum(3 if stem(w) in set(map(stem, T[i][2])) else 2 for w in words(q) if w not in STOP and stem(w) in d) for i, d in enumerate(D)]

def measure(T, tab, path, show=False):
    name = [('s:' + n.lower()) if k == 2 else n for k, n, *_ in T]
    r = {'meaning': [0, 0], 'plain words': [0, 0]}; tot = 0
    for l in open(path):
        l = l.strip()
        if not l or l[0] == ';': continue
        q, want = l.split('|'); want = [w for w in want.split(',')]; tot += 1
        for how, s in (('meaning', ask(q, tab, len(T))[0]), ('plain words', plain(q, T))):
            o = sorted(range(len(T)), key=lambda i: (-s[i], i))[:3]
            got = [name[i] for i in o if s[i] > 0]
            r[how][0] += bool(got) and got[0] in want; r[how][1] += any(g in want for g in got)
            if show and how == 'meaning' and not any(g in want for g in got): print('   ', q, '->', got, 'not', want)
    return tot, r

def read():
    T, tab = [], {}
    for l in open(os.path.join(ROOT, 'apps/smart.tab')):
        l = l.rstrip('\n')
        if l.startswith('='): k, n = l[1:].split('|'); T.append((int(k), n))
        elif l and l[0] != ';':
            w, *p = l.split(' '); tab[w] = [(int(x[:-1]), int(x[-1], 16)) for x in p]
    return T, tab

def h24(w):
    """the number a word is found by; shell/smart.p works out the same (iq_hash)"""
    h = 5381
    for c in w.encode(): h = (h * 33 + c) & 0xffffff
    return h

HEAD = '''; apps/smart.tab: made by tools/gensmart.py from apps/smart.txt, apps/settings.map and the word vectors of wink-embeddings-sg-100d 1.1.0
; (MIT licence, Copyright (c) 2024 GRAYPE Systems Private Limited; made from GloVe). Do not edit: edit apps/smart.txt and run it again.
; =kind|name    a thing, in order from 0 (kind 1 an app, 2 a page of Settings); then a word, and for each thing it points at its number
; and how strongly, 1 to f
'''
def main():
    a = sys.argv[1:]
    if len(a) == 1:
        T, tab = learn(a[0])
        used = {}
        for w, _ in tab:
            if h24(w) in used: sys.exit(f'{w} and {used[h24(w)]} have the same number: change iq_hash')
            used[h24(w)] = w
        with open(os.path.join(ROOT, 'apps/smart.tab'), 'w') as f:
            f.write(HEAD)
            for k, n, *_ in T: f.write(f'={k}|{n}\n')
            for w, l in tab: f.write(w + ''.join(f' {t}{v:x}' for t, v in l) + '\n')
        print(len(T), 'things,', len(tab), 'words,', sum(len(l) for _, l in tab), 'pairs')
        for s in ('dev', 'test'): print(s, *measure(T, dict(tab), os.path.join(ROOT, f'tests/data/smart_{s}.txt'), s == 'test'))
        return
    sys.exit(__doc__)

# ---------------------------------------------------------------- the words an action is made of (shell/smart.p, iq_class)
# class -> {value: words}. A word is in one class; what it means where depends on the words around it
CLASS = {
 'FILL': {0: 'please can could you i want need would like my id ill im hey hi ok okay now just lets let us have get with new set start make create give put add thanks some it all',
          1: 'a an', 2: 'the', 3: 'to', 4: 'for', 5: 'me', 6: 'about that of', 7: 'up'},
 'ASKW': {2: 'where wheres which', 0: 'what whats how why who whos whose when whens is are does did was were am should shall may might do has had',
          1: 'write explain summarise summarize translate tell describe compare suggest recommend brainstorm rewrite generate draft plan solve teach advise imagine invent compose think discuss analyse analyze improve correct'},
 'NUM': {**{i: w for i, w in enumerate('zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty'.split())},
         30: 'thirty', 40: 'forty fourty', 50: 'fifty', 60: 'sixty', 90: 'ninety'},
 'UNIT': {1: 'second seconds sec secs s', 60: 'minute minutes min mins m', 3600: 'hour hours hr hrs h'},
 'TIMER': {0: 'timer countdown timers'}, 'ALARM': {0: 'alarm alarms'}, 'WAKE': {0: 'wake'},
 'REMIND': {0: 'remind reminder reminders', 1: 'remember forget'}, 'DONT': {0: 'dont not never'},
 'DAY': {0: 'today', 1: 'tomorrow tommorow tomorow tmrw', 2: 'tonight'},
 'WDAY': {0: 'monday mondays', 1: 'tuesday tuesdays tue tues', 2: 'wednesday wednesdays', 3: 'thursday thursdays thu thur thurs', 4: 'friday fridays fri',
          5: 'saturday saturdays', 6: 'sunday sundays', 8: 'mon', 10: 'wed', 13: 'sat', 14: 'sun'},
 'MONTH': {1: 'january jan', 2: 'february feb', 3: 'march mar', 4: 'april apr', 5: 'may-month', 6: 'june jun', 7: 'july jul', 8: 'august aug',
           9: 'september sep sept', 10: 'october oct', 11: 'november nov', 12: 'december dec'},
 'AMPM': {0: 'oclock', 1: 'am', 2: 'pm'}, 'HALF': {0: 'half'}, 'QUART': {0: 'quarter'}, 'PAST': {0: 'past after'},
 'NOON': {720: 'noon midday lunchtime', 0: 'midnight'},
 'EVERY': {0: 'every each', 1: 'daily', 2: 'weekly', 3: 'monthly', 4: 'yearly annually'},
 'PERIOD': {1: 'day days', 2: 'week weeks', 3: 'month months', 4: 'year years', 5: 'weekday weekdays', 6: 'weekend weekends', 7: 'morning mornings', 8: 'evening evenings afternoon', 9: 'night nights'},
 'ONOFF': {0: 'off', 1: 'on'}, 'TURN': {1: 'enable activate', 2: 'disable deactivate stop', 3: 'turn switch toggle', 4: 'cancel delete remove clear'},
 'SWITCH': {0: 'dark', 1: 'light', 2: 'night nightlight', 3: 'animation animations motion', 4: 'contrast', 5: 'mute muted silence', 6: 'unmute'},
 'MODE': {0: 'mode theme high look', 1: 'reduce less fewer'}, 'VOL': {0: 'volume sound audio speakers'},
 'LOUD': {1: 'louder', 2: 'quieter softer'}, 'BRIGHT': {0: 'brightness', 1: 'brighter', 2: 'dimmer darker'}, 'UPDOWN': {2: 'down lower', 1: 'higher raise increase', 3: 'decrease'},
 'OPEN': {0: 'open launch run show find go'}, 'CALL': {0: 'call ring dial number phone telephone mobile contact contacts', 1: 'email mail', 2: 'address'},
 'POWER': {0: 'lock', 1: 'restart reboot', 2: 'shutdown', 3: 'sleep suspend', 4: 'shut', 5: 'power'},
 'AT': {0: 'at by around'}, 'IN': {0: 'in', 1: 'within'}, 'LINK': {0: 'next this from'}, 'AND': {0: 'and'},
 'AI': {0: 'vega ai assistant ask', 1: 'agent agents hive'}, 'EVENT': {0: 'appointment meeting event birthday calendar'},
 'THING': {0: 'computer pc laptop machine screen system neos'}, 'LIST': {0: 'list todo tasks'}, 'ORD': {0: 'st nd rd th'},
 'JOB': {0: 'fix repair check diagnose investigate inspect'},
 'OP': {1: 'plus', 2: 'minus', 3: 'times multiplied x', 4: 'divided over', 5: 'percent'},
}
# a word that stands in two classes: PERIOD keeps night (night light is found by the word after it), UNIT keeps second
FIRST_WINS = ['PERIOD', 'UNIT', 'FILL']

def classes():
    """[(hash, class number, value)]; 1 is the first class"""
    out, seen = [], {}
    names = list(CLASS)
    for c in FIRST_WINS + [c for c in names if c not in FIRST_WINS]:
        for v, ws in CLASS[c].items():
            for w in ws.split():
                w = {'may-month': 'may'}.get(w, w)
                if w in seen: continue
                seen[w] = 1; out.append((h24(w), names.index(c) + 1, v))
    return out

def ids():
    """the number each thing is opened by: an app's, or 16 + the page's place in apps/settings.map (as apps/gensettings.py counts them)"""
    app = {}
    for m in re.finditer(r'^APP(\d+)\|(.+)$', open(os.path.join(ROOT, 'tools/gentext.py')).read(), re.M): app[m[2]] = int(m[1])
    import glob
    for f in glob.glob(os.path.join(ROOT, 'pkg/*/app.txt')):
        t = open(f).read(); app[re.search(r'^name (.+)$', t, re.M)[1].strip()] = int(re.search(r'^id (\d+)', t, re.M)[1])
    page = {}
    for l in open(os.path.join(ROOT, 'apps/settings.map')):
        m = re.match(r'## (\w+)\|', l)
        if m: page[m[1].upper()] = 16 + len(page)
    return app, page

def blob():
    """what goes into the asset pack: how many things (2 bytes), of words that point (2), of words with a class (2), 2 bytes 0; each thing:
    its number, its kind; each pointing word: 3 bytes hash, how many, the things, how strongly (two to a byte); each class word: 3 bytes
    hash, class, value (2)"""
    T, tab = read(); app, page = ids(); cl = classes()
    # an app or page that is gone keeps its place with kind 0, which nothing finds
    miss = [n for k, n in T if n not in (app if k == 1 else page)]
    if miss: print('gensmart: not here:', *miss, file=sys.stderr)
    o = bytearray()
    for n in (len(T), len(tab), len(cl), 0): o += n.to_bytes(2, 'little')
    for k, n in T:
        i = (app if k == 1 else page).get(n)
        o += bytes([i or 0, k if i is not None else 0])
    for w, l in sorted(tab.items(), key=lambda x: h24(x[0])):
        o += h24(w).to_bytes(3, 'little') + bytes([len(l)]) + bytes(t for t, _ in l)
        s = [v for _, v in l] + [0]
        o += bytes(s[i] | s[i + 1] << 4 for i in range(0, len(l), 2))
    for h, c, v in cl: o += h.to_bytes(3, 'little') + bytes([c]) + v.to_bytes(2, 'little')
    return bytes(o)
def consts(): return [('IC_' + n, i + 1) for i, n in enumerate(CLASS)]
if __name__ == '__main__': main()
