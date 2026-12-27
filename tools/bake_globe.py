#!/usr/bin/env python3
"""Bake the still part of the plasma globe into assets/globe.bin: glass, reflections, electrode, stand and floor, as shell/globe.p needs them.

    python3 tools/bake_globe.py [still.png]

Without a picture it renders one with headless Chromium (node and Playwright; tools/globe/render.js, about ten seconds). The scene and its
numbers are in tools/globe/still.html: a hollow glass sphere (outer radius 2, wall 0.045, index 1.5), an electrode of radius 0.34 on a glass
stem, Fresnel by Schlick, Snell at all four faces, colour lost in the glass by Beer-Lambert, a room of three lights, and a floor that
mirrors once. The camera and the globe stand still, so this is traced once, here.

The file, all little endian:
  u32 magic 'GLB1', u32 where the small picture starts, u32 where the sharp pixels start, u32 where the tables start, u32 length, 3 x u32 0
  small picture: 240 x 135, three bytes a pixel (red, green, blue). Stretched eight times with shell/globe.p's own mixing it gives all that is soft
  sharp pixels: for each of 1080 rows, u16 how many runs, then for each run u16 pixels to skip, u16 pixels that follow, and those pixels, three
    bytes each: wherever the stretched picture is more than 2 of 255 away from the real one
  tables, 512 entries each, by distance from the globe's middle on the screen in pixels:
    u8 x 4: how much light from inside the globe gets out through the glass there (red, green, blue of 255, 0): Fresnel at both faces
      of the wall, what the wall takes, and the darkening towards the screen's corners
    u16: where a point that would show at this distance without glass does show, in sixteenths of a pixel (the wall moves it a little)
  light and what the screen shows of it (the ACES curve of still.html, then gamma 2.2). Light is a whole number, 262144 for 1.0:
    256 x u32: the least light that shows as each value of 0..255
    4096 x u8: what light 0..4095 shows as, and 4096 x u8: what light n x 256 shows as
"""
import math, os, struct, subprocess, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, F = 1920, 1080, 8
CAM, TGT, FOV = np.array([0, .1, -9.6]), np.array([0, -.42, 0]), 1.72
R1, R2, NG, SIGG = 2., 1.955, 1.5, np.array([.7, .42, .62])
ONE = 262144                                                 # light is kept in whole numbers: this much is 1.0

