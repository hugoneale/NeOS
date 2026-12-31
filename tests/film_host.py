"""The film decoder of media/ (and the sound decoders it leans on) compiled for Linux with a few lines around it, for the tests: a file
goes in, what the decoder says about it, its pictures and its sound come out."""
import os, struct, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import ROOT, PL, HEAD, ffmpeg
# the file stands in VD after 40 bytes: where to go first in ms (-1: nowhere), how many pictures at most (0: all), what to write
# (1: the pictures as they are stored, 2: the sound, 4: the pictures as mpg_show makes them, 8: smooth; 32: the last one again after the end, at half the size; 256, 512: film_fast 1, 2), and the size for film_show
MAIN = '''
fn mpg_pull off:i64 w:i64 -> i64
  d = static VD
  o = static MVIN
  t = static TOUT
  n = imin(t.u64[15] - off, 131072)
  if n <= 0
    ret 0
  end
  for i 0 n
    o[w * 131072 + i] = d[off + 40 + i]
  end
  ret n
endfn

fn snd_pull off:i64 -> i64
  if mv_get(MV_DIRECT) == 0
    ret mpg_snd_pull(off)
  end
  d = static VD
  o = static SNIN
  t = static TOUT
  n = imin(t.u64[15] - off, 131072)
  if n <= 0
    ret 0
  end
  for i 0 n
    o[i] = d[off + 40 + i]
  end
  ret n
endfn

fn put8 v:i64 !os
  t = static TOUT
  t.u64[12] = v
  h = slice t 96 8
  r = syscall 1 1 h
endfn

fn main -> i64 !os
  d = static VD
  n = 0
  loop
    s = slice d n 1048576
    r = syscall 0 0 s
    if r <= 0
      break
    end
    n += r
    if n > 66000000
      break
    end
  end
  o = static TOUT
  o.u64[15] = n - 40
  k = film_open(n - 40)
  t0 = 0
  if k != 0
    if d.u64[0] >= 0
      film_fast(d.u64[2] >> 8)
      t0 = film_seek(d.u64[0])
    end
  end
  o.u64[0] = k
  o.u64[1] = mv_get(MV_W)
  o.u64[2] = mv_get(MV_H)
  o.u64[3] = mv_get(MV_DW)
  o.u64[4] = mv_get(MV_DH)
  o.u64[5] = mv_get(MV_FPSN)
  o.u64[6] = mv_get(MV_FPSD)
  o.u64[7] = mv_get(MV_MS)
  o.u64[8] = mv_get(MV_SND)
  o.u64[9] = sn_get(SN_RATE)
  o.u64[10] = sn_get(SN_CHN)
  o.u64[11] = t0
  o.u64[12] = mv_get(MV_AT0)
  o.u64[13] = mv_get(MV_LW) | (mv_get(MV_LH) << 32)
  o.u64[14] = mv_get(MV_ASKIP)
  if k == FK_MP4
    film_fast(d.u64[2] >> 8)
    o.u64[14] = h2_sg(h2_g(HK_SEL), SP_CL) | (h2_sg(h2_g(HK_SEL), SP_CT) << 32)
  end
  h = slice o 0 120
  r = syscall 1 1 h
  if k == 0
    ret 0
  end
  mode = d.u64[2]
  most = d.u64[1]
  f = static MVF
  pix = static MVPIX
  fb = mv_get(MV_LW) * mv_get(MV_LH) * 3 / 2
  got = 0
  if d.u64[0] >= 0
    if t0 >= 0
      got = 1
    end
  end
  count = 0
  loop
    if got == 0
      if film_frame() == 0
        break
      end
    end
    got = 0
    if (mode & 1) != 0
      put8(1)
      if k == FK_MP4
        f2 = static H2F
        b = (h2_g(HK_SHOWN) - 1) * fb
        s = slice f2 b fb
        r = syscall 1 1 s
      else
        b = mv_get(MV_SHOW) * mv_get(MV_FR)
        s = slice f b fb
        r = syscall 1 1 s
      end
    end
    if (mode & 4) != 0
      put8(3)
      film_show(d.u64[3], d.u64[4], (mode >> 3) & 1)
      s = slice pix 0 1228800
      r = syscall 1 1 s
    end
    put8(5)
    put8(film_due())
    count += 1
    if count == most
      break
    end
  end
  ; the last picture once more after the end, at half the size
  if (mode & 32) != 0
    put8(3)
    film_show(d.u64[3] / 2, d.u64[4] / 2, 1)
    s = slice pix 0 1228800
    r = syscall 1 1 s
  end
  put8(4)
  put8(count)
  if (mode & 2) != 0
    if mv_get(MV_SND) != 0
      pcm = static SNPCM
      ch = sn_get(SN_CHN)
      loop
        fr = film_snd_next()
        if fr <= 0
          break
        end
        put8(2)
        put8(fr)
        nb = fr * ch * 2
        s = slice pcm 0 nb
        r = syscall 1 1 s
      end
    end
  end
  put8(0)
  ret 0
endfn
'''

