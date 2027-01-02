#!/usr/bin/env python3
"""The apps that live in a folder of their own: pkg/<name>/app.txt, its sources and its strings (docs/APPS.md, "Adding an app").
Nothing outside its folder names such an app: every table the desktop and the builds need is made here.
  genapps.py reg [inline]   build/appreg.p (core P-Type): NAPPS, A_<NAME> for each app, app_has, and for the apps in folders their
                            name, short name, window size, icon and colour. With `inline` also build/pkgapps.p (compact P-Type):
                            the calls into their handlers, for a build that has the apps inside the desktop (the simulator);
                            without it those calls do nothing and the apps run as programs only
  genapps.py parts          the sources of the apps in folders, in order, for an inline build
  genapps.py strings        their strings, for an inline build
  genapps.py progs          one line for each as in prog/PROGS: name app rights folder tick sources
  genapps.py prog NAME DIR  DIR/NAME.main.p (app_init, app_key, ... calling its handlers) and DIR/NAME.txt (its title and strings)
  genapps.py check          only the checks
  genapps.py new NAME ID [PREFIX]   start a folder pkg/NAME with an app that opens, says its name and counts
An app.txt holds one `key value` a line:
  id      its number, 32 to 255, never changed once released (settings and habits remember apps by number)
  name    what stands in its title bar and in the app drawer
  short   under its icon, when the name is long (optional)
  group   its heading in the app drawer: everyday, work, make, play or system (optional, everyday)
  size    width and height of its window when it opens
  icon    the number of a drawing in shell/icons.p, then what it is for: violet blue green amber rose slate teal yellow
  private what privacy mode covers of it (docs/PRIVACY.md): open (nothing in it is private), words or whole, and as what: messages, files, own, copied
          or other (optional; without it the whole window is covered)
  prefix  what its functions, constants, statics and strings all start with: <prefix>_draw, <PREFIX>_STATE, AT_<PREFIX>_HELLO
  rights  what its program may ask of the desktop, as in prog/PROGS (- for none)
  folder  the part of the user's files its file rights hold for (- for none)
  tick    how often it hears that time has passed, in 30ths of a second (0 never)
  uses    other sources it builds on, compact P-Type, by their paths: the desktop's (apps/files.p) or shared by several apps
          (media/mp3.p). In the simulator each is built in once (optional)
  raw     the same in core P-Type, taken as they are: generated tables (optional)
  prog    sources only its program has, after prog/sdk.p, where the last definition of a name wins: what is done one way inside
          the desktop (the simulator) and another way in a program, such as sound, which a program asks the sound service for
  gen     a command that makes files under build/ before anything is built, run from the top of the repository (optional)
  room    memory of the desktop that its program needs a share of, as `NAME bytes` pairs: `room VD 8388608 AMEM 33554432` for an
          app that reads picture files (VD holds the file, AMEM is the JPEG decoder's work memory). Inside the desktop the app
          uses the desktop's own (optional)
  later   names of large statics that have no memory when the program starts: it asks with late_room(a slice of one) just before it
          uses it (prog/later.p, tools/laterprog.py), and can be told that there is none left (optional)"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def pkgdir():
    """pkg/, or the folder NEOS_PKG names (tests/test_pkg.py builds with a hundred generated apps)"""
    return os.environ.get('NEOS_PKG', os.path.join(ROOT, 'pkg'))
FIRST, MAX = 32, 256
# which heading of the app drawer it stands under
GROUPS = ['everyday', 'work', 'make', 'play', 'system']
PURPOSE = ['violet', 'blue', 'green', 'amber', 'rose', 'slate', 'teal', 'yellow']
# the rights are the desktop's (tools/gendesk.py), without the two that belong to an agent's process and to the Terminal
import gendesk
RIGHTS = set(gendesk.RIGHTS) - {'ab', 'tm'}
# handler, its arguments as the desktop calls it, whether it answers
HANDLERS = {'init': 'win', 'draw': 'win x y w h', 'click': 'win hit x y', 'key': 'win c mods', 'tick': 'win', 'open': 'win ino',
            'may_close': 'win', 'leave': 'win', 'unsaved': 'win', 'frame': 'win', 'kept': 'win', 'carry': 'win id'}
END = re.compile(r'[a-z0-9]{1,7}')    # of a file's name, without the dot
NEEDED = ('init', 'draw', 'click', 'key')

def die(m): sys.exit('genapps: ' + m)

def builtin():
    """the apps the desktop itself names (apps/sdk.p): name -> number"""
    s = open(os.path.join(ROOT, 'apps', 'sdk.p')).read()
    return {k: int(v) for k, v in re.findall(r'^const (A_\w+) (\d+)', s, re.M)}

def desk_opens(base):
    """what the desktop's own apps open (prog/OPENS): [(ending, app)]"""
    out = []
    for l in open(os.path.join(ROOT, 'prog', 'OPENS'), encoding='utf-8'):
        w = l.split('#')[0].split()
        if not w: continue
        if w[0] not in base: die('prog/OPENS: the desktop has no app %s' % w[0])
        for e in w[1:]:
            if not END.fullmatch(e): die('prog/OPENS: `%s` is not the end of a file name: small letters and digits, at most 7' % e)
            out.append((e, w[0]))
    return out

