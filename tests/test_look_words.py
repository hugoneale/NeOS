#!/usr/bin/env python3
"""Looks asked for in words (apps/gene.p, apps/lookwords.txt): the words are understood, the colours are the ones exact OKLCH maths
gives, and every look that can be asked for can be read. Run: tests/test_look_words.py (builds the simulator)."""
import math, os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
NAMES = [l.split('|')[0] for l in open('apps/look.txt').read().splitlines() if l.strip() and l[0] not in '#=']
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)))
    fails += not ok
def looks(*said, how='chat vega '):
    """say each thing in a terminal; the numbers of the interface after each, as a list of dicts (None: as the theme has it)"""
    s = Sc().app('term').t(8)
    for w in said:
        # typed without drawing a picture for every key
        for ch in (how if isinstance(w, str) else '') + (w if isinstance(w, str) else w[0]): s.c += [f'K {ord(ch)} 0', 'T']
        s.c += ['K 13 0', 'T', 'T', 'Q']
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
    v = [int(l[2:]) - 1 for l in p.stderr.decode().split('\n') if l.startswith('Q ')]
    n = len(NAMES)
    assert p.returncode == 0 and len(v) == n * len(said), p.stderr.decode()[-300:]
    return [{k: (None if x < 0 else x) for k, x in zip(NAMES, v[i * n:(i + 1) * n])} for i in range(len(said))]

# ---------------------------------------------------------------- exact colour maths, in floating point
def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def rgb(c): return [lin((c >> s & 255) / 255) for s in (16, 8, 0)]
def lum(c): r, g, b = rgb(c); return 0.2126 * r + 0.7152 * g + 0.0722 * b
def contrast(a, b): x, y = sorted((lum(a), lum(b))); return (y + 0.05) / (x + 0.05)
def lch(c):
    r, g, b = rgb(c)
    l, m, s = (x ** (1 / 3) for x in (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b,
                                      0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b))
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360
def turn(a, b): return abs((a - b + 180) % 360 - 180)

def readable(name, k):
    bad = [x for x in (('ink', 'card'), ('muted', 'card')) if contrast(k[x[0]], k[x[1]]) < 4.5] + [x for x in ('accent', 'bar') if contrast(0xffffff, k[x]) < 4.5]
    check(name + ': text reads on its card, white reads on the accent and the bars', not bad, bad)

# ---------------------------------------------------------------- the words
r = looks('make it calmer and blue', 'keep', 'darker', 'make it a bit rounder', 'undo', 'make it look like windows xp', 'what time is it', 'is the sky blue?', 'i think blue whales are big')
a, kept, darker, rounder, undone, xp, time, sky, whale = r
check('"make it calmer and blue": hue is blue, energy is lower, softer corners, its own background', a['hue'] == 258 and a['energy'] == 25 and a['scene'] == 1 and a['corner'] == 11, a)
L, C, h = lch(a['accent'])
check('its accent is blue by exact OKLCH maths (hue within 4 degrees of 258)', turn(h, 258) <= 4, (L, C, h))
readable('"make it calmer and blue"', a)
check('"keep" keeps it', kept == a)
check('"darker" on trial: lower tone, a darker card, the same hue', darker['tone'] == a['tone'] - 14 and lch(darker['card'])[0] < lch(a['card'])[0] and darker['hue'] == 258, darker)
check('"a bit rounder": half the step', rounder['corner'] == 11 + 3, rounder['corner'])
check('"undo" ends the trial: back to what was kept', undone == a, undone)
check('a look by name still works and is not a grown one', xp['accent'] == 0x245edb and xp['hue'] is None and xp['scene'] is None, xp)
check('talk that is not about the look changes nothing', time == xp and sky == xp and whale == xp)

