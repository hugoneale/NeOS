#!/usr/bin/env python3
"""media/medlib.p: the library of films, shows and music, over the file system of NeOS (apps/vfs.p) compiled for Linux. A tree of files is
put in; what the library makes of it comes out as text."""
import os, struct, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sound_host import ROOT, PL, HEAD, ffmpeg
STUB = '''
const G_TICK 0
const G_DAY 51
const G_HM 35
static GG 1024
fn gget i:i64 -> i64
  g = static GG
  ret g.u64[i]
endfn
fn gset i:i64 v:i64
  g = static GG
  g.u64[i] = v
endfn
fn pst_bump -> i64
  ret 1
endfn
fn pst_drop
endfn
fn uw_eq a:buf n:i64 b:buf m:i64 -> i64
  if n != m
    ret 0
  end
  for i 0 n
    if a[i] != b[i]
      ret 0
    end
  end
  ret 1
endfn
'''
MAIN = '''
static OB 1048576
static ON 64
static NM 2048
fn oc c:i64
  o = static OB
  n = static ON
  o[n.u64[0]] = c
  n.u64[0] = n.u64[0] + 1
endfn
fn on v:i64
  if v >= 10
    on(v / 10)
  end
  oc(48 + v % 10)
  ret
endfn
fn ot at:i64
  b = static NM
  n = ml_copy(at, b, 0, 200)
  for i 0 n
    oc(b[i])
  end
endfn
fn ofile ino:i64
  b = static NM
  n = 0
  if ino != 0
    n = vfs_name(ino, b)
  end
  for i 0 n
    oc(b[i])
  end
endfn
fn onum v:i64
  oc(124)
  on(v)
endfn
fn otext v:i64
  oc(124)
  ot(v)
endfn
fn othing k:i64
  on(ml_i(k, MI_KIND))
  otext(ml_i(k, MI_GROUP))
  onum(ml_i(k, MI_PART))
  onum(ml_i(k, MI_NUM))
  otext(ml_i(k, MI_TITLE))
  otext(ml_who(k))
  otext(ml_i(k, MI_BY))
  onum(ml_i(k, MI_YEAR))
  onum(ml_i(k, MI_MS))
  onum(ml_i(k, MI_FLAGS))
  oc(124)
  ofile(ml_i(k, MI_INO))
  oc(124)
  ofile(ml_picture(k))
  onum(ml_far(k, MW_POS))
  onum(ml_far(k, MW_TIMES))
  onum(ml_far(k, MW_MARKS))
  oc(10)
endfn
fn ogroup g:i64
  on(ml_g(g, MG_KIND))
  otext(ml_g(g, MG_TITLE))
  otext(ml_g(g, MG_BY))
  onum(ml_g(g, MG_COUNT))
  onum(ml_g(g, MG_PARTS))
  onum(ml_g(g, MG_YEAR))
  oc(10)
endfn
; the file at path p, made with its folders
fn getfile p:buf n:i64 kind:i64 -> i64
  d = 1
  a = 1
  loop
    e = a
    while e < n
      if p[e] == 47
        break
      end
      e += 1
    end
    m = e - a
    s = slice p a m
    f = vfs_find(d, s)
    k = VKIND_DIR
    if e == n
      k = kind
    end
    if f == 0
      if kind != 0
        f = vfs_make(d, s, k)
      end
    end
    if f == 0
      ret 0
    end
    if e == n
      ret f
    end
    d = f
    a = e + 1
  end
  ret 0
endfn
fn main -> i64 !os
  d = static VD0
  n = 0
  loop
    s = slice d n 1048576
    r = syscall 0 0 s
    if r <= 0
      break
    end
    n += r
  end
  vset(1, V_KIND, VKIND_DIR)
  vset(1, V_PARENT, 0)
  i = 0
  while i < n
    what = d.u8[i]
    pn = d.u8[i + 1] | (d.u8[i + 2] << 8)
    x = 0
    for j 0 4
      x |= d.u8[i + 3 + j] << (j * 8)
    end
    pa = i + 8
    da = pa + pn
    p = slice d pa pn
    q = slice d da x
    i = da + x
    if what == 70
      f = getfile(p, pn, VKIND_FILE)
      if afs_put(f, q, x) < 0
        trap
      end
    end
    if what == 82
      f = vfs_remove(getfile(p, pn, 0))
    end
    if what == 86
      f = getfile(p, pn, 0)
      e = x
      while q[e - 1] != 47
        e -= 1
      end
      dn = e - 1
      t = slice q 0 dn
      dd = getfile(t, dn, VKIND_DIR)
      nn = x - e
      t = slice q e nn
      if vfs_move(f, dd, t) == 0
        trap
      end
    end
    if what == 83
      ml_start()
    end
    if what == 65
      ml_again()
    end
    if what == 87
      c = 0
      while ml_step() != 0
        c += 1
        if c > 100000
          trap
        end
      end
    end
    if what == 78
      f = getfile(p, pn, 0)
      m = static MLM
      ml_note(m.u32[f] - 1, q.u64[0], q.u64[1])
    end
    if what == 77
      f = getfile(p, pn, 0)
      m = static MLM
      ml_mark(m.u32[f] - 1, q.u64[0], q.u64[1])
    end
    if what == 84
      gset(G_DAY, q.u64[0])
      gset(G_HM, q.u64[1])
    end
    if what == 75
      ml_save()
    end
    if what == 76
      c = ml_get(ML_N)
      for j 0 c
        othing(ml_x(j))
      end
      oc(61)
      oc(10)
    end
    if what == 71
      c = ml_get(ML_GN)
      for j 0 c
        ogroup(j)
      end
      oc(61)
      oc(10)
    end
    if what == 67
      o = static CARRY
      c = ml_carry(q.u64[0], o)
      for j 0 c
        othing(o.u64[j * 2])
      end
      oc(61)
      oc(10)
    end
    if what == 79
      f = getfile(p, pn, 0)
      if f != 0
        z = afs_size(f)
        b = static BUFF
        t = slice b 0 z
        z = afs_read(f, 0, t, z)
        for j 0 z
          oc(b[j])
        end
      end
      oc(61)
      oc(10)
    end
  end
  o = static OB
  m = static ON
  c = m.u64[0]
  s = slice o 0 c
  r = syscall 1 1 s
  ret 0
endfn
static VD0 67108864
static CARRY 128
static BUFF 1048576
'''

