#!/usr/bin/env python3
"""apps/picx.p (GIF and WebP) against Pillow, compiled for Linux with a few lines around it: every kind of file, then hundreds of damaged
ones, which must end in an error or a picture, never in a fault.  Run: python3 tests/test_picx.py"""
import io, os, random, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PL = os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language')
HEAD = '''
static VD 1048576
static TOUT 32
static AMEM 25165824
fn clamp v:i64 lo:i64 hi:i64 -> i64
  if lt v lo
    ret lo
  end
  if gt v hi
    ret hi
  end
  ret v
endfn
fn imin a:i64 b:i64 -> i64
  if lt a b
    ret a
  end
  ret b
endfn
fn gm_drop slot:i64
endfn
fn imax a:i64 b:i64 -> i64
  if gt a b
    ret a
  end
  ret b
endfn
'''
MAIN = '''
fn main -> i64 !os
  d = static VD
  n = 0
  loop
    s = slice d n 65536
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
    if gt n 983040
      break
    end
  end
  rc = call picx_load 0 n
  o = static TOUT
  st64 o 0 rc
  w = call pic_get PC_OW
  st64 o 1 w
  h = call pic_get PC_OH
  st64 o 2 h
  r = syscall 1 1 o
  if eq rc 0
    im = static VIMG
    for y 0 h
      p = mul y 8192
      b = mul w 4
      s = slice im p b
      r = syscall 1 1 s
    end
  end
  ret 0
endfn
'''
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'picx')
core = ''.join(subprocess.run([sys.executable, PL + '/bin/p', 'op', os.path.join(ROOT, f)], stdout=subprocess.PIPE, check=True).stdout.decode() for f in ('apps/pic.p', 'apps/picxgen.p', 'apps/picx.p'))
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(HEAD + core + MAIN).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
if r.returncode: sys.exit('compile: ' + r.stderr.decode())
open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)

def decode(data):
    p = subprocess.run([exe], input=data, stdout=subprocess.PIPE, timeout=60)
    if p.returncode or len(p.stdout) < 32: return 'fault %d' % p.returncode, None
    rc, w, h, _ = struct.unpack('<4q', p.stdout[:32])
    if rc: return rc, None
    a = np.frombuffer(p.stdout[32:], '<u4').reshape(h, w)
    return 0, np.stack([a >> 16 & 255, a >> 8 & 255, a & 255], -1).astype(int)
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what); fails += not ok
def save(im, fmt, **k):
    b = io.BytesIO(); im.save(b, fmt, **k); return b.getvalue()
def white(im):
    a = np.asarray(im.convert('RGBA')).astype(int); al = a[..., 3:]
    return (a[..., :3] * al + 255 * (255 - al) + 127) // 255
def picture(w, h, seed=1):
    y, x = np.mgrid[0:h, 0:w].astype(float); rng = np.random.default_rng(seed)
    a = np.stack([127 + 120 * np.sin(x / 23 + seed), 127 + 120 * np.cos(y / 17), 255 * (x + y) / (w + h)], -1)
    a[h // 3:h // 2, w // 4:w // 2] = (200, 16, 46)
    return Image.fromarray(np.clip(a + rng.normal(0, 4, a.shape), 0, 255).astype(np.uint8))
def same(what, data, most=0):
    rc, a = decode(data)
    want = white(Image.open(io.BytesIO(data)))
    d = abs(a - want).max() if rc == 0 and a.shape == want.shape else 'rc %s' % rc
    check(not isinstance(d, str) and d <= most, '%s: largest difference %s of 255' % (what, d))
im = picture(301, 203); small = picture(37, 21, 3)
soft = im.copy(); soft.putalpha(Image.fromarray((np.mgrid[0:203, 0:301][1] * 255 // 300).astype(np.uint8)))
flat = Image.new('RGB', (300, 120), (240, 240, 250)); flat.paste((20, 90, 200), (30, 20, 180, 90)); flat.paste((250, 200, 0), (100, 50, 280, 110))
samples = []
def each(what, data, most=0): samples.append(data); same(what, data, most)
for n in (2, 4, 16, 100, 256): each('GIF, %d colours' % n, save(im.quantize(n), 'GIF', interlace=0))
each('GIF, interlaced', save(im.quantize(64), 'GIF', interlace=1))
each('GIF, 7 rows, interlaced', save(im.crop((0, 0, 50, 7)).quantize(64), 'GIF', interlace=1))
hole = im.quantize(30); each('GIF, one colour see-through', save(hole, 'GIF', transparency=3))
each('GIF, long runs', save(flat.quantize(8), 'GIF'))
each('GIF, moving: its first frame', save(im.quantize(64), 'GIF', save_all=True, append_images=[small.resize(im.size).quantize(64)]))
for q, m in ((0, 0), (50, 3), (100, 6)): each('WebP without loss, effort %d' % m, save(im, 'WEBP', lossless=True, quality=q, method=m))
for n in (2, 4, 16, 200): each('WebP without loss, %d colours' % n, save(im.quantize(n).convert('RGB'), 'WEBP', lossless=True))
each('WebP without loss, see-through', save(soft, 'WEBP', lossless=True, exact=True))
each('WebP without loss, flat areas', save(flat, 'WEBP', lossless=True)); each('WebP without loss, one colour', save(Image.new('RGB', (50, 40), (1, 2, 3)), 'WEBP', lossless=True))
for q in (5, 40, 75, 95): each('WebP with loss, quality %d' % q, save(im, 'WEBP', quality=q), 2)
for m in (0, 6): each('WebP with loss, effort %d' % m, save(im, 'WEBP', quality=60, method=m), 2)
each('WebP with loss, 37 x 21', save(small, 'WEBP', quality=70), 2); each('WebP with loss, 1 x 1', save(small.crop((0, 0, 1, 1)), 'WEBP'), 2)
each('WebP with loss, flat areas', save(flat, 'WEBP', quality=30), 2)
each('WebP with loss, see-through', save(soft, 'WEBP', quality=60), 2)
each('WebP with loss, see-through, coarse', save(soft, 'WEBP', quality=60, alpha_quality=20), 2)
b = io.BytesIO(); im.save(b, 'WEBP', save_all=True, append_images=[small.resize(im.size)], quality=60); each('WebP, moving: its first frame', b.getvalue(), 2)
rnd = random.Random(5); bad = 0; count = 0
for k in range(400):
    d = bytearray(samples[k % len(samples)])
    if k % 4 == 0: d = d[:rnd.randrange(12, len(d))]
    for _ in range(rnd.choice((1, 3, 20))): d[rnd.randrange(12 if k % 8 else 0, len(d))] = rnd.randrange(256)
    try: rc, a = decode(bytes(d))
    except subprocess.TimeoutExpired: rc = 'endless'
    bad += isinstance(rc, str); count += 1
    if isinstance(rc, str): print(k, rc)
check(bad == 0, '%d damaged files: no fault, no endless loop' % count)
print('all GIF and WebP tests passed' if not fails else '%d failed' % fails); sys.exit(fails != 0)
