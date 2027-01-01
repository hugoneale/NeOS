#!/usr/bin/env python3
"""media/medtag.p: names, length and cover of songs and films, against files ffmpeg writes, and files that are damaged."""
import os, random, struct, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import ROOT, PL, HEAD, ffmpeg
MAIN = '''
fn mt_pull off:i64 n:i64 -> i64
  d = static VD
  o = static MTIN
  t = static TOUT
  n = imin(n, t.u64[15] - off)
  if n > 4032
    trap
  end
  for i 0 n
    o[i] = d[off + i]
  end
  ret n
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
  t = static TOUT
  t.u64[15] = n
  k = mt_read(n)
  m = static MTS
  o = slice m 0 256
  r = syscall 1 1 o
  o = static MTT
  r = syscall 1 1 o
  t.u64[0] = mt_chapters()
  o = slice t 0 8
  r = syscall 1 1 o
  o = static MTC
  r = syscall 1 1 o
  ret 0
endfn
'''
KEYS = ('kind', 'track', 'disc', 'year', 'ms', 'art', 'artn', 'w', 'h', 'snd', 'subs')

def build():
    src, d = HEAD, tempfile.mkdtemp()
    open(d + '/m.p', 'w').write(MAIN)
    for f in (ROOT + '/media/medtag.p', d + '/m.p'):
        src += subprocess.run([sys.executable, PL + '/bin/p', 'op', f], stdout=subprocess.PIPE, check=True).stdout.decode()
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=src.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: sys.exit('compile: ' + r.stderr.decode() + r.stdout[:300].decode('latin1'))
    open(d + '/tags', 'wb').write(r.stdout); os.chmod(d + '/tags', 0o755)
    return d + '/tags'

def read(exe, data):
    r = subprocess.run([exe], input=data, stdout=subprocess.PIPE, timeout=20)
    if r.returncode or len(r.stdout) != 768 + 8 + 2048: return None
    o = dict(zip(KEYS, struct.unpack('<32q', r.stdout[:256]))); o['pulls'] = struct.unpack('<32q', r.stdout[:256])[24]
    o['text'] = [r.stdout[256 + i * 128:384 + i * 128].split(b'\0')[0].decode('utf-8') for i in range(4)]
    c = r.stdout[776:]; o['chapters'] = [(struct.unpack_from('<Q', c, i * 64)[0], c[i * 64 + 8:i * 64 + 64].split(b'\0')[0].decode('utf-8')) for i in range(r.stdout[768])]
    return o

