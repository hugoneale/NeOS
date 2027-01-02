#!/usr/bin/env python3
"""The page engine of the browser (apps/webdom.p, webcss.p, weblay.p, webdraw.p), as a Linux program: the same sources the browser is
built from, fed pages on standard input, answering with what it would draw (tests/web_host.p). Checked here: the tree (tags that end
others, text and its named characters), styles (which rule wins, what is inherited, the page's own value names, @media), layout (boxes,
lines, lists, tables, rows) and that no page, however broken, makes it fault or run on: every page of tests/web/, cut short and
scrambled several hundred ways, and every HTML file found on this machine.
Run: tests/test_web.py   (seconds; needs the asset pack's font sizes: tools/mkassets.py, which tools/build_webhost.sh runs)"""
import glob, json, os, random, re, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
subprocess.run(['tools/build_webhost.sh'], check=True, stdout=subprocess.DEVNULL)
fails = []
def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what, flush=True)
    if not ok: fails.append(what)

class Page:
    def __init__(self, html, width=800, find=''):
        if isinstance(html, str): html = html.encode()
        r = subprocess.run(['build/web-host'], input=(b'Q ' + find.encode() + b'\n' if find else b'') + b'%d\n' % width + html, capture_output=True, timeout=60)
        self.rc = r.returncode
        self.lines = r.stdout.decode('latin-1').split('\n')
        d = (self.lines[0] + ' ' * 6).split(' ', 6)
        self.ok = self.rc == 0 and d[0] == 'D'
        if self.ok: self.w, self.h, self.nodes, self.pieces, self.cut, self.title = int(d[1]), int(d[2]), int(d[3]), int(d[4]), int(d[5]), d[6].strip()
        self.texts, self.rects, self.links = [], [], []
        for l in self.lines[1:]:
            if l.startswith('T '):
                f, x, y, col, s = l[2:].split(' ', 4); self.texts.append((s, int(x), int(y), int(f), col))
            if l.startswith('R '):
                x, y, w, h, col, rad, op = l[2:].split(' ')[:7]; self.rects.append((int(x), int(y), int(w), int(h), col, int(rad), int(op)))
            if l.startswith('L '):
                x, y, href = l[2:].split(' ', 2); self.links.append((int(x), int(y), href))
    def t(self, s):
        """the piece of text that holds s: (text, x, y, font, colour)"""
        for e in self.texts:
            if s in e[0]: return e
        return None
    def all(self): return ' '.join(e[0] for e in self.texts)
    def rect(self, col):
        for r in self.rects[1:]:
            if r[4] == col: return r
        return None

gen = subprocess.run([sys.executable, 'tools/genweb.py'], capture_output=True, check=True).stdout
check(gen == open('apps/webgen.p', 'rb').read(), 'apps/webgen.p is what tools/genweb.py makes of the lists and of apps/web.css')