# what the desktop's own apps hold, for privacy mode: how much of the window is covered, and as what kind of thing
OWN_PRIV = {'A_START': 'open', 'A_CALC': 'open', 'A_MIX': 'open', 'A_CTL': 'open', 'A_JEPA': 'open', 'A_PERS': 'open', 'A_STUDIO': 'open', 'A_RES': 'words other',
            'A_FILES': 'words files', 'A_MOVE': 'words files', 'A_DISK': 'words files', 'A_SET': 'words own', 'A_CAL': 'words own', 'A_DEV': 'words own', 'A_TASK': 'words other',
            'A_HIVE': 'words other', 'A_VEGA': 'words other', 'A_CHECK': 'words files', 'A_NOTE': 'whole own', 'A_EDIT': 'whole files', 'A_IMG': 'whole files',
            'A_TERM': 'whole other', 'A_BROWSER': 'whole other', 'A_BOX': 'whole other'}
def priv(v, who):
    w = v.split()
    kinds = {'messages': 1, 'files': 2, 'own': 3, 'copied': 4, 'other': 5}
    if w == ['open']: return 5 << 4
    if len(w) != 2 or w[0] not in ('words', 'whole') or w[1] not in kinds: die('%s: private is `open`, or `words` or `whole` and one of %s' % (who, ' '.join(kinds)))
    return kinds[w[1]] << 4 | (1 if w[0] == 'words' else 2)

