#!/usr/bin/env python3
"""The names and tables the page engine is built with: apps/webgen.p from the lists below, apps/web.css (how a page looks before it
says anything itself), apps/webstart.html (the browser's first page), Python's list of HTML's named characters and Unicode's own tables. P-Type has no text in its sources, so a name
is known by a number worked out from its letters (FNV-1a, 64 bits, capitals as small letters), here and in apps/webdom.p alike.
usage: tools/genweb.py > apps/webgen.p     (tests/test_web.py refuses a file that no longer fits this script)"""
import html.entities, os, re, sys, unicodedata
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

def h(s, lower=True):
    v = 0xcbf29ce484222325
    for c in (s.lower() if lower else s).encode():
        v = ((v ^ c) * 0x100000001b3) & (2**64 - 1)
    return v

TAGS = """html head body div p span a b i u s em strong small big sub sup code kbd samp tt pre br hr img h1 h2 h3 h4 h5 h6 ul ol li dl dt dd
table thead tbody tfoot tr td th caption col colgroup script style title meta link base textarea input button select option optgroup form
label svg iframe template noscript blockquote center font address article aside details summary fieldset figcaption figure footer header
hgroup main menu nav section area embed source track wbr param noembed noframes xmp legend canvas video audio object picture g switch symbol use path rect circle
ellipse line polyline polygon clippath foreignobject stop lineargradient radialgradient progress meter""".split()
ATTRS = """id class style href src alt title width height align valign bgcolor color border cellpadding cellspacing colspan rowspan hidden
type value name placeholder checked selected disabled rel media content charset start size face action method target nowrap http-equiv
srcset download data-src data-srcset d x y rx ry cx cy r x1 y1 x2 y2 points viewbox preserveaspectratio clippathunits offset gradientunits gradienttransform
spreadmethod rows cols multiple label for min max step maxlength readonly low high optimum wrap controls autoplay muted loop poster preload""".split()
PROPS = """color background background-color font-size font-weight font-style font-family font text-align text-decoration
text-decoration-line white-space list-style list-style-type line-height text-transform visibility display float position width height
max-width min-width margin margin-top margin-right margin-bottom margin-left padding padding-top padding-right padding-bottom padding-left
border border-top border-right border-bottom border-left border-width border-top-width border-right-width border-bottom-width
border-left-width border-color border-top-color border-right-color border-bottom-color border-left-color border-style border-top-style
border-right-style border-bottom-style border-left-style border-radius box-sizing flex-direction flex-wrap flex-flow border-collapse
border-spacing vertical-align top right bottom left inset gap grid-gap row-gap grid-row-gap column-gap grid-column-gap flex flex-grow
flex-shrink flex-basis order z-index opacity justify-content align-items align-self align-content justify-items justify-self place-items
place-content place-self overflow overflow-x overflow-y clear min-height max-height grid-template-columns grid-template-rows
grid-template-areas grid-template grid-area grid-column grid-row grid-column-start grid-column-end grid-row-start grid-row-end
grid-auto-flow grid-auto-rows aspect-ratio transform color-scheme min-device-width max-device-width fill stroke
stroke-width stroke-linecap stroke-linejoin stroke-miterlimit stroke-dasharray stroke-dashoffset fill-rule clip-rule fill-opacity
stroke-opacity clip-path stop-color stop-opacity background-image background-size background-position background-repeat background-clip
-webkit-background-clip content box-shadow -webkit-box-shadow text-overflow object-fit counter-reset counter-set counter-increment""".split()
WORDS = """none block inline inline-block list-item table table-row table-cell table-row-group table-header-group table-footer-group
table-caption inline-table flex inline-flex grid inline-grid contents flow-root left right center justify start end bold bolder lighter
normal italic oblique underline line-through pre nowrap pre-wrap pre-line disc circle square decimal hidden visible collapse absolute
fixed relative static sticky uppercase lowercase capitalize auto transparent currentcolor inherit initial unset monospace courier solid
dashed dotted double groove ridge inset outset thin medium thick xx-small x-small small large x-large xx-large smaller larger border-box
content-box row column row-reverse column-reverse wrap wrap-reverse rgb rgba hsl hsla media screen all print and not only first-child
last-child link any-link root px em rem pt pc in cm mm ex ch vw vh vmin vmax separate stylesheet checkbox radio submit reset image
password file text search post _blank flex-start flex-end self-start self-end space-between space-around space-evenly stretch baseline
span repeat minmax auto-fill auto-fit dense fit-content calc -webkit-calc min max clamp translate translatex translatey translate3d scroll
clip both middle top bottom text-top text-bottom min-content max-content supports layer nth-child nth-of-type first-of-type last-of-type
only-child nth-last-child empty after enabled checked is where revert revert-layer hover pointer any-hover any-pointer fine prefers-color-scheme light prefers-reduced-motion no-preference orientation landscape portrait color-mix -webkit-any url linear-gradient
-webkit-linear-gradient radial-gradient conic-gradient repeating-linear-gradient repeating-radial-gradient deg turn grad rad to at
before ellipsis scale-down range number tel email date time datetime-local month week focus focus-visible focus-within has closest-side farthest-side closest-corner farthest-corner cover contain no-repeat repeat-x repeat-y""".split()

