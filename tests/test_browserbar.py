#!/usr/bin/env python3
"""What stands around a page in the Browser (docs/BROWSER.md, "The window"): the bar with the address, what it offers while one types, bookmarks
with folders, the menu, downloads, the panel at the side, the first page, the settings, and the pictures of the sites. The Browser's own program
runs here as a Linux process (tests/neos_run.py) against made-up sites.
Run: python3 tests/test_browserbar.py  (after tools/build_progs.sh)"""
import io, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path[:0] = ['tests', 'tools']
from urllib.parse import urlparse
from PIL import Image, ImageDraw
from neos_run import Program, Net
from progshot import Shot
fails = 0
def check(ok, what):
    global fails
    fails += not ok; print('PASS' if ok else 'FAIL', what, flush=True)

def icon(c, kind, size=32):
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0)); ImageDraw.Draw(im).ellipse((1, 1, size - 2, size - 2), fill=c + (255,)); b = io.BytesIO()
    im.save(b, kind, **({'sizes': [(16, 16), (32, 32)], 'bitmap_format': 'bmp'} if kind == 'ICO' else {})); return b.getvalue()
RED, VIOLET, GREEN = (200, 60, 40), (120, 60, 180), (26, 154, 80)
SITES = {'harbour.test': ('Harbour Weather', '<link rel="shortcut icon" href="/i.png">'), 'news.test': ('The Morning Paper', ''), 'www.maps.test': ('Maps <b>&amp;</b> coasts', '<link rel=icon href="i.svg">'),
         'shop.test': ('Garden Shop', ''), 'bad.test': ('Broken', '<link rel=icon href=/junk.ico>')}
asked = []
def serve(m, u, h, b):
    q = urlparse(u); asked.append(q.hostname + q.path)
    if q.path == '/i.png': return 200, [('Content-Type', 'image/png')], icon(RED, 'PNG', 64)
    if q.path == '/i.svg': return 200, [('Content-Type', 'image/svg+xml')], b'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="#1a9a50"/></svg>'
    if q.path == '/junk.ico': return 200, [], b'\0\0\1\0\xff\xff' + b'\xff' * 900
    if q.path == '/favicon.ico': return (302, [('Location', '/moved.ico')], b'') if q.hostname[0] == 'n' else (404, [], b'no')
    if q.path == '/moved.ico': return 200, [], icon(VIOLET, 'ICO')
    if q.path == '/file.bin': return 200, [('Content-Type', 'application/octet-stream')], b'x' * 5000
    t = SITES.get(q.hostname, ('A page', '')); return 200, [('Content-Type', 'text/html')], ('<!doctype html><title>%s</title>%s<h1>Hello from %s</h1>' % (t + (q.hostname,))).encode()
def start(w=1300, h=800, dark=False, shelf=None, jar=b''):
    shelf = shelf or {0: b'', 1: b''}; part = lambda b, w, room: (len(b[w:w + room]), b[w:w + room])      # what it reads as it starts, before Net is there
    p = Program('browser', w=w, h=h, desk={'page_sites': lambda w, d, r: part(jar, w[0], r), 'page_shelf': lambda w, d, r: part(shelf.get(w[0], b''), w[1], r)})
    n = Net(p, serve); s = Shot(p, dark); n.jar = jar; n.shelf_.update(shelf); p.calls['page_save'] = lambda w, d, r: 8
    p.tick(6); return p, n, s
def go(p, u, t=14): p.key(108, 4); p.type(u); p.key(13); p.tick(t)
def mark(p, folder=''):
    p.key(100, 4); p.tick(2)
    if folder: p.key(9); p.type(folder)
    p.key(13); p.tick(2)
