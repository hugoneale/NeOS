#!/usr/bin/env python3
"""media/mpg.p (the film decoder: MPEG-1 video, alone or with its sound in a program stream) compiled for Linux, against films ffmpeg
writes and what ffmpeg makes of them. Pictures must come out within a few steps of 256 of ffmpeg's (the two use different whole-number
transforms, as the format allows), the sound within one step of 65536. Then places in the middle of a film, the picture as red, green
and blue at other sizes, files that must be refused, and 400 damaged films, which must end in an error or in pictures, never in a fault
or an endless loop.
Run: python3 tests/test_film_files.py   (needs ffmpeg and numpy)"""
import os, random, struct, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from film_host import build, decode, ffmpeg, frames, film

exe = build(); fails = 0
def check(ok, what):
    global fails
    print(('PASS ' if ok else 'FAIL ') + what); fails += not ok

def sound_of(data, ch):
    return np.frombuffer(ffmpeg(['-i', '-', '-vn', '-f', 's16le', '-'], data), '<i2').astype(int).reshape(-1, ch)
def against(data):
    """(my film, the worst and the mean difference of its pictures from ffmpeg's, the worst of its sound; -1 where counts differ)"""
    m = decode(exe, data)
    if m is None or not m.ok: return m, -1, -1, -1
    ref = frames(data, m.w, m.h)
    if len(ref) != len(m.yuv): return m, -1, -1, -1
    worst = max(max(np.abs(a - b).max() for a, b in zip(r, y)) for r, y in zip(ref, m.yuv))
    mean = max(np.abs(r[0] - y[0]).mean() for r, y in zip(ref, m.yuv))
    snd = 0
    if m.snd:
        r = sound_of(data, m.ch)[m.askip:]
        snd = np.abs(r - m.pcm).max() if len(r) == len(m.pcm) else -1
    return m, worst, mean, snd
def lavfi(src, seconds, *args):
    return ffmpeg(['-f', 'lavfi', '-i', src, '-t', str(seconds)] + list(args) + ['-'])

# ---- pictures and sound against ffmpeg ----
plain = film(2)
m, worst, mean, snd = against(plain)
check(m is not None and (m.ok, m.w, m.h, m.dw, m.dh, m.fpsn, m.fpsd, m.ms, m.snd, m.rate, m.ch, m.count) == (1, 352, 288, 352, 288, 25, 1, 2000, 3, 44100, 2, 50),
      'a film of 2 seconds: what it says of itself')