# more properties, each with where its value goes (P_ in apps/webcss.p) and how it is read: 1 a length, 2 a number, 3 a word that places
LENS = 'top TOP right RIGHT bottom BOTTOM left LEFT row-gap GAPR grid-row-gap GAPR column-gap GAPC grid-column-gap GAPC flex-basis BASIS min-height MINH max-height MAXH grid-auto-rows GAR'
NUMS = 'flex-grow GROW flex-shrink SHRINK order ORDER z-index Z opacity OPAC'
ALIGNS = 'justify-content JUST align-items AI align-self AS align-content AC justify-items JI justify-self JS'
PLACES = """start 1 flex-start 1 left 1 self-start 1 end 2 flex-end 2 right 2 self-end 2 center 3 space-between 4 space-around 5 space-evenly 6
stretch 7 baseline 1 normal 0 auto 0""".split()

# what the fonts can draw above ASCII, as tools/mkassets.py packs it into single bytes from 128
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'
SPECIAL = {0x2018: "'", 0x2019: "'", 0x201a: ',', 0x201b: "'", 0x201c: '"', 0x201d: '"', 0x201e: '"', 0x2032: "'", 0x2033: '"',
           0x2010: '-', 0x2011: '-', 0x2012: '-', 0x2013: '-', 0x2015: '\x84', 0x2039: '<', 0x203a: '>', 0xab: '<<', 0xa9: '(c)',
           0xae: '(R)', 0x2122: 'TM', 0x20ac: 'EUR', 0xa3: 'GBP', 0xa5: 'JPY', 0xa2: 'c', 0xb0: 'deg', 0xb1: '+/-', 0xbd: '1/2',
           0xbc: '1/4', 0xbe: '3/4', 0xdf: 'ss', 0xe6: 'ae', 0xc6: 'AE', 0x153: 'oe', 0x152: 'OE', 0xf8: 'o', 0xd8: 'O', 0x142: 'l',
           0x141: 'L', 0x111: 'd', 0x110: 'D', 0xf0: 'd', 0xd0: 'D', 0xfe: 'th', 0xde: 'Th', 0x131: 'i', 0xa7: 'S', 0xb6: 'P',
           0xa1: '!', 0xbf: '?', 0xa6: '|', 0xac: '~', 0xb5: 'u', 0x2020: '+', 0x2021: '++', 0x2030: '%.', 0x2044: '/', 0x2211: 'E',
           0x2248: '~', 0x2260: '!=', 0x2264: '<=', 0x2265: '>=', 0x221e: 'oo', 0x2191: '\x82', 0x2193: '\x83', 0x21d2: '=>',
           0x2194: '<>', 0x25b6: '\x86', 0x25ba: '\x86', 0x25c0: '<', 0x25bc: 'v', 0x25b2: '^', 0x2713: '\x87', 0x2714: '\x87',
           0x2717: 'x', 0x25cb: '\x88', 0x25cf: '\x89', 0x25a0: '\x89', 0x25aa: '\x80', 0x2023: '\x86', 0x2043: '-', 0x2212: '\x8e',
           0x2605: '*', 0x2606: '*', 0x2665: '<3', 0x2026: '\x85', 0x2014: '\x84', 0x2022: '\x80', 0xb7: '\x81', 0x2192: '\x8a',
           0xbb: '\x8b', 0xd7: '\x8c', 0xf7: '\x8d', 0x2190: '\x8f', 0x2002: ' ', 0x2003: ' ', 0x2009: ' ', 0x200a: ' ', 0x2004: ' ',
           0x2005: ' ', 0x2006: ' ', 0x2007: ' ', 0x2008: ' ', 0x202f: ' ', 0x3000: ' ', 0xad: None, 0x200b: None, 0x200c: None,
           0x200d: None, 0x200e: None, 0x200f: None, 0x2028: ' ', 0x2029: ' ', 0x2060: None, 0xfeff: None, 0xfe0f: None, 0xb4: "'",
           0xb8: ',', 0xa8: '"', 0xaf: '-', 0xb2: '2', 0xb3: '3', 0xb9: '1', 0xaa: 'a', 0xba: 'o', 0xa4: '$', 0x192: 'f',
           0x2c6: '^', 0x2dc: '~', 0x2116: 'No', 0x2103: 'C', 0x2109: 'F'}
