#!/usr/bin/env python3
"""apps/pngz.p and apps/picw.p (writing PNG) against Pillow, compiled for Linux with a few lines around it: what it writes must read back as the
same pixels, for flat drawings, photographs, noise and the smallest and widest pictures, and flat pictures must come out small.
Run: python3 tests/test_picw.py"""
import io, os, random, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PL = os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language')
sys.path.insert(0, ROOT + '/tests')
HEAD = open(os.path.join(ROOT, 'tests/test_pic.py')).read().split("HEAD = '''")[1].split("'''")[0]
MAIN = '''
static TIN 16
fn main -> i64 !os
  t = static TIN
  r = syscall 0 0 t
  w = ld64 t 0
  h = ld64 t 1
  im = static VIMG
  for y 0 h
    p = mul y 8192
    b = mul w 4
    got = 0
    loop
      if uge got b
        break
      end
      q = add p got
      m = sub b got
      s = slice im q m
      r = syscall 0 0 s
      if le r 0
        ret 1
      end
      got = add got r
    end
  end
  n = call pnw_png 0 w h
  o = static PNWO
  at = 0
  loop
    if uge at n
      break
    end
    m = sub n at
    s = slice o at m
    r = syscall 1 1 s
    if le r 0
      ret 1
    end
    at = add at r
  end
  ret 0
endfn
'''
def op(f): return subprocess.run([sys.executable, PL + '/bin/p', 'op', os.path.join(ROOT, f)], stdout=subprocess.PIPE, check=True).stdout.decode()
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'picw')
# the writer's room is for a picture of 640 x 480 as it ships; here it gets room for the whole sheet
big = op('apps/pngz.p') + op('apps/picw.p').replace('static PNWO 2097152', 'static PNWO 8388608')
assert 'static PNWO 8388608' in big
STUB = '''
fn afs_write i:i64 off:i64 src:buf n:i64 -> i64
  ret 0
endfn
'''
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(HEAD + STUB + op('apps/pic.p') + big + MAIN).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
if r.returncode: sys.exit('compile: ' + r.stderr.decode())
open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def write(a):
    """a: h x w x 3 uint8 -> the PNG bytes NeOS writes"""
    h, w, _ = a.shape
    px = np.zeros((h, w, 4), np.uint8); px[..., 0] = a[..., 2]; px[..., 1] = a[..., 1]; px[..., 2] = a[..., 0]
    p = subprocess.run([exe], input=struct.pack('<2q', w, h) + px.tobytes(), stdout=subprocess.PIPE, timeout=120)
    return p.stdout if p.returncode == 0 else b''
def same(a, what, most=None):
    d = write(a)
    try: b = np.array(Image.open(io.BytesIO(d)).convert('RGB')); Image.open(io.BytesIO(d)).verify()
    except Exception as e: check(False, what + ': Pillow cannot read it (%s)' % e); return
    ok = b.shape == a.shape and (b == a).all()
    if most is not None: ok = ok and len(d) <= most
    check(ok, '%s: %d x %d reads back the same, %d bytes%s' % (what, a.shape[1], a.shape[0], len(d), '' if most is None else ' (at most %d)' % most))
rnd = np.random.RandomState(7)
flat = np.full((480, 640, 3), 255, np.uint8); flat[100:300, 50:400] = (200, 16, 46); flat[200:260, 300:620] = (20, 90, 220)
same(flat, 'a flat drawing', 12000)
yy, xx = np.mgrid[0:480, 0:640]
grad = np.stack([xx * 255 // 639, yy * 255 // 479, (xx + yy) % 256], -1).astype(np.uint8)
same(grad, 'a gradient', 400000)
same(rnd.randint(0, 256, (300, 400, 3)).astype(np.uint8), 'noise')
same(rnd.randint(0, 256, (1, 1, 3)).astype(np.uint8), 'one pixel')
same(rnd.randint(0, 2, (3, 2048, 3)).astype(np.uint8) * 255, 'the widest picture')
same(np.repeat(rnd.randint(0, 256, (1024, 1, 3)), 5, 1).astype(np.uint8), 'the tallest picture')
big = np.zeros((1024, 2048, 3), np.uint8); big[::7, ::5] = (255, 200, 0); big[300:700, 200:1800] = (30, 30, 34)
same(big, 'a whole screen of windows', 200000)
for k in range(40):
    h, w = rnd.randint(1, 90), rnd.randint(1, 120)
    a = rnd.randint(0, 256, (h, w, 3)).astype(np.uint8)
    if k % 2: a = np.repeat(np.repeat(a[::8, ::8], 8, 0), 8, 1)[:h, :w]
    d = write(a)
    try: ok = (np.array(Image.open(io.BytesIO(d)).convert('RGB')) == a).all()
    except Exception: ok = False
    if not ok: check(False, 'random picture %d (%d x %d)' % (k, w, h))
check(not fails, '40 random pictures read back the same')
print('picw: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