# ------------------------------------------------------------------ the tree and the text
p = Page('<title>A &amp; B</title><p>one<p>two &lt;b&gt; caf&eacute; &#8212; &#x2026; “q” na\u00efve \u4e2d</p>three')
check(p.ok and p.title == 'A & B', 'the title, with its named character')
a, b, c = p.t('one'), p.t('two'), p.t('three')
check(a and b and c and a[2] < b[2] < c[2], 'a paragraph ends the one before it; text after the last stands under it')
check(b and b[0] == 'two <b> cafe \x84 \x85 "q" naive ?', 'named and numbered characters, accents taken off, a sign the fonts lack shown as ?')
p = Page('<ul><li>a<li>b<ul><li>c</ul><li>d</ul><ol start=7><li>x<li>y</ol>')
ys = [p.t(s)[2] for s in 'abcd']
check(ys == sorted(ys) and len(set(ys)) == 4 and p.t('c')[1] > p.t('b')[1] == p.t('d')[1], 'list items end each other; a list inside a list is set in')
check(p.t('7.') and p.t('8.') and p.t('8.')[2] == p.t('y')[2] and p.t('7.')[1] < p.t('x')[1], 'a numbered list counts from its start, the number left of its item')
p = Page('<p>a<!-- <p>hidden --><script>document.write("<p>no")</script><style>p{color:red}</style><b>b</b></p><noscript>shown</noscript>')
check('hidden' not in p.all() and 'no' not in p.all().split() and p.t('shown') is not None, 'comments and scripts show nothing; what stands for a script that does not run is shown')
check(p.t('a')[4] == 'ff0000' and p.t('b')[3] == 6, 'a style sheet in the middle of the page counts; bold text uses the bold font')
p = Page('<table><tr><td>a<td>b<tr><td>c</table><p>after')
check(p.t('a')[2] == p.t('b')[2] < p.t('c')[2] < p.t('after')[2] and p.t('a')[1] < p.t('b')[1], 'cells and rows end each other without being told')
p = Page('<pre>\n a\n  b &amp;\n</pre><p>x   y\n\n z</p>')
check(p.t(' a') and p.t('  b &') and p.t(' a')[2] < p.t('  b')[2] and p.t(' a')[3] == 4, 'text in <pre> keeps its blanks and lines, in the fixed font')
check(p.t('x y z') is not None, 'elsewhere blanks and line ends are one blank')
p = Page('<div><span>deep' * 500)
check(p.ok and p.t('deep') is not None, 'five hundred boxes one inside the other')
p = Page(b'<p>caf\xe9 \xfcber</p>')
check(p.ok and p.t('cafe uber') is not None, 'a page in Latin-1 is read as Latin-1')

# ------------------------------------------------------------------ styles
p = Page('''<style>p{color:blue} .x{color:green} #y{color:#f00} p.x.z{color:rgb(1,2,3)} div > p{font-size:20px}
 div p + p{text-decoration:underline} [title=t]{color:hsl(120,100%,25%)} p:first-child{font-weight:bold}</style>
 <div><p>a</p><p class=x>b</p><p class="x q" id=y>c</p><p class="z x">d</p><p style="color:rgba(9,9,9,.5)">e</p><p title=t>f</p></div><p>g</p>''')
cols = [p.t(s)[4] for s in 'abcdefg']
check(cols == ['0000ff', '008000', 'ff0000', '010203', '090909', '008000', '0000ff'], 'the heavier selector wins: tag, class, id, two classes, the element\'s own style, an attribute: %s' % cols)
check(p.t('a')[3] == 3 and p.t('g')[3] == 1, 'a child selector reaches the children only, and 20 pixels is the 20 pixel font')
under = [r for r in p.rects if r[3] == 1 and r[2] > 0 and r[4] == '008000']
check(len(under) >= 1, 'the paragraph after a paragraph is underlined')
p = Page('<style>:root{--c:#123456;--d:var(--c)} p{color:var(--d)} b{color:var(--nope, teal)} i{color:var(--nope)}</style><p>a<b>b</b><i>i</i>')
check([p.t(s)[4] for s in 'abi'] == ['123456', '008080', '123456'], 'the page\'s own names for values, a name for a name, a fallback, and a missing name')
p = Page('<style>p{color:red!important} #a{color:blue} @media (max-width:500px){b{color:lime}} @media (min-width:500px){i{color:lime}} @media print{p{font-size:40px}}</style><p id=a>a<b>b</b><i>i</i>', 400)
check([p.t(s)[4] for s in 'abi'] == ['ff0000', 'ff0000', 'ff0000'] or [p.t(s)[4] for s in 'abi'] == ['ff0000', '00ff00', 'ff0000'], 'important beats an id')
check(p.t('b')[4] == '00ff00' and p.t('i')[4] == 'ff0000' and p.t('a')[3] == 1, '@media by the window\'s width; print rules are not used')
p = Page('<div style="color:#333;font-size:12px;text-align:right"><p>in<span style="display:none">gone</span></p></div><p hidden>h</p><input type=hidden value=v>')
check(p.t('in')[4] == '333333' and p.t('in')[3] == 9 and p.t('in')[1] > 600 and 'gone' not in p.all() and p.t('h') is None, 'colour, size and alignment are inherited; display none and hidden show nothing')
p = Page('<body bgcolor="#102030" text=white><font color=red size=5>r</font><table width=400 bgcolor=yellow cellpadding=10 border=1><tr><td align=right>c</table>')
check(p.rects[0][4] == '102030' and p.t('r')[4] == 'ff0000' and p.t('r')[3] in (12, 3) and p.rect('ffff00')[2] == 400, 'old attributes: bgcolor, font colour and size, a table\'s width')
p = Page('<style>a{color:red} .u{text-transform:uppercase} .k{font-family:Courier New, monospace} s{}</style><a>plain</a> <a href="/x">link</a> <span class=u>up</span> <span class=k>mono</span> <s>gone</s>')
check(p.t('plain')[4] == 'ff0000' and p.t('UP') and p.t('mono')[3] == 4 and p.links == [(p.t('link')[1], p.t('link')[2], '/x')], 'capitals, the fixed font, and a link is an <a> with an address')

