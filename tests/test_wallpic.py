#!/usr/bin/env python3
"""shell/wallpic.p (a picture as the desktop's background) against Pillow, compiled for Linux with a few lines around it: pictures
larger than the decoder's room come in several lots of rows and must join without a seam, small ones are enlarged, every one fills
the screen from its middle, and a damaged file leaves the theme's background.
Run: python3 tests/test_wallpic.py"""
import io, os, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PL = os.environ.get('PTYPE') or os.path.join(ROOT, '../P-Language')
HEAD = '''
static VD 16777216
static TIN 32
static AMEM 50331648
static THW 8294400
static THS 64
const S_WALLPIC 40
const S_WALLNAME 41
const G_TICK 4
const VMAXINO 2048
const V_KIND 0
const V_SIZE 3
const VKIND_FILE 1
const G_W 0
const G_H 1
const GT_PAINT 0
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
fn imax a:i64 b:i64 -> i64
  if gt a b
    ret a
  end
  ret b
endfn
fn gget k:i64 -> i64
  if eq k G_TICK
    ret 0
  end
  t = static TIN
  v = ld64 t k
  ret v
endfn
fn ss_get k:i64 -> i64
  ret 7
endfn
fn ss_put k:i64 v:i64
endfn
fn vget i:i64 k:i64 -> i64
  if eq k V_KIND
    ret VKIND_FILE
  end
  t = static TIN
  v = ld64 t 2
  ret v
endfn
fn pic_open ino:i64 -> i64
  t = static TIN
  n = ld64 t 2
  p = ld64 t 3
  p = add p 1
  st64 t 3 p
  r = call pic_decode 0 n
  ret r
endfn
fn vfs_path i:i64 dst:buf -> i64
  ret 0
endfn
fn gq_on -> i64
  ret 0
endfn
fn rp_other
endfn
fn gq_up t:i64 ofs:i64 xy:i64 wh:i64 stride:i64
endfn
fn theme_gpu ms:i64 done:i64
endfn
fn theme_rows fb:buf done:i64
endfn
fn lq_calm on:i64
endfn
fn gm_drop slot:i64
endfn
'''
MAIN = '''
fn main -> i64 !os
  t = static TIN
  r = syscall 0 0 t
  d = static VD
  want = ld64 t 2
  n = 0
  loop
    if uge n want
      break
    end
    m = sub want n
    s = slice d n m
    r = syscall 0 0 s
    if le r 0
      break
    end
    n = add n r
  end
  w = static THW
  drew = call wall_set 7
  for k 0 64
    drew = call wall_pic w
    st = static WPS
    ph = ld64 st 1
    if ne ph 1
      break
    end
  end
  st = static WPS
  ph = ld64 st 1
  st64 t 0 ph
  st64 t 1 drew
  r = syscall 1 1 t
  at = 0
  loop
    if uge at 8294400
      break
    end
    m = sub 8294400 at
    s = slice w at m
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
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'wallpic')
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(HEAD + op('apps/pic.p') + op('shell/wallpic.p') + MAIN).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
if r.returncode: sys.exit('compile: ' + r.stderr.decode())
open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)
def wall(data, W, H):
    """-> (state, drawn, passes over the file, the screen's part of the theme's memory as H x W x 3)"""
    out = subprocess.run([exe], input=struct.pack('<4Q', W, H, len(data), 0) + data, stdout=subprocess.PIPE).stdout
    st, drew, _, passes = struct.unpack('<4Q', out[:32])
    a = np.frombuffer(out[32:], dtype=np.uint32).reshape(1080, 1920)
    a = a[(1080 - H) // 2:(1080 - H) // 2 + H, (1920 - W) // 2:(1920 - W) // 2 + W]
    return st, drew, passes, np.stack([(a >> 16) & 255, (a >> 8) & 255, a & 255], axis=2).astype(np.int16)
def scene(w, h, seed=1):
    """a smooth picture with edges in it: a slanted gradient, a disc, bars"""
    y, x = np.mgrid[0:h, 0:w]
    a = np.zeros((h, w, 3), dtype=np.uint8)
    a[..., 0] = (x * 255 // max(w - 1, 1))
    a[..., 1] = (y * 255 // max(h - 1, 1))
    a[..., 2] = ((x + y) * 255 // max(w + h - 2, 1))
    a[(x - w * 0.6) ** 2 + (y - h * 0.4) ** 2 < (min(w, h) * 0.25) ** 2] = (250, 240, 200)
    a[:, (x[0] // max(w // 16, 1)) % 4 == 0, 2] //= 2
    return Image.fromarray(a, 'RGB')
def expect(im, W, H):
    w, h = im.size
    if w * H > h * W: cw, ch = max(h * W // H, 1), h
    else: cw, ch = w, max(w * H // W, 1)
    cx, cy = (w - cw) // 2, (h - ch) // 2
    part = im.crop((cx, cy, cx + cw, cy + ch))
    if cw > W: part = part.resize((W, H), Image.BOX)
    return np.asarray(part.resize((W, H), Image.BILINEAR), dtype=np.int16)
def enc(im, fmt):
    b = io.BytesIO(); im.save(b, fmt, **({'quality': 92} if fmt == 'JPEG' else {})); return b.getvalue()
CASES = [('a photo of 3000 x 2000 as JPEG on 1920 x 1080', scene(3000, 2000), 'JPEG', 1920, 1080, 4, 6.0),
         ('a PNG of 2600 x 1500 on 1920 x 1080', scene(2600, 1500), 'PNG', 1920, 1080, 4, 3.0),
         ('a PNG of exactly 1920 x 1080', scene(1920, 1080), 'PNG', 1920, 1080, 4, 0.01),
         ('a tall PNG of 1000 x 1500, enlarged', scene(1000, 1500), 'PNG', 1920, 1080, 2, 4.0),
         ('a small PNG of 192 x 120, enlarged', scene(192, 120), 'PNG', 1920, 1080, 1, 6.0),
         ('a wide JPEG of 4000 x 1000 on 1280 x 720', scene(4000, 1000), 'JPEG', 1280, 720, 3, 6.0),
         ('a PNG of 640 x 480 on 1024 x 768', scene(640, 480), 'PNG', 1024, 768, 1, 4.0)]
for name, im, fmt, W, H, least, tol in CASES:
    st, drew, passes, got = wall(enc(im, fmt), W, H)
    if st != 2 or drew != 1: check(False, '%s: state %d, drawn %d' % (name, st, drew)); continue
    want = expect(im, W, H)
    d = np.abs(got - want)
    rows = d.mean(axis=(1, 2))
    check(d.mean() <= tol and rows.max() <= tol * 4 + 2 and passes >= least, '%s: fills the screen in %d passes (mean difference %.2f, worst row %.2f)' % (name, passes, d.mean(), rows.max()))
# exactness where no scaling is involved
st, drew, passes, got = wall(enc(scene(1920, 1080), 'PNG'), 1920, 1080)
check(st == 2 and (got == np.asarray(scene(1920, 1080), dtype=np.int16)).all(), 'a picture of the screen\'s own size arrives pixel for pixel, its lots joined without a seam')
data = enc(scene(2600, 1500), 'PNG')
st, drew, passes, got = wall(data[:len(data) // 2], 1920, 1080)
check(st == 3 and drew == 0, 'a file cut in half leaves the theme\'s background (state %d, drawn %d)' % (st, drew))
st, drew, passes, got = wall(b'not a picture at all' * 40, 1920, 1080)
check(st == 3 and drew == 0 and passes == 1, 'a file that is no picture is tried once')
print('wallpic: ' + ('all passed' if not fails else '%d failed' % len(fails)))
sys.exit(1 if fails else 0)
