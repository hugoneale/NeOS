"""H.264 films in MP4 files against ffmpeg: every dot of every picture, the times, going to a place, the sound, damaged files.
python3 tests/test_h264.py [part ...]   the parts, which run side by side: films random streams rest damaged"""
import json, os, random, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import h264_gen as G
from film_host import build, decode, film, frames, ffmpeg, mp4
from sound_host import ROOT
bad = 0
def check(name, ok, note=''):
    global bad
    print(('PASS ' if ok else 'FAIL ') + name + (': ' + str(note) if note and not ok else ''), flush=True)
    bad += not ok

def differ(ours, theirs):
    """'' when all pictures are the same, else what is not"""
    if len(ours) != len(theirs): return '%d pictures, ffmpeg has %d' % (len(ours), len(theirs))
    for i, (a, b) in enumerate(zip(ours, theirs)):
        for p in range(3):
            if a[p].shape != b[p].shape: return 'picture %d has another size' % i
            if (a[p] != b[p]).any(): return 'picture %d, plane %d: %d dots, first at %s' % (i, p, (a[p] != b[p]).sum(), np.argwhere(a[p] != b[p])[0])
    return ''

FILMS = {
 'pictures that stand alone, plain code': dict(x264='bframes=0:cabac=0:keyint=1:8x8dct=0:no-deblock=1'),
 'the same with the edge filter': dict(x264='bframes=0:cabac=0:keyint=1:8x8dct=0'),
 'pictures that stand alone, arithmetic code': dict(x264='bframes=0:keyint=1:8x8dct=0'),
 '8 x 8 blocks': dict(x264='bframes=0:keyint=1'), '8 x 8 blocks, plain code': dict(x264='bframes=0:keyint=1:cabac=0'),
 'baseline': dict(args=['-profile:v', 'baseline']), 'main': dict(args=['-profile:v', 'main']),
 'every way to cut a block': dict(x264='bframes=0:weightp=0:partitions=all'),
 'pictures from both sides, vectors from the neighbours': dict(x264='direct=spatial:weightb=0:weightp=0:partitions=all'),
 'pictures from both sides, vectors from the times': dict(x264='direct=temporal:weightb=0:weightp=0:partitions=all'),
 'weights': dict(x264='direct=temporal:weightb=1:weightp=2:partitions=all'),
 'five in a row from both sides, plain code': dict(x264='cabac=0:ref=5:bframes=5:b-pyramid=normal'),
 'very slow settings, an odd size': dict(args=['-preset', 'veryslow'], size='350x282'),
 'five slices': dict(x264='slices=5:ref=4'), 'the finest quality': dict(x264='qp=1'), 'the coarsest': dict(x264='qp=50'),
 'a drawing that grows': dict(src='mandelbrot', x264='bframes=3'),
 'out of the dark, with noise': dict(vf='fade=in:0:20,noise=alls=20:allf=t', x264='weightp=2:ref=3'),
 'other quantiser weights': dict(x264='cqm=jvt'), 'groups that lean on the next': dict(x264='open-gop=1:keyint=8:bframes=3'),
 'alone also in mixed pictures': dict(x264='constrained-intra=1:bframes=2'), 'a tiny one': dict(size='34x18'),
 'a big one': dict(size='1280x720', seconds=0.4, x264='bframes=3'), 'Main at 1920 x 1080': dict(size='1920x1080', seconds=0.2, x264='bframes=2'),
}

def same(exe, data):
    m = decode(exe, data, mode=1)
    if m is None: return 'the decoder died'
    if not m.ok: return 'refused'
    return differ(m.yuv, frames(data, m.w, m.h, ['-vsync', '0']))