for i, c in enumerate(EXTRA): SPECIAL.setdefault(ord(c), chr(128 + i))

def shown(cp):
    """the bytes drawn for a character: '' when nothing is, None when the fonts have nothing like it"""
    if cp in SPECIAL: return SPECIAL[cp] or ''
    d = unicodedata.normalize('NFKD', chr(cp))
    t = ''.join(c for c in d if ord(c) < 128 and ord(c) >= 32)
    if t and all(ord(c) < 128 or unicodedata.combining(c) for c in d): return t[:4]
    return None

def pack(t):
    if t == '': return 0xff
    b = t.encode('latin-1')[:4]
    return int.from_bytes(b, 'little')

COLOURS = """aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff beige f5f5dc bisque ffe4c4 black 000000
blanchedalmond ffebcd blue 0000ff blueviolet 8a2be2 brown a52a2a burlywood deb887 cadetblue 5f9ea0 chartreuse 7fff00 chocolate d2691e
coral ff7f50 cornflowerblue 6495ed cornsilk fff8dc crimson dc143c cyan 00ffff darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b
darkgray a9a9a9 darkgreen 006400 darkgrey a9a9a9 darkkhaki bdb76b darkmagenta 8b008b darkolivegreen 556b2f darkorange ff8c00
darkorchid 9932cc darkred 8b0000 darksalmon e9967a darkseagreen 8fbc8f darkslateblue 483d8b darkslategray 2f4f4f darkslategrey 2f4f4f
darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493 deepskyblue 00bfff dimgray 696969 dimgrey 696969 dodgerblue 1e90ff
firebrick b22222 floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc ghostwhite f8f8ff gold ffd700 goldenrod daa520
gray 808080 green 008000 greenyellow adff2f grey 808080 honeydew f0fff0 hotpink ff69b4 indianred cd5c5c indigo 4b0082 ivory fffff0
khaki f0e68c lavender e6e6fa lavenderblush fff0f5 lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6 lightcoral f08080
lightcyan e0ffff lightgoldenrodyellow fafad2 lightgray d3d3d3 lightgreen 90ee90 lightgrey d3d3d3 lightpink ffb6c1 lightsalmon ffa07a
lightseagreen 20b2aa lightskyblue 87cefa lightslategray 778899 lightslategrey 778899 lightsteelblue b0c4de lightyellow ffffe0
lime 00ff00 limegreen 32cd32 linen faf0e6 magenta ff00ff maroon 800000 mediumaquamarine 66cdaa mediumblue 0000cd mediumorchid ba55d3
mediumpurple 9370db mediumseagreen 3cb371 mediumslateblue 7b68ee mediumspringgreen 00fa9a mediumturquoise 48d1cc
mediumvioletred c71585 midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5 navajowhite ffdead navy 000080
oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500 orchid da70d6 palegoldenrod eee8aa palegreen 98fb98
paleturquoise afeeee palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9 peru cd853f pink ffc0cb plum dda0dd powderblue b0e0e6
purple 800080 rebeccapurple 663399 red ff0000 rosybrown bc8f8f royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460
seagreen 2e8b57 seashell fff5ee sienna a0522d silver c0c0c0 skyblue 87ceeb slateblue 6a5acd slategray 708090 slategrey 708090
snow fffafa springgreen 00ff7f steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8 tomato ff6347 turquoise 40e0d0 violet ee82ee
wheat f5deb3 white ffffff whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32""".split()

