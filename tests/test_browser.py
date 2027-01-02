#!/usr/bin/env python3
"""The browser in the booted NeOS: a program outside the kernel that may ask for pages, show pictures and be heard (prog/PROGS, `browser`).
Here it starts and shows its own first page; a page is fetched over HTTPS from a server on this machine, laid out and drawn;
a site that sends the reader on is followed; a page in chunks is made whole; back returns to the page before; a site whose
certificate no root vouches for is refused and the window says so; the desktop goes on throughout.

The image for this test is built with one more root, the test's own authority (NEOS_TEST_ROOT, kernel/gen_roots.py), since no
real authority signs for a server on this machine. No other image carries it.
Run: tests/test_browser.py [part ...]   (five parts, two side by side, about 20 minutes; QEMU, openssl, numpy and Pillow needed)"""
import gzip, http.server, json, os, re, ssl, subprocess, sys, tempfile, threading, time, urllib.parse
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qemu_driver import Q
USB = ['-device', 'qemu-xhci', '-device', 'usb-tablet']
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
# The parts are apart: each boots its own machine and has servers of its own, so they run side by side (two processors each)
PARTS = 5
if len(sys.argv) < 3 or not os.path.isdir(sys.argv[2]):      # (part, folder) is how it starts its own parts
    tmp = tempfile.mkdtemp()
    def ssl_run(*a): subprocess.run(['openssl'] + list(a), check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=tmp)
    # an authority of the test's own, a server certificate it signed, and one nobody signed
    ssl_run('req', '-x509', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1', '-nodes', '-days', '2', '-subj', '/CN=NeOS browser test authority',
            '-addext', 'basicConstraints=critical,CA:TRUE', '-addext', 'keyUsage=critical,keyCertSign', '-keyout', 'ca.key', '-out', 'ca.pem')
    ssl_run('req', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1', '-nodes', '-subj', '/CN=10.0.2.2', '-keyout', 'k.pem', '-out', 'c.csr')
    open(tmp + '/ext', 'w').write('subjectAltName=DNS:10.0.2.2\nbasicConstraints=CA:FALSE\nextendedKeyUsage=serverAuth\n')
    ssl_run('x509', '-req', '-in', 'c.csr', '-CA', 'ca.pem', '-CAkey', 'ca.key', '-CAcreateserial', '-days', '2', '-extfile', 'ext', '-out', 'c.pem')
    ssl_run('req', '-x509', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1', '-nodes', '-days', '2', '-subj', '/CN=10.0.2.2',
            '-addext', 'subjectAltName=DNS:10.0.2.2', '-keyout', 'bad.key', '-out', 'bad.pem')
    subprocess.run(['tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, NEOS_TEST_ROOT=tmp + '/ca.pem'))
    want = [int(a) for a in sys.argv[1:]] or list(range(1, PARTS + 1))
    side = max(1, (os.cpu_count() or 2) // 2)
    bad = 0
    for i in range(0, len(want), side):
        run = [(n, subprocess.Popen([sys.executable, os.path.abspath('tests/test_browser.py'), str(n), tmp], stdout=open('build/browser-part-%d.log' % n, 'w'), stderr=subprocess.STDOUT)) for n in want[i:i + side]]
        for n, r in run:
            r.wait(); print('part %d\n%s' % (n, open('build/browser-part-%d.log' % n).read()), flush=True); bad += r.returncode != 0
    print('%d part(s) failed' % bad if bad else 'the browser works in the booted NeOS')
    sys.exit(1 if bad else 0)
PART, tmp = int(sys.argv[1]), sys.argv[2]
PORT = 4427 + 10 * PART
SITE, BAD = '10.0.2.2:%d' % PORT, '10.0.2.2:%d' % (PORT + 1)

GREEN, BLUE, ROSE, AMBER, TEAL, VIOLET, LIME = (18, 171, 52), (20, 60, 200), (230, 30, 120), (224, 138, 0), (0, 128, 128), (128, 0, 200), (150, 220, 0)
def block(rgb, words): return '<div style="background:#%02x%02x%02x;height:260px;color:white;padding:20px"><h1>%s</h1></div>' % (rgb + (words,))
PAGES = {
    '/': '<html><head><title>One</title><style>body{margin:0}</style></head><body>' + block(GREEN, 'Page one') + '<p><a href="two.html">to page two</a></p>' + '<p>line</p>' * 80 + '</body></html>',
    '/two.html': '<html><body style="margin:0">' + block(BLUE, 'Page two') + '</body></html>',
    '/styled.html': '<html><head><link rel="stylesheet" href="/look/s.css"><link rel="stylesheet" media="print" href="/look/print.css"></head><body><div class="box"><h1>Styled from a file</h1></div></body></html>',
    '/look/s.css': 'body{margin:0} .box{background:#%02x%02x%02x;height:300px;color:white}' % AMBER,
    '/look/print.css': '.box{background:#000 !important}',
    '/ask.html': '<html><body style="margin:0"><div style="background:#%02x%02x%02x;height:120px;padding:30px"><form action="/find"><input type="hidden" name="in" value="a&amp;b"><input name="q" size="30"> <input type="submit" name="go" value="Find"></form></div></body></html>' % TEAL,
    '/find?in=a%26b&q=neos+web%2F1': '<html><body style="margin:0">' + block(ROSE, 'Found') + '</body></html>',
    '/find?in=a%26b&q=neos+web%2F1&go=Find': '<html><body style="margin:0">' + block(GREEN, 'Found by the button') + '</body></html>',
    '/pics.html': '<html><body style="margin:0"><p>A picture as it is, one made smaller, one that is no picture:</p><img src="/p/violet.png"> <img src="/p/photo.jpg" width="120"> <img src="/p/none.png" alt="nothing here"></body></html>',
    # pictures of the newer kinds, in a row (flex): a WebP by its srcset, a drawing (SVG), a GIF written into the page; below them a box whose
    # picture its style sheet names from the sheet's own address, and one in two colours that run into each other
    '/new.html': '<html><head><link rel="stylesheet" href="/look/new.css"></head><body><div class="row"><img width="120" height="100" srcset="/p/lime.webp 1x, /p/none.png 2x"><img width="120" height="100" src="/p/draw.svg"><img width="120" height="100" src="data:image/gif;base64,@GIF@"></div><div class="row"><div class="back"></div><div class="fade"></div></div></body></html>',
    '/look/new.css': 'body{margin:0} .row{display:flex;gap:10px;margin:10px} .back{width:200px;height:100px;background:url(../p/back.webp)} .fade{width:200px;height:100px;background:linear-gradient(90deg,#e61e78,#143cc8)}',
    '/tabs.html': '<html><head><title>A page with a long name indeed, longer than its tab</title></head><body style="margin:0"><a target="_blank" href="/two.html" style="display:block;background:#%02x%02x%02x;height:260px">in a tab of its own</a></body></html>' % AMBER,
    '/three': '<html><body style="margin:0">' + block(ROSE, 'In chunks') + '</body></html>',
}
# a sign-in as sites have it: a hidden word of the site's own (a long one), a name, a secret, a tick box, sent in the body
SECRET, PAD = 'pass word:1', 'x/' * 9000
LOGIN = ('<html><body style="margin:0"><div style="background:#%02x%02x%02x;height:160px;padding:30px"><form method="post" action="/session?from=1"><input type="hidden" name="token" value="' % TEAL + PAD + '">'
         '<input name="user" size="20"> <input type="password" name="pw" size="20"> <input type="checkbox" name="keep"> <input type="submit" value="Sign in"></form></div></body></html>')
seen, posts, asked, conns, packed = [], [], [], [], []
# a page with scripts, as sites have them: what its script finds out it tells the server (said), as JSON. The other site is the same machine on
# another port, whose certificate is good
FAR = '10.0.2.2:%d' % (PORT + 2)
sys.path.insert(0, 'tests')
from web_app import APP, APPCSS, APPJS
APPJS = APPJS.replace('@FAR@', FAR)
PAGES.update({'/app.html': APP, '/look/app.css': APPCSS, '/app.js': APPJS})
said, far = [], []
import io
def picture(rgb, size, kind):
    b = io.BytesIO(); Image.new('RGB', size, rgb).save(b, kind, quality=95); return b.getvalue()
PICS = {'/p/violet.png': picture(VIOLET, (300, 200), 'PNG'), '/p/photo.jpg': picture(LIME, (480, 320), 'JPEG'), '/get/file': picture(AMBER, (300, 200), 'PNG'),
        '/p/lime.webp': picture(LIME, (240, 200), 'WEBP'), '/p/back.webp': picture(AMBER, (40, 40), 'WEBP'),
        '/p/draw.svg': ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 10"><rect width="12" height="10" fill="#%02x%02x%02x"/><circle cx="6" cy="5" r="3" fill="#%02x%02x%02x"/></svg>' % (VIOLET + GREEN)).encode()}
PAGES['/loud.html'] = '<!doctype html><body style="margin:0"><video loop width=320 height=180 src=colours.mp4></video>'
PAGES['/film.html'] = '<!doctype html><body style="margin:0"><video autoplay muted loop width=640 height=360 src=slow.mp4></video>'
import base64
PAGES['/new.html'] = PAGES['/new.html'].replace('@GIF@', base64.b64encode(picture(TEAL, (60, 50), 'GIF')).decode())
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def answer(self, status, body, *heads):
        body = body.encode(); self.send_response(status)
        for k, v in heads: self.send_header(k, v)
        self.send_header('Content-Type', 'text/html')
        if PART == 5:
            # this one keeps the connection, sends what is long in pieces, and packs it for the way when the browser can unpack that
            if len(body) > 200 and 'gzip' in (self.headers.get('Accept-Encoding') or ''): body = gzip.compress(body); self.send_header('Content-Encoding', 'gzip'); packed.append(self.path)
            if len(body) > 200: self.send_header('Transfer-Encoding', 'chunked'); body = b''.join(b'%x\r\n' % len(body[i:i + 700]) + body[i:i + 700] + b'\r\n' for i in range(0, len(body), 700)) + b'0\r\n\r\n'
            else: self.send_header('Content-Length', str(len(body)))
            self.end_headers(); self.wfile.write(body); return
        self.send_header('Content-Length', str(len(body))); self.send_header('Connection', 'close'); self.end_headers(); self.wfile.write(body); self.close_connection = True
    def setup(self): conns.append(1); super().setup()
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0)).decode()
        seen.append(self.path); posts.append((self.path, dict(self.headers), body))
        if self.path == '/said':
            m = json.loads(body); said.append((m['k'], m.get('v'))); self.answer(200, '{}'); return
        right = dict(urllib.parse.parse_qsl(body)).get('pw') == SECRET and 'sid=visitor' in (self.headers.get('Cookie') or '')
        if right: self.answer(303, '', ('Location', '/home'), ('Set-Cookie', 'sid=hugo-1; Path=/; HttpOnly; Secure; SameSite=Lax'), ('Set-Cookie', 'seen=; Max-Age=0; Path=/'))
        else: self.answer(200, '<html><body style="margin:0">' + block(AMBER, 'Wrong') + '</body></html>')
    # what a page's script asks of another site: the browser asks that site first whether it may
    def do_OPTIONS(self):
        far.append(('OPTIONS', dict(self.headers), b'')); self.answer(204, '', ('Access-Control-Allow-Origin', 'https://' + SITE), ('Access-Control-Allow-Methods', 'PUT'), ('Access-Control-Allow-Headers', 'x-key'))
    def do_PUT(self):
        far.append(('PUT', dict(self.headers), self.rfile.read(int(self.headers.get('Content-Length') or 0)))); self.answer(200, 'open to you', ('Access-Control-Allow-Origin', '*'))
    def do_GET(self):
        if self.path == '/favicon.ico':      # the site's picture, asked for once by each start of the Browser when a page is there (tests/test_browserbar.py)
            self.send_response(404); self.send_header('Content-Length', '0'); self.send_header('Connection', 'close'); self.end_headers(); return
        seen.append(self.path); asked.append((self.path, self.headers.get('Cookie') or '', self.headers.get('Origin')))
        if self.path == '/login':
            self.answer(200, LOGIN, ('Set-Cookie', 'sid=visitor; Path=/'), ('Set-Cookie', 'seen=1; Path=/'), ('Set-Cookie', 'kept=1; Max-Age=86400; Path=/two.html')); return
        if self.path == '/home':
            inside = 'sid=hugo-1' in (self.headers.get('Cookie') or '')
            self.answer(200, '<html><body style="margin:0">' + (block(GREEN, 'Signed in') + '<img src="/p/violet.png">' if inside else block(ROSE, 'Not signed in')) + '</body></html>'); return
        if self.path == '/go':
            self.send_response(302); self.send_header('Location', '/two.html'); self.send_header('Content-Length', '0'); self.send_header('Connection', 'close'); self.end_headers(); return
        if self.path in PICS:
            body = PICS[self.path]
            self.send_response(200); self.send_header('Content-Type', {'png': 'image/png', 'svg': 'image/svg+xml', 'webp': 'image/webp'}.get(self.path.split('.')[-1], 'image/jpeg')); self.send_header('Connection', 'close')
            if self.path == '/get/file':        # a file to be saved, sent in chunks
                self.send_header('Content-Disposition', 'attachment; filename="My  picture.png"'); self.send_header('Transfer-Encoding', 'chunked'); self.end_headers()
                for i in range(0, len(body), 100): self.wfile.write(b'%x\r\n' % len(body[i:i + 100]) + body[i:i + 100] + b'\r\n')
                self.wfile.write(b'0\r\n\r\n'); self.close_connection = True; return
            self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(body); self.close_connection = True; return
        if self.path == '/closed': self.answer(200, 'a secret'); return
        if self.path == '/app.html': self.answer(200, APP, ('Set-Cookie', 'sid=s-1; Path=/; HttpOnly'), ('Set-Cookie', 'open=1; Path=/')); return
        if self.path == '/app.js': self.answer(200, APPJS); return
        if self.path in ('/colours.mp4', '/slow.mp4'):     # a film: the piece that is asked for
            film = open('tests/data/av' + self.path, 'rb').read(); m = re.fullmatch(r'bytes=(\d+)-(\d+)', self.headers.get('Range') or 'bytes=0-9'); body = film[int(m[1]):int(m[2]) + 1]
            self.send_response(206); self.send_header('Content-Range', 'bytes %s-%d/%d' % (m[1], int(m[1]) + len(body) - 1, len(film))); self.send_header('Content-Type', 'video/mp4')
            self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(body); return
        body = PAGES.get(self.path)
        if body is None:
            self.send_response(404); self.send_header('Content-Length', '0'); self.send_header('Connection', 'close'); self.end_headers(); return
        body = body.encode()
        self.send_response(200); self.send_header('Content-Type', 'text/css' if self.path.endswith('.css') else 'text/html; charset=utf-8'); self.send_header('Connection', 'close')
        if self.path == '/three':
            self.send_header('Transfer-Encoding', 'chunked'); self.end_headers()
            for i in range(0, len(body), 37): self.wfile.write(b'%x\r\n' % len(body[i:i + 37]) + body[i:i + 37] + b'\r\n')
            self.wfile.write(b'0\r\n\r\n')
        else:
            self.send_header('Content-Length', str(len(body))); self.end_headers(); self.wfile.write(body)
        self.close_connection = True
def serve(port, cert, key):
    s = http.server.ThreadingHTTPServer(('127.0.0.1', port), H)
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.minimum_version = ssl.TLSVersion.TLSv1_3; c.load_cert_chain(cert, key)
    s.socket = c.wrap_socket(s.socket, server_side=True)
    threading.Thread(target=s.serve_forever, daemon=True).start()
serve(PORT, tmp + '/c.pem', tmp + '/k.pem')
serve(PORT + 1, tmp + '/bad.pem', tmp + '/bad.key')
if PART == 5: serve(PORT + 2, tmp + '/c.pem', tmp + '/k.pem')

DISK = 'build/browser-test-%d.img' % PART
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
fails = []
T0 = time.time()
PROGS = [l.split()[0] for l in open('prog/PROGS') if l.strip() and l[0] != '#']
def started(q, name): return q.count('u1' + chr(97 + PROGS.index(name)))
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what + '  [%d s]' % (time.time() - T0), flush=True)
    if not ok: fails.append(what)
def shot(q, name):
    q.shot('build/%s.ppm' % name)
    im = Image.open('build/%s.ppm' % name).convert('RGB'); im.save('build/%s.png' % name); os.remove('build/%s.ppm' % name)
    return np.asarray(im, dtype=np.int16)
def has(a, rgb): return int((abs(a - np.array(rgb, dtype=np.int16)).sum(axis=2) < 12).sum())
def shown(q, name, rgb, t=40, n=50000):
    """a screenshot once enough of the colour is on the screen, or the last one taken"""
    end = time.time() + t
    while True:
        a = shot(q, name)
        if has(a, rgb) > n or time.time() > end: return a
        time.sleep(2)
def gone(q, name, rgb, t=40):
    """a screenshot once the colour is off the screen, or the last one taken"""
    end = time.time() + t
    while True:
        a = shot(q, name)
        if has(a, rgb) < 500 or time.time() > end: return a
        time.sleep(2)
def click(q, x, y):
    ev = [{'type': 'abs', 'data': {'axis': a, 'value': int(v) * 32767 // (n - 1)}} for a, v, n in (('x', x, 1920), ('y', y, 1080))]
    q.cmd('input-send-event', events=ev); time.sleep(0.4)
    for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'left', 'down': down}}])
    time.sleep(2)
def wheel(q, up, n=3):
    for _ in range(n):
        for down in (True, False): q.cmd('input-send-event', events=[{'type': 'btn', 'data': {'button': 'wheel-up' if up else 'wheel-down', 'down': down}}])
        time.sleep(0.2)
def field(q, x, y):
    """a click on a field of a page, and then the blue edge it gets: only then does it have the keys"""
    click(q, x, y); end = time.time() + 20
    while has(shot(q, 'browser-field-%d' % PART), (11, 87, 208)) < 200 and time.time() < end: time.sleep(1)
def box(a, rgb):
    """the corners of what has this colour on the screen"""
    ys, xs = np.nonzero(abs(a - np.array(rgb, dtype=np.int16)).sum(axis=2) < 12)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
def until(q, mark, n=1, t=60):
    try: q.wait_for(mark, n, t); return True
    except TimeoutError: return False
def go(q, addr, mark='P0', t=90):
    """type an address into the browser and wait for the network thread's word on the debug console ('P' and a digit)"""
    n = q.count(mark)
    q.key('ctrl', 'l'); time.sleep(0.6)
    q.typ(addr); q.press('ret')
    return until(q, mark, n + 1, t)

# part 5 has a sound card; what it plays goes into a file
HEARD = os.path.join(tmp, 'heard.raw'); CARD = []
if PART == 5:
    os.environ.update(SDL_AUDIODRIVER='disk', SDL_DISKAUDIOFILE=HEARD)
    CARD = ['-audiodev', 'sdl,id=snd0,out.frequency=44100,out.format=s16,out.channels=2', '-device', 'intel-hda', '-device', 'hda-output,audiodev=snd0']
def tone(hz):
    """how many quarter seconds of what was heard are mostly this tone"""
    a = np.fromfile(HEARD, dtype='<i2')[:].astype(float) if os.path.exists(HEARD) else np.zeros(0); a = a[:len(a) // 2 * 2].reshape(-1, 2).mean(1); n, k = 11025, 0
    fr = np.fft.rfftfreq(n, 1 / 44100); band = (fr > hz - 13) & (fr < hz + 13)
    for i in range(0, len(a) - n, n):
        w = a[i:i + n]
        if np.abs(w).max() < 300: continue
        sp = np.abs(np.fft.rfft(w * np.hanning(n))); k += sp[band].sum() > 0.4 * sp[fr > 100].sum()
    return int(k)
q = Q(DISK, kernel='build/neos-os.bin', extra=CARD + ['-smp', '2', '-cpu', 'max', '-netdev', 'user,id=n0', '-device', 'e1000,netdev=n0'] + USB, mem='1024')     # the Image Viewer beside the Browser needs more than 512 MB
try:
    q.wait_for('B', 1, 90); time.sleep(1)
    check(until(q, '~2', t=60) or '~3' in q.dbg(), 'the network has an address')
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    until(q, 'p1', t=120); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC)
    q.terminal()
    before = started(q, 'browser')
    q.typ('open browser'); q.press('ret', settle=6)
    check(started(q, 'browser') == before + 1, 'the browser runs as a program outside the kernel')
    TILE = (142, 135, 236)      # the first place to begin with, a letter on its colour
    a = shown(q, 'browser-1-start-%d' % PART, TILE, 40, 300)
    check(has(a, TILE) > 300, 'it shows its own first page')
    if PART == 1:
        check(go(q, SITE + '/'), 'a page is fetched over HTTPS, its certificate checked up to the test\'s authority')
        a = shown(q, 'browser-2-page', GREEN)
        check(has(a, GREEN) > 50000 and '/' in seen, 'the page is laid out and drawn: its green box fills the window\'s width')
        q.press('spc', settle=6)
        b = shot(q, 'browser-3-scrolled')
        check(has(b, GREEN) < has(a, GREEN) // 2, 'the space bar moves down the page')
        q.press('pgup'); a = shown(q, 'browser-3b-pageup', GREEN, n=150000); check(has(a, GREEN) > 150000, 'Page Up goes back up')
        q.press('end'); b = gone(q, 'browser-3c-end', GREEN); check(has(b, GREEN) < 500, 'End goes to the end')
        q.press('home'); a = shown(q, 'browser-3d-home', GREEN, n=150000); check(has(a, GREEN) > 150000, 'Home to the start')
        q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': c, 'value': v * 32767 // n}} for c, v, n in (('x', 500, 1919), ('y', 400, 1079))]); time.sleep(1)
        wheel(q, False, 5); b = gone(q, 'browser-3e-wheel', GREEN); check(has(b, GREEN) < 500, 'the mouse wheel moves the page under the pointer down')
        wheel(q, True, 6); a = shown(q, 'browser-3f-wheel', GREEN, n=150000); check(has(a, GREEN) > 150000, 'and up again')
        check(go(q, SITE + '/go') and '/go' in seen, 'a site that sends the reader on is asked')
        a = shown(q, 'browser-4-sent-on', BLUE)
        check(has(a, BLUE) > 50000 and seen[-1] == '/two.html', 'and followed to where it points')
        check(go(q, 'https://' + SITE + '/three'), 'a page that comes in chunks is fetched')
        a = shown(q, 'browser-5-chunks', ROSE)
        check(has(a, ROSE) > 50000, 'and made whole')
        n = q.count('P0'); q.key('backspace')
        check(until(q, 'P0', n + 1, 60), 'Backspace asks for the page before')
        a = shown(q, 'browser-6-back', BLUE)
        check(has(a, BLUE) > 50000, 'which is shown again')
        n = q.count('P0')
        check(go(q, SITE + '/styled.html') and until(q, 'P0', n + 2, 60), 'a page that names a style sheet in a file of its own: the sheet is fetched too')
        a = shown(q, 'browser-6b-sheet', AMBER)
        check(has(a[230:330, 190:500], (255, 255, 255)) > 600, 'its words stand at the very left edge of the page and are drawn')
        check(has(a, AMBER) > 50000 and '/look/s.css' in seen and '/look/print.css' not in seen, 'and the page takes its look from it (a sheet for print is left alone)')
        check(go(q, SITE + '/ask.html'), 'a page with a form is fetched')
        a = shown(q, 'browser-6c-form', TEAL)
        if has(a, TEAL) > 20000:
            x0, y0, x1, y1 = box(a, TEAL)
            n = q.count('P0'); field(q, x0 + 60, y0 + 44); q.typ('neos web/1'); time.sleep(1)
            b = shot(q, 'browser-6d-typed')
            check(abs(a - b).sum() > 3000, 'a click on a field and what is typed shows in it')
            q.press('ret')
            check(until(q, 'P0', n + 1, 60) and '/find?in=a%26b&q=neos+web%2F1' in seen, 'Enter sends the form as a question in the address, each sign written as an address carries it')
            check(has(shown(q, 'browser-6e-found', ROSE), ROSE) > 50000, 'and the answer is shown')
            n = q.count('P0'); q.key('backspace'); until(q, 'P0', n + 1, 60)
            a = shown(q, 'browser-6f-form', TEAL)
            x0, y0, x1, y1 = box(a, TEAL)
            field(q, x0 + 60, y0 + 44); q.typ('neos web/1'); time.sleep(1)
            b = shot(q, 'browser-6g-typed')
            # the button stands right of the field: the grey thing in the teal box
            ys, xs = np.nonzero(abs(b[y0:y1, x0:x1] - np.array((233, 233, 237), dtype=np.int16)).sum(axis=2) < 12)
            n = q.count('P0')
            if len(xs): click(q, x0 + int(xs.mean()), y0 + int(ys.mean()))
            check(len(xs) > 0 and until(q, 'P0', n + 1, 60) and '/find?in=a%26b&q=neos+web%2F1&go=Find' in seen, 'a click on the form\'s button sends it too, and says which button')
        else: check(False, 'the form\'s page is shown')
    if PART == 2:
        n = q.count('P0')
        check(go(q, SITE + '/pics.html') and until(q, 'P0', n + 3, 90) and '/p/violet.png' in seen and '/p/photo.jpg' in seen, 'a page with pictures: each one is asked for after the page')
        near = lambda a, rgb: int((abs(a - np.array(rgb, dtype=np.int16)).sum(axis=2) < 40).sum())
        end = time.time() + 90
        while True:                      # working a JPEG out takes the emulated machine a while
            a = shot(q, 'browser-6i-pictures')
            if (has(a, VIOLET) > 50000 and near(a, LIME) > 5000) or time.time() > end: break
            time.sleep(3)
        v, l = has(a, VIOLET), near(a, LIME)
        check(55000 < v < 65000, 'a PNG is shown at its own size, 300 x 200 (%d pixels of its colour)' % v)
        check(8500 < l < 10500, 'a JPEG is shown at the width the page gives it, 120 x 80 (%d pixels of its colour)' % l)
        check(go(q, SITE + '/two.html') and has(shown(q, 'browser-6j-after', BLUE), VIOLET) < 500, 'on the next page the pictures are gone')
        check(go(q, SITE + '/new.html'), 'a page with a WebP, a drawing, a GIF in the page itself, a picture behind a box and a run of colours')
        end = time.time() + 90
        while True:
            a = shot(q, 'browser-6o-new'); v = [near(a, k) for k in (LIME, VIOLET, GREEN, TEAL, AMBER)]
            if (min(v) > 2000 and v[4] > 15000) or time.time() > end: break
            time.sleep(3)
        check(11000 < v[0] < 12600, 'the WebP its srcset names is shown, 120 x 100 (%d pixels of its colour)' % v[0])
        check(8500 < v[1] < 9600 and 2500 < v[2] < 3100, 'the drawing is drawn at the size the page gives it (%d and %d pixels of its colours)' % (v[1], v[2]))
        check(11000 < v[3] < 12600, 'the GIF is shown (%d)' % v[3])
        check('/p/back.webp' in seen and 18500 < v[4] < 20500, 'the picture behind the box is asked for from its sheet\'s address and fills the box (%d)' % v[4])
        x0, y0, x1, y1 = box(a, AMBER); row = a[(y0 + y1) // 2, x1 + 11:x1 + 209].astype(int)
        want = np.array(ROSE) + (np.array(BLUE) - np.array(ROSE)) * (np.arange(len(row))[:, None] + .5) / 200
        check(len(row) == 198 and abs(row - want).max() < 12, 'and the other box runs from one colour to the other (at most %d of 255 off)' % (abs(row - want).max() if len(row) == 198 else -1))
        # a picture by its own address is shown; a file is offered and saved, twice, the second beside the first
        n = q.count('P0')
        check(go(q, SITE + '/p/violet.png') and until(q, 'P0', n + 2, 60) and has(shown(q, 'browser-6k-picture', VIOLET, 60), VIOLET) > 55000, 'a picture opened by its own address is shown')
        check(go(q, SITE + '/get/file'), 'a file the site means to be saved is fetched')
        time.sleep(6); a = shot(q, 'browser-6l-offer')
        check(has(a, VIOLET) < 500 and has(a, AMBER) < 500, 'and offered, not shown')
        q.key('ctrl', 's'); time.sleep(5); b = shot(q, 'browser-6m-saved')
        check(abs(a - b).sum() > 3000, 'Ctrl+S saves it, and the window says so')
        check(go(q, SITE + '/get/file'), 'the same file again')
        time.sleep(6); click(q, 188 + 612, 234 + 164 + 18); time.sleep(4); c = shot(q, 'browser-6n-again')
        check(abs(a - c).sum() > 3000, 'a click on the button saves it too')
        # the search over the dock: what is typed there goes to the browser by its top row, and by that row only
        n = q.count('P0'); m = len(seen)
        q.key('meta_l'); time.sleep(2); q.typ(SITE + '/two.html'); time.sleep(1); q.press('ret'); time.sleep(12)
        check(len(seen) == m and q.count('P0') == n, 'Enter in the search sends nothing to the web')
        q.key('meta_l'); time.sleep(2); q.typ(SITE + '/two.html'); time.sleep(1)
        for _ in range(16): q.press('up')                # to the top row, the web's: the best match stands at the bottom, and the list has 16 rows at most
        q.press('ret')
        check(until(q, 'P0', n + 1, 60) and '/two.html' in seen[m:], 'its row for the web opens the address in the browser')
        check(has(shown(q, 'browser-6h-drawer', BLUE), BLUE) > 50000, 'and shown')
        check(go(q, BAD + '/', 'P3'), 'a site whose certificate no root vouches for is refused')
        time.sleep(10); a = shot(q, 'browser-7-refused')
        check(has(a, BLUE) < 1000 and has(a, ROSE) < 1000 and has(a, tuple(a[850, 700])) > 100000, 'nothing of it is shown, and the window says why')
        check(go(q, 'http://' + SITE + '/') and has(shown(q, 'browser-7b', GREEN), GREEN) > 50000, 'an http address is asked for as https')
    if PART == 3:
        def form(name):
            a = shown(q, name, TEAL)
            return box(a, TEAL) if has(a, TEAL) > 20000 else None
        check(go(q, SITE + '/home') and has(shown(q, 'browser-9a-out', ROSE), ROSE) > 50000, 'a page for those who signed in says one has not')
        check(go(q, SITE + '/login'), 'the sign-in page is fetched')
        at = form('browser-9b-login'); check(at is not None, 'and shown')
        x0, y0, x1, y1 = at or (190, 200, 900, 400)
        field(q, x0 + 60, y0 + 44); q.typ('hugo'); q.press('tab'); q.typ(SECRET); time.sleep(1); b = shot(q, 'browser-9c-typed')
        # the tick box is the narrow white one right of the two fields
        band = (abs(b[y0 + 25:y0 + 65, x0:x1] - 255).sum(axis=2) < 12).sum(axis=0) >= 8; runs, i = [], 0
        while i < len(band):
            j = i
            while j < len(band) and band[j]: j += 1
            if j - i: runs.append((i, j))
            i = j + 1
        bx = next((x0 + (l + r) // 2 for l, r in runs if 8 <= r - l <= 16 and l > 300), x0 + 361)
        click(q, bx, y0 + 41); end = time.time() + 30
        while True:
            c = shot(q, 'browser-9d-ticked'); n = (abs(c[y0 + 20:y0 + 70, bx - 12:bx + 12] - np.array((11, 87, 208))).sum(axis=2) < 40).sum()
            if 40 < n < 400 or time.time() > end: break
            time.sleep(1)
        check(40 < n < 400, 'a click ticks the box')
        click(q, x0 + 60 + 190, y0 + 44); n = q.count('P0'); q.press('ret')
        ok = until(q, 'P0', n + 2, 90)
        path, heads, body = posts[-1] if posts else ('', {}, '')
        check(ok and path == '/session?from=1' and heads.get('Content-Type') == 'application/x-www-form-urlencoded', 'Enter sends the form in the body, to the address the form gives')
        want = urllib.parse.urlencode([('token', PAD), ('user', 'hugo'), ('pw', SECRET), ('keep', 'on')])
        check(body == want, 'every field of it, whole and written as such a body is (%d bytes; %s)' % (len(body), body[-60:]))
        check(heads.get('Origin') == 'https://' + SITE and heads.get('Cookie') == 'sid=visitor; seen=1', 'with the origin of its page and the cookies the site gave before (%s, %s)' % (heads.get('Origin'), heads.get('Cookie')))
        check(len(posts) == 1 and asked[-2 if asked[-1][0] != '/home' else -1][:3] == ('/home', 'sid=hugo-1', None) or ('/home', 'sid=hugo-1', None) in asked, 'the page it leads to is asked for once, without the form, with the new cookie; one taken back is gone')
        check(has(shown(q, 'browser-9e-in', GREEN), GREEN) > 50000, 'and one is signed in')
        until(q, 'P0', n + 3, 60)
        check(('/p/violet.png', 'sid=hugo-1', None) in asked, 'a picture of the same site is asked for with the cookie')
        n = q.count('P0')
        check(go(q, SITE + '/home') and has(shown(q, 'browser-9f-again', GREEN), GREEN) > 50000, 'the next visit is still signed in')
        until(q, 'P0', n + 2, 60); time.sleep(4)          # its picture too: a tab left before its page came asks again
        # tabs: a new one, back to the first without asking the site for its page again, a link with a tab of its own, closing
        q.key('ctrl', 't'); check(has(gone(q, 'browser-9i-new', GREEN), GREEN) < 500, 'Ctrl+T opens a tab with the browser\'s own first page')
        q.typ(SITE + '/tabs.html'); n = q.count('P0'); q.press('ret')
        check(until(q, 'P0', n + 1, 60) and has(shown(q, 'browser-9j-second', AMBER), AMBER) > 50000, 'an address typed there opens in it')
        homes, n = seen.count('/home'), q.count('P0')
        q.key('ctrl', '1'); a = shown(q, 'browser-9k-first', GREEN)
        check(has(a, GREEN) > 50000 and has(a, AMBER) < 500 and seen.count('/home') == homes, 'Ctrl+1 shows the first tab as it was, and its site is not asked for the page again')
        check(until(q, 'P0', n + 1, 60) and seen[-1] == '/p/violet.png', 'only its picture is asked for again')
        q.key('ctrl', '2'); a = shown(q, 'browser-9l-next', AMBER); check(has(a, AMBER) > 50000, 'Ctrl+2 the second')
        x0, y0, x1, y1 = box(a, AMBER); click(q, x0 + 200, y0 + 150)
        check(has(shown(q, 'browser-9m-own', BLUE), BLUE) > 50000, 'a link that asks for a tab of its own gets one')
        q.key('ctrl', 'w'); check(has(shown(q, 'browser-9n-closed', AMBER), AMBER) > 50000, 'Ctrl+W closes it, and the page it was opened from is there')
        click(q, 190 + 60, 162); check(has(shown(q, 'browser-9o-click', GREEN), GREEN) > 50000, 'a click on a tab shows it')
        # the browser is closed and opened again: the site is a stranger again, but for the cookie it gave an end in time, which was put away on the drive
        time.sleep(8); q.key('alt', 'f4'); time.sleep(4); shot(q, 'browser-9g-closed')
        q.key('meta_l', 't'); time.sleep(3); n = started(q, 'browser'); q.typ('open browser'); q.press('ret', settle=6)
        check(started(q, 'browser') == n + 1, 'the browser is closed and opened again')
        check(go(q, SITE + '/home') and asked[-1][:2] == ('/home', '') and has(shown(q, 'browser-9h-out', ROSE), ROSE) > 50000, 'nothing is left of the sign-in')
        check(go(q, SITE + '/two.html') and asked[-1][:2] == ('/two.html', 'kept=1'), 'but the cookie with an end in time was kept on the drive')
    if PART == 4:
        MARK = (255, 159, 67)
        def rows(a, d=0):
            """the lines of the panel at the window's right side, which stands d further down and right: the middle of each site's picture in it"""
            part = a[330 + d:900 + d, 1122 + d:1144 + d]; hit = (abs(part - a[895 + d, 1130 + d]).sum(axis=2) > 60).sum(axis=1) > 2; out = []; at = None
            for y in range(len(hit) + 1):
                on = y < len(hit) and hit[y]
                if on and at is None: at = y
                if not on and at is not None: out.append(330 + d + (at + y) // 2); at = None
            return out
        def still(name, t=30):
            """a screenshot once two in a row are the same"""
            a = shot(q, name); end = time.time() + t
            while time.time() < end:
                time.sleep(2); b = shot(q, name)
                if abs(a[234:530, 190:815] - b[234:530, 190:815]).sum() < 1000: return b
                a = b
            return a
        check(go(q, SITE + '/') and has(shown(q, 'browser-10a-page', GREEN), GREEN) > 50000, 'a page to look in')
        q.key('ctrl', 'f'); time.sleep(1); q.typ('Page TWO'); a = still('browser-10b-find')
        check(has(a, MARK) > 200, 'Ctrl+F: what is looked for is marked on the page')
        q.key('ctrl', 'a'); time.sleep(1); q.typ('line'); q.press('ret'); [q.press('ret') for _ in range(20)]; a = still('browser-10c-next')
        check(has(a, (255, 226, 138)) > 1000 and has(a, MARK) > 100 and has(a, GREEN) < 500, 'Enter goes on, and the page moves along')
        q.press('esc'); a = still('browser-10d-closed')[234:900, 190:1110]      # the page alone: the Browser's picture in the dock has an amber bead
        check(has(a, MARK) == 0 and has(a, (255, 226, 138)) == 0, 'Esc takes the marks away')
        check(go(q, SITE + '/ask.html'), 'a page to make larger'); a = shown(q, 'browser-10e-size', TEAL); a = still('browser-10e-size'); b0 = box(a, TEAL)
        for _ in range(2): q.key('ctrl', 'equal'); time.sleep(3)
        b1 = box(still('browser-10f-larger'), TEAL); q.key('ctrl', '0'); time.sleep(3); b2 = box(still('browser-10g-back'), TEAL)
        check(b0[3] - b0[1] + 1 == 180 and abs(b1[3] - b1[1] + 1 - 225) <= 1 and b2 == b0, 'Ctrl+= twice shows it at 125 percent, Ctrl+0 as it is (%d, %d, %d lines)' % tuple(b[3] - b[1] + 1 for b in (b0, b1, b2)))
        q.key('ctrl', 'd'); end = time.time() + 40
        while True:
            time.sleep(2); b = shot(q, 'browser-10h-marked'); full = abs(a[188:228, 1256:1296] - b[188:228, 1256:1296]).sum() > 2000
            if full or time.time() > end: break
        check(full, 'Ctrl+D keeps it as a bookmark, and the star fills'); q.press('ret'); time.sleep(2)
        check(go(q, SITE + '/login'), 'a site leaves a cookie'); still('browser-10i-login')
        q.key('ctrl', 'shift', 'n'); time.sleep(3)
        check(go(q, SITE + '/two.html') and asked[-1][:2] == ('/two.html', '') and has(shown(q, 'browser-10j-private', BLUE), BLUE) > 50000, 'a private tab does not send it')
        q.key('ctrl', 'w'); gone(q, 'browser-10k-left', BLUE)
        q.key('ctrl', 'h'); time.sleep(3); r = rows(still('browser-10l-history'))
        check(len(r) == 3, 'Ctrl+H shows three visited pages beside the page, not the private one (%d lines)' % len(r))
        q.key('ctrl', 'shift', 'o'); time.sleep(3); r = rows(still('browser-10l-marks')); check(len(r) == 1, 'Ctrl+Shift+O the bookmark (%d lines)' % len(r))
        m = len(seen); n = q.count('P0'); click(q, 1180, r[0]) if r else None
        check(until(q, 'P0', n + 1, 60) and '/ask.html' in seen[m:], 'a click on the bookmark opens it')
        q.key('alt', 'f4'); time.sleep(4)
        q.key('meta_l', 't'); time.sleep(3); q.typ('cat /home/neo/Browser/Bookmarks.txt'); q.press('ret', settle=3); shot(q, 'browser-10m-file')
        q.typ('open browser'); q.press('ret', settle=6)
        q.cmd('input-send-event', events=[{'type': 'abs', 'data': {'axis': 'x', 'value': 200}}])        # off the panel: a tooltip would lie over its lines
        q.key('ctrl', 'h'); time.sleep(3); r = rows(still('browser-10n-again'), 34)      # two terminals are open now, so the window opens a step further
        check(len(r) == 3, 'after the browser was closed the history is there again (%d lines)' % len(r))
        if r: click(q, 188 + 34 + 1240 - 25, r[0])
        r = rows(still('browser-10o-removed'), 34); check(len(r) == 2, 'a line can be removed (%d lines)' % len(r))
    if PART == 5:
        def tells(k, t=60):
            """what the page's script said about k, or None when it said nothing"""
            end = time.time() + t
            while time.time() < end:
                for n, v in said:
                    if n == k: return v
                time.sleep(0.5)
        check(go(q, SITE + '/app.html'), 'a page with scripts is fetched')
        v = tells('start') or {}
        check(v.get('early') == '120px' and v.get('w', 0) > 500 and v.get('at') == '/app.html', 'its scripts run, after its style sheet: they read what the page looks like (%s)' % v)
        check(v.get('cookie') == 'open=1' and v.get('was') is None, 'they see the site\'s cookies but the one it keeps from them')
        check(v.get('day') == time.strftime('%Y-%m-%d', time.gmtime()) and v.get('same') is False and len(set(v.get('rnd') or [])) > 3, 'they know the day, and chance is chance')
        h = next(({k.lower(): x for k, x in h.items()} for p, h, b in posts if p == '/said'), {})
        check(h.get('content-type') == 'application/json' and h.get('x-app') == 'neos' and h.get('origin') == 'https://' + SITE and 'sid=s-1' in (h.get('cookie') or ''), 'what a script sends has its own lines, where it comes from, and the site\'s cookies')
        check(tells('time') == 3, 'a timer comes round')
        a = shown(q, 'browser-11-app', AMBER); x0, y0, x1, y1 = box(a, AMBER)
        click(q, x0 + 200, y0 + 100); v = tells('click') or {}
        check(v.get('on') == 'on' and abs(v.get('x', 0) - 200) < 4 and abs(v.get('y', 0) - 100) < 4, 'a click reaches the script, with its place (%s)' % v)
        a = shown(q, 'browser-11b-pressed', VIOLET); check(has(a, VIOLET) > 50000 and has(a, AMBER) < 500, 'and what the script changes is on the screen')
        x0, y0, x1, y1 = box(a, TEAL); field(q, x0 + 60, y0 + 34); q.typ('neos web'); time.sleep(2); shot(q, 'browser-11c-typed'); q.press('ret')
        # the question stands in the middle of the window, over the violet box; what the script asked of the network goes on when it is answered
        end = time.time() + 30
        while has(shot(q, 'browser-11d-question'), VIOLET) > 1000 and time.time() < end: time.sleep(1)
        q.press('ret'); v = tells('submit', 120) or {}
        check(v.get('v') == 'neos web' and v.get('out') == 'NEOS WEB', 'each key in a field reaches the script, and Enter sends the form to it (%s)' % v)
        v = tells('asked', 240) or {}
        check(v.get('c') is True, 'confirm() asks the person and waits for the answer')
        check(v.get('no') == 'TypeError', 'what another site answers stays closed to the page unless that site opens it')
        check(v.get('yes') == 'open to you' and [f[0] for f in far] == ['OPTIONS', 'PUT'] and far[1][2] == bytes([0, 13, 10, 255]) and far[1][1].get('x-key') == 'a b' and not far[1][1].get('Cookie'), 'a site that opens it is asked first, then gets what the script sends, byte for byte and without cookies (%s)' % ([v] + far))
        n = len(seen) + len(far); check('/app.html' in packed and '/app.js' in packed and len(conns) < n, 'the page and its script came packed, and connections were used for more than one request (%d for %d)' % (len(conns), n))
        # a film, three colours for ten seconds each, over and over
        check(go(q, SITE + '/film.html'), 'a page with a film is fetched'); came, end = [], time.time() + 120
        while len(set(came)) < 3 and time.time() < end:
            a = shot(q, 'browser-11e-film'); top = a.max(axis=2) > 200; low = np.sort(a, axis=2)[:, :, 1] < 40
            for i, c in enumerate(('red', 'green', 'blue')):
                if (top & low & (a.argmax(axis=2) == i)).sum() > 150000 and came[-1:] != [c]: came.append(c)
        check(len(set(came)) == 3, 'it plays on the screen: %s' % ' '.join(came))
        # the same with its sound: silent until the person presses it, then heard
        check(go(q, SITE + '/loud.html') and tone(440) == 0, 'a film with sound is fetched, and nothing was heard so far')
        a = shown(q, 'browser-11f-loud', (254, 0, 0), 60, 20000); x0, y0, x1, y1 = box(a, (254, 0, 0)) if has(a, (254, 0, 0)) else (190, 270, 500, 400)
        click(q, x0 + 40, y0 + 40); end = time.time() + 90
        while tone(440) < 6 and time.time() < end: time.sleep(4)
        check(tone(440) >= 6, 'a press on it, and its tone of 440 Hz is heard (%d quarter seconds)' % tone(440)); shot(q, 'browser-11g-loud')
        # the rest of what this page does (its picture, going back, what it keeps) is in test_page.py, which takes seconds
    check(q.alive() and 'NEOS-PANIC' not in q.dbg(), 'no kernel panic, the machine runs')
    q.key('meta_l', 't'); time.sleep(3)
    c = shot(q, 'browser-8a-%d' % PART); q.typ('uptime'); q.press('ret', settle=2); d = shot(q, 'browser-8b-%d' % PART)
    check(abs(c - d).sum() > 5000, 'the Terminal answers beside it')
    if PART == 2:
      q.typ('view /home/neo/Downloads/My__picture.png'); q.press('ret')
      check(has(shown(q, 'browser-8c-file', AMBER, 60), AMBER) > 50000, 'the saved file is whole: the Image Viewer shows it')
      q.key('meta_l', 't'); time.sleep(3); q.typ('ls /home/neo/Downloads'); q.press('ret', settle=3); shot(q, 'browser-8d-list')
finally:
    open('build/browser-boot-%d.log' % PART, 'w').write(q.dbg()); q.close()
print('\n%d failed' % len(fails) if fails else '\npart passed')
sys.exit(1 if fails else 0)