def films(exe):
    with ThreadPoolExecutor(4) as e:
        for k, r in zip(FILMS, e.map(lambda k: same(exe, mp4(**FILMS[k])), FILMS)): check('film: ' + k, r == '', r)
    d = mp4(args=['-pix_fmt', 'gray']); m = decode(exe, d, mode=1)
    f = tempfile.NamedTemporaryFile(suffix='.mp4'); f.write(d); f.flush()
    r = np.frombuffer(ffmpeg(['-i', f.name, '-f', 'rawvideo', '-pix_fmt', 'gray', '-']), 'u1').reshape(-1, 288, 352)
    check('film: without colours', len(r) == len(m.yuv) and all((a[0] == b).all() and (a[1] == 128).all() and (a[2] == 128).all() for a, b in zip(m.yuv, r)))

def settings(seed):
    r = random.Random(seed); c = r.choice
    src = c(['testsrc2', 'mandelbrot=start_scale=0.3:end_scale=0.01:end_pts=60', 'life=ratio=0.4:mold=9:life_color=#C83232:death_color=#3232C8', 'cellauto=rule=110', 'rgbtestsrc'])
    vf = c([None, 'noise=alls=%d:allf=t' % r.randint(3, 60), 'rotate=PI*t/3:c=red', 'fade=in:0:12,noise=alls=8:allf=t', 'scroll=h=0.013:v=0.021,hue=h=90*t', 'crop=iw/2:ih/2:x=5*n:y=3*n,scale=iw*2:ih*2'])
    q = r.random(); cqm = c(['flat', 'jvt'])
    o = ['bframes=%d' % r.randint(0, 6), 'ref=%d' % r.randint(1, 8), 'cabac=%d' % c([0, 1, 1]), '8x8dct=%d' % c([0, 1]), 'direct=%s' % c(['spatial', 'temporal', 'auto', 'none']),
         'weightb=%d' % c([0, 1]), 'weightp=%d' % c([0, 1, 2]), 'partitions=%s' % c(['all', 'none', 'p8x8,b8x8,i4x4']), 'me=%s' % c(['dia', 'hex', 'umh']), 'subme=%d' % r.randint(1, 9),
         'slices=%d' % c([1, 1, 3]), 'keyint=%d' % c([5, 12, 250]), 'open-gop=%d' % c([0, 1]), 'b-pyramid=%s' % c(['none', 'strict', 'normal']), 'constrained-intra=%d' % c([0, 0, 1]),
         'deblock=%d,%d' % (r.randint(-6, 6), r.randint(-6, 6)), 'chroma-qp-offset=%d' % r.randint(-12, 12), 'cqm=' + cqm, 'trellis=%d' % c([0, 1, 2]), 'b-bias=60', 'b-adapt=%d' % c([0, 1]),
         # x264 will not use the finest steps with those weights
         'qp=%d' % c([10, 18, 24, 30, 38, 46] + ([1, 4] if cqm == 'flat' else [])) if q < .7 else 'bitrate=300', 'no-deblock=%d' % c([0, 0, 0, 1])]
    return dict(seconds=0.8, src=src, vf=vf, x264=':'.join(o), size='%dx%d' % (2 * r.randint(12, 170), 2 * r.randint(12, 130)))

def rand(exe, n=200):
    with ThreadPoolExecutor(4) as e: r = list(e.map(lambda s: same(exe, mp4(**settings(s))), range(n)))
    w = [(i, x) for i, x in enumerate(r) if x]
    check('%d films made with settings picked at random' % n, not w, w[:4])

def stream(exe, s):
    f = G.make(s, 2 + s % 5, 2 + s % 3); w, h = f[3]; m = decode(exe, G.mp4(f), mode=1)
    if m is None or not m.ok: return 'died or refused'
    o = [x for x in m.yuv]; r = frames(G.mp4(f), w, h, ['-vsync', '0'])
    if len(o) != len(f[2]): return '%d pictures of %d' % (len(o), len(f[2]))
    # with numbers missing ffmpeg now and then keeps the last two pictures to itself
    if f[4]['gaps'] and len(o) - 2 <= len(r) < len(o): o = o[:len(r)]
    return differ(o, r)

def streams(exe, n=400):
    with ThreadPoolExecutor(4) as e: r = list(e.map(lambda s: stream(exe, s), range(n)))
    w = [(i, x) for i, x in enumerate(r) if x]
    check('%d streams written at random (kept for long, lists and weights by hand, gaps, raw blocks)' % n, not w, w[:4])

