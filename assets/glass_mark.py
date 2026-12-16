#!/usr/bin/env python3
"""Renders the NeOS mark as liquid glass with a cherry core, from the flat vector, in 2.5D:
signed distance -> tube height field -> normals -> fresnel, refraction of the cherry core, two speculars,
environment reflection, drop shadow and red caustic glow. Output: RGBA over transparent (premultiplied later).
  assets/glass_mark.py assets/src/neos-mark-flat.svg assets/src/neos-mark-glass.png 1400"""
import io, re, sys
import numpy as np
from PIL import Image
from scipy import ndimage
import cairosvg

svg_path, out, W = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 1400
svg = open(svg_path).read()
vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg).group(1).split()]
pad = int(W * 0.12)
iw = W - 2 * pad; ih = int(iw * vb[3] / vb[2])
H = ih + 2 * pad
png = cairosvg.svg2png(bytestring=svg.encode(), output_width=iw * 2, output_height=ih * 2)
m = np.asarray(Image.open(io.BytesIO(png)).convert('RGBA'))[..., 3].astype(float) / 255
m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).resize((iw, ih), Image.LANCZOS)).astype(float) / 255
mask = np.zeros((H, W)); mask[pad:pad + ih, pad:pad + iw] = m
big = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((W * 3, H * 3), Image.BICUBIC)) > 127
inside = ndimage.zoom(ndimage.distance_transform_edt(big) / 3.0, 1 / 3.0, order=1)[:H, :W]
inside = ndimage.gaussian_filter(inside, 0.8)
R = np.percentile(inside[inside > 0], 92)                        # tube radius ~ half the stroke
# local radius: the widest point nearby, so thin strands are round tubes too
LR = ndimage.maximum_filter(inside, size=int(R * 1.6))
LR = np.maximum(ndimage.gaussian_filter(LR, R * 0.5), 3)
d = np.clip(inside, 0, LR)
h = np.sqrt(np.clip(LR * LR - (LR - d) ** 2, 0, None))           # round tube profile
h = ndimage.gaussian_filter(h, 1.6) * (mask > 0.02)
gy, gx = np.gradient(h)
n = np.dstack([-gx, -gy, np.ones_like(h) * 1.0])
n /= np.linalg.norm(n, axis=2, keepdims=True)
nz = n[..., 2]

# cherry core: the inner part of the tube, refracted through the glass
core = np.clip((inside / LR - 0.6) / 0.14, 0, 1)
core = ndimage.gaussian_filter(core, 1.0)
yy, xx = np.mgrid[0:H, 0:W].astype(float)
k = R * 0.55
core_r = ndimage.map_coordinates(core, [yy - n[..., 1] * k, xx - n[..., 0] * k], order=1)
cd = ndimage.map_coordinates(np.clip(inside / LR * 1.4, 0, 2), [yy - n[..., 1] * k, xx - n[..., 0] * k], order=1)
cherry = np.array([200, 16, 46]) / 255.0
deep = np.array([110, 4, 20]) / 255.0
light = np.array([1.0, 0.36, 0.42])
t = np.clip((cd - 0.45) / 1.1, 0, 1)[..., None]
core_col = deep * (1 - t) + cherry * t
core_col = core_col + light * (np.clip(-n[..., 1] * 0.8 + 0.2, 0, 1) ** 2)[..., None] * 0.35

bg = np.array([253, 246, 246]) / 255.0
# glass body: mostly clear; environment reflection brighter from above, fresnel at the rim
fres = (1 - nz) ** 2.2
env = np.clip(0.55 - n[..., 1] * 0.6, 0, 1)
env_col = np.array([0.72, 0.66, 0.67]) * (1 - env[..., None]) + np.array([1.0, 1.0, 1.0]) * env[..., None]
body = bg * (1 - 0.06) + np.array([0.92, 0.88, 0.89]) * 0.06
col = body[None, None, :] * np.ones((H, W, 3))
col = col * (1 - core_r[..., None] * 0.95) + core_col * core_r[..., None] * 0.95
col = col * (1 - fres[..., None] * 0.85) + env_col * fres[..., None] * 0.85
rim = np.clip(1 - np.abs(inside - 1.4) / 1.6, 0, 1) * (mask > 0.3)
col = col * (1 - rim[..., None] * 0.5) + np.array([0.6, 0.5, 0.52]) * rim[..., None] * 0.5
def spec(L, p, s):
    L = np.array(L, float); L /= np.linalg.norm(L)
    Hh = L + np.array([0, 0, 1.0]); Hh /= np.linalg.norm(Hh)
    return np.clip((n * Hh).sum(2), 0, 1) ** p * s
sp = spec([-0.45, -0.6, 0.66], 90, 1.0) + spec([0.5, 0.55, 0.67], 40, 0.35) + spec([-0.2, -0.2, 0.96], 300, 0.6)
col = col + sp[..., None]
col = np.clip(col, 0, 1)
a_glass = np.clip(mask, 0, 1)

# floor: soft shadow and the red caustic glow under the core
sh = ndimage.gaussian_filter(np.roll(mask, int(R * 0.9), 0), R * 0.9) * 0.20
glowc = ndimage.gaussian_filter(np.roll(core, int(R * 1.1), 0), R * 1.2) * 0.30
floor = bg[None, None, :] * (1 - sh[..., None]) + np.array([0.45, 0.30, 0.32]) * sh[..., None]
floor = floor * (1 - glowc[..., None]) + np.array([1.0, 0.55, 0.6]) * glowc[..., None]
rgb = floor * (1 - a_glass[..., None]) + col * a_glass[..., None]
# alpha: opaque where anything differs from the background, so it composites seamlessly on #FDF6F6
diff = np.abs(rgb - bg).max(2)
alpha = np.clip(np.maximum(a_glass, diff * 12), 0, 1)
rgb_un = np.where(alpha[..., None] > 0.001, (rgb - bg * (1 - alpha[..., None])) / np.maximum(alpha[..., None], 1e-3), 0)
img = np.dstack([np.clip(rgb_un, 0, 1), alpha])
Image.fromarray((img * 255 + 0.5).astype(np.uint8), 'RGBA').save(out)
print('glass mark', W, H, 'tube radius', round(R, 1))
