"""helpers to script the simulator: open apps through Start, type, click, wait."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shot
# the number of the first file or folder made in a fresh simulator: behind everything NeOS brings (18-21 pictures, 22-36 the typefaces)
NEW = 37
class Sc:
    def __init__(s): s.c = []
    def t(s, n=1): s.c += ['T'] * n; return s
    def key(s, code, mods=0, h=2): s.c += ['R', f'K {code} {mods}'] + ['T'] * h; return s
    def typ(s, text, h=1):
        for ch in text: s.key(ord(ch), 0, h)
        return s
    def click(s, x, y, h=3): s.c += ['R', f'M {x} {y}', 'T', f'D {x} {y}', 'T', f'U {x} {y}'] + ['T'] * h; return s
    def move(s, x, y): s.c += [f'M {x} {y}', 'T']; return s
    def drag(s, x0, y0, x1, y1, n=10):
        s.c += [f'M {x0} {y0}', 'T', f'D {x0} {y0}', 'T']
        for i in range(1, n + 1): s.c += [f'M {x0 + (x1-x0)*i//n} {y0 + (y1-y0)*i//n}', 'T']
        s.c += [f'U {x1} {y1}'] + ['T'] * 3; return s
    def app(s, name):
        s.key(255, 0, 14).typ(name, 1).key(13, 0, 30); return s
    def shot(s, n=1): s.c += ['T', 'S'] * n; return s
    def run(s, prefix): return shot.run(s.c, prefix)

def _check(s, a, b, c): s.c.append(f'E {a} {b} {c}'); return s
Sc.check = _check