def load():
    apps, PKG = [], pkgdir()
    if not os.path.isdir(PKG): return apps
    for d in sorted(os.listdir(PKG)):
        f = os.path.join(PKG, d, 'app.txt')
        if not os.path.isfile(f): continue
        a = {'dir': d, 'path': os.path.join(PKG, d), 'short': '', 'uses': '', 'raw': '', 'prog': '', 'gen': '', 'later': '', 'room': '', 'rights': '-', 'folder': '-', 'tick': '0', 'opens': '', 'private': 'whole other', 'group': 'everyday'}
        for l in open(f, encoding='utf-8'):
            l = l.split('#')[0].strip()
            if not l: continue
            k, _, v = l.partition(' ')
            a[k] = v.strip()
        for k in ('id', 'name', 'size', 'icon', 'prefix'):
            if k not in a: die('%s: no `%s` line' % (f, k))
        if not re.fullmatch(r'[a-z][a-z0-9]{1,15}', d): die('pkg/%s: a folder name is 2 to 16 small letters and digits' % d)
        a['id'] = int(a['id'])
        if not FIRST <= a['id'] < MAX: die('%s: id %d is not in %d..%d' % (f, a['id'], FIRST, MAX - 1))
        if not re.fullmatch(r'[a-z][a-z0-9]{1,7}', a['prefix']): die('%s: a prefix is 2 to 8 small letters and digits' % f)
        if not all(32 <= ord(c) < 127 for c in a['name'] + a['short']) or not 0 < len(a['name']) <= 40 or len(a['short']) > 14:
            die('%s: the name is 1 to 40 plain letters, the short name at most 14' % f)
        w, h = (int(x) for x in a['size'].split())
        if not (320 <= w <= 1600 and 240 <= h <= 1000): die('%s: size %d x %d is not a window' % (f, w, h))
        a['w'], a['h'] = w, h
        g, _, p = a['icon'].partition(' ')
        if p.strip() not in PURPOSE: die('%s: icon is a number and one of %s' % (f, ' '.join(PURPOSE)))
        if a['group'] not in GROUPS: die('%s: group is one of %s' % (f, ' '.join(GROUPS)))
        a['glyph'], a['purpose'] = int(g), PURPOSE.index(p.strip())
        for r in a['rights'].split(','):
            if r not in RIGHTS: die('%s: no right `%s` (an app in a folder may have: %s)' % (f, r, ' '.join(sorted(RIGHTS))))
        int(a['tick'])
        for e in a['opens'].split():
            if not END.fullmatch(e): die('%s: opens holds the ends of file names, small letters and digits: %s' % (f, e))
        r = a['room'].split()
        if len(r) % 2 or not all(re.fullmatch(r'[A-Z][A-Z0-9]{1,7}', n) and b.isdigit() and 8 <= int(b) <= 1 << 27 for n, b in zip(r[::2], r[1::2])):
            die('%s: room is pairs of a name and a count of bytes, 8 to 134217728' % f)
        a['statics'] = list(zip(r[::2], r[1::2]))
        a['src'] = sorted(x for x in os.listdir(a['path']) if x.endswith('.p'))
        if not a['src']: die('pkg/%s holds no .p file' % d)
        a['const'] = 'A_' + d.upper()
        apps.append(a)
    apps.sort(key=lambda a: a['id'])
    return apps

def strings(a):
    f = os.path.join(a['path'], 'strings.txt')
    if not os.path.isfile(f): return []
    return [l for l in open(f, encoding='utf-8').read().splitlines() if l.strip() and not l.startswith('#')]

def handlers(a):
    """which handlers its sources bring, and every name they define"""
    have, names = set(), []
    for s in a['src']:
        for l in open(os.path.join(a['path'], s), encoding='utf-8'):
            m = re.match(r'(fn|const|static)\s+([A-Za-z_][\w.]*)', l)
            if m: names.append((m[1], m[2], s))
    for kind, n, s in names:
        if kind == 'fn' and n.startswith(a['prefix'] + '_') and n[len(a['prefix']) + 1:] in HANDLERS: have.add(n[len(a['prefix']) + 1:])
    return have, names

def taken():
    """the first part, up to the _, of every name the desktop and its libraries define"""
    t = set()
    pl = os.environ.get('PTYPE', os.path.join(ROOT, '..', 'P-Language'))
    fs = [os.path.join(ROOT, d, f) for d in ('apps', 'shell', 'prog', 'ai', 'sim', 'boot', 'gpu') for f in sorted(os.listdir(os.path.join(ROOT, d))) if f.endswith('.p')]
    fs += [os.path.join(pl, 'lib', f) for f in ('fx.p', 'uw.p', 'lm.p', 'rx.p')]
    for f in fs:
        if not os.path.isfile(f): continue
        for m in re.finditer(r'^(?:fn|const|static)\s+([A-Za-z][A-Za-z0-9]*)_', open(f, encoding='utf-8', errors='replace').read(), re.M): t.add(m[1].lower())
    return t

