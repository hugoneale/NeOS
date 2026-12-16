#!/usr/bin/env python3
"""Lava Lamp Liquid: the NeOS mark as a thick, clear glass tube with cherry liquid flowing inside it.

Renders three layers from the flat vector, so NeoBoot can animate them cheaply at run time:
  shell   clear glass: rim light, inner channel walls, speculars, little bubbles, soft floor shadow
  liquid  the cherry liquid as seen through the glass, plus its red caustic on the floor
  flow    u in [0,1): distance along the tube from the pour point, the long way round (u16 map)
At run time a pixel of liquid shows when its u is behind the pour front and inside one of the flowing blobs,
and the glass appears along u while the logo forms.
  assets/lava_mark.py assets/src/neos-mark-flat.svg OUTDIR 640"""
import io, os, re, sys
import numpy as np
from PIL import Image
from scipy import ndimage
import cairosvg
from skimage.graph import MCP_Geometric

svg_path, outdir = sys.argv[1], sys.argv[2]
W = int(sys.argv[3]) if len(sys.argv) > 3 else 640
SS = 2                                    # render supersampled, then reduce
BG = np.array([253, 246, 246]) / 255.0

svg = open(svg_path).read()
vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
w2 = W * SS
pad = int(w2 * 0.13)
iw = w2 - 2 * pad; ih = int(iw * vb[3] / vb[2])
H2 = ih + 2 * pad + int(w2 * 0.05)        # a little extra floor below for the shadow
png = cairosvg.svg2png(bytestring=svg.encode(), output_width=iw, output_height=ih)
m = np.asarray(Image.open(io.BytesIO(png)).convert('RGBA'))[..., 3].astype(float) / 255
flat = np.zeros((H2, w2)); flat[pad:pad + ih, pad:pad + iw] = m
flatb = flat > 0.5