def stretch(lo):
    """the small picture eight times as large, exactly as pg_still in shell/globe.p does it (without its grain)"""
    lo = lo.astype(np.int64)
    def taps(n, m):
        f = (np.arange(n) * 2 + 1) * 256 // (2 * F) - 128
        i = np.clip(f >> 8, 0, m - 1); j = np.clip((f >> 8) + 1, 0, m - 1); fr = np.where(f < 0, 0, f & 255)
        return i, j, fr
    i, j, fx = taps(W, W // F); a, b, fy = taps(H, H // F)
    row = lo[:, i] * (256 - fx)[None, :, None] + lo[:, j] * fx[None, :, None]
    return ((row[a] * (256 - fy)[:, None, None] + row[b] * fy[:, None, None] + 32768) >> 16).astype(np.int64)

def schlick(c, f0=.04): return f0 + (1 - f0) * (1 - np.clip(c, 0, 1)) ** 5
def refract(d, n, eta):
    c = -np.dot(d, n); k = 1 - eta * eta * (1 - c * c)
    return None if k < 0 else eta * d + (eta * c - math.sqrt(k)) * n
def sph(ro, rd, r):
    b = np.dot(ro, rd); c = np.dot(ro, ro) - r * r; h = b * b - c
    return None if h < 0 else (-b - math.sqrt(h), -b + math.sqrt(h))

def tables():
    f = TGT - CAM; f /= np.linalg.norm(f); r = np.cross([0, 1, 0], f); r /= np.linalg.norm(r); u = np.cross(f, r)
    foc = FOV * H
    mid = -CAM; cy = np.dot(mid, u) / np.dot(mid, f) * foc; depth = np.dot(mid, f)
    out = np.zeros((512, 4), np.uint8); seen = []
    for d in range(512):
        rd = f * foc + r * d + u * cy; rd /= np.linalg.norm(rd)
        t = sph(CAM, rd, R1)
        if t is None or t[0] <= 0: continue
        p = CAM + rd * t[0]; n = p / R1; thr = 1 - schlick(np.dot(-rd, n))
        rg = refract(rd, n, 1 / NG); ts = sph(p, rg, R2)
        if ts is None or ts[1] < 0: continue
        pi = p + rg * ts[0]; ni = pi / R2; g = refract(rg, ni, NG)
        if g is None: continue
        thr = thr * np.exp(-SIGG * ts[0]) * (1 - schlick(np.dot(-rg, ni)))
        # darker towards the corners: the globe's middle is the screen's, near enough
        thr = thr * (1 - (d / H) ** 2 * .55)
        out[d, :3] = np.clip(np.round(thr * 255), 0, 255)
        # the middle of the way through the gas, and where it would show without glass
        te = sph(pi, g, R2)[1]; q = pi + g * te / 2 - CAM
        seen.append((math.hypot(np.dot(q, r), np.dot(q, u) - cy * np.dot(q, f) / foc) * foc / np.dot(q, f), d))
    seen = np.array(seen); bare = np.arange(512)
    shown = np.interp(bare, seen[:, 0], seen[:, 1], right=seen[-1, 1])
    def show(lin): return np.round(np.clip(lin * (2.51 * lin + .03) / (lin * (2.43 * lin + .59) + .14), 0, 1) ** (1 / 2.2) * 255).astype(np.int64)
    low = show(np.arange(4096) / ONE); high = show(np.arange(4096) * 256 / ONE)
    # the least light that shows as v: so that a pixel nothing is added to comes out as it went in
    every = np.r_[np.arange(4096), np.arange(16, 4096) * 256]; shown_as = show(every / ONE)
    top = int(shown_as[-1])                                  # the curve never quite reaches 255: brighter than this is as bright as it gets
    back = np.array([every[min(np.searchsorted(shown_as, v, 'left'), len(every) - 1)] for v in range(256)], np.uint32)
    # where the curve is steep a value can be skipped; such a pixel shows one step brighter once light is added to it
    assert sum((low[b] if b < 4096 else high[b >> 8]) != v for v, b in enumerate(back[:top + 1])) < 8
    return out.tobytes() + np.round(shown * 16).astype(np.uint16).tobytes() + back.tobytes() + low.astype(np.uint8).tobytes() + high.astype(np.uint8).tobytes(), len(seen)

def main():
    src = sys.argv[1] if len(sys.argv) > 1 else None
    if not src:
        src = os.path.join(ROOT, 'build', 'globe-still.png'); os.makedirs(os.path.dirname(src), exist_ok=True)
        subprocess.run(['node', os.path.join(ROOT, 'tools/globe/render.js'), src, '3'], check=True)
    im = np.asarray(Image.open(src).convert('RGB')).astype(np.int64)
    assert im.shape == (H, W, 3)
    lo = np.asarray(Image.fromarray(im.astype(np.uint8)).resize((W // F, H // F), Image.BOX))
    on = np.abs(im - stretch(lo)).max(-1) > 2
    sharp = bytearray()
    for y in range(H):
        e = np.flatnonzero(np.diff(np.r_[0, on[y].astype(np.int8), 0])).reshape(-1, 2)
        sharp += struct.pack('<H', len(e)); x = 0
        for a, b in e:
            sharp += struct.pack('<2H', a - x, b - a) + im[y, a:b].astype(np.uint8).tobytes(); x = b
    sharp += b'\0' * (-len(sharp) % 4)
    tab, n = tables()
    small = lo.tobytes()
    o1 = 32; o2 = o1 + len(small); o3 = o2 + len(sharp)
    data = struct.pack('<4s7I', b'GLB1', o1, o2, o3, o3 + len(tab), 0, 0, 0) + small + sharp + tab
    data += b'\0' * (-len(data) % 8)
    open(os.path.join(ROOT, 'assets', 'globe.bin'), 'wb').write(data)
    print('globe.bin %d bytes: %d sharp pixels, glass %d pixels across' % (len(data), int(on.sum()), n))

if __name__ == '__main__': main()
