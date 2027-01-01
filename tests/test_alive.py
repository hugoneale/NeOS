#!/usr/bin/env python3
"""Living colour (apps/alive.p, docs/LOOK.md): any accent colours the whole system, the soda room has a dark light, and the
colours follow the sound NeOS plays, smoothly and never past what can be read.
Run: python3 tests/test_alive.py   (build the simulator first: tools/build_sim.sh)"""
import colorsys, io, os, subprocess, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
sys.path.insert(0, 'tools')
import shot
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok: fails.append(what)

def run(lines):
    """the script after sign-in, with no tiles over the wallpaper: the pictures it asked for and the numbers of every A"""
    p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(['P 42 1'] + shot.login() + ['T', 'R'] + lines) + '\n').encode(), capture_output=True)
    out, i, frames = p.stdout, 0, []
    while i < len(out):
        parts = out[i:i + 20].split(b'\n', 3); w, h = map(int, parts[1].split()); hl = len(parts[0]) + len(parts[1]) + len(parts[2]) + 3
        frames.append(np.frombuffer(out[i + hl:i + hl + w * h * 3], np.uint8).reshape(h, w, 3)); i += hl + w * h * 3
    v = [int(l[2:]) for l in p.stderr.decode().split('\n') if l.startswith('A ')]
    return frames, [v[k:k + 5] for k in range(0, len(v), 5)]
def lum(c):
    o = 0
    for sh, w in ((16, .2126), (8, .7152), (0, .0722)):
        x = ((c >> sh) & 255) / 255; o += w * (x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4)
    return o
def ratio(a, b):
    x, y = lum(a) + .05, lum(b) + .05
    return max(x, y) / min(x, y)
def hue(c): return colorsys.rgb_to_hsv((c >> 16 & 255) / 255, (c >> 8 & 255) / 255, (c & 255) / 255)[0] * 360
def gap(a, b): return min((a - b) % 360, (b - a) % 360)
# the wallpaper where no window, bar, panel or tile stands
def wall(f): return f[620:960, 1320:1900].reshape(-1, 3).astype(float)
def soda_hue(f):
    """the hue of the most colourful tenth of the wallpaper: the soda"""
    w = wall(f); s = w.max(1) - w.min(1); top = w[s >= np.percentile(s, 90)].mean(0)
    return colorsys.rgb_to_hsv(*(top / 255))[0] * 360
def chroma(f):
    w = wall(f); return (w.max(1) - w.min(1)).mean()
def light(f): return wall(f).mean() / 255

HOME = 0xc43d4e
# ---- at rest, under the theme's own accent, nothing is changed
fr, a = run(['A', 'S', 'G 0', 'T', 'A', 'S'])
check(a[0][0] == HOME and a[0][4] == 0, 'at rest the accent is the one chosen and the sound has no hold (%06x, %d)' % (a[0][0], a[0][4]))
base_ink, base_card = a[0][1], a[0][3]
check((a[0][1], a[0][3]) == (0x300f12, 0xf7f1f1), 'under the theme\'s own accent writing and card are the Soda palette as it was')

# ---- any accent: twelve hues, in light and in dark
hs = list(range(0, 360, 30))
worst = {'white on the accent': 99, 'writing': 99, 'muted writing': 99}; hue_off = 0; soda_off = 0; lights = {}
for dark in (0, 1):
    L = ['P 0 %d' % dark]
    for h in hs: L += ['H %d' % h] + ['T', 'R'] * 14 + ['A', 'S']
    fr, a = run(L)
    lights[dark] = np.mean([light(f) for f in fr])
    for i, h in enumerate(hs):
        acc, ink, mut, card, _ = a[i]
        worst['white on the accent'] = min(worst['white on the accent'], ratio(0xffffff, acc))
        worst['writing'] = min(worst['writing'], ratio(ink, card)); worst['muted writing'] = min(worst['muted writing'], ratio(mut, card))
        soda_off = max(soda_off, gap(soda_hue(fr[i]), hue(acc)))
        if i: hue_off = max(hue_off, 0 if acc != a[i - 1][0] else 999)