# ------------------------------------------------------------------ layout
# how high a line of ordinary words is: what the asset pack says of the font they are shown in (tools/mkassets.py)
LINE = int(re.search(r'const F_BODY_LH (\d+)', open('build/assets_gen.p').read()).group(1))
p = Page('<body style="margin:0"><div style="width:300px;margin:0 auto;padding:10px;border:5px solid #abcdef;background:#fedcba">x</div>')
r = p.rect('fedcba')
check(r and r[:4] == (235, 0, 330, LINE + 30) and p.t('x')[1] == 250 and p.t('x')[2] == 15, 'width, padding, border and automatic margins: the box stands in the middle: %s' % (r,))
p = Page('<body style="margin:0"><div style="box-sizing:border-box;width:50%;padding:10px;background:#010101">x</div><div style="max-width:200px;background:#020202">y</div>')
check(p.rect('010101')[2] == 400 and p.rect('020202')[2] == 200, 'a share of the width, the border-box way of counting, a largest width')
p = Page('<body style="margin:0"><p style="margin:10px 0 30px">a</p><p style="margin:20px 0">b</p><div style="height:100px;background:#030303"></div><p>c')
check(p.t('a')[2] == 10 and p.t('b')[2] == 10 + LINE + 30 and p.rect('030303')[3] == 100 and p.t('c')[2] == p.rect('030303')[1] + 100 + 16, 'the larger of two margins that meet; a height')
words = ' '.join(['word'] * 200)
p = Page('<body style="margin:0;width:300px"><p style="margin:0">' + words + '</p><p style="text-align:center;margin:0">mid</p>')
lines = [e for e in p.texts if 'word' in e[0]]
check(len(lines) > 5 and all(e[1] == 0 for e in lines) and len({e[2] for e in lines}) == len(lines) and all(len(e[0]) < 60 for e in lines), 'a long paragraph wraps at the box\'s width, every line at the left edge')
m = p.t('mid')
check(m and 120 < m[1] < 150, 'a centred line')
p = Page('<body style="margin:0"><p style="margin:0">' + 'x' * 400 + '</p>', 300)
check(len(p.texts) > 3 and p.w <= 300, 'a word longer than the line is cut where the line ends')
p = Page('<body style="margin:0"><table cellspacing=0 cellpadding=0><tr><td>a<td>' + words + '</table><table width=600 cellspacing=0><tr><td>p<td>q</table>')
check(p.t('a')[1] == 0 and 0 < p.t('word')[1] < 30 and p.w <= 800, 'a table gives the cell with much text the room and the short one what it needs')
check(280 < p.t('q')[1] < 320, 'a table of a given width shares it out between its columns')
p = Page('<body style="margin:0"><div style="display:flex"><div>left</div><div style="padding-left:20px">right</div></div><div style="display:flex;flex-direction:column"><div>up</div><div>down</div></div>')
check(p.t('left')[2] == p.t('right')[2] and p.t('right')[1] > p.t('left')[1] and p.t('up')[2] < p.t('down')[2], 'a flex row sets its boxes side by side, a flex column one under another')
p = Page('<p>a<img alt="pic" width=100 height=50>b <img alt="words for it" src=x> <input value="typed"> <input type=submit value=Send></p>')
r = p.rect('eef0f3')
check(r and r[2:4] == (100, 50) and p.t('pic') and p.t('words for it') and p.t('typed') and p.t('Send'), 'a picture keeps its room and says what it shows; fields and buttons show their words')
p = Page('<h1>h</h1><h2>i</h2><h3>j</h3><small>k</small><code>l</code><hr><blockquote>m</blockquote><center>n</center>')
check([p.t(s)[3] for s in 'hijkl'] == [5, 12, 3, 9, 4] and p.t('m')[1] == 48 and 380 < p.t('n')[1] < 400, 'headings, small print, code, a quotation set in, a centred box')

