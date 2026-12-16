#!/usr/bin/env python3
"""Lava Lamp Liquid, built from Hugo's reference render (assets/src/lava-reference.jpg).

The finished frame of the start-up is the reference glass itself. This script cuts it into the layers that
NeBoot animates at run time, so the logo can still form and the cherry liquid can still pump through it:
  shell   the glass with the liquid taken out (clear, empty tube), on an alpha mask, background evened out
  liquid  the reference pixels wherever there is liquid (or its red shadow), alpha = how red they are
  flat    the abstract NeOS mark, fitted over the glass (it lines up with the tube's strands)
  flow    u in [0,1): distance along the mark from the pour point, the long way round (u16 map)
Shell then liquid at full strength gives back the reference exactly.
  assets/lava_ref.py assets/src OUTDIR [scale]"""
import io, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
import cairosvg
from skimage.graph import MCP_Geometric

src, outdir = sys.argv[1], sys.argv[2]
S = float(sys.argv[3]) if len(sys.argv) > 3 else 0.8
BGN = np.array([248, 243, 242], float)          # the warm white the start-up screen is painted with
CROP = (40, 360, 1040, 1120)                    # the logo and its shadow in the reference
FLAT_BOX = (85, 80, 825, 600)                   # where the flat mark sits over the glass, in crop pixels

ref = np.asarray(Image.open(os.path.join(src, 'lava-reference.jpg')).convert('RGB').crop(CROP)).astype(float)
H, W = ref.shape[:2]

# ---------------------------------------------------------------- even out the background to BGN
diff0 = np.abs(ref - ref[5:40, 5:40].reshape(-1, 3).mean(0)).max(2)
bgm = ndimage.binary_erosion(diff0 < 6, iterations=6)
bgm[:4] = bgm[-4:] = True; bgm[:, :4] = bgm[:, -4:] = True
# a smooth (quadratic) fit of the background colour, from background pixels only
yy, xx = np.mgrid[0:H, 0:W].astype(float)
X = np.stack([np.ones(H * W), xx.ravel() / W, yy.ravel() / H, (xx.ravel() / W) ** 2, (yy.ravel() / H) ** 2,
              xx.ravel() * yy.ravel() / (W * H)], 1)
sel = bgm.ravel()
bgf = np.dstack([(X @ np.linalg.lstsq(X[sel], ref[..., c].ravel()[sel], rcond=None)[0]).reshape(H, W) for c in range(3)])
img = np.clip(ref * (BGN / bgf), 0, 255)

# ---------------------------------------------------------------- alpha: everything that is not plain background
diff = np.abs(img - BGN).max(2)
alpha = np.clip((diff - 1.5) / 8.0, 0, 1)
alpha = np.maximum(alpha, ndimage.grey_dilation(alpha, size=5))
alpha = ndimage.gaussian_filter(alpha, 1.5)
# feather to nothing at the crop border so the layer sits on the screen without a seam
yy, xx = np.mgrid[0:H, 0:W].astype(float)
edge = np.minimum.reduce([xx, yy, W - 1 - xx, H - 1 - yy])
alpha = alpha * np.clip(edge / 60.0, 0, 1) ** 2

# ---------------------------------------------------------------- liquid: how red each pixel is
red = img[..., 0] - (img[..., 1] + img[..., 2]) / 2
la = np.clip((red - 10) / 34.0, 0, 1) ** 0.85
la = ndimage.gaussian_filter(la, 0.7) * np.clip(edge / 60.0, 0, 1) ** 2
# the same pixel with the liquid taken out: clear glass. Keep the light and shade, lose the colour and lift it.
lum = img @ np.array([0.30, 0.59, 0.11])
gb = (img[..., 1] + img[..., 2]) / 2
glassv = np.clip(0.62 * BGN.mean() + 0.38 * np.maximum(lum, gb) + 26, 0, 255)
empty = np.dstack([glassv * BGN[c] / BGN.max() for c in range(3)])
empty = empty * 0.97 + ndimage.gaussian_filter(empty, (3, 3, 0)) * 0.03
shell_rgb = img * (1 - la[..., None]) + empty * la[..., None]

