#!/usr/bin/env python3
"""What the Browser hands over to be read after a restart (apps/webtab.p, tz_keep; docs/TABS.md, "What comes back"), in the browser's window as
NeOS runs it with this file in the place of the desktop (tests/neos_run.py): the page and what was typed in its fields, and never a password,
a cookie or anything of a private tab. Seconds, no virtual machine.   test_session_web.py [--built]"""
import os, struct, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, 'tests')
from neos_run import Program, Net
if '--built' not in sys.argv: subprocess.run(['tools/build_progs.sh' if os.path.exists('build/looktexts.txt') else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
fails = []
def check(ok, what): print('PASS' if ok else 'FAIL', what, flush=True); fails.append(what) if not ok else None
FORM = '<!doctype html><title>Harbour</title><form action=/s method=post><p><input name=n value="Ada"> <input type=password name=p value=""> <input type=submit></p></form><p>Boats leave at nine.</p>'
JS = '<script>addEventListener("input",e=>0)</script>'
def serve(m, url, h, body): return 200, [('Content-Type', 'text/html'), ('Set-Cookie', 'sid=COOKIE77; Path=/')], (FORM + (JS if '/js' in url else '')).encode()
def start():
    p = Program('browser', w=900, h=800); net = Net(p, serve); p.kept = {}; p.back = b''
    def give(w, d, room): t, at = w[0], w[1]; b = p.kept[t]; b[at:at + len(d)] = d; return 1
    def take(w, d, room): o = p.back[w[1]:w[1] + room]; return len(o), o
    def given(w, d, room): p.n = w[1]; return 0
    p.calls.update(d_ts_room=lambda w, d, r: p.kept.__setitem__(w[0], bytearray(w[1])) or 1, d_ts_give=give, d_ts_given=given, d_ts_size=lambda w, d, r: len(p.back), d_ts_take=take)
    p.tick(3); return p, net
def go(p, u): p.key(ord('l'), 4); p.type('a.test' + u); p.key(13); p.tick(30)
def keep(p, s):
    """wish 10 for the tab in slot s: the bytes that would go to the drive"""
    p.n, p.kept[1] = 0, bytearray(); p.send(14, 10, s, 1); return bytes(p.kept[1][:p.n]) if p.n > 0 else b''
def has(b, w): return w.encode() in b or w.encode('utf-16-le') in b
for u in ('/f', '/js'):
    p, net = start()
    go(p, u); p.key(9); p.type('Grace'); p.key(9); p.type('hunter2secret'); p.tick(3)
    words = p.words(); check('Grace' in words and '\x80' * 13 in words, '%s: a name and a password are typed' % u)
    b = keep(p, 0); check(has(b, 'a.test' + u), '%s: the address is kept (%d bytes)' % (u, len(b)))
    check(not has(b, 'hunter2secret') and not has(b, 'hunter'), '%s: the password is not' % u)
    check(not has(b, 'COOKIE77'), '%s: nor the cookie of the site' % u)
    if u == '/f': check(has(b, 'Grace'), 'what was typed in the other field is')
    check('\x80' * 13 in p.tick(3).words() and 'Grace' in p.words(), '%s: and the page that shows still has both' % u)
    # put aside behind another tab it is the same
    p.send(14, 3, 1, 0); p.tick(2); c = keep(p, 0); check(has(c, 'a.test' + u) and not has(c, 'hunter2secret'), '%s: behind another tab: the same' % u); p.close()
    q, net = start(); q.back = b; q.send(14, 5, 0, 1); q.tick(30); w = q.words()
    check('Boats leave' in w and '\x80' not in w, '%s: in a new window the page is there again, its password field empty' % u)
    if u == '/f': check('Grace' in w, 'with what was typed')
    q.close()
p, net = start(); p.send(14, 3, 1, 0); p.tick(2)
x, y = [(a + w // 2, b + h // 2) for i, a, b, w, h in p.hits() if i & 1023 == 36][-1]; p.click(36, x, y); p.tick(2)
x, y = [(a + w // 2, b + h // 2) for i, a, b, w, h in p.hits() if i & 1023 == 342][-1]; p.click(342, x, y); p.tick(2)
check('Private tab' in p.words(), 'a private tab is open'); go(p, '/f')
check('Boats leave' in p.words(), 'and shows a page'); got = [keep(p, s) for s in range(32)]
check(not any(has(b, 'a.test') or has(b, 'Boats') for b in got), 'nothing of it is handed over, whichever tab is asked for'); p.close()
print('the Browser and what is kept: ' + ('%d failed' % len(fails) if fails else 'all passed')); sys.exit(1 if fails else 0)