def times(data):
    with tempfile.NamedTemporaryFile(suffix='.mp4') as f:
        f.write(data); f.flush()
        o = subprocess.run(['ffprobe', '-v', 'quiet', '-select_streams', 'v', '-show_entries', 'frame=pts_time', '-of', 'json', f.name], stdout=subprocess.PIPE).stdout
    return [float(x['pts_time']) * 1000 for x in json.loads(o)['frames']]

def rest(exe):
    for name, a in (('three from both sides', dict(x264='bframes=3:b-pyramid=normal')), ('30000/1001 a second', dict(rate='30000/1001')), ('groups that lean on the next', dict(x264='open-gop=1:keyint=8:bframes=3'))):
        d = mp4(**a); t = times(d); m = decode(exe, d, mode=0)
        check('times: ' + name, len(t) == len(m.due) and all(abs(x - y) <= 1 for x, y in zip(m.due, t)), (m.due[:6], t[:6]))
    d = mp4(seconds=4, sound=True, x264='keyint=20:bframes=3:open-gop=1'); m = decode(exe, d, mode=3); r = frames(d, m.w, m.h, ['-vsync', '0'])
    check('a film with sound: its size, length and sound', (m.ok, m.w, m.h, m.rate, m.ch) == (2, 352, 288, 44100, 2) and abs(m.ms - 4000) < 60, (m.ok, m.w, m.h, m.rate, m.ch, m.ms))
    check('a film with sound: 100 pictures, the same', differ(m.yuv, r) == '' and len(r) == 100, differ(m.yuv, r))
    f = tempfile.NamedTemporaryFile(suffix='.mp4'); f.write(d); f.flush()
    s = np.frombuffer(ffmpeg(['-i', f.name, '-vn', '-f', 's16le', '-']), '<i2').reshape(-1, 2).astype(int); n = min(len(s), len(m.pcm))
    check('a film with sound: the sound is ffmpeg\'s', abs(len(s) - len(m.pcm)) <= 2048 and abs(s[:n] - m.pcm[:n]).max() <= 2, (len(s), len(m.pcm), abs(s[:n] - m.pcm[:n]).max()))
    w = []
    for ms in (0, 30, 777, 800, 1601, 2500, 3999, 9000):
        q = decode(exe, d, seek=ms, mode=3, most=6)
        if q is None: w.append((ms, 'died')); continue
        if q.t0 < 0:
            if ms < 4000: w.append((ms, 'no picture'))
            continue
        i = round(q.due[0] * 25 / 1000)
        if ms < 4000 and not ms - 41 <= q.due[0] <= ms + 1: w.append((ms, 'landed at', q.due[0]))
        x = differ(q.yuv, r[i:i + len(q.yuv)])
        if x: w.append((ms, x))
        k = q.at0 * 441 // 10; n = min(len(q.pcm), len(s) - k, 20000)
        # the time is a whole number of thousandths: the sound may lie up to 45 frames from where it says
        if n > 4000 and min(abs(q.pcm[3000:4000] - s[k + z + 3000:k + z + 4000]).max() for z in range(0, 46) if k + z + 4000 <= len(s)) > 2: w.append((ms, 'other sound', q.at0))
        if abs(q.at0 - q.due[0]) > 60: w.append((ms, 'sound far from the picture', q.at0, q.due[0]))
    check('going to a place: the picture due then and the ones after it, and the sound of that moment', not w, w)
    q = decode(exe, d, mode=1 | 256); k = [i for i, p in enumerate(r) if any((p[0] == x[0]).all() for x in q.yuv)]
    check('a slow machine: pictures nothing leans on are left out, the others are the same', 25 <= len(q.yuv) < 100 and len(k) == len(q.yuv), (len(q.yuv), len(k)))
    q = decode(exe, d, mode=1 | 512); check('a slower one: the film goes on without the edge filter', q is not None and 25 <= len(q.yuv) < 100)
    q = decode(exe, d, mode=4, ow=176, oh=144, most=20)
    v = np.frombuffer(ffmpeg(['-i', f.name, '-an', '-vf', 'scale=176:144:flags=area,format=rgb24', '-frames:v', '20', '-f', 'rawvideo', '-']), 'u1').reshape(-1, 144, 176, 3).astype(int)
    e = np.mean([abs(a - b).mean() for a, b in zip(q.rgb, v)]); check('the colours on the screen', e < 6, e)
    g = mp4(seconds=0.4, sound=False); q = decode(exe, g, mode=4 | 32, ow=176, oh=144); a = q.rgb[-2][:, :].reshape(72, 2, 88, 2, 3).mean((1, 3)); b = q.rgb[-1][:72, :88]
    check('after the end the last picture is still there, and in another size', abs(a - b).mean() < 12, abs(a - b).mean())
    d = mp4(size='350x282', vf='setsar=4/3'); q = decode(exe, d, mode=0); check('dots that are not square', (q.w, q.h, q.dh) == (350, 282, 282) and abs(q.dw - 467) <= 1, (q.dw, q.dh))
    for name, a in (('two fields', ['-flags', '+ilme+ildct', '-x264-params', 'interlaced=1']), ('4:2:2', ['-pix_fmt', 'yuv422p']), ('4:4:4', ['-pix_fmt', 'yuv444p']), ('MPEG-4 part 2', ['-c:v', 'mpeg4'])):
        try: d = mp4(args=a)
        except RuntimeError: continue
        q = decode(exe, d, mode=0); check('not read, and said so: ' + name, q is not None and not (q.ok and q.count), q and (q.ok, q.count))