for k, v in worst.items(): check(v >= 4.5, '%s reads at every one of 12 hues, light and dark: %.2f to 1 at the least' % (k, v))
check(hue_off == 0, 'each hue of the strip gives an accent of its own')
check(soda_off <= 40, 'the soda in the glass takes the hue of the accent (furthest off: %.0f degrees)' % soda_off)
check(lights[0] > 0.6 and lights[1] < 0.3, 'Soda Fluid has both lights: the room is pale in light mode and dark in dark mode (%.2f, %.2f)' % (lights[0], lights[1]))

# ---- the sound: fuller while it sounds, back when it stops, never in a jump, readable all the way
for dark in (0, 1):
    def take(level):
        L = ['P 0 %d' % dark, 'G 100'] + ['T', 'R'] * 14 + ['A', 'S', 'Y 41 %d' % level]
        for k in range(30): L += ['T', 'R', 'A']
        L += ['S', 'Y 41 0']
        for k in range(120): L += ['T', 'R', 'A']
        return run(L + ['S'])
    fr, a = take(256)
    quiet, _ = take(0)                                  # the same seconds in silence: the soda moves, so only these compare
    amt = [x[4] for x in a]
    name = 'dark' if dark else 'light'
    check(amt[0] == 0 and amt[30] > 200, '%s: a loud sound takes hold of the colours (%d of 256 after a second)' % (name, amt[30]))
    check(max(abs(amt[i + 1] - amt[i]) for i in range(len(amt) - 1)) <= 115, '%s: the colours rise over several pictures, none differs from the last by more than 45 percent of the way' % name)
    check(amt[-1] == 0 and a[-1][0] == a[0][0], '%s: four seconds after the sound the colours are at rest again' % name)
    check(chroma(fr[1]) > chroma(quiet[1]) * 1.15, '%s: the wallpaper is fuller while it sounds: %.1f against %.1f in silence' % (name, chroma(fr[1]), chroma(quiet[1])))
    check((fr[2] == quiet[2]).all(), '%s: afterwards the picture is the very one silence gives' % name)
    check(min(ratio(0xffffff, x[0]) for x in a) >= 4.5, '%s: white writing reads on the accent at every moment of it' % name)
    check(len({(x[1], x[2], x[3]) for x in a}) == 1, '%s: writing and cards stay as they are' % name)

# ---- the switches
fr, a = run(['G 0', 'Y 41 256'] + ['T', 'R'] * 30 + ['A', 'G 60', 'P 10 1'] + ['T', 'R'] * 30 + ['A', 'P 10 0'] + ['T', 'R'] * 30 + ['A'])
check(a[0][4] == 0, 'Off: the colours stay still whatever sounds')
check(a[1][4] == 0, 'Reduce motion: the colours stay still')
check(60 < a[2][4] < 256, 'Lively, as NeOS starts: the sound has part of the hold (%d of 256)' % a[2][4])

# ---- Settings: the strip and Dark, by the pointer
from shotlib import Sc
s = Sc(); s.app('settings'); s.t(10); s.key(27, 0, 6); s.c += ['o 45'] + ['T', 'R'] * 3; s.click(1156, 340, 20); s.c += ['A']; s.click(1202, 282, 6); s.c += ['T', 'R'] * 24 + ['A', 'S']   # the change fades across over a few pictures
fr, a = run(s.c)
check(gap(hue(a[0][0]), 200) < 25 and a[0][0] != HOME, 'Settings: a press on the strip gives that colour (%06x)' % a[0][0])
check(lum(a[1][3]) < 0.02 and np.median(fr[0][240:980, 1250:1900]) / 255 < 0.25, 'Settings: Dark on Soda Fluid gives dark cards in a dark room')
print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
