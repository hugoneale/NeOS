#!/usr/bin/env python3
"""The browser's JavaScript, on this machine, without NeOS. First the engine alone (build/js-host) on the scripts of tests/js: what they write
is compared with what Node 22 wrote for the same script (the .out files). Then pages with scripts in the page engine (build/web-host): what
they write to the console and the page they leave behind, compared with what Chromium made of them (the .want files; .act holds clicks and
keys: C a selector to click, H to hover, T text, N a key, W ms to wait, S how far to scroll, X a script).
  test_js.py [name...]     new expectations: node tests/js/x.js > tests/js/x.out"""
import difflib, glob, os, re, subprocess, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for b in ('tools/build_jshost.sh', 'tools/build_webhost.sh'): subprocess.run([b], check=True, stdout=subprocess.DEVNULL)
fails = 0
def verdict(name, want, got, code, what):
    global fails
    d = [l for l in difflib.unified_diff(want, got, lineterm='', n=0) if l[:2] not in ('--', '++', '@@')]
    print('PASS' if not d and not code else 'FAIL', name + ':', what, '' if not code else '(ended with %d)' % code)
    for l in d[:8]: print('    ' + l[:240])
    fails += bool(d or code)
pick = lambda e: [f for f in sorted(glob.glob('tests/js/*' + e)) if not sys.argv[1:] or os.path.basename(f)[:-len(e)] in sys.argv[1:]]
for f in pick('.js'):
    r = subprocess.run(['build/js-host'], stdin=open(f), capture_output=True, timeout=120, env={})
    verdict(os.path.basename(f), open(f[:-3] + '.out').read().split('\n'), r.stdout.decode('utf8', 'replace').split('\n'), r.returncode, 'as Node')
# what a page's modules ask for and the page itself does not name
EXTRA = {'m1.html': ('m/one.js', 'mlib.js', 'mdef.js', 'mcls.js', 'mcyc1.js', 'mcyc2.js', 'mtla.js', 'mthrow.js', 'mbad.js'), 'm2.html': ('m/one.js', 'mlib.js', 'mdef.js', 'mcls.js', 'mcyc1.js', 'mcyc2.js', 'mtla.js', 'mthrow.js', 'mbad.js')}
KIND = {'js': 'text/javascript', 'css': 'text/css', 'json': 'application/json', 'html': 'text/html'}
for f in pick('.html'):
    page = open(f, 'rb').read(); b = b'J 800\nU https://t.test/page.html\n'
    for g in sorted(glob.glob('tests/js/files/**', recursive=True)):
        n = g[15:]
        if os.path.isfile(g) and (n.encode() in page or n in EXTRA.get(os.path.basename(f), ())):
            d = ('HTTP/1.1 200 OK\r\nContent-Type: %s\r\n\r\n' % KIND.get(n.split('.')[-1], 'text/plain')).encode() + open(g, 'rb').read()
            b += b'F https://t.test/%s %d\n' % (n.encode(), len(d)) + d + b'\n'
    b += b'P %d\n' % len(page) + page + b'\n'
    if os.path.exists(f[:-5] + '.act'): b += b''.join(l + b'\n' for l in open(f[:-5] + '.act', 'rb').read().split(b'\n') if l)
    r = subprocess.run(['build/web-host'], input=b, capture_output=True, timeout=120); o = r.stdout.decode('utf8', 'replace')
    log, _, rest = o.partition('\n=\n') if '\n=\n' in o else ('', '', o[2:] if o.startswith('=\n') else o)
    got, keep = [], True
    for l in log.split('\n'):
        m = re.match(r'C (\d) (.*)', l)
        if m: got.append(m[2]); keep = True
        elif re.match(r'([GALX]) ', l): keep = False; got += [l] if l[0] == 'X' else []
        elif keep and not l.startswith('    at '): got.append(l)
    got += ['='] + rest[:rest.rfind('\nD ')].split('\n')
    want = [l for l in open(f[:-5] + '.want').read().rstrip('\n').split('\n') if not l.startswith('    at ')]
    verdict(os.path.basename(f), want, got, r.returncode, 'the page and its console as in Chromium')
print('\n%d failed' % fails if fails else '\nall passed'); sys.exit(1 if fails else 0)