def damaged(exe, n=400):
    base = [mp4(seconds=0.6, size='128x96', sound=True, x264=x) for x in ('bframes=2:ref=3', 'cabac=0:bframes=2', 'direct=temporal:bframes=3:slices=2', 'bframes=0:keyint=4')] + [G.mp4(G.make(s, 5, 4)) for s in (3, 14, 21, 54)]
    def one(i):
        r = random.Random(i); d = bytearray(base[i % len(base)])
        k = r.randrange(4)
        if k == 0: d = d[:r.randrange(len(d))]
        for _ in range(0 if k == 0 else r.choice([1, 3, 20, 200])):
            if k == 3:
                # the settings and the tables of the file, which stand at its end or in the first bytes of the pictures
                p = d.find(b'moov'); p = r.randrange(p, len(d)) if r.random() < .8 else r.randrange(min(len(d), 900))
            else: p = r.randrange(len(d))
            d[p] = r.randrange(256) if r.random() < .5 else d[p] ^ (1 << r.randrange(8))
        try: m = decode(exe, bytes(d), seek=r.choice([-1, -1, 0, 300]), mode=2 | (r.randrange(3) << 8), timeout=60)
        except subprocess.TimeoutExpired: return 'never ends'
        return '' if m is not None else 'died'
    with ThreadPoolExecutor(4) as e: r = list(e.map(one, range(n)))
    w = [(i, x) for i, x in enumerate(r) if x]
    check('%d damaged films: none stops the decoder' % n, not w, (len(w), w[:6]))

PARTS = dict(films=films, random=rand, streams=streams, rest=rest, damaged=damaged)
if __name__ == '__main__':
    exe = os.environ.get('FILM_EXE') or build()
    if len(sys.argv) > 1:
        for p in sys.argv[1:]: PARTS[p](exe)
    else:
        ps = [subprocess.Popen([sys.executable, os.path.abspath(__file__), p], env=dict(os.environ, FILM_EXE=exe), stdout=subprocess.PIPE) for p in PARTS]
        for p in ps:
            o = p.communicate()[0].decode(); print(o, end='', flush=True); bad += o.count('FAIL ') + (p.returncode != 0 and 'FAIL ' not in o)
    if bad: print('%d checks failed' % bad)
    sys.exit(1 if bad else 0)