check(0 <= worst <= 4 and mean < 0.1 and 0 <= snd <= 1, 'its 50 pictures within %s of ffmpeg (mean %.3f), its sound within %s' % (worst, mean, snd))
check(m.askip == 441 and m.at0 == 0, 'the sound that would come before the first picture is left out (%s frames)' % m.askip)
cases = [
    ('pictures that lean on those before and after', lambda: film(2, args=['-bf', '2']), 4),
    ('six seconds with one picture that stands alone', lambda: film(6, args=['-bf', '2', '-g', '300']), 6),
    ('six seconds, each leaning on the one before', lambda: film(6, args=['-g', '300']), 8),
    ('320 x 240 at 29.97 a second', lambda: film(2, '320x240', '30000/1001', args=['-bf', '2']), 4),
    ('100 x 60: not whole blocks', lambda: film(2, '100x60', args=['-bf', '1']), 4),
    ('pictures alone, no sound (.m1v)', lambda: film(2, sound=False, fmt='mpeg1video', args=['-bf', '2']), 4),
    ('a Video CD', lambda: ffmpeg(['-f', 'lavfi', '-i', 'testsrc2=size=352x288:rate=25:duration=3', '-f', 'lavfi', '-i', 'sine=440:d=3', '-target', 'pal-vcd', '-f', 'vcd', '-']), 4),
    ('sound on one channel at 32000', lambda: film(2, args=['-ac', '1', '-ar', '32000', '-bf', '2']), 4),
    ('sound as MP3', lambda: film(2, args=['-c:a', 'libmp3lame', '-bf', '2']), 4),
    ('the finest steps', lambda: film(2, args=['-q:v', '2', '-bf', '2']), 4),
    ('the coarsest steps', lambda: film(2, args=['-q:v', '31', '-bf', '2']), 4),
    ('its own weights for a block', lambda: film(2, args=['-bf', '2', '-intra_matrix', ','.join(str(8 + i // 2) for i in range(64)), '-inter_matrix', ','.join(str(16 + i // 3) for i in range(64))]), 4),
    ('720 x 576', lambda: film(1, '720x576', args=['-bf', '2', '-b:v', '4000k']), 4),
    ('1280 x 720', lambda: film(1, '1280x720', args=['-bf', '2', '-b:v', '6000k']), 4),
    ('as a DVD packs it (MPEG-1 inside)', lambda: film(2, fmt='vob', args=['-bf', '2']), 4),
    ('noise', lambda: ffmpeg(['-f', 'lavfi', '-i', 'nullsrc=s=352x288:d=2,geq=random(1)*255:128:128', '-c:v', 'mpeg1video', '-q:v', '3', '-bf', '2', '-f', 'mpeg', '-']), 4),
]
for name, make, tol in cases:
    m, worst, mean, snd = against(make())
    check(m is not None and m.ok == 1 and 0 <= worst <= tol and mean < 0.1 and 0 <= snd <= 1, '%s: pictures within %s (mean %.3f), sound within %s' % (name, worst, mean, snd))
m = decode(exe, film(1, args=['-aspect', '16:9']), most=1)
check(m is not None and (m.w, m.h, m.dh) == (352, 288, 288) and abs(m.dw - 512) <= 12, 'a wide film says its shape: %s x %s shown as %s x %s' % (m.w, m.h, m.dw, m.dh))
m = decode(exe, b'RIFF' + bytes(40) + plain, most=2)
check(m is not None and m.ok == 1 and len(m.yuv) == 2, 'a film with something in front of it')

# ---- what is not read ----
for name, data in (('MPEG-2 video', film(1, args=['-c:v', 'mpeg2video'])), ('1920 x 1080: too large', film(1, '1920x1080', args=['-b:v', '6000k'])),
                   ('a sound file', lavfi('sine=440', 1, '-f', 'wav')), ('nothing', b''), ('text', b'This is not a film. ' * 500),
                   ('a start with nothing after it', b'\0\0\1\xba' + bytes(5000)), ('a size of nothing', b'\0\0\1\xb3' + bytes(200) + b'\0\0\1\0' + bytes(100))):
    m = decode(exe, data)
    check(m is not None and m.ok == 0, 'refused: ' + name)

# ---- places in the middle ----
for name, data in (('a film', film(8, args=['-bf', '2'])),
                   ('a Video CD', ffmpeg(['-f', 'lavfi', '-i', 'testsrc2=size=352x288:rate=25:duration=8', '-f', 'lavfi', '-i', 'sine=440:d=8', '-target', 'pal-vcd', '-f', 'vcd', '-'])),
                   ('pictures alone', film(8, sound=False, fmt='mpeg1video', args=['-bf', '2', '-b:v', '1000k', '-maxrate', '1000k', '-minrate', '1000k', '-bufsize', '400k']))):
    whole = decode(exe, data); ref = sound_of(data, whole.ch) if whole.snd else None; bad = []
    for ms in (0, 300, 1000, 2500, 4000, 7900, 20000):
        m = decode(exe, data, seek=ms, most=8)
        if m is None or not m.yuv: bad.append((ms, 'nothing')); continue
        at = [i for i in range(len(whole.yuv)) if (whole.yuv[i][0] == m.yuv[0][0]).all()]
        if not at: bad.append((ms, 'no such picture')); continue
        at = at[0]
        if not all((whole.yuv[at + k][0] == m.yuv[k][0]).all() for k in range(min(len(m.yuv), len(whole.yuv) - at))): bad.append((ms, 'pictures after it'))
        if m.t0 > max(ms, 0) or (ms < 7000 and m.t0 < ms - 1500): bad.append((ms, 'lands at %s' % m.t0))
        if whole.snd:
            # the picture's time is exact, and the sound starts where it says, to 3 ms
            if m.t0 != at * 40: bad.append((ms, 'says %s, is %s' % (m.t0, at * 40)))
            want = int((m.at0 + 10) * m.rate / 1000); x = m.pcm[2000:4000, 0]
            lag = [l for l in range(max(0, want - 140), want + 140) if l + 4000 <= len(ref) and np.abs(ref[l + 2000:l + 4000, 0] - x).max() <= 2]
            if len(m.pcm) > 4000 and not lag: bad.append((ms, 'sound'))
        elif abs(m.t0 - at * 40) > 600: bad.append((ms, 'says %s, is %s' % (m.t0, at * 40)))
    check(not bad, 'seven places in %s: the pictures from there are the right ones, at the time said, with their sound %s' % (name, bad or ''))

# ---- red, green and blue ----
def rgb(y, cb, cr):
    yy = ((y - 16) * 76309) >> 16; cb = cb - 128; cr = cr - 128
    return np.clip(np.stack([yy + ((cr * 104597) >> 16), yy - ((cb * 25674 + cr * 53278) >> 16), yy + ((cb * 132201) >> 16)], -1), 0, 255)
def shown(y, cb, cr, ow, oh, smooth):
    h, w = y.shape
    if not smooth:
        xi = np.arange(ow) * w // ow; yi = np.arange(oh) * h // oh; yy = y[yi][:, xi]
    else:
        fx = np.minimum(np.maximum(0, (2 * np.arange(ow) + 1) * w * 128 // ow - 128), (w - 1) << 8); fy = np.minimum(np.maximum(0, (2 * np.arange(oh) + 1) * h * 128 // oh - 128), (h - 1) << 8)
        xi, xf, yi, yf = fx >> 8, (fx & 255)[None, :], fy >> 8, (fy & 255)[:, None]
        x1 = np.minimum(xi + 1, w - 1); y1 = np.minimum(yi + 1, h - 1)
        a = y[yi][:, xi] * (256 - xf) + y[yi][:, x1] * xf; b = y[y1][:, xi] * (256 - xf) + y[y1][:, x1] * xf
        yy = (a * (256 - yf) + b * yf + 32768) >> 16
    return rgb(yy, cb[yi >> 1][:, xi >> 1], cr[yi >> 1][:, xi >> 1])
m = decode(exe, plain, most=3, mode=5, ow=352, oh=288)
r = np.frombuffer(ffmpeg(['-i', '-', '-frames:v', '3', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], plain), 'u1').reshape(3, 288, 352, 3).astype(int)
check(m is not None and (shown(*m.yuv[2], 352, 288, 0) == m.rgb[2]).all() and np.abs(r[2] - m.rgb[2]).mean() < 1.5, 'the picture as red, green and blue, close to ffmpeg\'s')
for ow, oh, smooth in ((640, 480, 0), (640, 480, 1), (176, 144, 0), (176, 144, 1), (640, 100, 1), (1, 1, 1), (333, 77, 0)):
    k = decode(exe, plain, most=3, mode=5 | 8 * smooth, ow=ow, oh=oh)
    check(k is not None and (shown(*k.yuv[2], ow, oh, smooth) == k.rgb[2]).all(), 'shown at %s x %s%s' % (ow, oh, ', smooth' if smooth else ''))
k = decode(exe, plain, most=1, mode=4, ow=9999, oh=9999)
check(k is not None and k.count == 1, 'asked for more than the screen: no fault')

# ---- damaged films ----
rnd = random.Random(7); small = film(1, '176x144', args=['-bf', '2', '-b:v', '300k']); alone = film(1, '176x144', sound=False, fmt='mpeg1video', args=['-bf', '2', '-b:v', '300k'])
kinds = {}; faults = []
for i in range(400):
    d = bytearray(small if i % 4 else alone); how = i % 5
    if how == 0:
        for _ in range(rnd.randint(1, 30)): d[rnd.randrange(len(d))] = rnd.randrange(256)
    elif how == 1: d = d[:rnd.randrange(len(d))]
    elif how == 2:
        a = rnd.randrange(len(d)); d[a:a + rnd.randint(1, 3000)] = bytes(rnd.randint(1, 3000))
    elif how == 3:
        a = rnd.randrange(len(d)); n = rnd.randint(1, 5000); d[a:a + n] = bytes(rnd.randrange(256) for _ in range(n))
    else:
        for _ in range(rnd.randint(1, 8)):
            a = rnd.randrange(len(d)); d[a] ^= 1 << rnd.randrange(8)
        d = d[rnd.randrange(200):]
    try:
        m = decode(exe, bytes(d), seek=rnd.choice((-1, -1, 0, 400, 900, 5000)), mode=7, ow=320, oh=240, timeout=30)
        rc = 'fault' if m is None else 'pictures' if m.ok else 'refused'
    except subprocess.TimeoutExpired: rc = 'endless'
    kinds[rc] = kinds.get(rc, 0) + 1
    if rc in ('fault', 'endless'): faults.append((i, rc))
check(not faults, '400 damaged films: %s' % kinds + (' %s' % faults[:8] if faults else ''))
sys.exit(1 if fails else 0)