# ---------------------------------------------------------------- flat mark fitted over the glass
fx, fy, fw, fh = FLAT_BOX
svg = open(os.path.join(src, 'neos-mark-flat.svg')).read()
m = np.asarray(Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=fw, output_height=fh)))
               .convert('RGBA'))[..., 3].astype(float) / 255
flat = np.zeros((H, W)); flat[fy:fy + fh, fx:fx + fw] = m
flatb = flat > 0.5

# ---------------------------------------------------------------- flow map u along the mark
inside = ndimage.distance_transform_edt(flatb)
R = np.percentile(inside[flatb], 93)
cl = (inside > R * 0.8) & flatb
cand = np.argwhere(cl)
score = cand[:, 0] * 1.0 - cand[:, 1] * 1.6               # low and to the left
sy, sx = cand[np.argmax(score)]
u0, _ = MCP_Geometric(np.where(flatb, 1.0, np.inf)).find_costs([(sy, sx)])
ring = (np.abs(u0 - R * 4.0) < 1.5) & cl
pts = np.argwhere(ring)
by, bx = pts[np.argmin(pts[:, 1])] if len(pts) else (sy, sx + int(R * 4))
barrier = ((yy - by) ** 2 + (xx - bx) ** 2) < (R * 2.2) ** 2
u1, _ = MCP_Geometric(np.where(flatb & ~barrier, 1.0, np.inf)).find_costs([(sy, sx)])
fin = np.isfinite(u1) & flatb
umax = u1[fin].max()
u = np.where(fin, u1, umax) / umax
u = np.where(flatb, u, 0)
idx = ndimage.distance_transform_edt(~flatb, return_distances=False, return_indices=True)
u = ndimage.gaussian_filter(u[idx[0], idx[1]], 7.0)

# ---------------------------------------------------------------- reduce and write
OW, OH = int(round(W * S)), int(round(H * S))
def rs(a, mode=Image.LANCZOS):
    return np.asarray(Image.fromarray(a.astype(np.float32), 'F').resize((OW, OH), mode))
def rgba(rgb, a):
    pm = [rs(rgb[..., c] * a) for c in range(3)]
    al = np.clip(rs(a), 0, 1)
    out = np.dstack(pm) / np.maximum(al[..., None], 1e-4)
    return np.dstack([np.clip(out / 255, 0, 1), al])
os.makedirs(outdir, exist_ok=True)
shell = rgba(shell_rgb, alpha)
liquid = rgba(img, la)
save = lambda a, n: Image.fromarray((a * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(outdir, n))
save(shell, 'lava-shell.png')
save(liquid, 'lava-liquid.png')
fl = np.clip(rs(flat, Image.BOX), 0, 1)
save(np.dstack([np.full_like(fl, 200 / 255), np.full_like(fl, 16 / 255), np.full_like(fl, 46 / 255), fl]), 'lava-flat.png')
ud = np.clip(rs(u, Image.BILINEAR), 0, 1)
np.save(os.path.join(outdir, 'lava-flow.npy'), (ud * 65535).astype(np.uint16))
open(os.path.join(outdir, 'lava-pour.txt'), 'w').write('%d %d\n' % (sx * S, sy * S))

# previews: empty glass, full glass (should be the reference), flow
bg = np.ones((OH, OW, 3)) * BGN / 255
def over(b, l): return b * (1 - l[..., 3:4]) + l[..., :3] * l[..., 3:4]
full = over(over(bg, shell), liquid)
Image.fromarray((over(bg, shell) * 255 + .5).astype(np.uint8)).save(os.path.join(outdir, 'lava-empty-preview.png'))
Image.fromarray((full * 255 + .5).astype(np.uint8)).save(os.path.join(outdir, 'lava-preview.png'))
Image.fromarray((ud * 255).astype(np.uint8)).save(os.path.join(outdir, 'lava-flow-preview.png'))
print('lava (from reference)', OW, OH, 'pour', (int(sx * S), int(sy * S)), 'R', round(R * S, 1))
