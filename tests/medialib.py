"""A small library of films, shows and music for the tests of NeoMedia: made by ffmpeg and Pillow, all names invented.
  files()        [(path in NeOS, bytes)]
  script(files)  the lines that put them into the simulator (sim/sim_linux.p: d and a)
The films have a picture every thirty seconds (the first one every four), so an hour and a half takes few bytes."""
import io, math, os, random, subprocess, tempfile
from PIL import Image, ImageDraw, ImageFilter

HOME = '/home/neo/'
FILMS = [('The Glass Harbour', 2021, 102, 1), ('Night Ferry', 2018, 96, 0), ('A Map of Rivers', 2023, 118, 1), ('Copper Sky', 2009, 88, 0),
         ('Seven Winters', 2015, 131, 0), ('The Last Lamplighter', 1998, 109, 0), ('Orchard Road', 2020, 84, 0)]
SHOW = ('Harbour Lights', [(1, 1, 'The Keeper'), (1, 2, 'Fog'), (1, 3, 'The Blue Boat'), (2, 1, 'Return'), (2, 2, 'Low Tide'), (2, 3, 'A Letter'), (2, 4, 'The Lamplighter')])
SHOW2 = ('Kitchen Atlas', [(1, 1, 'Bread'), (1, 2, 'Salt')])
ALBUMS = [('Mira Lund', 'Slow Water', 2022, ['First Light', 'Slow Water', 'Paper Birds', 'Under the Bridge', 'The Long Way Home', 'Silver']),
          ('The Harbour Quartet', 'Glass Songs', 2019, ['Overture', 'Glass', 'Blue Hour', 'Coda']),
          ('Juno Park', 'City at Night', 2024, ['Neon', 'Last Train', 'Rooftops', 'Four in the Morning', 'Taxi']),
          ('Otto Vale', 'Field Notes', 2016, ['Barley', 'Crows', 'Weather'])]
PALETTE = [((20, 40, 80), (240, 140, 90)), ((60, 20, 60), (250, 190, 120)), ((10, 70, 80), (190, 230, 200)), ((90, 30, 20), (250, 200, 90)),
           ((30, 30, 40), (150, 190, 230)), ((70, 50, 20), (250, 220, 160)), ((20, 60, 40), (220, 220, 120)), ((80, 20, 40), (250, 150, 170))]

def picture(seed, w, h):
    r = random.Random(seed)
    a, b = PALETTE[seed % len(PALETTE)]
    im = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], tuple(int(p + (q - p) * t ** 1.6) for p, q in zip(a, b)))
    q = min(w, h)
    x, y, s = w * r.uniform(.3, .7), h * r.uniform(.2, .4), q * r.uniform(.12, .22)
    d.ellipse([x - s, y - s, x + s, y + s], fill=tuple(min(c + 30, 255) for c in b))
    for k in range(4):
        y0 = h * (.55 + .11 * k); f, p = r.uniform(1, 3), r.uniform(0, 6)
        c = tuple(int(u * (1 - k * .22)) for u in a)
        d.polygon([(0, h)] + [(i, y0 - q * .07 * math.sin(i / w * 6.28 * f + p)) for i in range(0, w + 8, 8)] + [(w, h)], fill=c)
    im = im.filter(ImageFilter.GaussianBlur(.6))
    o = io.BytesIO(); im.save(o, 'JPEG', quality=72); return o.getvalue()

def _run(args): subprocess.run(['ffmpeg', '-y', '-loglevel', 'error'] + args, check=True)

SIZE = (320, 180)         # of a film's picture

def film(d, seed, minutes, chapters=0, secs=10):
    """a slow walk along one of the invented landscapes, with a picture every so many seconds"""
    p = os.path.join(d, 'f.mp4'); w, h = SIZE
    st = os.path.join(d, 'still.jpg'); open(st, 'wb').write(picture(seed, w * 3 // 2, h))
    a = ['-loop', '1', '-framerate', '1/%d' % secs, '-i', st]
    extra = []
    if chapters:
        m = os.path.join(d, 'c.txt'); n = [('The quay', 0), ('Night watch', .18), ('What the map said', .41), ('Storm', .66), ('Morning', .9)]
        ms = minutes * 60000
        open(m, 'w').write(';FFMETADATA1\n' + ''.join('[CHAPTER]\nTIMEBASE=1/1000\nSTART=%d\nEND=%d\ntitle=%s\n' % (ms * s, ms * (n[i + 1][1] if i + 1 < len(n) else 1), t) for i, (t, s) in enumerate(n)))
        extra = ['-i', m, '-map', '0:v', '-map_metadata', '1']
    _run(a + extra + ['-t', str(minutes * 60), '-vf', "crop=%d:%d:'(iw-ow)*abs(sin(n/25))':0" % (w, h), '-c:v', 'libx264', '-profile:v', 'baseline', '-pix_fmt', 'yuv420p', '-crf', '34', '-g', '30', '-movflags', '+faststart', p])
    return open(p, 'rb').read()

def song(d, secs, tags, cover):
    p = os.path.join(d, 's.flac'); c = os.path.join(d, 'c.jpg'); open(c, 'wb').write(cover)
    t = sum((['-metadata', '%s=%s' % kv] for kv in tags.items()), [])
    _run(['-f', 'lavfi', '-i', 'anullsrc=r=22050:cl=mono', '-i', c, '-t', str(secs), '-map', '0:a', '-map', '1:v', '-c:v', 'copy', '-disposition:v', 'attached_pic', '-frame_size', '8192'] + t + [p])
    return open(p, 'rb').read()

def files(few=False):
    o = []
    with tempfile.TemporaryDirectory() as d:
        for i, (t, y, m, c) in enumerate(FILMS[:3] if few else FILMS):
            n = '%s (%d)' % (t, y)
            o.append((HOME + 'Videos/%s.mp4' % n, film(d, i, m, c, 4 if i == 0 else 30)))
            if i != 3: o.append((HOME + 'Videos/%s.jpg' % n, picture(i, 300, 450)))
            if i == 0: o.append((HOME + 'Videos/%s.srt' % n, b''.join(b'%d\n00:%02d:%02d,000 --> 00:%02d:%02d,000\nSomebody is out on the water,\nand the lamp is not lit.\n\n' % (k + 1, k // 6, k % 6 * 10, k // 6, k % 6 * 10 + 8) for k in range(360))))
        for name, eps in ([SHOW] if few else [SHOW, SHOW2]):
            for s, e, t in eps: o.append((HOME + 'Videos/%s/S%02dE%02d %s.mp4' % (name, s, e, t), film(d, s * 3 + e, 24, 0, 30)))
            if name == SHOW[0]: o.append((HOME + 'Videos/%s/poster.jpg' % name, picture(11, 300, 450)))
        for a, (by, al, y, songs) in enumerate(ALBUMS[:2] if few else ALBUMS):
            cov = picture(20 + a, 300, 300)
            for k, t in enumerate(songs):
                o.append((HOME + 'Music/%s/%02d %s.flac' % (al, k + 1, t), song(d, 150 + (k * 37 + a * 23) % 120, dict(title=t, artist=by, album=al, date=y, track=k + 1), cov if k == 0 or a != 1 else cov)))
    return o

def script(fs):
    o = []
    for p, data in fs:
        o += ['d %d' % b for b in p.encode()] + ['d 0']
        o += ['a %d %d' % (int.from_bytes(data[i:i + 7], 'little'), len(data[i:i + 7])) for i in range(0, len(data), 7)]
    return o