def ids(p): return {a for a, *_ in p.hits()}
def at(p, i): return next(((x + w // 2, y + h // 2) for a, x, y, w, h in reversed(p.hits()) if a == i), None)
def push(p, i): p.press(*at(p, i)); p.tick(3)          # by the place, so that what lies on top gets it
def has(shot, c, box=None): im = shot.draw(); im = im.crop(box) if box else im; return sum(n for n, k in im.getcolors(1 << 24) if max(abs(a - b) for a, b in zip(k, c)) < 12)

if __name__ == '__main__':
    p, net, s = start()
    w = p.words(); check('Wikipedia' in w and ('Good' in w or 'New tab' in w) and not any(asked), 'a new tab: the search field and some places to begin with, and nothing is fetched for it')
    top = max(y + h for a, x, y, w, h in p.hits() if a == 4); check({2, 3} & ids(p) == set() and {301, 302, 303, 304, 36, 4} <= ids(p), 'back and forward can do nothing yet, the rest can')
    for u, f in (('harbour.test/a', ''), ('news.test/front', 'News'), ('www.maps.test/x', 'News'), ('shop.test/', '')): go(p, u); mark(p, f)
    marks = net.shelf_[0].decode().split('\n')
    check(marks[0] == 'https://harbour.test/a\tHarbour Weather' and marks[1] == 'https://news.test/front\tThe Morning Paper\tNews' and len(marks) == 5, 'Ctrl+D keeps a page, and its folder is a third field of the line (%s)' % marks)
    check(310 in ids(p) and 311 in ids(p) and 312 not in ids(p) and 700 in ids(p) and 701 not in ids(p), 'the bookmarks stand under the address, those of a folder in the folder')
    push(p, 700); check('Maps' in p.words(), 'the folder opens'); n = len(asked); push(p, 360); p.tick(10); check('news.test/front' in asked[n:], 'and a page of it too')
    # the sites' pictures
    icons = [a for a in asked if 'ico' in a or '/i.' in a]
    check(sorted(icons) == ['harbour.test/i.png', 'news.test/favicon.ico', 'news.test/moved.ico', 'shop.test/favicon.ico', 'www.maps.test/i.svg'], 'each site is asked for its picture once: the one the page names, else /favicon.ico, also when that is elsewhere (%s)' % icons)
    row = (0, top, 1300, top + 40); check(has(s, RED, row) > 60, 'a PNG with see-through corners stands in the row of bookmarks')
    push(p, 700); check(has(s, VIOLET) > 60 and has(s, GREEN) > 60, 'and an .ico and a drawing in the open folder'); p.key(27); p.tick(1)
    x, y = at(p, 310); im = s.draw(); k = [im.getpixel((x0, y)) for x0 in range(4, 40)]; check((0, 0, 0) not in k and (255, 255, 255) not in k, 'what is see-through shows the bar')
    go(p, 'bad.test/'); check('Hello from bad.test' in p.words(), 'a broken picture does no harm')
    # the address bar
    p.key(108, 4); p.type('ha'); p.tick(2); w = p.words(); check('rbour.test' in w and 'Harbour Weather' in w and 'Search the web' in w, 'what is typed goes on to the site that begins with it, and the list says what else there is')
    n = len(asked); p.key(13); p.tick(10); check(asked[n:n + 1] == ['harbour.test'], 'Enter opens what stands there (%s)' % asked[n:n + 1])
    p.key(108, 4); p.type('paper'); p.tick(2); p.key(203); p.tick(1); n = len(asked); p.key(13); p.tick(10); check(asked[n:n + 1] == ['news.test/front'], 'a word of a title finds the page: Down and Enter open it (%s)' % asked[n:n + 1])
    p.key(108, 4); p.type('ha'); p.key(8); p.tick(2); check('rbour.test' not in [t for *_, t in p.texts()], 'after Backspace nothing is added'); p.key(27); p.key(27)
    p.key(108, 4); p.type('two words & more'); p.tick(2); n = len(asked); p.key(13); p.tick(10); check(asked[n:n + 1] == ['html.duckduckgo.com/html/'], 'words are looked for on the web')
    p.key(108, 4); p.type('harbour'); p.tick(2); n = len(asked); r = [i for i in range(360, 370) if i in ids(p)][-1]; push(p, r); p.tick(8); check(asked[n:n + 1] == ['html.duckduckgo.com/html/'], 'the last line of the list looks for one word too')
    # menu, zoom, downloads
    go(p, 'shop.test/'); push(p, 36); check(set(range(340, 354)) <= ids(p) and 'Developer tools' in p.words(), 'the menu'); push(p, 348); check('110%' in p.words(), 'its zoom stays open and says how large'); push(p, 347)
    p.press(400, 500); p.tick(1); check(340 not in ids(p) and 'Hello from shop.test' in p.words(), 'a press beside it shuts it')
    push(p, 36); push(p, 346); check(310 not in ids(p), 'the row of bookmarks can be put away'); push(p, 346); check(310 in ids(p), 'and be had again'); p.key(27)
    go(p, 'shop.test/file.bin'); push(p, 8); p.tick(4); p.key(106, 4); p.tick(1); w = p.words(); check(w.count('file.bin') >= 2 and 'in Downloads' in w, 'Ctrl+J shows what was saved'); p.key(27)
    more = []; p.calls['d_win_more'] = lambda w, d, r: more.append(1) or 0; p.key(110, 4); check(more == [1], 'Ctrl+N asks for another window')
    # the panel
    go(p, 'shop.test/'); p.key(104, 4); p.tick(2); check(400 in ids(p) and at(p, 400)[0] > 980, 'Ctrl+H: the history beside the page'); n = len(net.shelf_[1].split(b'\n')); push(p, 450)
    check(len(net.shelf_[1].split(b'\n')) == n - 1, 'a line of it can be taken away'); push(p, 306); check('News' in p.words() and 403 in ids(p), 'and the bookmarks with their folders')
    push(p, 402); k = len([i for i in ids(p) if 400 <= i < 450]); push(p, 402); check(len([i for i in ids(p) if 400 <= i < 450]) == k + 2, 'a folder shuts and opens'); p.key(27); push(p, 303); check(400 not in ids(p), 'and it goes again')
    p.tick(250); jar = net.jar; p.close(); p, net, s = start(600, 500, shelf=dict(net.shelf_)); go(p, 'shop.test/'); p.key(104, 4); p.tick(2); check(400 in ids(p) and at(p, 400)[0] > 280, 'in a narrow window the panel lies over the page'); p.close(); p, net, s = start(shelf=dict(net.shelf_), jar=jar)
    # start page, private
    push(p, 302); w = p.words(); check('Carry on reading' in w and 501 in ids(p) and 520 in ids(p) and has(s, RED) > 500, 'home: the bookmarks as tiles with their pictures, and what was read last')
    n = len(asked); push(p, 501); p.tick(8); check(asked[n:n + 1] == ['harbour.test/a'], 'a tile opens its page'); p.key(100, 4); p.tick(2); push(p, 332); check(b'harbour' not in net.shelf_[0], 'the box behind the star takes a bookmark away')
    h = net.shelf_[1]; push(p, 36); push(p, 342); check('Private tab' in p.words(), 'a private tab says what it does'); go(p, 'harbour.test/secret'); check(net.shelf_[1] == h, 'and leaves nothing in the history')
    push(p, 36); push(p, 353); check('Settings' in p.words() and {540, 541, 542, 543, 544} <= ids(p), 'the settings'); push(p, 543); check(net.shelf_[1] == b'', 'they empty the history')
    push(p, 540); p.tick(250); jar = net.jar; p.close()
    p, net, s = start(jar=jar, shelf={0: b'https://news.test/front\tThe Morning Paper\nhttps://a.test/\n'}); n = len(asked)
    check(310 not in ids(p) and has(s, VIOLET) > 300 and len(asked) == n, 'opened again: no row of bookmarks, as it was left, and the picture of a bookmark without asking its site'); p.close()
    # lists that somebody else wrote into, and a narrow window
    junk = {0: b'\t\t\t\n\nhttps://\nx\thttps://a\t' + b'f' * 300 + b'\n' + b''.join(b'https://s%d.test/\tName %d\tFolder %d\n' % (i, i, i) for i in range(60)) + b'https://cut', 1: b'\n' * 50 + bytes(range(11, 256)) * 20}
    for size in ((1300, 800), (420, 300), (200, 160)):
        p, net, s = start(*size, shelf=junk)
        for k in ((104, 4), (111, 12), (106, 4), (108, 4)): p.key(*k); p.tick(1)
        for c in 'fo': p.key(ord(c)); p.tick(1)
        p.key(27); p.key(27)
        for i in (36, 309, 303, 302): p.click(i, 1, 1); p.tick(1)
        p.send(2, 213, 3 << 8); check(len(p.draw()) > 10, 'lists full of nonsense in a window of %d x %d do no harm' % size); p.close()
    print('%d failed' % fails); sys.exit(fails > 0)