# ------------------------------------------------------------------ boxes and selectors as Chromium has them
# tests/weblay/pages.json: pages whose boxes each have a colour of their own; chromium.json: where Chromium puts each (made once with
# tests/weblay/measure.js, so no browser is needed here). Every box has to stand within a pixel of that
pages2, theirs = json.load(open('tests/weblay/pages.json')), json.load(open('tests/weblay/chromium.json'))
off = []
for name in pages2:
    p = Page(pages2[name]); mine = {}
    for r in p.rects: mine.setdefault(r[4], r[:4])
    if not p.ok or any(w[2] > 0 and w[3] > 0 and (c not in mine or any(abs(a - b) > 1.01 for a, b in zip(w, mine[c]))) for c, w in theirs[name].items()): off.append(name)
sel = sum(n.startswith('sel ') for n in pages2)
check(not off, 'flex, grids, floats, positions, margins, calc(): %d pages laid out as in Chromium, and %d selectors that fit the same elements: %s' % (len(pages2) - sel, sel, off))
v = [t[0] for t in Page('<!doctype html><style>body{counter-reset:h}h2{counter-reset:s}h2::before{counter-increment:h;content:counter(h) ". "}h3::before{counter-increment:s;content:counter(h) "." counter(s) " "}ol{counter-reset:i;list-style:none}'
    'li{counter-increment:i}li::before{content:counters(i,".") ") "}</style><h2>A</h2><h3>a</h3><h3>b</h3><h2>B</h2><h3>c</h3><ol><li>x<ol><li>y<li>z</ol><li>w</ol>').texts]
check(' '.join(v) == '1. A 1.1 a 1.2 b 2. B 2.1 c 1) x 1.1) y 1.2) z 2) w', 'counters, also in each other: %s' % v)
v = [t[0] for t in Page('<!doctype html><style>q::before{content:"\\201C" attr(data-a) "-"}q::after{content:\'"\'}p::before{content:none}b::before{color:red}</style><q data-a=n7>hi</q><p>p</p><b>b</b>').texts]
check(''.join(v).endswith('n7-hi"pb'), 'text before and after what an element holds: %s' % v)
p = Page('<body style="margin:0"><div style="position:relative;height:50px"><a href="/under" style="position:absolute;left:0;top:0;width:100px;height:50px">u</a><a href="/over" style="position:absolute;left:0;top:0;width:60px;height:50px;z-index:2">o</a></div>')
check([l[2] for l in p.links] == ['/over'], 'where boxes lie over each other the one on top has the click: %s' % p.links)
p = Page('<body style="margin:0"><div style="width:50px;height:30px;overflow:hidden;background:#0a0b0c"><p style="margin:0">in</p><p style="margin:0">cut</p><div style="height:9px;width:400px;background:#0b0c0d"></div></div><div style="display:none;position:absolute">no</div>')
check(p.t('in') and not p.t('cut') and not p.rect('0b0c0d') and not p.t('no'), 'what a box hides at its edge is not drawn')

