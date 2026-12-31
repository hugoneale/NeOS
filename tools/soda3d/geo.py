"""the strip's inside as numbers on a grid, for the soda solver: distance to the glass (negative inside) and where along the strip"""
import numpy as np, sys
from scipy.spatial import cKDTree
H = float(sys.argv[1]) if len(sys.argv) > 1 else .0125
O = np.array([-2.65, -.8, -.5]); S = np.array([5.3, 1.6, 1.0]); N = np.round(S / H).astype(int)
CORE = .68; T0, T1 = -2.32, 2.32

def curve(t):
    c = np.stack([t + .26 * np.sin(3 * t), .34 * np.sin(2.1 * t + .6) + .09 * np.sin(4.3 * t + 1), .20 * np.cos(2.6 * t)], 1)
    d = np.stack([1 + .78 * np.cos(3 * t), .714 * np.cos(2.1 * t + .6) + .387 * np.cos(4.3 * t + 1), -.52 * np.sin(2.6 * t)], 1)
    e = np.stack([-2.34 * np.sin(3 * t), -1.4994 * np.sin(2.1 * t + .6) - 1.6641 * np.sin(4.3 * t + 1), -1.352 * np.cos(2.6 * t)], 1)
    return c, d, e
def frame(t):
    c, d, e = curve(t); D = d / np.linalg.norm(d, axis=1)[:, None]
    up = np.array([0, 0, 1.]) - D * D[:, 2:]; up /= np.linalg.norm(up, axis=1)[:, None]
    side = np.cross(D, up); tw = (t * 2.7 + .5)[:, None]
    A = side * np.cos(tw) + up * np.sin(tw); B = np.cross(D, A)
    return c, D, A, B, (.25 + .02 * np.sin(5 * t)) * CORE, np.full(len(t), .105 * CORE)

ts = np.linspace(T0 - .1, T1 + .1, 4000); tree = cKDTree(curve(ts)[0])
phi = np.full(N[::-1], 1.0, np.float32); tt = np.zeros(N[::-1], np.float32)
x = O[0] + (np.arange(N[0]) + .5) * H
for k in range(N[2]):
    y, xx = np.meshgrid(O[1] + (np.arange(N[1]) + .5) * H, x, indexing='ij')
    p = np.stack([xx, y, np.full_like(xx, O[2] + (k + .5) * H)], -1).reshape(-1, 3)
    dist, i = tree.query(p); near = dist < .40
    q = p[near]; t = ts[i[near]]
    for _ in range(3):
        c, d, e = curve(t); o = q - c; dd = (d * d).sum(1)
        t = np.clip(t + np.clip((o * d).sum(1) / np.maximum(dd - (o * e).sum(1), dd * .3), -.05, .05), T0 - .1, T1 + .1)
    c, D, A, B, ra, rb = frame(t); o = q - c
    a = (o * A).sum(1); b = (o * B).sum(1)
    kk = np.sqrt((a / ra) ** 2 + (b / rb) ** 2)
    f = (kk - 1) * kk / np.maximum(np.sqrt(a ** 2 / ra ** 4 + b ** 2 / rb ** 4), 1e-6)
    f = np.where(kk < 1e-3, -rb, f)
    f = np.maximum(f, np.maximum(T0 + .02 - t, t - (T1 - .02)))                 # the two ends are closed
    ph = np.full(len(p), 1.0, np.float32); ph[near] = f; phi[k] = ph.reshape(N[1], N[0])
    th = np.zeros(len(p), np.float32); th[near] = t; tt[k] = th.reshape(N[1], N[0])
with open('/tmp/bl/geo.bin', 'wb') as fo:
    np.array([N[0], N[1], N[2]], np.int32).tofile(fo); np.array([H, O[0], O[1], O[2]], np.float32).tofile(fo); phi.tofile(fo); tt.tofile(fo)
print(N, (phi < 0).sum(), 'cells inside')