def build():
    src, d = HEAD, tempfile.mkdtemp()
    v = open(ROOT + '/apps/vfs.p').read()
    v = v[:v.index('fn vseed_dir')]                      # without the files NeOS brings along
    for n, t in (('s', STUB), ('v', v), ('m', MAIN)): open(d + '/%s.p' % n, 'w').write(t)
    for f in (d + '/s.p', d + '/v.p', ROOT + '/media/medname.p', ROOT + '/media/medtag.p', ROOT + '/media/medlib.p', d + '/m.p'):
        src += subprocess.run([sys.executable, PL + '/bin/p', 'op', f], stdout=subprocess.PIPE, check=True).stdout.decode()
    src = src.replace('static VD 67108864\n', '', 1)
    r = subprocess.run([PL + '/bootstrap/pc-x86_64'], input=src.encode(), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        open('/tmp/lib.p', 'w').write(src); sys.exit('compile (/tmp/lib.p): ' + r.stderr.decode() + r.stdout[:300].decode('latin1'))
    open(d + '/lib', 'wb').write(r.stdout); os.chmod(d + '/lib', 0o755)
    return d + '/lib'

HOME = '/home/neo'
class Lib:
    """the steps are gathered and run as one program; each answer is a list of lines"""
    def __init__(s): s.b = b''; s.many = 0
    def op(s, c, path='', data=b''):
        p = path.encode(); d = data.encode() if isinstance(data, str) else data
        s.b += c.encode() + struct.pack('<HIB', len(p), len(d), 0) + p + d; return s
    def file(s, path, data=b'x' * 100): return s.op('F', HOME + '/' + path, data)
    def two(s, c, path, a, b): return s.op(c, HOME + '/' + path if path else '', struct.pack('<qq', a, b))
    def ask(s, c, *a): s.many += 1; return s.op(c, *a)
    def lists(s): return s.op('W').ask('L').ask('G')
    def go(s, exe):
        r = subprocess.run([exe], input=s.b, stdout=subprocess.PIPE, timeout=60)
        assert r.returncode == 0, 'the program died (%d)' % r.returncode
        t = r.stdout.decode().split('=\n'); assert len(t) == s.many + 1, 'an answer is missing'
        return [x.split('\n')[:-1] for x in t[:-1]]

KEYS = 'kind group part num title who by year ms flags file pic pos times marks'.split()
def things(lines): return [dict(zip(KEYS, l.split('|'))) for l in lines]
bad = 0
def check(what, got, want):
    global bad
    if got == want: print('right ', what)
    else: bad += 1; print('WRONG ', what, '\n   wanted', want, '\n   got   ', got)

def song(d, name, secs=3, pic=None, **tags):
    a = ['-f', 'lavfi', '-i', 'sine=frequency=300:duration=%s' % secs]
    if pic: a += ['-i', pic, '-map', '0:a', '-map', '1:v', '-c:v', 'copy', '-disposition:v', 'attached_pic']
    for k, v in tags.items(): a += ['-metadata', '%s=%s' % (k, v)]
    ffmpeg(a + ['-b:a', '64k', d + '/' + name]); return open(d + '/' + name, 'rb').read()

def main():
    exe = build(); d = tempfile.mkdtemp()
    ffmpeg(['-f', 'lavfi', '-i', 'testsrc=size=64x36:rate=25:duration=100', '-f', 'lavfi', '-i', 'sine=duration=100', '-c:v', 'libx264', '-preset', 'ultrafast', '-c:a', 'aac', '-b:a', '32k', d + '/f.mp4'])
    film = open(d + '/f.mp4', 'rb').read()
    l = Lib().op('F', HOME + '/Documents/notes.txt', b'x')
    # films and shows
    for n in ('The Long Tide (2019).mp4', 'aviator.1080p.mp4', 'Émile.mp4', 'Zebra.mp4', 'IMG_1234.mov', '.hidden.mp4', 'notes.txt', 'The Long Tide (2019).jpg'): l.file('Videos/' + n, film if n == 'Zebra.mp4' else b'x' * 100)
    for s, e, t in ((1, 1, 'Pilot'), (1, 2, 'Salt'), (1, 10, 'Ice'), (2, 1, 'Return')): l.file('Videos/Blue Harbour/Season %d/%02d - %s.mp4' % (s, e, t))
    l.file('Videos/Blue Harbour/poster.jpg').file('Videos/blue.harbour.S02E02.mp4').file('Videos/The Abbey/S01E01.mp4')
    # music: an album with names in its files, one by several people, one that only its folders name, and a loose song
    l.file('Music/a/2.mp3', song(d, 'a2.mp3', title='Second', artist='The Waves', album='Low Water', track='2', date='2020'))
    l.file('Music/a/1.mp3', song(d, 'a1.mp3', title='First', artist='The Waves', album='Low Water', track='1/2', date='2020'))
    l.file('Music/a/cover.jpg').file('Music/b/x.mp3', song(d, 'b1.mp3', title='Hail', artist='Anna', album='Mixed', track='2'))
    l.file('Music/b/y.mp3', song(d, 'b2.mp3', title='Rain', artist='Ben', album='Mixed', track='1'))
    l.file('Music/Ólafur/Winter/01 Snow.wav').file('Music/Ólafur/Winter/02 - Frost.wav').file('Music/Cara - Alone.ogg').file('Music/Recording 2.wav')
    l.two('T', '', 20819, 16 * 60 + 40).op('S').lists()
    r = l.go(exe); t = things(r[0])
    check('films and own videos in order', [(x['title'], x['year'], x['kind']) for x in t if x['kind'] in '13'],
          [('aviator', '0', '1'), ('Émile', '0', '1'), ('The Long Tide', '2019', '1'), ('Zebra', '0', '1'), ('IMG 1234', '0', '3')])
    check('episodes in order', [(x['group'], x['part'], x['num'], x['title']) for x in t if x['kind'] == '2'],
          [('The Abbey', '1', '1', ''), ('Blue Harbour', '1', '1', 'Pilot'), ('Blue Harbour', '1', '2', 'Salt'), ('Blue Harbour', '1', '10', 'Ice'), ('Blue Harbour', '2', '1', 'Return'), ('blue harbour', '2', '2', '')])
    check('songs in order', [(x['who'], x['group'], x['num'], x['title'], x['by']) for x in t if x['kind'] == '4'],
          [('Cara', '', '0', 'Alone', 'Cara'), ('Ólafur', 'Winter', '1', 'Snow', 'Ólafur'), ('Ólafur', 'Winter', '2', 'Frost', 'Ólafur'),
           ('Various artists', 'Mixed', '1', 'Rain', 'Ben'), ('Various artists', 'Mixed', '2', 'Hail', 'Anna'), ('The Waves', 'Low Water', '1', 'First', 'The Waves'), ('The Waves', 'Low Water', '2', 'Second', 'The Waves')])
    check('recordings apart', [x['title'] for x in t if x['kind'] == '5'], ['Recording 2'])
    check('groups', r[1], ['1|aviator||1|1|0', '1|Émile||1|1|0', '1|The Long Tide||1|1|2019', '1|Zebra||1|1|0', '2|The Abbey||1|1|0', '2|Blue Harbour||5|2|0', '3|IMG 1234||1|1|0',
          '4||Cara|1|1|0', '4|Winter|Ólafur|2|1|0', '4|Mixed|Various artists|2|1|0', '4|Low Water|The Waves|2|1|2020', '5|Recording 2||1|1|0'])
    z = [x for x in t if x['title'] == 'Zebra'][0]
    check('a film is looked into', (abs(int(z['ms']) - 100000) < 100, z['flags']), (True, '3'))
    check('pictures beside the files', {x['title'] or x['file']: x['pic'] for x in t if x['pic']},
          {'The Long Tide': 'The Long Tide (2019).jpg', 'Pilot': 'poster.jpg', 'Salt': 'poster.jpg', 'Ice': 'poster.jpg', 'Return': 'poster.jpg', 'First': 'cover.jpg', 'Second': 'cover.jpg'})
    # how far: noted, kept in the file, read again, found after a move
    V = 'Videos/'; BH = V + 'Blue Harbour/Season 1/'
    l.two('N', V + 'Zebra.mp4', 31000, 100000).two('N', V + 'aviator.1080p.mp4', 3000, 100000)
    l.two('T', '', 20819, 1010).two('N', BH + '01 - Pilot.mp4', 50000, 100000).two('N', BH + '01 - Pilot.mp4', 99000, 100000).two('N', BH + '01 - Pilot.mp4', 99500, 100000)
    l.two('T', '', 20818, 900).two('N', 'Music/b/y.mp3', 172000, 180000).two('M', 'Music/b/y.mp3', 1, 1).two('M', V + 'The Long Tide (2019).mp4', 2, 1)
    l.ask('C', '', struct.pack('<q', 1)).ask('C', '', struct.pack('<q', 2)).op('K').ask('O', HOME + '/Documents/Media/watched.txt')
    l.op('V', HOME + '/Videos/Zebra.mp4', HOME + '/Videos/Animals/Zebra.mp4').op('R', HOME + '/Videos/aviator.1080p.mp4')
    l.op('A').lists().ask('C', '', struct.pack('<q', 1)).op('K').op('S').lists().ask('C', '', struct.pack('<q', 1))
    r = l.go(exe)[2:]
    go = lambda x: [(y['title'], y['pos'], y['times']) for y in things(x)]
    check('carry on watching: the next episode, then the film begun', go(r[0]), [('Salt', '0', '0'), ('Zebra', '31000', '0')])
    check('carry on listening', go(r[1]), [('Hail', '0', '0')])
    check('the file', r[2][1:], ['31|100|0|2027-01-01 16:40|0|/home/neo/Videos/Zebra.mp4', '0|100|1|2027-01-01 16:50|0|/home/neo/Videos/Blue Harbour/Season 1/01 - Pilot.mp4',
          '0|180|1|2026-12-31 15:00|1|/home/neo/Music/b/y.mp3', '0|0|0|1970-01-01 00:00|2|/home/neo/Videos/The Long Tide (2019).mp4'])
    for when, i in (('after looking again', 3), ('after a fresh start', 6)):
        t = things(r[i]); x = {y['title']: y for y in t}
        check(when + ': what is gone is gone', 'aviator' in x, False)
        check(when + ': the moved film keeps its place', (x['Zebra']['pos'], len([y for y in t if y['title'] == 'Zebra'])), ('31000', 1))
        check(when + ': marks', (x['Rain']['marks'], x['The Long Tide']['marks'], x['Rain']['times']), ('1', '2', '1'))
        check(when + ': carry on', go(r[i + 2]), [('Salt', '0', '0'), ('Zebra', '31000', '0')])
    # folders the user chose
    l = Lib().op('F', HOME + '/Documents/Media/folders.txt', HOME + '/Films\n/nothing\n' + HOME + '/Films/Old').file('Films/One.mp4').file('Films/Old/Two.mp4').file('Videos/No.mp4').op('S').lists()
    check('the chosen folders, each file once', [x['title'] for x in things(l.go(exe)[0])], ['One', 'Two'])
    # many
    l = Lib()
    for i in range(3000): l.file('Music/%s/%s/%02d x.mp3' % ('artist%02d' % (i // 100), 'album%d' % (i // 10 % 10), i % 10 + 1), b'x' * 40)
    import time; a = time.time(); t = things(l.op('S').lists().go(exe)[0])
    check('3000 songs', (len(t), t == sorted(t, key=lambda x: (x['who'], x['group'], int(x['num'])))), (3000, True)); print('       in %.1f s' % (time.time() - a))
    sys.exit(1 if bad else 0)

if __name__ == '__main__': main()
