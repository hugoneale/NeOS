#!/usr/bin/env python3
"""The browser's window with pages that have scripts: the program as NeOS runs it (build/prog/browser.bin), with this file in the place of the
desktop and of the network (tests/neos_run.py). Seconds, no virtual machine. Part 5 of test_browser.py does the same in NeOS, over HTTPS.
  test_page.py [--built]: --built takes build/prog/browser.bin as it is"""
import gzip, json, os, subprocess, sys, time
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, 'tests')
from neos_run import Program, Net, Died
from web_app import *
if '--built' not in sys.argv: subprocess.run(['tools/build_progs.sh' if os.path.exists('build/looktexts.txt') else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SITE, FAR = 'https://shop.test', 'https://far.test'
fails = []
def check(ok, what):
    print('PASS' if ok else 'FAIL', what); fails.append(what) if not ok else None
asked, SHEETS = [], {}
packed, said, far, two = [], {}, [], '<html><body style="margin:0"><h1>Another page</h1></body></html>'
HTML = lambda s, *h: (200, [('Content-Type', 'text/html')] + list(h), s.encode())
PAGES = {'/two.html': two}
def png(w, h):
    import zlib, struct
    c = lambda k, d: struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d))
    return b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>2I5B', w, h, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress((b'\0' + bytes((150, 220, 0)) * w) * h)) + c(b'IEND', b'')
def serve(m, url, h, body):
    """the site; what is long is packed for the way when the browser says it can unpack that"""
    st, hs, b = site(m, url, h, body)
    if 'gzip' in h.get('accept-encoding', '') and len(b) > 60: packed.append(url); return st, hs + [('Content-Encoding', 'gzip')], gzip.compress(b)
    return st, hs, b
def site(m, url, h, body):
    path = url.split('/', 3)[3]; path = '/' + path
    if url.startswith(FAR):
        far.append((m, h, body))
        if m == 'OPTIONS': return 204, [('Access-Control-Allow-Origin', SITE), ('Access-Control-Allow-Methods', 'PUT'), ('Access-Control-Allow-Headers', 'x-key')], b''
        return 200, [('Access-Control-Allow-Origin', '*')] if path == '/open' else [], b'open to you'
    asked.append(path)
    if path.startswith('/sent/'): return 302, [('X-Location', '/no'), ('Location', path[5:])], b''
    if path in SHEETS: return 200, [('Content-Type', 'text/css')], SHEETS[path].encode()
    if path == '/two.png': return 200, [('Content-Type', 'image/png')], png(200, 100)
    if path == '/said': v = json.loads(body); said[v['k']] = v.get('v'); said[v['k'] + ' lines'] = h; return 200, [('Content-Type', 'application/json')], b'{}'
    if path == '/app.html': return HTML(APP, ('Set-Cookie', 'sid=s-1; Path=/; HttpOnly'), ('Set-Cookie', 'open=1; Path=/'))
    if path == '/look/app.css': return 200, [('Content-Type', 'text/css')], APPCSS.encode()
    if path == '/app.js': return 200, [('Content-Type', 'text/javascript')], APPJS.replace('https://@FAR@', FAR).encode()
    if path == '/p/lime.webp': return 200, [('Content-Type', 'image/png')], png(240, 200)
    if path.endswith('.bin'): return 200, [('Content-Type', 'application/octet-stream')], PAGES[path].encode()
    if path in PAGES: return HTML(PAGES[path])
    return 404, [], b''
p = Program('browser'); net = Net(p, serve)
def go(path, n=60):
    p.key(ord('l'), 4); p.type(SITE[8:] + path); p.key(13); p.tick(n)
def rgb(c): return c[0] << 16 | c[1] << 8 | c[2]
def place(c):
    """the largest box of a colour in the window"""
    return max([(w * h, x, y, w, h) for x, y, w, h in p.boxes(rgb(c))] or [(0, 0, 0, 0, 0)])[1:]