def cname(s): return re.sub(r'[^A-Z0-9]', '_', s.upper())

out = ['; apps/webgen.p: made by tools/genweb.py, do not edit. The names the page engine knows, as numbers, and its tables.']
HEADERS = 'location content-type transfer-encoding content-disposition content-length content-range content-encoding set-cookie date domain path max-age expires samesite __host- httponly'.split()
for pre, names in (('TG', TAGS), ('HA', ATTRS), ('CP', PROPS), ('KW', WORDS), ('HH', HEADERS)):
    for n in names: out.append('const %s_%s 0x%016x' % (pre, cname(n), h(n)))

fills = []   # (static, kind, [values])
ents = sorted(html.entities.name2codepoint.items())
fills.append(('WENT', 'u64', [v for n, cp in ents for v in (h(n, False), cp)]))
direct = [pack(shown(cp)) if shown(cp) is not None else 0 for cp in range(0xa0, 0x250)]
fills.append(('WCMD', 'u32', direct))
sparse = sorted(cp for cp in SPECIAL if cp >= 0x250)
fills.append(('WCMS', 'u32', [v for cp in sparse for v in (cp, pack(SPECIAL[cp] or ''))]))
cols = [(COLOURS[i], int(COLOURS[i + 1], 16)) for i in range(0, len(COLOURS), 2)]
fills.append(('WCOL', 'u64', [v for n, c in cols for v in (h(n), c)]))
pnum = {}
def prop(n):
    if n not in pnum: pnum[n] = 40 + len(pnum); out.append('const P_%s %d' % (n, pnum[n]))
    return pnum[n]
more = []
for kind, l in ((1, LENS), (2, NUMS), (3, ALIGNS)):
    l = l.split()
    for i in range(0, len(l), 2): more.append((l[i], prop(l[i + 1]), kind))
