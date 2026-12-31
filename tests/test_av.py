#!/usr/bin/env python3
"""Sound and films in pages: the Browser's program as NeOS runs it, with this file in the place of the desktop and of the network
(tests/neos_run.py). Seconds, no virtual machine; no sound service, so the clock stands in for the sound card.
tests/data/av/colours.mp4 is two seconds each of red, green and blue with a tone, its table of contents at the end of the file.
  test_av.py [--built]: --built takes build/prog/browser.bin as it is"""
import os, re, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, 'tests')
from neos_run import Program, Net, Died
if '--built' not in sys.argv: subprocess.run(['tools/build_progs.sh' if os.path.exists('build/looktexts.txt') else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
fails, asked, PAGES, how = [], [], {}, {'ranges': True, 'late': 0}
def check(ok, what): print('PASS' if ok else 'FAIL', what); fails.append(what) if not ok else None
FILES = {'/' + f: open('tests/data/av/' + f, 'rb').read() for f in os.listdir('tests/data/av')}
# the same film with half a megabyte of nothing in the middle: it comes in several pieces, and the end is needed first
f = FILES['/colours.mp4']; i = f.index(b'moov') - 4; FILES['/long.mp4'] = f[:i] + (6 << 20).to_bytes(4, 'big') + b'free' + bytes((6 << 20) - 8) + f[i:]
FILES['/bad.mp4'] = f[:3000]; FILES['/noise.mp3'] = bytes((i * 7919 >> 3) & 255 for i in range(5000))
def serve(m, url, h, body):
    path = '/' + url.split('/', 3)[3]; asked.append((path, h.get('range')))
    if path in PAGES: return 200, [('Content-Type', 'text/html')], PAGES[path].encode()
    if path == '/moved.mp3': return 302, [('Location', '/tone.mp3')], b''
    if path not in FILES: return 404, [], b'none'
    d = FILES[path]; r = re.fullmatch(r'bytes=(\d+)-(\d+)', h.get('range', ''))
    if not r or not how['ranges']: return 200, [], d
    a, z = int(r[1]), min(int(r[2]), len(d) - 1); return 206, [('Content-Range', 'bytes %d-%d/%d' % (a, z, len(d)))], d[a:z + 1]
p = Program('browser'); net = Net(p, serve); pix, slots = {}, []
def new(w, d, room): slots.append(1); pix.clear(); return 1
def put(w, d, room):
    for i in range(0, len(d) // 4, 37): pix[w[1] // 4 + i] = d[i * 4 + 2], d[i * 4 + 1], d[i * 4]
    return 1
def gone(w, d, room): slots and slots.pop(); return 1
p.calls.update(d_pix_new=new, d_pix_put=put, d_pix_free=gone)
def go(path, n=30): asked.clear(); p.key(ord('l'), 4); p.type('films.test' + path); p.key(13); p.tick(n)
def colour():
    """what most of the picture is, when the window shows it"""
    if not pix or not any(e[0] == 28 for e in p.draw()): return None
    l = [max(range(3), key=lambda i: v[i]) for v in pix.values() if max(v) > 120]; return 'red green blue'.split()[max(set(l), key=l.count)] if l else 'dark'
WORDS = 'st 1 on kind ms vol mute loop size miss ask'.split() + [str(i) for i in range(11, 29)] + ['pos', 'seek']
def now(k): return p.word('MMS', WORDS.index(k))
def until(f, n=120):
    for i in range(n):
        if f(): return i + 1
        p.tick()
    return 0
def text(): return p.words().split('films.test/')[-1]
VIEW = '<!doctype html><body style="margin:0">'
top = 120
try:
    p.tick(12)
    p.mouse = (80 << 32 | 300) + 1; PAGES['/under'] = VIEW + '<video src=colours.mp4></video><script>1</script>'; go('/under'); check(now('st') == 2, 'the pointer may rest where a film comes'); p.mouse = 0
    # a page without scripts
    PAGES['/film'] = VIEW + '<video controls src=colours.mp4></video><p>after'; go('/film')
    check(now('st') == 2 and now('ms') == 6000 and colour() == 'red' and now('on') == 0, 'the first picture of a film is on the page, and it waits (%s ms)' % now('ms'))
    y = next(y for x, y, t in p.texts() if t == 'after'); top = y - 90 - 16 - 2
    check(100 < y < 260, 'its place on the page is as large as its picture (%d)' % y)
    p.press(80, y - 70); p.tick(4); check(now('on') == 1, 'a press on it plays it')
    a = until(lambda: colour() == 'green'); t1 = now('pos'); b = until(lambda: colour() == 'blue'); t2 = now('pos')
    check(a and b and 1900 < t1 < 2300 and 3900 < t2 < 4300, 'red, green and blue come when they are due (%d, %d ms)' % (t1, t2))
    p.press(80, y - 70); p.tick(2); t = now('pos'); p.tick(10); check(now('on') == 0 and now('pos') == t, 'another press stops it')
    p.press(80, y - 70); check(until(lambda: now('st') == 3), 'and it goes on to its end'); p.press(80, y - 70); p.tick(4); check(now('st') == 2 and colour() == 'red' and now('pos') < 900, 'pressed there it begins anew')
    PAGES['/none'] = VIEW + 'nothing'; n = len(slots); go('/none'); check(now('st') == 0 and n == 1 and not slots, 'on another page it is over, and its picture is given back')
    PAGES['/wide'] = VIEW + '<video controls width=640 height=360 src=colours.mp4></video><p>after'; go('/wide'); y = next(y for x, y, t in p.texts() if t == 'after'); bar = y - 16 - 18
    def at(x, y): p.mouse = (x << 32 | y) + 1
    at(16, bar); p.press(16, bar); p.tick(3); check(now('on') == 1 and '/ 0:06' in p.words(), 'the button on the bar plays')
    n = until(lambda: '/ 0:06' not in p.words(), 40); at(18, bar); p.tick(); check(n and '/ 0:06' in p.words(), 'the bar goes when the pointer rests, and is back when it moves')
    p.press(16, bar); p.tick(2); p.press(16, bar); p.tick(2)
    p.press(130 + (640 - 174) * 5 // 6, bar); p.tick(4); check(colour() == 'blue' and 4900 < now('pos') < 5900, 'a press on the line goes there (%d ms)' % now('pos'))
    p.press(620, bar); p.tick(2); check(now('mute') == 1, 'the loudspeaker makes it silent'); p.mouse = 0
    # a long file: only the pieces that are needed, the end first
    PAGES['/long'] = VIEW + '<video controls src=long.mp4></video>'; go('/long', 60); r = [int(b.split('=')[1].split('-')[0]) for a, b in asked if b]
    check(now('st') == 2 and colour() == 'red' and len(r) < 6 and max(r) > 5 << 20, 'a long film is fetched in pieces, no more than it takes to begin (%s)' % r)
    how['ranges'] = False; go('/long', 60); check(now('st') == 2 and colour() == 'red' and len([a for a in asked if 'long.mp4' in a[0]]) == 1, 'from a server that knows no pieces it comes whole'); how['ranges'] = True
    # where the kernel takes the pictures itself, it gets whole ones
    whole = []
    def rows(at, n, what, step):
        d = p.get(at, n); y, m, w = what & 65535, what >> 16 & 65535, 160
        if step != 2560 or n != (m - 1) * step + w * 4 or m * w * 4 > 65536: return -22
        for i in range(0, m * w, 37): o = i // w * step + i % w * 4; pix[y * w + i] = d[o + 2], d[o + 1], d[o]
        if what >> 32: whole.append(y + m)
        return 0
    p.calls.update(d_pix_fast=lambda w, d, room: 1, pix_rows=rows); go('/film'); p.press(80, 160); p.tick(2); n = len(whole); check(colour() == 'red' and n and until(lambda: colour() == 'blue') and set(whole) == {90} and len(whole) > n + 25, 'where the kernel takes the pictures itself it gets whole ones (%d, %d)' % (n, len(whole))); del p.calls['d_pix_fast'], p.calls['pix_rows']
    # sounds
    for e in ('mp3', 'ogg', 'wav', 'flac'):
        PAGES['/' + e] = VIEW + '<audio controls src=tone.%s></audio>' % e; go('/' + e); p.press(20, 157); p.tick(6); a = now('kind'), now('on'); b = until(lambda: now('st') == 3)
        check(a == (2, 1) and b and abs(now('ms') - 3000) < 60, 'a sound plays to its end: %s (%d ms)' % (e, now('ms')))
    PAGES['/pick'] = VIEW + '<audio controls><source src=x.webm type="audio/webm; codecs=opus"><source src=moved.mp3 type=audio/mpeg></audio>'; go('/pick'); p.press(20, 157); p.tick(8)
    check(now('on') == 1 and [a for a, b in asked[1:]] == ['/moved.mp3', '/tone.mp3'], 'of several the first that is known is taken, and followed to where it is')
    PAGES['/off'] = VIEW + '<audio src=tone.mp3></audio>x'; go('/off'); check(p.texts()[-1][1] < 180, 'a sound without controls takes no place')
    for n in ('bad.mp4', 'noise.mp3', 'missing.mp4'):
        PAGES['/b'] = VIEW + '<video controls src=%s></video>' % n; go('/b'); p.press(80, 180); p.tick(20); check(now('st') == 4 and 'cannot be played' in p.words(), 'a file that is no film says so: ' + n)
    PAGES['/auto'] = VIEW + '<video autoplay muted loop src=colours.mp4></video>'; go('/auto', 20); check(now('on') == 1 and now('mute') == 1, 'a silent film may play by itself')
    check(until(lambda: colour() == 'blue') and until(lambda: colour() == 'red', 60), 'round and round')
    PAGES['/auto'] = VIEW + '<video autoplay src=colours.mp4></video>'; go('/auto', 20); check(now('on') == 0, 'one with sound may not')
    # scripts
    LOG = 'loadstart loadedmetadata canplay play playing pause seeking seeked ended error volumechange'
    PAGES['/js'] = VIEW + '''<video id=v controls src=colours.mp4></video><p id=o>-<script>
      const v = document.getElementById('v'), o = document.getElementById('o'), l = [], say = s => { l.push(s); o.textContent = l.join(' '); };
      for (const k of '%s'.split(' ')) v.addEventListener(k, () => say(k)); v.addEventListener('loadedmetadata', () => say(v.videoWidth + 'x' + v.videoHeight + '/' + v.duration + '/' + v.readyState));
      say([v.canPlayType('video/mp4; codecs="avc1.42E01E, mp4a.40.2"'), v.canPlayType('audio/mpeg'), v.canPlayType('video/webm') || 'no', v.paused].join());
      v.play().catch(e => say(e.name));
      onkeydown = e => { if (e.key === 's') v.currentTime = 5; if (e.key === 'c') { l.length = 0; say(v.currentTime.toFixed(1) + v.paused + v.ended); } if (e.key === 'v') v.volume = .5; if (e.key === 'p') v.play().then(() => say('plays'));
        if (e.key === 'a') { const a = window.a = new Audio('tone.mp3'); a.onended = () => say('a-ended' + a.currentTime + v.paused); a.play().then(() => say('a-plays')); }
        if (e.key === 'x') { v.src = 'bad.mp4'; v.play().catch(e => say(e.name + v.error.code)); } };</script>''' % LOG
    go('/js'); t = p.words(); check('probably,maybe,no,true' in t and 'NotAllowedError' in t and 'loadedmetadata 160x90/6/1 canplay' in t, 'scripts learn what can be played and how large it is; none starts a sound before the person does something')
    p.press(80, 180); p.tick(8); t = p.words(); check('play playing' in t and now('on') == 1, 'a press on the controls reaches the scripts as play and playing')
    p.key(ord('s')); p.tick(3); check('seeking seeked' in p.words() and colour() == 'blue', 'a script goes to a place'); p.key(ord('v')); p.tick(2); check(now('vol') == 51 and 'volumechange' in p.words(), 'and sets how loud it is')
    check(until(lambda: 'pause ended' in p.words()), 'the end is told'); p.key(ord('c')); p.tick(2); check('6.0truetrue' in p.words(), 'and it rests there')
    p.key(ord('p')); p.tick(10); check('play playing plays' in p.words() or 'play plays playing' in p.words(), 'the promise of play() is kept (%s)' % p.words()[-60:])
    p.key(ord('a')); p.tick(6); check('a-plays' in p.words() and 'pause' in p.words(), 'new Audio() plays, and the film stops for it'); check(until(lambda: 'a-ended3true' in p.words()), 'to its end (%s)' % p.words()[-60:])
    p.key(ord('x')); p.tick(20); check('NotSupportedError4' in p.words() and 'error' in p.words(), 'what cannot be played is an error the script sees')
    # damaged files end in silence or an error, never in the end of the browser
    import random
    rnd = random.Random(5); d = bytearray(FILES['/colours.mp4']); PAGES['/hurt'] = VIEW + '<video autoplay muted src=hurt.mp4></video>'; seen = []
    for i in range(30):
        b = bytearray(d)
        for _ in range(rnd.choice((1, 4, 30))): b[rnd.randrange(len(b))] = rnd.randrange(256)
        FILES['/hurt.mp4'] = bytes(b[:rnd.randrange(200, len(b))] if i % 5 == 4 else b); go('/hurt', 40); seen.append(now('st'))
    check(4 in seen and max(seen) <= 4, '30 damaged films do no harm (%s)' % ''.join(map(str, seen)))
except Died as e: check(False, 'the browser goes on running: %s' % e)
if fails and not p.dead: print(p.words()[-400:], [now(k) for k in ('st', 'on', 'pos', 'miss')], asked[-5:])
p.close()
print('\n%d failed' % len(fails) if fails else '\nall passed'); sys.exit(1 if fails else 0)