def check(apps):
    base = builtin()
    used = taken()
    ids, pre, cn, ext = {v: k for k, v in base.items()}, {}, dict(base), {}
    for e, n in desk_opens(base):
        if e in ext: die('prog/OPENS: files called .%s are claimed by both %s and %s' % (e, ext[e], n))
        ext[e] = n
    for a in apps:
        w = 'pkg/%s' % a['dir']
        if a['id'] in ids: die('%s: id %d is taken by %s' % (w, a['id'], ids[a['id']]))
        ids[a['id']] = w
        if a['prefix'] in pre: die('%s: prefix %s is taken by %s' % (w, a['prefix'], pre[a['prefix']]))
        pre[a['prefix']] = w
        if a['prefix'] in used: die('%s: the desktop has names that start with %s_ already; choose another prefix' % (w, a['prefix']))
        if a['const'] in cn: die('%s: the desktop has an app called %s already' % (w, a['const']))
        cn[a['const']] = a['id']
        have, names = handlers(a)
        for e in a['opens'].split():
            if e in ext: die('files called .%s are claimed by both %s and %s' % (e, ext[e], w))
            if 'open' not in have: die('%s: opens files and has no function %s_open' % (w, a['prefix']))
            ext[e] = w
        for h in NEEDED:
            if h not in have: die('%s: no function %s_%s' % (w, a['prefix'], h))
        # one name space for the whole desktop when the apps are built into it: every app keeps to its prefix
        for kind, n, s in names:
            ok = n.startswith(a['prefix'] + '_') if kind == 'fn' else n.startswith(a['prefix'].upper() + '_')
            if not ok: die('%s/%s: %s %s does not start with %s_' % (w, s, kind, n, a['prefix'] if kind == 'fn' else a['prefix'].upper()))
        for l in strings(a):
            k = l.split('|')[0]
            if '|' not in l or not k.startswith(a['prefix'].upper() + '_'): die('%s/strings.txt: `%s` does not start with %s_' % (w, k, a['prefix'].upper()))
        for u in a['uses'].split():
            if not os.path.isfile(os.path.join(ROOT, u)): die('%s: uses %s, which is not there' % (w, u))
        for u in a['raw'].split():
            # a generated file is made by `gen`, later than this check
            if not u.startswith('build/') and not os.path.isfile(os.path.join(ROOT, u)): die('%s: raw %s is not there' % (w, u))

