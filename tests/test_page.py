#!/usr/bin/env python3
"""The browser's window with pages that have scripts: the program as NeOS runs it (build/prog/browser.bin), with this file in the place of the
desktop and of the network (tests/neos_run.py). Seconds, no virtual machine. Part 5 of test_browser.py does the same in NeOS, over HTTPS.
  test_page.py [--built]: --built takes build/prog/browser.bin as it is"""
import json, os, subprocess, sys, time
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, 'tests')
from neos_run import Program, Net, Died
from web_app import *
if '--built' not in sys.argv: subprocess.run(['tools/build_progs.sh' if os.path.exists('build/looktexts.txt') else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SITE, FAR = 'https://shop.test', 'https://far.test'
fails = []
def check(ok, what):
    print('PASS' if ok else 'FAIL', what); fails.append(what) if not ok else None
said, far, two = {}, [], '<html><body style="margin:0"><h1>Another page</h1></body></html>'
HTML = lambda s, *h: (200, [('Content-Type', 'text/html')] + list(h), s.encode())
PAGES = {'/two.html': two}
def png(w, h):
    import zlib, struct
    c = lambda k, d: struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d))
    return b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>2I5B', w, h, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress((b'\0' + bytes((150, 220, 0)) * w) * h)) + c(b'IEND', b'')
def serve(m, url, h, body):
    path = url.split('/', 3)[3]; path = '/' + path
    if url.startswith(FAR):
        far.append((m, h, body))
        if m == 'OPTIONS': return 204, [('Access-Control-Allow-Origin', SITE), ('Access-Control-Allow-Methods', 'PUT'), ('Access-Control-Allow-Headers', 'x-key')], b''
        return 200, [('Access-Control-Allow-Origin', '*')] if path == '/open' else [], b'open to you'
    if path == '/said': v = json.loads(body); said[v['k']] = v.get('v'); said[v['k'] + ' lines'] = h; return 200, [('Content-Type', 'application/json')], b'{}'
    if path == '/app.html': return HTML(APP, ('Set-Cookie', 'sid=s-1; Path=/; HttpOnly'), ('Set-Cookie', 'open=1; Path=/'))
    if path == '/look/app.css': return 200, [('Content-Type', 'text/css')], APPCSS.encode()
    if path == '/app.js': return 200, [('Content-Type', 'text/javascript')], APPJS.replace('https://@FAR@', FAR).encode()
    if path == '/p/lime.webp': return 200, [('Content-Type', 'image/png')], png(240, 200)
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
