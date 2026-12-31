#!/usr/bin/env python3
"""apps/pic.p (PNG and JPEG decoding) against Pillow, compiled for Linux with a few lines around it.
Every kind of file the decoder says it reads, then hundreds of damaged ones, which must end in an error or a picture, never in a fault.
Run: python3 tests/test_pic.py"""
import io, os, random, struct, subprocess, sys, tempfile, zlib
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
fn imax a:i64 b:i64 -> i64
  if gt a b
    ret a
  end
  ret b
endfn
fn gm_drop slot:i64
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
  rc = call pic_load 0 n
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
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'pic')
core = subprocess.run([sys.executable, PL + '/bin/p', 'op', os.path.join(ROOT, 'apps/pic.p')], stdout=subprocess.PIPE, check=True).stdout.decode()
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

def picture(w, h, seed=1):
    """smooth colour, a hard edge and some noise"""
    y, x = np.mgrid[0:h, 0:w].astype(float); rng = np.random.default_rng(seed)
    a = np.stack([127 + 120 * np.sin(x / 23 + seed), 127 + 120 * np.cos(y / 17), 255 * (x + y) / (w + h)], -1)
    a[h // 3:h // 2, w // 4:w // 2] = (200, 16, 46)
    return Image.fromarray(np.clip(a + rng.normal(0, 4, a.shape), 0, 255).astype(np.uint8))
def save(im, fmt, **k):
    b = io.BytesIO(); im.save(b, fmt, **k); return b.getvalue()
def white(im):
    im = im.convert('RGBA'); a = np.asarray(im).astype(int); al = a[..., 3:]
    return (a[..., :3] * al + 255 * (255 - al) + 127) // 255
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
def png_raw(w, h, dep, ct, row, lace=0, extra=b'', level=6, cut=10 ** 9):
    """a PNG written here, for the kinds Pillow does not write; row(y, pass columns) gives the bytes of a row"""
    ps = [(0, 0, 1, 1)] if not lace else [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]
    raw = b''.join(b'\0' + row(y, range(x0, w, dx)) for x0, y0, dx, dy in ps if x0 < w for y in range(y0, h, dy))
    z = zlib.compress(raw, level)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, dep, ct, 0, 0, lace)) + extra + b''.join(chunk(b'IDAT', z[i:i + cut]) for i in range(0, len(z), cut)) + chunk(b'IEND', b'')

im = picture(301, 203)
def exact(what, data, want):
    rc, a = decode(data); check(rc == 0 and a.shape == want.shape and (a == want).all(), 'PNG ' + what)
rgb = np.asarray(im).astype(int)
exact('colour', save(im, 'PNG'), rgb)
exact('grey', save(im.convert('L'), 'PNG'), np.asarray(im.convert('L').convert('RGB')).astype(int))
pal = im.quantize(200); exact('palette', save(pal, 'PNG'), np.asarray(pal.convert('RGB')).astype(int))
for n in (2, 4, 16):
    pal = im.quantize(n); exact('palette of %d colours' % n, save(pal, 'PNG', bits={2: 1, 4: 2, 16: 4}[n]), np.asarray(pal.convert('RGB')).astype(int))