# thicken the ribbon into a fat glass tube (the reference glass is chunkier than the flat mark)
din = ndimage.distance_transform_edt(flatb)
R0 = np.percentile(din[flatb], 92)
dout = ndimage.distance_transform_edt(~flatb)
shape = dout < R0 * 0.28
shape = ndimage.binary_opening(shape, iterations=2)
inside = ndimage.distance_transform_edt(shape)
inside = ndimage.gaussian_filter(inside, 1.2) * shape
R = np.percentile(inside[shape], 93)
LR = ndimage.maximum_filter(inside, size=int(R * 1.7))
LR = np.maximum(ndimage.gaussian_filter(LR, R * 0.5), 3)
d = np.clip(inside, 0, LR)
h = np.sqrt(np.clip(LR * LR - (LR - d) ** 2, 0, None))
h = ndimage.gaussian_filter(h, 2.0) * shape
gy, gx = np.gradient(h)
n = np.dstack([-gx, -gy, np.ones_like(h)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
nz = n[..., 2]
rr = np.clip(inside / LR, 0, 1)            # 0 at the glass surface edge, 1 on the tube's centre line
yy, xx = np.mgrid[0:H2, 0:w2].astype(float)

# ---------------------------------------------------------------- flow map u
# pour point: on the centre line, low on the left strand
cl = (rr > 0.93) & shape
cand = np.argwhere(cl)
score = cand[:, 0] * 1.0 - cand[:, 1] * 1.6           # low and to the left
sy, sx = cand[np.argmax(score)]
cost = np.where(shape, 1.0, np.inf)
mcp = MCP_Geometric(cost)
u0, _ = mcp.find_costs([(sy, sx)])
# block one direction just next to the pour point so the liquid runs the long way round the loop
ring = np.abs(u0 - R * 2.2) < 1.5
ring &= cl | (rr > 0.8)
pts = np.argwhere(ring)
by, bx = pts[np.argmin(pts[:, 1])] if len(pts) else (sy, sx + int(R * 2))
barrier = ((yy - by) ** 2 + (xx - bx) ** 2) < (R * 1.35) ** 2
cost2 = np.where(shape & ~barrier, 1.0, np.inf)
u1, _ = MCP_Geometric(cost2).find_costs([(sy, sx)])
fin = np.isfinite(u1) & shape
umax = u1[fin].max()
u = np.where(fin, u1, umax)                            # the barrier closes the loop: it is the very end
u = np.where(shape, u / umax, 0)
# outside the glass (shadow, caustic) take the u of the nearest glass pixel
idx = ndimage.distance_transform_edt(~shape, return_distances=False, return_indices=True)
u = u[idx[0], idx[1]]
# a curved meniscus: the liquid's front leads in the middle of the channel and lags at the walls
u = u - 0.010 * (rr ** 2) * shape

# ---------------------------------------------------------------- liquid (as seen through the glass)
k = R * 0.45
sy_, sx_ = yy - n[..., 1] * k, xx - n[..., 0] * k      # refraction: look up the channel bent by the surface
ch = np.clip((rr - 0.40) / 0.10, 0, 1)                 # the inner channel
ch_r = ndimage.map_coordinates(ndimage.gaussian_filter(ch, 1.0), [sy_, sx_], order=1) * shape
depth = ndimage.map_coordinates(rr, [sy_, sx_], order=1)
cherry = np.array([200, 16, 46]) / 255.0
deep = np.array([122, 6, 26]) / 255.0
bright = np.array([236, 70, 92]) / 255.0
t = np.clip((depth - 0.45) / 0.55, 0, 1)[..., None]
liq = bright * (1 - t) ** 2 + cherry * 2 * t * (1 - t) + deep * t ** 2
# gloss on the liquid's top surface and a soft internal glow
top = np.clip(-n[..., 1] * 0.9 + 0.1, 0, 1) ** 3
liq = liq + np.array([1.0, 0.75, 0.78]) * (top * 0.35)[..., None]
liq = np.clip(liq, 0, 1)
la = ch_r * 0.94
# red caustic on the floor under the liquid
caus = ndimage.gaussian_filter(np.roll(ch, int(R * 1.2), 0), R * 1.3) * 0.34 * (1 - shape * 0.8)
liq_rgb = liq * la[..., None] + np.array([0.93, 0.35, 0.42]) * caus[..., None] * (1 - la[..., None])
liq_a = np.clip(la + caus * (1 - la), 0, 1)

# ---------------------------------------------------------------- clear glass shell
fres = (1 - nz) ** 1.6
env = np.clip(0.5 - n[..., 1] * 0.7, 0, 1)
env_col = np.array([0.52, 0.46, 0.48]) * (1 - env[..., None]) + np.array([1, 1, 1.0]) * env[..., None]
g_rgb = np.ones((H2, w2, 3)) * np.array([0.93, 0.90, 0.91])
g_a = shape * 0.06                                        # nearly clear body
g_rgb = g_rgb * (1 - fres[..., None]) + env_col * fres[..., None]
g_a = g_a + fres * 0.95 * shape
# the channel's wall inside the thick glass: a bright line with a faint dark line just inside it
wall = np.exp(-((rr - 0.40) / 0.035) ** 2) * shape
wall_d = np.exp(-((rr - 0.46) / 0.03) ** 2) * shape
g_rgb = g_rgb * (1 - wall[..., None] * 0.9) + np.ones(3) * wall[..., None] * 0.9
g_a = np.maximum(g_a, wall * 0.55)
g_rgb = g_rgb * (1 - wall_d[..., None] * 0.35) + np.array([0.55, 0.45, 0.48]) * wall_d[..., None] * 0.35
g_a = np.maximum(g_a, wall_d * 0.35)
# outer rim: a crisp grey-rose edge line
edge = np.exp(-((inside - 2.2) / 2.0) ** 2) * shape
g_rgb = g_rgb * (1 - edge[..., None] * 0.6) + np.array([0.50, 0.42, 0.45]) * edge[..., None] * 0.6
g_a = np.maximum(g_a, edge * 0.8)
def spec(L, p, s):
    L = np.array(L, float); L /= np.linalg.norm(L)
    Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
    return np.clip((n * Hh).sum(2), 0, 1) ** p * s * shape
sp = spec([-0.5, -0.62, 0.6], 70, 1.0) + spec([0.45, 0.6, 0.66], 35, 0.45) + spec([-0.15, -0.25, 0.95], 400, 0.9)
sp = np.clip(sp, 0, 1)
g_rgb = g_rgb * (1 - sp[..., None]) + np.ones(3) * sp[..., None]
g_a = np.maximum(g_a, sp)
# little air bubbles trapped in the glass wall
rng = np.random.default_rng(7)
wallzone = np.argwhere(shape & (rr > 0.15) & (rr < 0.34))
for _ in range(int(14 * (W / 640))):
    by_, bx_ = wallzone[rng.integers(len(wallzone))]
    br = rng.uniform(1.6, 3.4) * SS
    dd = np.sqrt((yy - by_) ** 2 + (xx - bx_) ** 2)
    ringb = np.exp(-((dd - br) / (0.7 * SS)) ** 2)
    dot = np.exp(-(((yy - by_ + br * 0.4) ** 2 + (xx - bx_ + br * 0.4) ** 2) / (0.6 * SS) ** 2))
    g_rgb = g_rgb * (1 - ringb[..., None] * 0.5) + np.array([0.6, 0.55, 0.57]) * ringb[..., None] * 0.5
    g_a = np.maximum(g_a, ringb * 0.45)
    g_rgb = g_rgb * (1 - dot[..., None]) + np.ones(3) * dot[..., None]
    g_a = np.maximum(g_a, dot)
g_a = np.clip(g_a, 0, 1)
# neutral floor shadow, part of the shell
sh = ndimage.gaussian_filter(np.roll(shape.astype(float), int(R * 0.8), 0), R * 1.0) * 0.24 * (1 - shape)
sh_rgb = np.array([0.42, 0.30, 0.33])
s_rgb = g_rgb * g_a[..., None] + sh_rgb * sh[..., None] * (1 - g_a[..., None])
s_a = np.clip(g_a + sh * (1 - g_a), 0, 1)

# ---------------------------------------------------------------- reduce and write
def down(rgb_pm, a):
    """premultiplied supersampled -> unpremultiplied RGBA at W"""
    out = []
    for c in range(3):
        out.append(np.asarray(Image.fromarray(rgb_pm[..., c].astype(np.float32), 'F').resize((W, H2 // SS), Image.BOX)))
    al = np.asarray(Image.fromarray(a.astype(np.float32), 'F').resize((W, H2 // SS), Image.BOX))
    rgb = np.dstack(out) / np.maximum(al[..., None], 1e-4)
    return np.dstack([np.clip(rgb, 0, 1), np.clip(al, 0, 1)])

os.makedirs(outdir, exist_ok=True)
shell = down(s_rgb, s_a)
liquid = down(liq_rgb, liq_a)
Image.fromarray((shell * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(outdir, 'lava-shell.png'))
Image.fromarray((liquid * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(outdir, 'lava-liquid.png'))
ud = np.asarray(Image.fromarray(u.astype(np.float32), 'F').resize((W, H2 // SS), Image.BILINEAR))
np.save(os.path.join(outdir, 'lava-flow.npy'), np.clip(ud * 65535, 0, 65535).astype(np.uint16))

# preview: everything composited over the background with the resting lava pattern
def blobs(uu, phase, k=3, fill=0.58):
    v = (uu * k + phase) % 1.0
    return np.clip((fill - v) / 0.04, 0, 1) * np.clip(v / 0.04, 0, 1)
bgimg = np.ones((H2 // SS, W, 3)) * BG
lm = blobs(ud, 0.15)[..., None] * liquid[..., 3:4]
comp = bgimg * (1 - lm) + liquid[..., :3] * lm
comp = comp * (1 - shell[..., 3:4]) + shell[..., :3] * shell[..., 3:4]
Image.fromarray((comp * 255 + 0.5).astype(np.uint8)).save(os.path.join(outdir, 'lava-preview.png'))
Image.fromarray((ud * 255).astype(np.uint8)).save(os.path.join(outdir, 'lava-flow-preview.png'))
fl = np.asarray(Image.fromarray(flat.astype(np.float32), 'F').resize((W, H2 // SS), Image.BOX))
fimg = np.dstack([np.ones_like(fl) * 200 / 255, np.ones_like(fl) * 16 / 255, np.ones_like(fl) * 46 / 255, np.clip(fl, 0, 1)])
Image.fromarray((fimg * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(outdir, 'lava-flat.png'))
open(os.path.join(outdir, 'lava-pour.txt'), 'w').write('%d %d\n' % (sx // SS, sy // SS))
print('lava mark', W, H2 // SS, 'tube radius', round(R / SS, 1), 'pour point', (sx // SS, sy // SS))
