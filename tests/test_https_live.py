#!/usr/bin/env python3
"""Roadmap step 4.4's check on the real internet: NeOS in QEMU fetches the front pages of well-known sites over HTTPS, each
checked up to a root NeOS carries; and a wrong or expired certificate is refused.
python3 tests/test_https_live.py [--must]

Needs a direct way out to the internet (QEMU's user-mode network). Where there is none, or connections are opened and
re-signed by a proxy on the way, the test says so and counts as skipped: what it would show cannot be seen from there.

Pass: at least five of the sites answer over HTTPS; a site asked for under another site's name is refused for its
certificate; with the clock set past or before the certificates' time every site is refused for its certificate."""
import os, socket, ssl, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, 'build', 'neos.bin')
SITES = ['www.google.com', 'www.wikipedia.org', 'github.com', 'www.cloudflare.com', 'www.amazon.com', 'www.mozilla.org',
         'letsencrypt.org', 'www.apple.com', 'www.bbc.co.uk', 'www.microsoft.com']
NET = ['-netdev', 'user,id=n0', '-device', 'virtio-net-pci,netdev=n0,disable-modern=on']
fails = []
def check(name, cond, detail=''):
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond:
        fails.append(name)
        if detail: print(detail)

def direct():
    """Is there a way out that is not opened on the way? The host itself must see a certificate public roots vouch for."""
    try:
        import certifi
        ctx = ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        ctx = ssl.create_default_context()
    try:
        with socket.create_connection(('www.wikipedia.org', 443), timeout=8) as s:
            with ctx.wrap_socket(s, server_hostname='www.wikipedia.org'): return True
    except OSError:
        return False

def boot(append, extra=()):
    cmd = ['qemu-system-x86_64', '-kernel', BIN, '-m', '256M', '-display', 'none', '-serial', 'stdio',
           '-device', 'isa-debug-exit,iobase=0xf4,iosize=4', '-no-reboot', '-append', 'tlstest ' + append] + NET + list(extra)
    try:
        out = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=180).stdout
    except subprocess.TimeoutExpired as e:
        out = (e.stdout or b'').decode(errors='replace') + '\n<<timeout>>'
    d = {}
    for l in out.splitlines():
        if l.startswith('KAT '):
            p = l.split(' ', 2)
            if len(p) == 3: d[p[1]] = p[2].strip()
    return d, out

WHY = {'0': 'not tried', '1': 'no address for the name', '2': 'no connection', '3': 'TLS refused', '4': 'no answer', '5': 'answered'}

def fetch(site, extra=()):
    d, out = boot('web=' + site, extra)
    w = (d.get('web') or '0 0 0 0').split()
    return {'status': int(w[0]), 'far': w[1], 'tls': w[2], 'bytes': int(w[3]), 'line': d.get('wl1', ''), 'out': out}

def main():
    if not os.path.exists(BIN): sys.exit('build first: tools/build.sh')
    if not direct():
        print('SKIPPED: no direct, unopened way to the internet from here, so real sites cannot be reached as they are')
        if '--must' in sys.argv: sys.exit('--must: where this test has to run, a skip is a failure')
        return
    good = []
    for s in SITES:
        r = fetch(s)
        if r['far'] != '5': r = fetch(s)           # the internet may hiccup once
        ok = r['far'] == '5' and 100 <= r['status'] < 600
        print('  %-20s %s' % (s, ('%d, %d bytes: %s' % (r['status'], r['bytes'], r['line'][:40])) if ok else
              '%s%s' % (WHY.get(r['far'], r['far']), (' (code %s)' % r['tls']) if r['far'] == '3' else '')), flush=True)
        if ok: good.append(s)
        elif r['far'] == '3' and r['tls'] in ('4', '5'):
            # a real site refused for its certificate is a fault of NeOS's, never an excuse
            check('%s: its certificate is accepted' % s, False, r['out'][-400:])
    check('at least five well-known sites fetched over HTTPS (%d of %d)' % (len(good), len(SITES)), len(good) >= 5)
    if len(good) < 2:
        sys.exit(1)
    a, b = good[0], good[1]
    d, out = boot('web=%s as=%s' % (a, b))
    check('%s asked for under the name %s: refused for its certificate' % (a, b), d.get('was') == '0 04', out[-400:])
    d, out = boot('web=%s as=%s' % (a, a))
    check('%s asked for under its own name the same way: accepted' % a, d.get('was') == '1 00', out[-400:])
    for when, what in (('2045-01-01T00:00:00', 'expired'), ('2012-01-01T00:00:00', 'not valid yet')):
        for s in good[:3]:
            r = fetch(s, ['-rtc', 'base=' + when])
            check('%s with the clock at %s (%s): refused for its certificate' % (s, when[:4], what),
                  r['far'] == '3' and r['tls'] == '4', r['out'][-400:])
    if fails:
        print('\n%d FAILED' % len(fails)); sys.exit(1)
    print('\nall live https tests passed')

if __name__ == '__main__':
    main()
