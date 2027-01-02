"""Spacing, measured from what was drawn: the lines of words and the sheets of glass of a picture (command u of build/neos-sim-words, in
the order they were drawn) and its controls (command L). tests/test_ground.py runs it over every screen it reads, tests/test_space.py over every
app in a folder on a large and a small screen. Each rule gives (rule, what, where); boxes are x, y, width, height."""
import collections, struct

CARDS = ('solitaire', 'spider', 'freecell', 'hearts', 'mahjong', 'chess')      # cards and tiles lie on each other, and their signs in the corner

def cap(assets, f): return max(6, struct.unpack_from('<H', assets, f + 72 * 16 + 6)[0])

def on_sheets(lines):
    """the words nothing lies over, each with the sheet it stands on: {sheet: [(x, top, w, h, font)]}; pieces of one line are joined"""
    sheets, words = [], []
    for k, (x, y, w, f, c) in enumerate(lines):
        if f == 0: sheets.append((k, x, y, w, c))
        else: words.append((k, x, y, w, f))
    res = collections.defaultdict(list)
    for k, x, y, w, f in words:
        over = lambda s: s[1] < x + w and x < s[1] + s[3] and s[2] < y and y - 6 < s[2] + s[4]
        holds = lambda s: s[1] <= x + w / 2 <= s[1] + s[3] and s[2] <= y <= s[2] + s[4]
        if any(s[0] > k and over(s) for s in sheets): continue
        under = [s for s in sheets if s[0] < k and holds(s)]
        on = res[under[-1] if under else None]
        if any(o[:5] == [x, y, w, f, o[4]] for o in on): continue
        for o in on:
            if o[1] == y and o[3] == f and -2 <= x - o[0] - o[2] <= 9: o[2] = max(o[2], x + w - o[0]); break
        else: on.append([x, y, w, f, 0])
    return res

def faults(name, lines, controls, assets):
    """what is wrong on one picture"""
    out = []; cards = name.split(':')[0] in CARDS
    top = max([a >> 12 for a, *_ in controls if a >> 12 not in (999, 904)] or [0])
    ctl = sorted({(a >> 12, a & 4095, x, y, w, h) for a, x, y, w, h in controls if w > 0 and h > 0 and (a >> 12 in (0, 999, top))})
    for sheet, words in on_sheets(lines).items():
        box = [(x, y - cap(assets, f), w, cap(assets, f), f) for x, y, w, f, _ in words if w > 1]
        for i, a in enumerate(box):
            for b in box[:i]:
                ox = min(a[0] + a[2], b[0] + b[2]) - max(a[0], b[0]); oy = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1])
                if ox > 3 and oy > 2 and not cards: out.append(('words on words', a[:4], b[:4]))
        if cards: continue
        for a in box:
            cx, cy = a[0] + a[2] / 2, a[1] + a[3] / 2
            last = max([i for i, (k, x, y, w, h) in enumerate(controls) if k & 4095 == 999 and x <= cx < x + w and y <= cy < y + h] or [-1])
            shut = {(k >> 12, k & 4095, x, y, w, h) for k, x, y, w, h in controls[:max(last, 0)]} - {(k >> 12, k & 4095, x, y, w, h) for k, x, y, w, h in controls[last + 1:]}
            inside = [c for c in ctl if c not in shut and c[2] <= cx < c[2] + c[4] and c[3] <= cy < c[3] + c[5] and
                      (sheet is None or (c[2] >= sheet[1] - 2 and c[3] >= sheet[2] - 2 and c[2] + c[4] <= sheet[1] + sheet[3] + 2 and c[3] + c[5] <= sheet[2] + sheet[4] + 2))]
            if not inside: continue
            c = min(inside, key=lambda c: c[4] * c[5]); l, r = a[0] - c[2], c[2] + c[4] - a[0] - a[2]
            button = 28 <= c[5] <= 44
            if 1 <= a[2] <= 18 and l > c[4] / 2 and cy < c[3] + c[5] / 2 and c[4] <= 48: continue      # the count on the corner of a picture
            need = 6 if c[5] == 36 and c[4] > 50 else 2 if c[5] > 64 and abs(l - r) <= 1 else 3        # a name in the middle under its picture: the place next to it starts 4 further on
            if c[4] > 16 and min(l, r) < need: out.append(('words at the edge of their control', a[:4], c[2:]))
            t, b = a[1] - c[3], c[3] + c[5] - a[1] - a[3]
            alone = [q for q in box if c[2] <= q[0] + q[2] / 2 < c[2] + c[4] and c[3] <= q[1] + q[3] / 2 < c[3] + c[5]]
            if len(alone) == 1 and button and abs(t - b) > 5: out.append(('words not in the middle', a[:4], c[2:]))
    if cards: return out
    rows = collections.defaultdict(list)
    for c in ctl: rows[c[0], c[3], c[4], c[5]].append(c)           # like ones only: the gaps between groups are wider on purpose
    for k, r in rows.items():
        r.sort(key=lambda c: c[2]); g = [v for v in (q[2] - p[2] - p[4] for p, q in zip(r, r[1:])) if 2 <= v < 40]
        if len(g) >= 2 and 2 <= max(g) - min(g) <= 4: out.append(('uneven gaps', k, tuple(g)))
    for i, a in enumerate(ctl):
        for b in ctl[:i]:
            if a[0] != b[0] or a[0] == 0 or 999 in (a[1], b[1]): continue       # the desktop's tiles lie under its panels; 999 only says something when pointed at
            ox = min(a[2] + a[4], b[2] + b[4]) - max(a[2], b[2]); oy = min(a[3] + a[5], b[3] + b[5]) - max(a[3], b[3])
            into = lambda p, q: p[2] >= q[2] - 1 and p[3] >= q[3] - 1 and p[2] + p[4] <= q[2] + q[4] + 1 and p[3] + p[5] <= q[3] + q[5] + 1
            if ox > 3 and oy > 3 and not into(a, b) and not into(b, a): out.append(('controls over each other', a, b))
    return out
