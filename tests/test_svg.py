#!/usr/bin/env python3
"""apps/svg.p (SVG drawings) against Chromium: the drawings of tests/svg at their own size, then damaged ones, which must end in an error or a
picture, never in a fault. The pictures of Chromium are kept beside them (tests/svg/shot.js makes them).  Run: python3 tests/test_svg.py"""
import glob, os, random, struct, subprocess, sys, tempfile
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
  w = ld32 d 0
  h = ld32 d 1
  bg = ld32 d 2
  n = sub n 12
  rc = call svg_size 12 n
  if eq rc 0
    if eq w 0
      w = call sg SG_W
      h = call sg SG_H
    end
    rc = call svg_draw w h bg
  end
  o = static TOUT
  st64 o 0 rc
  st64 o 1 w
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
tmp = tempfile.mkdtemp(); exe = os.path.join(tmp, 'svg')
core = ''.join(subprocess.run([sys.executable, PL + '/bin/p', 'op', os.path.join(ROOT, f)], stdout=subprocess.PIPE, check=True).stdout.decode() for f in ('apps/pic.p', 'apps/webgen.p', 'apps/svg.p'))
r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=(HEAD + core + MAIN.replace('n = 0\n', 'n = 0\n  call wgen_init\n', 1)).encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
if r.returncode: sys.exit('compile: ' + r.stderr.decode())
open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
BG = 0xf4f0e8
def draw(data, w=0, h=0):
    p = subprocess.run([exe], input=struct.pack('<3I', w, h, BG) + data, stdout=subprocess.PIPE, timeout=60)
    if p.returncode or len(p.stdout) < 32: return 'fault %d' % p.returncode, None
    rc, w, h, _ = struct.unpack('<4q', p.stdout[:32])
    if rc: return rc, None
    a = np.frombuffer(p.stdout[32:], '<u4').reshape(h, w)
    return 0, np.stack([a >> 16 & 255, a >> 8 & 255, a & 255], -1).astype(int)
fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what); fails += not ok
files = sorted(glob.glob(os.path.join(ROOT, 'tests/svg/*.svg')))
only = sys.argv[1:]
for f in files:
    n = os.path.basename(f)[:-4]
    if only and n not in only: continue
    rc, a = draw(open(f, 'rb').read())
    want = np.asarray(Image.open(f[:-4] + '.png').convert('RGB')).astype(int)
    if rc or a.shape != want.shape: check(False, '%s: rc %s, size %s' % (n, rc, None if a is None else a.shape)); continue
    if only: Image.fromarray(np.concatenate([a, want, np.minimum(255, abs(a - want) * 3)], 1).astype(np.uint8)).resize((a.shape[1] * 9, a.shape[0] * 3), 0).save('/tmp/svg-%s.png' % n)
    d = abs(a - want).max(-1); check(d.mean() < 2.6 and (d > 40).mean() < 0.007, '%s: mean difference %.2f of 255, %d pixels far off' % (n, d.mean(), (d > 40).sum()))
if not only:
    rnd = random.Random(7); bad = 0
    texts = [open(f, 'rb').read() for f in files]
    for k in range(400):
        d = bytearray(texts[k % len(texts)])
        if k % 5 == 0: d = d[:rnd.randrange(60, len(d))]
        for _ in range(rnd.choice((1, 4, 30))):
            i = rnd.randrange(60, len(d)); d[i] = rnd.choice(b'<>/"\'= 0123456789-.eE#()MmLlCcAaZz%\x00\xff')
            if rnd.random() < .2: d[i:i] = b'9' * 9
        try: rc, a = draw(bytes(d))
        except subprocess.TimeoutExpired: rc = 'endless'
        bad += isinstance(rc, str)
        if isinstance(rc, str): print(k, rc); open('/tmp/svg-bad.svg', 'wb').write(d)
    check(bad == 0, '400 damaged drawings: no fault, no endless loop')
    loop = b'<svg xmlns="http://www.w3.org/2000/svg" width="50" height="50"><g id="a"><use href="#a"/><use href="#a"/><rect width="9" height="9"/></g></svg>'
    check(draw(loop)[0] == 0, 'a drawing that uses itself comes to an end')
print('all SVG tests passed' if not fails else '%d failed' % fails); sys.exit(fails != 0)