# ------------------------------------------------------------------ what is worked out for a page: drawings and colours that run into each other
def pictures(html, w=400):
    """the pictures the engine makes for a page, as rows of (r, g, b) put where they are shown: {(x, y): colour}"""
    r = subprocess.run(['build/web-host'], input=b'I\n%d\n' % w + html.encode(), capture_output=True, timeout=60); kept, at = {}, {}
    lines = r.stdout.decode('latin-1').split('\n')
    for l in lines:
        if l.startswith('I '): n, a, b, h = l[2:].split(' ', 3); kept[int(n)] = (int(a), bytes.fromhex(h))
    for l in lines:
        if l.startswith('P '):
            n, x, y, a, b, sx, sy, z = map(int, l[2:].split()[:8]); width, dots = kept[n]
            for j in range(b):
                for i in range(a):
                    k = ((sy + j * 100 // (z or 100)) * width + sx + i * 100 // (z or 100)) * 3; at[x + i, y + j] = tuple(dots[k:k + 3])
    return at if r.returncode == 0 else {}
near = lambda a, b, most=3: a is not None and all(abs(p - q) <= most for p, q in zip(a, b))
a = pictures('<body style="margin:0"><div style="width:200px;height:40px;background:linear-gradient(90deg,#ff0000,#0000ff)"></div><div style="width:100px;height:60px;background:linear-gradient(#000,#fff 50%,#00ff00)"></div>')
check(all(near(a.get((x, 20)), (255 - 255 * (x + .5) / 200, 0, 255 * (x + .5) / 200)) for x in range(0, 200, 7)), 'a gradient from left to right')
check(near(a.get((50, 54)), (123, 123, 123), 6) and near(a.get((50, 99)), (2, 255, 2), 4), 'a gradient downwards with a colour halfway')
a = pictures('<body style="margin:0;color:#1020f0"><svg width="60" height="40" viewBox="0 0 6 4"><path fill="currentColor" d="M0 0h3v4H0z"/><circle cx="4.5" cy="2" r="1" fill="#e01010"/></svg>')
check(near(a.get((10, 20)), (0x10, 0x20, 0xf0)) and near(a.get((45, 20)), (0xe0, 0x10, 0x10)) and near(a.get((45, 5)), (255, 255, 255)), 'a drawing in the page, in the colour of its words, over what lies behind it')

# ------------------------------------------------------------------ pages from elsewhere, and pages made wrong on purpose
pages = sorted(glob.glob('tests/web/*.html'))
local = []
for root in ('/usr/share', '/usr/local', '/opt'):
    for d, _, fs in os.walk(root):
        for f in fs:
            if f.endswith(('.html', '.htm')) and os.path.isfile(os.path.join(d, f)): local.append(os.path.join(d, f))
        if len(local) > 300: break
bad = []
for f in pages + local[:300]:
    try:
        q = Page(open(f, 'rb').read())
        if not q.ok: bad.append(f)
    except subprocess.TimeoutExpired: bad.append(f + ' (ran on)')
check(len(pages) >= 3 and not bad, '%d pages of tests/web and %d found on this machine are laid out without a fault: %s' % (len(pages), len(local[:300]), bad[:3]))
rnd = random.Random(7)
bad = []; n = 0
junk = [b'<', b'>', b'"', b"'", b'&', b'{', b'}', b'(', b';', b'<!--', b'</', b'<table>', b'<style>', b'var(--', b'\x00', b'\xff', b'&#', b'<td>', b'</div>', b'@media', b'/*']
for f in pages:
    src = open(f, 'rb').read()
    for k in range(120):
        s = bytearray(src)
        kind = k % 4
        if kind == 0: s = s[:rnd.randrange(len(s))]
        if kind == 1:
            for _ in range(rnd.randrange(1, 30)): s[rnd.randrange(len(s))] = rnd.randrange(256)
        if kind == 2:
            for _ in range(rnd.randrange(1, 12)):
                at = rnd.randrange(len(s)); s[at:at] = rnd.choice(junk)
        if kind == 3:
            a = rnd.randrange(len(s)); b = rnd.randrange(a, min(len(s), a + 400)); s[a:b] = s[a:b] * rnd.randrange(2, 30)
        n += 1
        try:
            q = Page(bytes(s), rnd.choice((120, 400, 800, 1600)))
            if not q.ok: bad.append((f, k))
        except subprocess.TimeoutExpired: bad.append((f, k, 'ran on'))
check(not bad, '%d pages cut short, scrambled, stuffed and repeated are laid out without a fault: %s' % (n, bad[:3]))
big = b'<p>' + b'<b>x</b> y ' * 300000
q = Page(big)
check(q.ok and q.cut == 1 and q.pieces > 1000, 'a page larger than the engine\'s tables is cut and says so, the rest is shown')
q = Page(b'<table>' + b'<tr><td>a<table><tr><td>b' * 3000)
check(q.ok, 'three thousand tables one inside another')
q = Page(b'<style>' + b'a b c d e f g h > i ~ j + k.l#m[n=o]:first-child, ' * 4000 + b'p{color:red}</style><p>x')
check(q.ok and q.t('x') is not None, 'a style sheet with more selectors than the engine keeps')

# words looked for in the page
mk = lambda p: [r for r in p.rects if r[4] in ('ffe28a', 'ff9f43')]
p = Page('<body style="margin:0"><p>One fish, two FISH.</p><p>red <b>fi</b>sh, fishfish</p><script>fish</script>', find='fish')
check(len(mk(p)) == 4 and [r[4] for r in mk(p)].count('ff9f43') == 1 and mk(p)[0][0] > 20 and len({r[1] for r in mk(p)}) == 2, 'words looked for are marked wherever they stand, capitals or not, the one the reader is at in its own colour: %s' % mk(p))
p = Page('<p>' + 'long word ' * 40 + '</p>', width=300, find='word long')
check(len(mk(p)) > 39 and not Page('<p>nothing</p>', find='fish').rects[1:], 'also from one line into the next; nothing is marked when there is nothing')
# larger and smaller: the width given as percent * 100000 + width
Z = '<style>body{margin:0}.a{width:100px;height:4em;background:#010101;border-top:1px solid #020202}@media (max-width:500px){i{color:#ff0000}}</style><div class=a>x</div><h1>big</h1><p>text <i>narrow</i></p>'
p, q, r = Page(Z), Page(Z, 20000800), Page(Z, 5000800)
check(p.rect('010101')[2:4] == (100, 65) and q.rect('010101')[2:4] == (200, 129 + 1) and r.rect('010101')[2:4] == (50, 33), 'at 200 and 50 percent a box is twice and half as large, a thin line stays a line: %s' % [x.rect('010101')[2:4] for x in (p, q, r)])
check(p.t('narrow')[4] != 'ff0000' and q.t('narrow')[4] == 'ff0000' and q.t('text')[3] != p.t('text')[3], 'at 200 percent a window of 800 is a narrow one to the page, and the words are larger')
# the cookie jar (apps/webjar.p): what a site may set, and which requests carry it
D = 'Thu, 31 Dec 2026 10:00:00 GMT'
def jar(*steps):
    """each step: ('S', url, cookie[, date]) or ('G', url[, from]); returns the answers to the G steps, sorted names=values, and to S steps 1 or 0"""
    t = 'K\n'
    for s in steps:
        if s[0] == 'J': t += 'J %d\n' % s[1]; continue
        t += 'S 0 %s\t%s\t%s\n' % (s[1], s[3] if len(s) > 3 else D, s[2]) if s[0] == 'S' else 'G %d %s\n' % (s[2] if len(s) > 2 else 0, s[1])
    out = subprocess.run(['build/web-host'], input=t.encode(), capture_output=True, timeout=60).stdout.decode().split('\n')[:-1]
    if len(out) != len(steps): return ['died after %d of %d' % (len(out), len(steps))]
    return [o[2:].strip() for o, s in zip(out, steps) if s[0] == 'G']
W, S = 'https://www.shop.com', 'https://shop.com'
def jars(what, *cases):
    bad = [(c[:-1], jar(*c[:-1]), c[-1]) for c in cases if jar(*c[:-1]) != c[-1]]
    check(not bad, what + ('' if not bad else ': %s' % bad[:3]))
jars('cookies: one goes back to the host that set it, two go in one line, a new value takes the old one\'s place',
     (('S', W + '/', 'a=1'), ('G', W + '/x'), ['a=1']),
     (('S', W + '/', 'a=1; Secure; HttpOnly'), ('S', W + '/', ' b = "2 3" '), ('G', W + '/'), ['a=1; b = "2 3"']),
     (('S', W + '/', 'a=1'), ('S', W + '/', 'a=2'), ('G', W + '/'), ['a=2']),
     (('S', W + ':444/', 'a=1'), ('G', 'https://WWW.Shop.com?q'), ['a=1']))
jars('and to no other host, unless the host named its own site',
     (('S', W + '/', 'a=1'), ('G', S + '/'), ('G', 'https://a.www.shop.com/'), ('G', 'https://wwwxshop.com/'), ['', '', '']),
     (('S', W + '/', 'a=1; Domain=shop.com'), ('G', S + '/'), ('G', 'https://pay.shop.com/'), ('G', 'https://evilshop.com/'), ('G', 'https://shop.com.evil.com/'), ['a=1', 'a=1', '', '']),
     (('S', W + '/', 'a=1; domain=.SHOP.com'), ('G', S + '/'), ['a=1']))
jars('a host cannot name another\'s site, nor an ending many sites share',
     (('S', W + '/', 'a=1; Domain=bank.com'), ('G', 'https://bank.com/'), ('G', W + '/'), ['', '']),
     (('S', W + '/', 'a=1; Domain=com'), ('G', 'https://bank.com/'), ('G', W + '/'), ['', '']),
     (('S', 'https://www.shop.co.uk/', 'a=1; Domain=co.uk'), ('G', 'https://bank.co.uk/'), ('G', 'https://www.shop.co.uk/'), ['', '']),
     (('S', 'https://www.shop.co.uk/', 'a=1; Domain=shop.co.uk'), ('G', 'https://pay.shop.co.uk/'), ['a=1']),
     (('S', 'https://hop.com/', 'a=1; Domain=shop.com'), ('G', S + '/'), ['']),
     (('S', 'https://10.0.2.2/', 'a=1; Domain=2.2'), ('G', 'https://9.0.2.2/'), ('G', 'https://10.0.2.2/'), ['', '']),
     (('S', 'https://10.0.2.2/', 'a=1; Domain=10.0.2.2'), ('G', 'https://1.10.0.2.2/'), ('G', 'https://10.0.2.2/'), ['', 'a=1']),
     (('S', W + '/', '__Host-a=1; Domain=shop.com; Path=/'), ('G', W + '/'), ['']),
     (('S', W + '/', '__Host-a=1; Path=/'), ('G', W + '/'), ['__Host-a=1']))
jars('its path holds, whole names only; without one it is the folder of the page',
     (('S', W + '/', 'a=1; Path=/acc'), ('G', W + '/acc'), ('G', W + '/acc/in?x'), ('G', W + '/account'), ('G', W + '/'), ['a=1', 'a=1', '', '']),
     (('S', W + '/in/login', 'a=1'), ('G', W + '/in/x'), ('G', W + '/other'), ['a=1', '']),
     (('S', W + '/in/login', 'a=1; Path=/'), ('G', W + '/other'), ['a=1']))
jars('a cookie whose time is over is taken away: by its age, or by a date against the answer\'s own',
     (('S', W + '/', 'a=1'), ('S', W + '/', 'a=; Max-Age=0'), ('G', W + '/'), ['']),
     (('S', W + '/', 'a=1'), ('S', W + '/', 'a=x; Expires=Thu, 01 Jan 1970 00:00:00 GMT'), ('G', W + '/'), ['']),
     (('S', W + '/', 'a=1'), ('S', W + '/', 'a=x; expires=Thu, 31-Dec-2026 09:59:59 GMT'), ('G', W + '/'), ['']),
     (('S', W + '/', 'a=1; expires=Thu, 31-Dec-26 10:00:01 GMT'), ('G', W + '/'), ['a=1']),
     (('S', W + '/', 'a=1; expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=60'), ('G', W + '/'), ['a=1']),
     (('S', W + '/', 'a=1; expires=Fri, 01 Jan 2100 00:00:00 GMT', ''), ('S', W + '/', 'b=1; expires=Fri, 03 Jan 2020 00:00:00 GMT', ''), ('G', W + '/'), ['a=1']))
jars('from another site: SameSite as the site asked, and a form sent from elsewhere carries none that did not ask for it',
     tuple(('S', W + '/', c) for c in ('d=1', 'l=1; SameSite=Lax', 's=1; SameSite=Strict', 'n=1; samesite=None; Secure')) + (('G', W + '/', 0), ('G', W + '/', 1), ('G', W + '/', 2), ['d=1; l=1; s=1; n=1', 'd=1; l=1; n=1', 'n=1']))
jars('the private tabs have a jar of their own, and emptying it leaves the other',
     (('S', W + '/', 'a=1'), ('J', 1), ('G', W + '/'), ('S', W + '/', 'a=2'), ('G', W + '/'), ('J', 0), ('G', W + '/'), ('J', 1), ('J', 2), ('G', W + '/'), ('J', 0), ('G', W + '/'), ['', 'a=2', 'a=1', '', 'a=1']))
jars('what is no cookie, or could end a line, is not kept; a full jar drops the oldest; a line too long leaves some out',
     (('S', W + '/', '=1'), ('S', W + '/', 'x'), ('S', W + '/', ''), ('S', W + '/', 'a=1\r2'), ('S', W + '/', 'a=\x012'), ('S', W + '/', 'b=' + 'x' * 5000), ('G', W + '/'), ['']),
     tuple(('S', W + '/', 'c%d=1' % i) for i in range(241)) + (('G', W + '/'), ['; '.join(['c240=1'] + ['c%d=1' % i for i in range(1, 240)])]),
     tuple(('S', W + '/', 'c%d=%s' % (i, 'y' * 3000)) for i in range(4)) + (('G', W + '/'), ['; '.join('c%d=%s' % (i, 'y' * 3000) for i in range(2))]))
# the numbered words of the window, the tabs, the engine and a fetch fit into their blocks, and the tab's own copy is as long as what goes into it
srcs = {f: open(f).read() for f in ('apps/web.p', 'apps/webtab.p', 'apps/webdom.p', 'apps/webfld.p', 'apps/webfx.p', 'apps/webjar.p')}
size = {m[1]: int(m[2]) for t in srcs.values() for m in re.finditer(r'(?m)^static (\w+) (\d+)', t)}
last = lambda f, pre: max(int(m[1]) for m in re.finditer(r'(?m)^const %s_\w+ (\d+)' % pre, srcs[f]) if int(m[1]) < 1000)
move = srcs['apps/webtab.p']; move = move[move.index('fn tb_move'):]; move = move[:move.index('endfn')]
parts = sum(size[n] for n in re.findall(r'static (\w+)', move))
num = lambda n: int(re.search(r'(?m)^const %s (\d+)' % n, srcs['apps/webtab.p'])[1])
check(last('apps/web.p', 'B') * 8 < size['BR'] and last('apps/webdom.p', 'G') * 8 < size['WG'] and parts == num('TB_W') and size['TBX'] == parts * num('TB_N'),
      'the numbered words fit their blocks, and a tab\'s copy is exactly as long as what goes into it (%d bytes)' % parts)
print('%d failed' % len(fails) if fails else 'all passed')
sys.exit(1 if fails else 0)