# the same by the direction of writing, which is left to right here: one side, or both
P0 = dict(MT=14, MR=15, MB=16, ML=17, PT=18, PR=19, PB=20, PL=21, W=27, H=28, MAXW=29, MINW=30)
SIDES = 'margin-inline-start ML margin-inline-end MR margin-block-start MT margin-block-end MB padding-inline-start PL padding-inline-end PR padding-block-start PT padding-block-end PB inline-size W block-size H max-inline-size MAXW min-inline-size MINW inset-inline-start LEFT inset-inline-end RIGHT'
BOTH = 'margin-inline ML MR margin-block MT MB padding-inline PL PR padding-block PT PB inset-inline LEFT RIGHT inset-block TOP BOTTOM'
l = SIDES.split()
for i in range(0, len(l), 2): more.append((l[i], P0.get(l[i + 1]) or prop(l[i + 1]), 1))
l = BOTH.split()
for i in range(0, len(l), 3): more.append((l[i], (P0.get(l[i + 1]) or prop(l[i + 1])) | (P0.get(l[i + 2]) or prop(l[i + 2])) << 16, 4))
for n in 'CLEAR OVER VALIGN ASPECT TRX TRY GTC GTR GTA GCOL GLINE GAREA GFLOW BGI BGS BGP BGR FILL STROKE STROKEW BCLIP CONT SHAD DOTS OFIT BC0 BC1 BC2 BC3 CRES CINC'.split(): prop(n)
out.append('const P_COUNT %d' % (40 + len(pnum)))
out.append('const WPL_N %d' % (len(PLACES) // 2))
out.append('const WPT_N %d' % len(more))
fills.append(('WPT', 'u64', [v for n, k, kind in more for v in (h(n), k | kind << 8)]))
fills.append(('WPL', 'u64', [v for i in range(0, len(PLACES), 2) for v in (h(PLACES[i]), int(PLACES[i + 1]))]))
css = re.sub(r'/\*.*?\*/', '', open(os.path.join(ROOT, 'apps/web.css')).read(), flags=re.S)
css = re.sub(r'\s+', ' ', css).strip().encode()
css += b' ' * (-len(css) % 8)
fills.append(('WUA', 'u64', [int.from_bytes(css[i:i + 8], 'little') for i in range(0, len(css), 8)]))
start = open(os.path.join(ROOT, 'apps/webstart.html'), 'rb').read()
out.append('const WSTART_N %d' % len(start))
start += b' ' * (-len(start) % 8)
fills.append(('WSTART', 'u64', [int.from_bytes(start[i:i + 8], 'little') for i in range(0, len(start), 8)]))
# what stands on a field the page gave no words
words = b'SubmitResetChoose fileNo file chosen'
words += b' ' * (-len(words) % 8)
fills.append(('WFW', 'u64', [int.from_bytes(words[i:i + 8], 'little') for i in range(0, len(words), 8)]))
# where words typed instead of an address are looked for: a search page that needs no scripts. One line to change
find = b'https://html.duckduckgo.com/html/?q='
out.append('const WFIND_N %d' % len(find))
find += b' ' * (-len(find) % 8)
fills.append(('WFIND', 'u64', [int.from_bytes(find[i:i + 8], 'little') for i in range(0, len(find), 8)]))
# the pieces of the page with the bookmarks and the history (apps/webshelf.p puts the lines between them)
OWN = [('HEAD', '<!doctype html><title>Bookmarks and history</title><style>body{margin:24px 28px}h1{font-size:26px;margin:0 0 6px}h2{font-size:20px;margin:26px 0 6px}p{margin:8px 0}'
                '.a{color:#5b6472}a.x{color:#8a8f98}</style><h1>Bookmarks</h1>'),
       ('A', '<p><a href="'), ('B', '">'), ('C', '</a> <span class=a>'), ('D', '</span> <a class=x href="x:'), ('COLON', ':'), ('E', '">remove</a></p>'),
       ('NONE', '<p class=a>Nothing here yet.</p>'), ('HIST', '<h2>History</h2><p><a class=x href="x:1:c">Clear the history</a></p>'), ('END', '</body></html>'),
       ('SITES', '<h2>Sites that know you</h2>'), ('SITE', '<p><span>'),
       ('SON', '<p class=a>These sites left something here to know you again, most of them so that you stay signed in. It is kept on the sealed drive when the Browser is closed.</p><p><a class=x href="x:2:0">Forget all of them</a> &nbsp; <a class=x href="x:3:0">Forget them each time the Browser is closed</a></p>'),
       ('SOFF', '<p class=a>These sites left something here to know you again. It is forgotten when the Browser is closed.</p><p><a class=x href="x:2:0">Forget all of them</a> &nbsp; <a class=x href="x:3:0">Keep it, so that you stay signed in</a></p>'),
       ('MARKS', '<h2>Bookmarks</h2>'), ('AMP', '&amp;'), ('LT', '&lt;'), ('GT', '&gt;'), ('QUOT', '&quot;')]
own, at = b'', [0]
for i, (n, t) in enumerate(OWN):
    out.append('const OW_%s %d' % (n, i)); own += t.encode(); at.append(len(own))
own += b' ' * (-len(own) % 8)
fills.append(('WOWN', 'u64', [int.from_bytes(own[i:i + 8], 'little') for i in range(0, len(own), 8)]))
fills.append(('WOWX', 'u64', at))
out.append('const WENT_N %d' % len(ents))
out.append('const WCMS_N %d' % len(sparse))
out.append('const WCOL_N %d' % len(cols))
out.append('const WUA_N %d' % len(css))
nfn = 0
calls = []
for name, kind, vals in fills:
    size = len(vals) * (8 if kind == 'u64' else 4)
    out.append('static %s %d' % (name, (size + 7) // 8 * 8))
    for a in range(0, len(vals), 200):
        out.append('fn wgen_%d' % nfn); calls.append('wgen_%d' % nfn); nfn += 1
        out.append('  t = static %s' % name)
        for i, v in enumerate(vals[a:a + 200]): out.append('  t.%s[%d] = 0x%x' % (kind, a + i, v))
        out.append('endfn')
out.append('fn wgen_init')
for c in calls: out.append('  %s()' % c)
out.append('endfn')
print('\n'.join(out))