r = looks('make it look like a forest at night', 'bluer', 'bluish', 'much more blue', 'less vivid', 'high contrast', 'square', 'pill')
check('"a forest at night": green and dark', r[0]['hue'] == 148 and r[0]['dark'] == 1 and r[0]['tone'] < 20, r[0])
check('"bluer" goes two fifths of the way to blue, "bluish" one fifth, "much more blue" most of what is left',
      r[1]['hue'] == 148 + (258 - 148) * 40 // 100 and r[2]['hue'] == r[1]['hue'] + (258 - r[1]['hue']) * 20 // 100 and r[3]['hue'] > 235, [x['hue'] for x in r[:4]])
check('"less vivid" takes colour away', r[4]['vivid'] == r[3]['vivid'] - 25, r[4]['vivid'])
check('two words that mean one thing: "high contrast"', r[5]['contrast'] == 100 and r[5]['card_opacity'] == 256 and contrast(r[5]['ink'], r[5]['card']) > 12, r[5])
check('"square" and "pill" set the corners', r[6]['corner'] == 1 and r[7]['corner'] == 24)

r = looks('make it red', 'make it green', 'lava', 'marble and gold')
check('the hue turns the short way and the colours follow it', all(turn(lch(x['accent'])[2], x['hue']) <= 6 for x in r[:2]), [(x['hue'], lch(x['accent'])) for x in r[:2]])
check('"lava" brings the lava background back, "marble" the stone, which is pale', r[2]['scene'] == 0 and r[2]['theme'] == 1 and r[3]['theme'] == 2 and r[3]['dark'] == 0, r[3])

# every hue, dark and light, strong and weak: the colour is the one asked for and everything can be read
bad = []
said = []
for hue in range(0, 360, 24):
    for tone in (0, 30, 60, 100):
        said.append((f'look hue {hue}', f'look tone {tone}', f'look vivid {(hue * 7 + tone) % 101}', f'look contrast {(hue + tone * 3) % 101}', f'look tint {(hue * 3) % 101}'))
flat = [(c,) for group in said for c in group]
r = looks(*flat)
n = 0
for i, group in enumerate(said):
    k = r[i * 5 + 4]
    hue = int(group[0].split()[-1]); tone = int(group[1].split()[-1])
    L, C, h = lch(k['accent'])
    cl = lch(k['card'])[0]
    if contrast(k['ink'], k['card']) < 4.5 or contrast(k['muted'], k['card']) < 4.5 or contrast(0xffffff, k['accent']) < 4.5 or contrast(0xffffff, k['bar']) < 4.5: bad.append(('unreadable', group))
    elif C > 0.03 and turn(h, hue) > 8: bad.append(('hue', group, h))
    elif (tone < 50) != (cl < 0.5) or k['dark'] != (tone < 50): bad.append(('tone', group, cl))
    n += 1
check(f'{n} looks set number by number (15 hues, 4 tones): right hue, right light or dark, all readable', not bad, bad[:3])

r = looks('surprise me', 'surprise me', 'something different')
check('"surprise me" gives a new look each time, and "something different" another background', r[0]['hue'] is not None and (r[0]['hue'], r[0]['seed']) != (r[1]['hue'], r[1]['seed']) and r[2]['seed'] != r[1]['seed'] and r[2]['hue'] == r[1]['hue'], [(x['hue'], x['seed']) for x in r])
for i, x in enumerate(r[:2]): readable(f'surprise {i + 1}', x)

# every word of the list alone: understood, and what it gives can be read
words = [l.split('|')[0].strip() for l in open('apps/lookwords.txt').read().splitlines() if '|' in l and l[0] != '#']
bad = []
for i in range(0, len(words), 40):
    part = words[i:i + 40]
    r = looks(*sum(([w, 'undo'] for w in part), []))
    for j, w in enumerate(part):
        k = r[j * 2]
        if k['hue'] is None: bad.append((w, 'not understood'))
        elif contrast(k['ink'], k['card']) < 4.5 or contrast(k['muted'], k['card']) < 4.5 or contrast(0xffffff, k['accent']) < 4.5: bad.append((w, 'unreadable'))
check(f'each of the {len(words)} words alone is understood and gives a readable look', not bad, bad[:5])
sys.exit(1 if fails else 0)