exact('black and white', save(im.convert('1'), 'PNG'), np.asarray(im.convert('1').convert('RGB')).astype(int))
al = im.copy(); al.putalpha(Image.fromarray((np.mgrid[0:203, 0:301][1] * 255 // 300).astype(np.uint8)))
exact('with transparency', save(al, 'PNG'), white(al))
la = al.convert('LA'); exact('grey with transparency', save(la, 'PNG'), white(la))
exact('stored without compression', save(im, 'PNG', compress_level=0), rgb)
a = np.asarray(im)
exact('interlaced, cut into 100-byte chunks', png_raw(301, 203, 8, 2, lambda y, xs: a[y, list(xs)].tobytes(), 1, cut=100), rgb)
exact('interlaced, 3 x 2 pixels', png_raw(3, 2, 8, 2, lambda y, xs: a[y, list(xs)].tobytes(), 1), rgb[:2, :3])
exact('16 bits per colour', png_raw(301, 203, 16, 2, lambda y, xs: np.repeat(a[y, list(xs)], 2, -1).tobytes()), rgb)
key = rgb.copy(); key[(rgb == rgb[80, 100]).all(-1)] = 255
exact('one colour transparent', png_raw(301, 203, 8, 2, lambda y, xs: a[y, list(xs)].tobytes(), extra=chunk(b'tRNS', b''.join(struct.pack('>H', v) for v in rgb[80, 100]))), key)
flat = Image.new('RGB', (40, 40), (1, 2, 3)); exact('one colour (fixed codes)', save(flat, 'PNG'), np.asarray(flat).astype(int))

def close(what, data, tol, want=None):
    rc, a = decode(data)
    if want is None: want = np.asarray(Image.open(io.BytesIO(data)).convert('RGB')).astype(int)
    d = abs(a - want).mean() if rc == 0 and a.shape == want.shape else 999
    check(d < tol, 'JPEG %s: mean difference %.2f of 255' % (what, d))
sm = Image.fromarray(np.stack([np.mgrid[0:203, 0:301][1] * 200 // 300 + 20, np.mgrid[0:203, 0:301][0] + 20, np.full((203, 301), 90)], -1).astype(np.uint8))
close('grey', save(im.convert('L'), 'JPEG', quality=90), 0.2)
for ss, name in ((0, '4:4:4'), (1, '4:2:2'), (2, '4:2:0')):
    close('baseline ' + name, save(im, 'JPEG', quality=88, subsampling=ss), 0.6 if ss == 0 else 3)
    close('progressive ' + name, save(im, 'JPEG', quality=88, subsampling=ss, progressive=True), 0.6 if ss == 0 else 3)
    base, prog = (decode(save(im, 'JPEG', quality=88, subsampling=ss, progressive=p))[1] for p in (False, True))
    check(base is not None and prog is not None and (base == prog).all(), 'JPEG progressive gives the same pixels as baseline ' + name)
close('smooth 4:2:0', save(sm, 'JPEG', quality=95), 1)
close('restart markers', save(im, 'JPEG', quality=80, subsampling=0, restart_marker_blocks=7), 0.6)
close('restart markers, progressive', save(im, 'JPEG', quality=80, subsampling=0, restart_marker_rows=1, progressive=True), 0.6)
close('own Huffman tables', save(im, 'JPEG', quality=40, subsampling=0, optimize=True), 0.6)
close('1 x 1', save(im.crop((0, 0, 1, 1)), 'JPEG'), 1.5)
from PIL import ImageOps
for o in range(1, 9):
    ex = Image.Exif(); ex[0x112] = o; d = save(sm, 'JPEG', quality=95, subsampling=0, exif=ex)
    close('turned, orientation %d' % o, d, 0.6, np.asarray(ImageOps.exif_transpose(Image.open(io.BytesIO(d))).convert('RGB')).astype(int))

big = picture(2000, 1500, 3).resize((2000, 1500))
def binned(im, w, h):
    """every pixel of the original added to the one shown pixel it falls on"""
    a = np.asarray(im).astype(float); H, W = a.shape[:2]; s = np.zeros((h, w, 4))
    np.add.at(s, (np.mgrid[0:H, 0:W][0] * h // H, np.mgrid[0:H, 0:W][1] * w // W), np.dstack([a, np.ones((H, W))]))
    return np.floor(s[..., :3] / s[..., 3:] + 0.5).astype(int)
for fmt, k, tol in (('JPEG', dict(quality=75), 3), ('PNG', {}, 0.01)):
    d = save(big if fmt == 'JPEG' else big.crop((0, 0, 1000, 300)), fmt, **k)
    w = binned(Image.open(io.BytesIO(d)), 640, 480 if fmt == 'JPEG' else 192)
    rc, a = decode(d); diff = abs(a - w).mean() if rc == 0 and a.shape == w.shape else 999
    check(len(d) < 983040 and diff < tol, '%s larger than the window is averaged down (%.2f)' % (fmt, diff))
check(decode(png_raw(20000, 1, 8, 0, lambda y, xs: bytes(20000)))[0] == 2, 'a picture too wide is refused as too large')
check(decode(b'hello there, not a picture')[0] == 1, 'a text file is refused')

# damage: flipped bytes, cut files, overwritten stretches
random.seed(5); small = im.resize((90, 70)); faults = []; kinds = {}
seeds = [save(small, 'PNG'), save(small.quantize(16), 'PNG'), save(small, 'JPEG'), save(small, 'JPEG', progressive=True), save(small, 'JPEG', restart_marker_blocks=3)]
for i in range(600):
    d = bytearray(seeds[i % len(seeds)]); how = i % 3
    if how == 0:
        for _ in range(random.randint(1, 6)): d[random.randrange(len(d))] = random.randrange(256)
    elif how == 1: d = d[:random.randrange(1, len(d))]
    else:
        at = random.randrange(len(d)); n = random.randint(1, 40); d[at:at + n] = random.randbytes(n)
    try: rc = decode(bytes(d))[0]
    except subprocess.TimeoutExpired: rc = 'endless'
    kinds[rc] = kinds.get(rc, 0) + 1
    if rc not in (0, 1, 2): faults.append((i, rc))
check(not faults, '600 damaged files: %s' % kinds + (' faults %s' % faults[:5] if faults else ''))
sys.exit(1 if fails else 0)