def st(d, b='b', ind='    '):
    d = d + b'\0' * (-len(d) % 8)
    return ['%sst64 %s %d 0x%x' % (ind, b, j // 8, int.from_bytes(d[j:j + 8], 'little')) for j in range(0, len(d), 8)]

def gen(apps):
    for a in apps:
        if a['gen'] and subprocess.run(a['gen'], shell=True, cwd=ROOT).returncode: die('pkg/%s: `%s` failed' % (a['dir'], a['gen']))

def shared(apps):
    """what the apps use beyond their folders and the desktop does not hold already, each once: for a build with the apps inside"""
    have = {'apps/' + l.strip() for l in open(os.path.join(ROOT, 'apps', 'PARTS'))}
    out = []
    for a in apps:
        for u in ['raw:' + u for u in a['raw'].split()] + a['uses'].split():
            if u not in have and u not in out and 'raw:' + u not in have: out.append(u)
    return out

def reg(apps, inline):
    base = builtin()
    top = max(list(base.values()) + [a['id'] for a in apps]) + 1
    o = ['; generated by tools/genapps.py from apps/sdk.p and pkg/*/app.txt. Do not edit.',
         '; one more than the highest app number; numbers in between may be free (app_has)', 'const NAPPS %d' % top,
         '; no app has this number or a higher one, whatever is added: tables and click ranges are this wide', 'const APP_MAX %d' % MAX,
         'const APP_FIRST_PKG %d' % FIRST, '; a text number from here on is the name of an app in a folder (shell/text.p)', 'const T_PKG0 65536']
    o += ['const %s %d' % (a['const'], a['id']) for a in apps]
    o += ['; 1 when app a exists. The window of a file job (A_MOVE) has an app number and is nothing to start: it is in no list of apps',
          'fn app_has a:i64 -> i64', '  if eq a %d' % base['A_MOVE'], '    ret 0', '  end', '  if ult a %d' % (max(base.values()) + 1), '    ret 1', '  end']
    for a in apps: o += ['  if eq a %d' % a['id'], '    ret 1', '  end']
    o += ['  ret 0', 'endfn']
    def num(fn, f, dflt):
        r = ['fn %s a:i64 -> i64' % fn]
        for a in apps: r += ['  if eq a %d' % a['id'], '    ret %d' % f(a), '  end']
        return r + ['  ret %d' % dflt, 'endfn']
    # the app in a folder whose picture is glyph a, or 0 (the first one, where two share a picture)
    seen = {}
    for a in apps: seen.setdefault(a['glyph'], a['id'])
    o += ['fn pkg_of_glyph a:i64 -> i64'] + [l for g, i in sorted(seen.items()) for l in ('  if eq a %d' % g, '    ret %d' % i, '  end')] + ['  ret 0', 'endfn']
    o += num('pkg_size', lambda a: a['w'] << 16 | a['h'], 0) + num('pkg_glyph', lambda a: a['glyph'], 0) + num('pkg_purpose', lambda a: a['purpose'], 0) + num('pkg_group', lambda a: 1 + GROUPS.index(a['group']), 1)
    # 1 when it keeps what it shows (apps/keep.p)
    o += num('pkg_keeps', lambda a: 1 if 'kept' in handlers(a)[0] else 0, 0)
    # what privacy mode covers of an app (apps/priv.p): kind << 4 | 0 nothing, 1 its words, 2 the whole window. Who says nothing is covered whole
    pv = dict(OWN_PRIV)
    for n in pv:
        if n not in base: die('OWN_PRIV: the desktop has no app %s' % n)
    o += ['fn app_priv a:i64 -> i64'] + [l for i, v in [(base[n], v) for n, v in pv.items()] + [(a['id'], a['private']) for a in apps] for l in ('  if eq a %d' % i, '    ret %d' % priv(v, i), '  end')] + ['  ret %d' % priv('whole other', 0), 'endfn']
    # which app opens a file whose name ends in these letters (the first one highest); 0 when none of these does
    o += ['fn pkg_opens k:i64 -> i64']
    for e, i in [(e, base[n]) for e, n in desk_opens(base)] + [(e, a['id']) for a in apps for e in a['opens'].split()]:
        o += ['  if eq k 0x%x' % int.from_bytes(e.encode(), 'big'), '    ret %d' % i, '  end']
    o += ['  ret 0', 'endfn']
    # the name into TXT, like text() does; short: the one for under an icon
    for fn, key in (('pkg_text', 'name'), ('pkg_short', 'short')):
        o += ['fn %s a:i64 -> i64' % fn, '  b = static TXT', '  n = 0']
        for a in apps:
            d = (a[key] or a['name']).encode()
            o += ['  if eq a %d' % a['id']] + st(d) + ['    n = %d' % len(d), '  end']
        o += ['  ret n', 'endfn']
    open(os.path.join(ROOT, 'build', 'appreg.p'), 'w').write('\n'.join(o) + '\n')
    # the handlers: 1 when app a is one of these and was called
    c = ['; generated by tools/genapps.py from pkg/*/app.txt. Do not edit.']
    sig = {'draw': 'win:i64 x:i64 y:i64 w:i64 h:i64 a:i64', 'click': 'win:i64 hit:i64 x:i64 y:i64 a:i64', 'key': 'win:i64 c:i64 mods:i64 a:i64',
           'tick': 'win:i64 a:i64', 'init': 'win:i64 a:i64', 'open': 'win:i64 ino:i64 a:i64', 'leave': 'win:i64 a:i64',
           'may_close': 'win:i64 a:i64', 'unsaved': 'win:i64 a:i64', 'frame': 'win:i64 a:i64', 'kept': 'win:i64 a:i64', 'carry': 'win:i64 id:i64 a:i64'}
    for h, args in sig.items():
        ans = h in ('may_close', 'unsaved')
        c += ['fn pkg_%s %s -> i64' % (h, args)]
        for a in apps if inline else []:
            if h not in handlers(a)[0]: continue
            call = '%s_%s(%s)' % (a['prefix'], h, ', '.join(HANDLERS[h].split()))
            if ans: c += ['  if a == %d' % a['id'], '    ret %s' % call, '  end']
            else: c += ['  if a == %d' % a['id'], '    ' + call, '    ret 1', '  end']
        c += ['  ret %d' % (1 if h == 'may_close' else 0), 'endfn']
    open(os.path.join(ROOT, 'build', 'pkgapps.p'), 'w').write('\n'.join(c) + '\n')

def rel(p): return os.path.relpath(p, ROOT)

def prog(apps, name, out):
    a = next((a for a in apps if a['dir'] == name), None)
    if a is None: die('no pkg/%s' % name)
    have, p = handlers(a)[0], a['prefix']
    o = ['; generated by tools/genapps.py: pkg/%s as a program of its own' % name] + ['static %s %s' % x for x in a['statics']] + [
         'fn app_init win:i64', '  %s_init(win)' % p, 'endfn',
         'fn app_key win:i64 c:i64 mods:i64', '  %s_key(win, c, mods)' % p, 'endfn',
         'fn app_click win:i64 hit:i64 x:i64 y:i64', '  %s_click(win, hit, x, y)' % p, 'endfn',
         'fn app_draw win:i64 w:i64 h:i64', '  %s_draw(win, 0, 0, w, h)' % p, 'endfn']
    if 'tick' in have: o += ['fn app_tick win:i64', '  n = ticks_since()', '  for i 0 n', '    %s_tick(win)' % p, '  end', 'endfn']
    if 'frame' in have: o += ['fn app_frame win:i64', '  %s_frame(win)' % p, 'endfn']
    if 'open' in have: o += ['fn app_open win:i64 ino:i64', '  %s_open(win, ino)' % p, 'endfn']
    if 'carry' in have: o += ['fn app_drag win:i64 id:i64', '  %s_carry(win, id)' % p, 'endfn']
    bye = ['  %s_leave(win)' % p] if 'leave' in have else []
    if 'kept' in have:
        o += ['fn app_tab win:i64 op:i64 s:i64 t:i64', '  kp_ev(win, op, s, t)', 'endfn', 'fn kp_app win:i64', '  %s_kept(win)' % p, 'endfn']
        bye += ['  kp_bye(win)']
    if bye: o += ['fn app_leave win:i64', *bye, 'endfn']
    if 'may_close' in have: o += ['fn app_may_close win:i64 -> i64', '  ret %s_may_close(win)' % p, 'endfn']
    if 'unsaved' in have: o += ['fn app_unsaved win:i64 -> i64', '  ret %s_unsaved(win)' % p, 'endfn']
    open(os.path.join(out, name + '.main.p'), 'w').write('\n'.join(o) + '\n')
    f = os.path.join(out, name + '.later')
    if a['later']: open(f, 'w').write(a['later'] + '\n')
    elif os.path.exists(f): os.remove(f)
    open(os.path.join(out, name + '.txt'), 'w', encoding='utf-8').write('\n'.join(['TITLE|' + a['name']] + strings(a)) + '\n')

SAMPLE = """; pkg/%(n)s: %(N)s. Every name here starts with %(p)s_ (functions) or %(P)s_ (constants, statics, strings): tools/genapps.py checks it.
; State lives in the window's cells (as_get, as_set: 128 for each window) or in statics of its own.
const %(P)s_COUNT 0

fn %(p)s_init win:i64
  as_set(win, %(P)s_COUNT, 0)
endfn

; where everything is: a row of tools, 1 the greeting, 2 the number. In Edit layout the person moves, resizes and hides these (apps/frame.p)
fn %(p)s_places
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 4, 4)
  i = fm_tools()
  hot_set(1)
  i = fm_tool(1, 130, 83 << 16 | AT_%(P)s_MORE)
  el_close()
  i = fm_part(1, 200, 500, 76)
  el(i, EC_GROW, 1)
  i = fm_part(2, 200, 500, 60)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
endfn

fn %(p)s_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  %(p)s_places()
  fm_solve(A_%(N2)s, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_%(N2)s, win)
  i = fm_at(1)
  if fm_w(i) != 0
    dk(F_H2, fm_x(i), fm_y(i), AT_%(P)s_HELLO, th_ink())
    fm_word(F_BODY, fm_x(i), fm_y(i) + 48, AT_%(P)s_HINT, fit(fm_w(i), th_muted()))
  end
  i = fm_at(2)
  if fm_w(i) != 0
    nw = dnum(F_H1, fm_x(i), fm_y(i), as_get(win, %(P)s_COUNT), th_ink())
  end
endfn

fn %(p)s_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    as_set(win, %(P)s_COUNT, as_get(win, %(P)s_COUNT) + 1)
  end
endfn

fn %(p)s_key win:i64 c:i64 mods:i64
  if c == 13
    as_set(win, %(P)s_COUNT, as_get(win, %(P)s_COUNT) + 1)
  end
endfn
"""

def new(name, i, p=None):
    d = os.path.join(pkgdir(), name)
    if os.path.exists(d): die('pkg/%s is there already' % name)
    p = p or name[:8]
    apps = load()
    if p in taken() or any(a['prefix'] == p for a in apps): die('names that start with %s_ exist already: give another prefix, `genapps.py new %s %s <prefix>`' % (p, name, i))
    if any(a['id'] == int(i) for a in apps) or not FIRST <= int(i) < MAX: die('number %s is taken or not in %d..%d' % (i, FIRST, MAX - 1))
    os.makedirs(d)
    v = {'n': name, 'N': name.capitalize(), 'p': p, 'P': p.upper(), 'N2': name.upper()}
    open(os.path.join(d, 'app.txt'), 'w').write('id %d\nname %s\nsize 640 420\nicon 70 slate\nprefix %s\nrights -\nfolder -\ntick 0\n' % (int(i), v['N'], p))
    open(os.path.join(d, name + '.p'), 'w').write(SAMPLE % v)
    open(os.path.join(d, 'strings.txt'), 'w').write('%(P)s_HELLO|%(N)s\n%(P)s_HINT|Press the button, or Enter.\n%(P)s_MORE|One more\n' % v)
    open(os.path.join(d, 'tips.txt'), 'w').write('about|Says what %(N)s is for, on its tile and its title bar.\n1|Says what this button does.\n' % v)
    check(load())
    print('pkg/%s made. Build and look: tools/build_sim.sh, python3 tests/test_pkg.py' % name)

if __name__ == '__main__':
    m = sys.argv[1] if len(sys.argv) > 1 else 'check'
    if m == 'new': new(*sys.argv[2:5]); sys.exit()
    apps = load(); check(apps)
    if m == 'reg':
        os.makedirs(os.path.join(ROOT, 'build'), exist_ok=True); gen(apps); reg(apps, sys.argv[2:] == ['inline'])
    elif m == 'parts':
        # a line `raw:path` is core P-Type and goes in as it is
        print('\n'.join(shared(apps) + [rel(os.path.join(a['path'], s)) for a in apps for s in a['src']]))
    elif m == 'strings':
        print('\n'.join(l for a in apps for l in strings(a)))
    elif m == 'progs':
        for a in apps:
            print(a['dir'], a['const'], a['rights'], a['folder'], a['tick'], ' '.join(['raw:' + u for u in a['raw'].split()] + a['uses'].split() + (['apps/keep.p'] if 'kept' in handlers(a)[0] else []) + [rel(os.path.join(a['path'], s)) for s in a['src']] + (['prog:prog/tabs.p'] if 'kept' in handlers(a)[0] else []) + ['prog:' + u for u in a['prog'].split() + ['prog/later.p'] * bool(a['later'])]))
    elif m == 'prog': prog(apps, sys.argv[2], sys.argv[3])
    elif m != 'check': die(__doc__)