def lower(text):
    with tempfile.NamedTemporaryFile('w', suffix='.p', delete=False) as f: f.write(text)
    r = subprocess.run([sys.executable, PL + '/bin/p', 'op', f.name], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    os.unlink(f.name)
    if r.returncode: sys.exit('p op: ' + r.stderr.decode()[-600:] + r.stdout.decode()[-300:])
    return r.stdout.decode()

def build():
    src = HEAD
    parts = ''
    for f in ('snd.p', 'flac.p', 'mp3tab.p', 'mp3.p', 'vorbistab.p', 'vorbis.p', 'mp4.p', 'aactab.p', 'aac.p', 'mpgtab.p', 'mpg.p', 'h264tab.p', 'h264.p', 'h264mb.p', 'h264px.p', 'film.p'):
        t = open(os.path.join(ROOT, 'media', f)).read()
        if f.endswith('tab.p'): src += t
        else: parts += t
    src += lower(parts + MAIN)
    exe = os.path.join(tempfile.mkdtemp(), 'film')
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=src.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        e = r.stderr.decode(); n = int(e.split()[-1]) if e.split() else 0
        sys.exit('compile: ' + e + '\n'.join(src.split('\n')[max(n - 6, 0):n + 1]))
    open(exe, 'wb').write(r.stdout); os.chmod(exe, 0o755)
    return exe

class Film:
    pass

def decode(exe, data, seek=-1, most=0, mode=3, ow=0, oh=0, timeout=300):
    """what the decoder makes of a file: None when the program died, else a Film (ok 0: refused). yuv: a list of (Y, Cb, Cr);
    rgb: a list of arrays oh x ow x 3; pcm: frames x channels"""
    p = subprocess.run([exe], input=struct.pack('<5q', seek, most, mode, ow, oh) + data, stdout=subprocess.PIPE, timeout=timeout)
    o = p.stdout
    if p.returncode or len(o) < 120: return None
    m = Film()
    (m.ok, m.w, m.h, m.dw, m.dh, m.fpsn, m.fpsd, m.ms, m.snd, m.rate, m.ch, m.t0, m.at0, l, m.askip) = struct.unpack('<15q', o[:120])
    m.yuv, m.rgb, m.due, pcm, m.count = [], [], [], [], 0
    if not m.ok: return m
    lw, lh = l & 0xffffffff, l >> 32; at = 120; cl = ct = 0
    if m.ok == 2: cl, ct = m.askip & 0xffffffff, m.askip >> 32
    while at + 8 <= len(o):
        tag = struct.unpack_from('<q', o, at)[0]; at += 8
        if tag == 0: break
        if tag == 1:
            a = np.frombuffer(o, 'u1', lw * lh * 3 // 2, at); at += len(a)
            y = a[:lw * lh].reshape(lh, lw)[ct:ct + m.h, cl:cl + m.w]
            c = a[lw * lh:].reshape(2, lh // 2, lw // 2)[:, ct // 2:(ct + m.h + 1) // 2, cl // 2:(cl + m.w + 1) // 2]
            m.yuv.append((y.astype(int), c[0].astype(int), c[1].astype(int)))
        elif tag == 3:
            a = np.frombuffer(o, '<u4', 640 * 480, at).reshape(480, 640)[:oh, :ow]; at += 1228800
            m.rgb.append(np.stack([(a >> 16) & 255, (a >> 8) & 255, a & 255], -1).astype(int))
        elif tag == 5:
            m.due.append(struct.unpack_from('<q', o, at)[0]); at += 8
        elif tag == 4:
            m.count = struct.unpack_from('<q', o, at)[0]; at += 8
        elif tag == 2:
            n = struct.unpack_from('<q', o, at)[0]; at += 8
            pcm.append(np.frombuffer(o, '<i2', n * m.ch, at)); at += n * m.ch * 2
        else: return None
    else: return None
    m.pcm = np.concatenate(pcm).astype(int).reshape(-1, m.ch) if pcm else np.zeros((0, max(m.ch, 1)), int)
    return m

def frames(data, w, h, extra=()):
    """the pictures of a film as ffmpeg works them out: a list of (Y, Cb, Cr). One thread: with more, its H.264 pictures are now and then
    different from one run to the next when the vectors of another picture are used"""
    with tempfile.NamedTemporaryFile() as f:
        f.write(data); f.flush()
        raw = ffmpeg(['-threads', '1', '-i', f.name] + list(extra) + ['-an', '-f', 'rawvideo', '-pix_fmt', 'yuv420p', '-'])
    cw, chh = (w + 1) // 2, (h + 1) // 2; n = w * h + 2 * cw * chh; out = []
    for i in range(len(raw) // n):
        a = np.frombuffer(raw, 'u1', n, i * n).astype(int)
        out.append((a[:w * h].reshape(h, w), a[w * h:w * h + cw * chh].reshape(chh, cw), a[w * h + cw * chh:].reshape(chh, cw)))
    return out

def film(seconds=2, size='352x288', rate=25, sound=True, args=(), fmt='mpeg', src='testsrc2'):
    """a film made by ffmpeg: moving test pictures, and a tone that rises as its sound"""
    a = ['-f', 'lavfi', '-i', '%s=size=%s:rate=%s:duration=%s' % (src, size, rate, seconds)]
    if sound: a += ['-f', 'lavfi', '-i', 'aevalsrc=0.4*sin(2*PI*(300+200*t)*t)|0.3*sin(2*PI*500*t):s=44100:d=%s' % seconds]
    a += ['-c:v', 'mpeg1video', '-b:v', '1500k'] + (['-c:a', 'mp2', '-b:a', '192k'] if sound else []) + list(args) + ['-f', fmt, '-']
    return ffmpeg(a)

def mp4(seconds=1, size='352x288', rate=25, x264='', args=(), sound=False, src='testsrc2', vf=None):
    """an MP4 film with H.264 pictures made by ffmpeg and x264; x264: its own settings"""
    a = ['-f', 'lavfi', '-t', str(seconds), '-i', '%s%ssize=%s:rate=%s' % (src, ':' if '=' in src else '=', size, rate)]
    if sound: a += ['-f', 'lavfi', '-i', 'aevalsrc=0.4*sin(2*PI*(300+200*t)*t)|0.3*sin(2*PI*500*t):s=44100:d=%s' % seconds, '-c:a', 'aac', '-aac_pns', '0', '-b:a', '128k']
    if vf: a += ['-vf', vf]
    f = os.path.join(tempfile.mkdtemp(), 'f.mp4')
    ffmpeg(a + ['-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-x264-params', 'threads=1' + (':' + x264 if x264 else '')] + list(args) + ['-y', f])
    d = open(f, 'rb').read(); os.unlink(f)
    return d