def main():
    exe = build(); d = tempfile.mkdtemp(); bad = 0; files = {}
    ffmpeg(['-f', 'lavfi', '-i', 'testsrc=size=64x64:rate=1', '-frames:v', '1', d + '/c.jpg'])
    cover = open(d + '/c.jpg', 'rb').read()
    tone = ['-f', 'lavfi', '-i', 'sine=frequency=440:duration=7.5']
    tags = ['Łódź – São', 'Björk & Ωmega', 'Blue Harbour', 'Many Hands']
    meta = []
    for k, v in zip(('title', 'artist', 'album', 'album_artist'), tags): meta += ['-metadata', '%s=%s' % (k, v)]
    meta += ['-metadata', 'track=3/12', '-metadata', 'disc=2', '-metadata', 'date=2019-05-01']
    pic = ['-i', d + '/c.jpg', '-map', '0:a', '-map', '1:v', '-c:v', 'copy', '-disposition:v', 'attached_pic']
    def make(name, args, pre=tone):
        ffmpeg(pre + args + [d + '/' + name]); files[name] = open(d + '/' + name, 'rb').read()
    def check(name, kind, text=tags, track=3, disc=2, year=2019, art=True, near=60, ms=7500, data=None, **more):
        nonlocal bad
        data = data or files[name]; files[name] = data; g = read(exe, data); why = []
        if g is None: why = ['died']
        else:
            for k, v in dict(kind=kind, track=track, disc=disc, year=year, **more).items():
                if g[k] != v: why.append('%s %s, wanted %s' % (k, g[k], v))
            if g['text'] != text: why.append('texts %s' % g['text'])
            if abs(g['ms'] - ms) > near: why.append('%d ms, wanted %d' % (g['ms'], ms))
            if art and data[g['art']:g['art'] + g['artn']] != cover: why.append('the cover is not where it says (%d, %d)' % (g['art'], g['artn']))
            if not art and g['artn']: why.append('a cover where there is none')
        print('%-12s %s' % (name, '; '.join(why) if why else 'right, %d reads of %d KB' % (g['pulls'], len(data) >> 10))); bad += bool(why)
    make('v23.mp3', pic + ['-id3v2_version', '3'] + meta); check('v23.mp3', 1)
    make('v24.mp3', pic + ['-id3v2_version', '4'] + meta); check('v24.mp3', 1)
    make('cbr.mp3', ['-b:a', '128k', '-write_xing', '0', '-id3v2_version', '3'] + meta); check('cbr.mp3', 1, art=False)
    make('slow.mp3', ['-ar', '22050', '-ac', '1', '-b:a', '64k', '-id3v2_version', '3'] + meta); check('slow.mp3', 1, art=False, near=90)
    make('none.mp3', ['-map_metadata', '-1', '-fflags', '+bitexact', '-id3v2_version', '0']); check('none.mp3', 1, text=[''] * 4, track=0, disc=0, year=0, art=False)
    # version 1 and version 2.2 by hand
    old = b'TAG' + b'Old tag'.ljust(30, b'\0') + b'Nobody'.ljust(30) + bytes(30) + b'1999' + bytes(28) + b'\0\7\1'
    check('v1.mp3', 1, text=['Old tag', 'Nobody', '', ''], track=7, disc=0, year=1999, art=False, data=files['none.mp3'] + old)
    def f22(i, b): return i + len(b).to_bytes(3, 'big') + b
    body = f22(b'TT2', b'\0Old song') + f22(b'TP1', b'\1' + 'Björk'.encode('utf-16')) + f22(b'TRK', b'\0009') + f22(b'PIC', b'\0JPG\3\0' + cover)
    n = len(body); tag = b'ID3\2\0\0' + bytes([n >> 21 & 127, n >> 14 & 127, n >> 7 & 127, n & 127]) + body
    check('v22.mp3', 1, text=['Old song', 'Björk', '', ''], track=9, disc=0, year=0, data=tag + files['none.mp3'])
    make('a.flac', pic + meta); check('a.flac', 2)
    make('b.flac', meta); check('b.flac', 2, art=False)
    make('a.ogg', ['-c:a', 'vorbis', '-strict', '-2', '-ac', '2'] + meta); check('a.ogg', 3, art=False)
    make('a.opus', ['-c:a', 'opus', '-strict', '-2', '-ac', '2', '-ar', '48000'] + meta); check('a.opus', 3, art=False)
    make('a.wav', ['-metadata', 'title=Łódź', '-metadata', 'artist=Björk', '-metadata', 'album=Blue', '-metadata', 'date=2019'])
    check('a.wav', 4, text=['Łódź', 'Björk', 'Blue', ''], track=0, disc=0, art=False)
    make('a.m4a', pic + ['-c:a', 'aac'] + meta); check('a.m4a', 5, w=0, snd=1)
    open(d + '/s.srt', 'w').write('1\n00:00:00,500 --> 00:00:02,000\nHello\n')
    film = ['-f', 'lavfi', '-i', 'testsrc=size=640x360:rate=25:duration=7.5'] + tone
    make('film.mp4', ['-i', d + '/s.srt', '-map', '0:v', '-map', '1:a', '-map', '2:s', '-c:v', 'libx264', '-c:a', 'aac', '-c:s', 'mov_text', '-metadata', 'title=The Tide', '-metadata', 'date=2019'], film)
    check('film.mp4', 5, text=['The Tide', '', '', ''], track=0, disc=0, art=False, w=640, h=360, snd=1, subs=1)
    open(d + '/ch.txt', 'w').write(';FFMETADATA1\n' + ''.join('[CHAPTER]\nTIMEBASE=1/1000\nSTART=%d\nEND=%d\ntitle=%s\n' % (i * 2500, i * 2500 + 2500, t) for i, t in enumerate(('The café', 'Out at sea ' * 9, 'Home'))))
    make('chap.mp4', ['-i', d + '/ch.txt', '-map_metadata', '2', '-map', '0:v', '-map', '1:a', '-c:v', 'libx264', '-c:a', 'aac'], film)
    g = read(exe, files['chap.mp4'])['chapters']; ok = g == [(0, 'The café'), (2500, ('Out at sea ' * 9)[:55].rstrip()), (5000, 'Home')]; bad += not ok; print('chapters     %s' % ('right' if ok else g))
    make('front.mp4', ['-c:v', 'libx264', '-an', '-movflags', '+faststart'], film[:4]); check('front.mp4', 5, text=[''] * 4, track=0, disc=0, year=0, art=False, w=640, h=360, snd=0)
    make('film.mov', ['-c:v', 'libx264', '-c:a', 'aac'], film); check('film.mov', 5, text=[''] * 4, track=0, disc=0, year=0, art=False, w=640, h=360, snd=1)
    make('film.mpg', ['-c:v', 'mpeg1video', '-c:a', 'mp2'], film)
    check('film.mpg', 6, text=[''] * 4, track=0, disc=0, year=0, art=False, ms=0)
    for name, data in (('text', b'just a text, ' * 200), ('empty', b''), ('zeros', bytes(5000)), ('ones', b'\xff' * 5000)):
        g = read(exe, data); ok = g is not None and g['kind'] == 0; bad += not ok; print('%-12s %s' % (name, 'refused' if ok else 'not refused: %s' % g))
    rng = random.Random(3); died = 0
    for i in range(600):
        b = bytearray(files[rng.choice(sorted(files))])
        for _ in range(rng.choice((1, 4, 30))):
            p = rng.randrange(min(len(b), 6000)); b[p:p + rng.choice((1, 1, 4))] = bytes(rng.choice((0, 255, rng.randrange(256))) for _ in range(rng.choice((1, 4))))
        if i % 5 == 0: b = b[:rng.randrange(len(b))]
        try: g = read(exe, bytes(b))
        except subprocess.TimeoutExpired: g = None
        except UnicodeDecodeError: g = None
        died += g is None
    print('600 damaged files: %d without an answer' % died); bad += died
    sys.exit(1 if bad else 0)

if __name__ == '__main__': main()
