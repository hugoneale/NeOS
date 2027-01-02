"""How a picture gets from one arrangement to the next (shell/latmove.p). Every element keeps how far it was from its new place, and ONE clock
for each direction shrinks that for all of them: drawn = new + (old - new) * d(t). So whatever is true of both arrangements (inside its
parent, left of its neighbour, no smaller than this) is true of every picture between. What was side by side and becomes one above the other
is the only case left: then one direction goes first, and the other starts when the first has made the room. Where one pair needs it one
way and another pair the other way, the old picture fades into the new one (turn says 3)."""
import math
W = 0.018                                    # per millisecond: 98 % there after 320 ms
def d(t, w=W): return 1.0 if t <= 0 else (1 + w * t) * math.exp(-w * t)
def edges(e): return (e['x'], e['y'], e['x'] + e['w'], e['y'] + e['h'])
def turn(a, b):
    """which direction goes first: 0 both together, 1 down first (things get stacked), 2 sideways first. a, b: lists of edges (None: not there)"""
    down = side = False; live = [i for i in range(len(a)) if a[i] and b[i]]
    for k, i in enumerate(live):
        for j in live[k + 1:]:
            p, q, r, s = a[i], a[j], b[i], b[j]
            bx = (p[2] <= q[0]) - (q[2] <= p[0]); by = (p[3] <= q[1]) - (q[3] <= p[1]); cx = (r[2] <= s[0]) - (s[2] <= r[0]); cy = (r[3] <= s[1]) - (s[3] <= r[1])
            if (bx and bx == cx) or (by and by == cy): continue
            if not (bx or by) or not (cx or cy): continue       # one inside the other
            if bx and cy: down = True
            elif by and cx: side = True
    return 3 if down and side else 1 if down else 2 if side else 0
FIRST = 0.032; WAIT = 176                   # the direction that goes first is quicker
def drawn(a, b, t, how):
    tx, ty = t - (WAIT if how == 1 else 0), t - (WAIT if how == 2 else 0); dx, dy = d(tx, FIRST if how == 2 else W), d(ty, FIRST if how == 1 else W)
    return tuple(math.floor(q + (p - q) * (dx if k % 2 == 0 else dy)) for k, (p, q) in enumerate(zip(a, b)))