try:
    p.tick(12); go('/app.html'); v = said.get('start') or {}
    check(v.get('early') == '120px' and v.get('w', 0) > 500 and v.get('at') == '/app.html', 'the scripts of a page run, after its style sheet: they read what the page looks like (%s)' % v)
    check(v.get('cookie') == 'open=1' and v.get('was') is None, 'they see the site\'s cookies but the one it keeps from them')
    check(v.get('day') == time.strftime('%Y-%m-%d', time.gmtime((p.day - 1) * 86400)) and v.get('same') is False and len(set(v.get('rnd') or [])) > 3, 'they know the day, and chance is chance')
    h = said.get('start lines', {})
    check(h.get('content-type') == 'application/json' and h.get('x-app') == 'neos' and h.get('origin') == SITE and 'sid=s-1' in h.get('cookie', ''), 'what a script sends has its own lines, where it comes from, and the site\'s cookies (%s)' % h)
    check(said.get('time') == 3, 'a timer comes round')
    x, y, w, h = place(AMBER); p.press(x + 200, y + 100); p.tick(4); v = said.get('click') or {}
    check(v.get('on') == 'on' and v.get('x') == 200 and v.get('y') == 100, 'a click reaches the script, with its place (%s)' % v)
    check(place(VIOLET)[2] > 500 and not place(AMBER)[2], 'and what the script changes is on the screen')
    x, y, w, h = place(TEAL); p.press(x + 60, y + 34); p.tick(2); p.type('neos web'); p.tick(2)
    check('NEOS WEB' in p.words(), 'each key in a field reaches the script')
    p.key(13); p.tick(4); v = said.get('submit') or {}
    check(v.get('v') == 'neos web' and v.get('out') == 'NEOS WEB', 'and Enter sends the form to it (%s)' % v)
    check('Is this right?' in p.words() and 'asked' not in said, 'confirm() asks the person and waits for the answer')
    p.key(13); p.tick(40); v = said.get('asked') or {}
    check(v.get('c') is True and v.get('no') == 'TypeError', 'what another site answers stays closed to the page unless that site opens it (%s)' % v)
    f = far[-2:]
    check(v.get('yes') == 'open to you' and [a[0] for a in f] == ['OPTIONS', 'PUT'] and f[1][2] == bytes([0, 13, 10, 255]) and f[1][1].get('x-key') == 'a b' and not f[1][1].get('cookie'), 'a site that opens it is asked first, then gets what the script sends, byte for byte and without cookies (%s)' % far)
    check(said.get('picture') == [240, 200], 'a picture that a script puts on the page is fetched and has its size')
    p.key(200, 2); p.tick(40)
    check(said.get('back') == '/app.html', 'Alt+Left goes back inside the page, among the addresses it gave itself')
    check('Another page' in p.words(), 'and a script can go to another page')
    said.clear(); go('/app.html'); check((said.get('start') or {}).get('was') == '1', 'what the page kept (localStorage) is there the next time')
    # what sites left with an end in time, and what they store, is put away and there when the Browser is opened again; private tabs leave nothing
    PAGES['/keep.html'] = "<p>keep</p><script>localStorage.n = 'store-' + ((+localStorage.n?.slice(6) || 0) + 1); document.cookie = 'long=1; max-age=9000'; document.cookie = 'short=1'; fetch('/said', { method: 'POST', body: JSON.stringify({ k: 'keep', v: localStorage.n }) })</script>"
    said.clear(); go('/keep.html'); p.tick(250); jar = net.jar
    check(b'long=1' in jar and b'store-1' in jar and b'short=1' not in jar and b's-1' not in jar, 'cookies with an end and what a site stores are put away, cookies without one are not (%d bytes)' % len(jar))
    p.key(ord('n'), 12); p.tick(4); go('/keep.html'); PAGES['/hide.html'] = "<script>document.cookie = 'hidden=1; max-age=9000'; localStorage.x = 'hidden-2'</script>"; go('/hide.html'); p.tick(250)
    check(b'hidden' not in net.jar and b'store-2' not in net.jar, 'a private tab leaves nothing there'); p.close()
    def again(jar):
        q = Program('browser', desk={'page_sites': lambda w, d, room: (len(jar[w[0]:w[0] + room]), jar[w[0]:w[0] + room])}); n = Net(q, serve); n.jar = jar; q.tick(4); return q, n
    def link(t):
        x, y = next((x, y) for x, y, s in p.texts() if s.startswith(t)); p.press(x + 4, y + 4); p.tick(4)
    p, net = again(jar); said.clear(); go('/keep.html')
    check(said.get('keep') == 'store-2' and said.get('keep lines', {}).get('cookie') == 'long=1; short=1', 'opened again, the Browser still has them (%s)' % said)
    p.key(ord('h'), 4); p.tick(4); check('Sites that know you' in p.words() and 'shop.test' in p.words(), 'the page with the history lists the site')
    link('Forget all'); p.tick(60); check(b'long=1' not in net.jar and b'store' not in net.jar, 'and lets go of all of them')
    link('Forget them each'); go('/keep.html'); p.tick(250); check(len(net.jar) == 24, 'or keeps nothing from then on')
    for bad in (jar[:len(jar) // 2], jar[:16] + b'\xff' * 400, jar[:40] + b'\xff' * 8 + jar[48:], b'x' * 5000):
        p.close(); p, net = again(bad); go('/two.html'); check('Another page' in p.words(), 'a damaged file of these does no harm')
    check(any('app.html' in u for u in packed) and any('app.css' in u for u in packed) and any('app.js' in u for u in packed) and any('lime' in u for u in packed), 'pages, styles, scripts and pictures came packed for the way (%s)' % sorted({u.rsplit('/', 1)[-1] for u in packed}))
    n = len(packed); PAGES['/tool.bin'] = 'x' * 900; go('/tool.bin'); check('tool.bin' in p.words() and '900' in p.words(), 'a file to save is asked for again, not packed')
    # what page styles do beyond boxes and letters: the pointer, the keys, bars that stay, edges, sheets that name other sheets, pictures in a box
    for s, t in (('fx.css', '@charset "utf-8"; /* one */ @import url("sub/b.css") screen;\n@import "paper.css" print; .k { background: #010203 }'), ('sub/b.css', "@import 'c.css'; .k { background: #aa0000; height: 20px; width: 50px } .c { width: 70px }"),
                 ('sub/c.css', '.c { background: #040506; height: 10px; width: 10px }'), ('in.css', '.i { background: #070809; height: 10px }')): SHEETS['/' + s] = t
    FX = """<!doctype html><link rel=stylesheet href=/sent/fx.css><style>@import url(in.css);
      .bar { position: sticky; top: 0; background: #224466; color: #fff; padding: 6px } .tip { position: relative } .tip .t { display: none; position: absolute; left: 100px; top: 0 } .tip:hover .t { display: block }
      a.b { display: inline-block; padding: 6px 12px; background: #28a745; color: #fff } a.b:hover { background: #00aa55 } input:focus { background: #ffeeff } .on:checked + i { background: #0b0c0d }
      i { display: inline-block; width: 20px; height: 20px } .d { width: 160px; overflow: hidden; white-space: nowrap; text-overflow: ellipsis } .s { width: 90px; height: 30px; box-shadow: 0 0 0 3px #110022 }
      .e { width: 40px; height: 20px; border: 5px solid; border-color: #210000 #002200 #000023 #242400 } .v { width: 100px; height: 100px; object-fit: cover } .w { object-fit: contain }</style>
      <p>Top<div class=bar>Bar that stays</div><div class=k></div><div class=c></div><div class=i></div><div class=tip>Point here<span class=t>The tip</span></div><a class=b href=#x>Button</a> <input value=field>
      <input type=checkbox class=on><i></i><div class=d>A long line of text that does not fit in here</div><div class=s></div><div class=e></div><img class=v src=/sent/two.png><img class="v w" src=/two.png>%s""" + '<p>row</p>' * 60
    def at(w): return next(((x, y) for x, y, t in p.texts() if w in t), None)
    def over(w): x, y = at(w); p.mouse = ((x + 6) << 32 | (y + 6)) + 1; p.tick(4)
    pix = {}
    def box(w, d, room):
        for i in range(len(d) // 4): pix[(w[1] >> 16 & 65535) + i % w[2], (w[1] & 65535) + i // w[2]] = int.from_bytes(d[i * 4:i * 4 + 3], 'little')
        return 1
    for how, js in (('', ''), (' (a page with scripts)', '<script>document.title = "x"</script>')):
        PAGES['/fx.html'] = FX % js; asked.clear(); pix.clear(); p.calls.update(d_pix_new=lambda *a: 1, d_pix_box=box); go('/fx.html')
        b = [p.boxes(c)[0][2:] if p.boxes(c) else None for c in (0x010203, 0x040506, 0x070809)]
        check(b[0] == (50, 20) and b[1] == (70, 10) and b[2] and not any('paper' in u for u in asked), 'sheets that name other sheets with @import, in the right order, not those for paper%s (%s)' % (how, b))
        check(not at('The tip') and '\x85' in p.words(), 'the end of a line that is cut off is dots%s' % how)
        over('Point here'); t = at('The tip'); over('Button'); check(t and not at('The tip') and p.boxes(0x00aa55), ':hover, for what is in the element too%s' % how)
        x, y = at('field'); p.press(x + 4, y + 4); p.tick(3); a = p.boxes(0xffeeff); p.mouse = 0; p.tick(2); check(a and not p.boxes(0x00aa55), ':focus, and no :hover when the pointer is gone%s' % how)
        c = [p.boxes(c) for c in (0x210000, 0x002200, 0x000023, 0x242400)]; check([len(q) and max(q[0][2:]) for q in c] == [50, 20, 50, 20] and p.boxes(0x110022), 'edges with four colours, and a shadow%s' % how)
        v = [pix.get(q) for q in ((50, 5), (150, 5), (150, 50), (50, 50))]; check(v[0] == v[2] == v[3] and v[1] == 0xffffff, 'a picture fills its box, or keeps all of itself in it%s (%s)' % (how, v))
        p.press(*at('Top')); x, y = at('Bar that'); p.key(203); p.key(203); p.tick(2); q = at('Bar that'); p.key(211); p.tick(2); check(q and q[1] < y and at('Bar that') == q and not at('Top'), 'a bar stays at the top%s' % how)
        p.key(208); p.tick(2)
    PAGES['/fx.html'] = '<p>round<img src=/sent/sent/sent/sent/sent/sent/sent/two.png>'; asked.clear(); go('/fx.html'); check(5 < len([u for u in asked if 'sent' in u]) < 8, 'a picture that is always somewhere else is given up (%d)' % len(asked))
    # the tools for people who make pages: the console with a line to try, the page as a tree, the network
    PAGES['/dev.html'] = "<p id=a class=k>hi <b>there</b></p><script>console.log('said'); fetch('/nothing.txt'); setTimeout(() => { throw new TypeError('oops') }, 10)</script>"
    def hit(k):
        a, x, y, w, h = [h for h in p.hits() if h[0] == k][-1]; p.click(k, x + 2, y + 2); p.tick(2)
    go('/dev.html'); p.key(ord('I'), 12); p.tick(2); check('said' in p.words() and 'Uncaught TypeError: oops' in p.words(), 'Ctrl+Shift+I shows what the scripts said and what went wrong')
    for s, r in (('1 + 1', '2'), ('document.querySelector("#a")', '<p id="a" class="k">'), ('({ a: 1, b: [1, 2] })', '{a: 1, b: [1, 2]}'), ('let q = 5', 'undefined'), ('q', '5'), ('await Promise.resolve(7n)', '7n'), ('nope', 'Uncaught ReferenceError: nope is not defined')):
        p.type(s); p.key(13); p.tick(3); check(p.console().rstrip('\n').split('\n')[-1][1:].startswith(r), 'a line tried there: %s' % s)
    p.type('document.body.append("NEW")'); p.key(13); p.tick(3); check('NEW' in p.words(), 'and it reaches the page')
    p.key(202); p.key(202); check(p.words().endswith('> nope'), 'the arrow up brings lines back'); p.key(203); p.key(203)
    hit(52); check('<b>there</b>' in p.words() and 'NEW' in p.words(), 'the page as a tree'); hit(53); check('GET 404' in p.words() and 'nothing.txt' in p.words(), 'what was asked of the network, and what came back')
    p.key(ord('l'), 4); p.type(SITE[8:] + '/two.html'); p.key(13); p.tick(40); check('Another page' in p.words() and 'nothing.txt' not in p.words(), 'another page begins them anew'); hit(51); p.type('1+2'); p.key(13); p.tick(4); check(p.console() == '71+2\n83\n', 'a page without scripts has them too')
    p.key(27); p.tick(2); check('Network' not in p.words(), 'Esc puts them away')
    # what is deeper than anything sensible, in the page and in its scripts, must end in an error of the script, never in the end of the browser
    N = 20000
    for name, js in (('brackets', "eval('['.repeat(N) + ']'.repeat(N))"), ('blocks', "eval('{'.repeat(N) + '}'.repeat(N))"), ('a function that calls itself', 'const f = () => f() + 1; f()'),
                     ('one that calls itself through sort', 'const f = () => [2, 1].sort(f); f()'), ('text made from itself', 'const o = { toString: () => `${o}` }; `${o}`'), ('getters', "const o = { get a() { return this.a; } }; o.a"),
                     ('proxies', 'let p = {}; for (let i = 0; i < N; i++) p = new Proxy(p, {}); p.x'), ('eval in eval', "globalThis.f = () => eval('('.repeat(800) + 'f()' + ')'.repeat(800)); f()")):
        PAGES['/deep.html'] = "<html><body>%s<p>still here</p><script>const N = %d; let r = 'no error'; try { (() => { %s })(); } catch (e) { r = e.name; } fetch('/said', { method: 'POST', body: JSON.stringify({ k: 'deep', v: r }) })</script></body></html>" % ('<div>' * 3000, N, js)
        said.clear(); go('/deep.html', 40); check(said.get('deep') in ('RangeError', 'SyntaxError') and 'still here' in p.words(), 'too deep for a script: %s (%s)' % (name, said.get('deep')))
    for tag in ('div', 'table><tr><td', 'ul><li', 'div style="display:flex"', 'div style="display:grid"', 'b', 'svg><g', 'details open'):
        PAGES['/deep.html'] = '<html><body>' + ('<%s>' % tag) * 3000 + 'x'; go('/deep.html', 20)
    check(True, 'pages with 3000 boxes in each other')
except Died as e: check(False, 'the browser goes on running: %s' % e)
if fails: print(p.console(), p.words()[:400], said)
p.close()
print('\n%d failed' % len(fails) if fails else '\nall passed'); sys.exit(1 if fails else 0)
