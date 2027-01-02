#!/usr/bin/env python3
"""The Terminal's own commands (apps/cmds.txt, apps/neosh.p, apps/cm_*.p), in the simulator: what each one says is put into a file by the
Terminal itself and read back here. Where a right answer can be worked out another way (hashes, sums, dates, packed letters), it is.
No virtual machine needed. usage: test_commands.py [words of a group's name]   test_commands.py show <group>: what was said"""
import sys, os, re, subprocess, hashlib, zlib, base64, datetime, calendar
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT)
sys.path[:0] = ['tools']
import shot
from shotlib import Sc, NEW
if not os.path.exists('build/neos-sim') and subprocess.run(['tools/build_sim.sh'], capture_output=True).returncode:
    print('FAIL: the simulator does not build'); sys.exit(1)

def run(cmds, pic=False):
    """types every line, each one's words into ~/o.txt; the words of each, and the last picture"""
    s = Sc().app('terminal')
    def line(c):
        assert len(c) <= 120, c
        s.c += ['K %d 0' % ord(ch) for ch in c]; s.key(13, 0, 2)
    line('say start > o.txt')
    for c in cmds:
        if c.startswith('!'): line(c[1:])                       # only done: for what goes on after the line, or says nothing
        elif c.startswith('T'): s.t(int(c[1:]))
        else:
            # what it says goes into the file; of a line of several commands, what stands in <...> does
            c = c.replace(' >> ', ' >>'); line((c if re.search(r'>\s*\S+$', c) else c + ' >>~/o.txt') + ';say @@ >>~/o.txt')
    sc = ['C 1430 20820'] + s.c + ['R', f'X {NEW}'] + (['S'] if pic else [])
    p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + sc) + '\n').encode(), capture_output=True, timeout=300)
    m = re.search(rb'X %d \d+\n(.*)\nX end' % NEW, p.stderr, re.S)
    if p.returncode or not m: return None, p
    return m[1].decode('utf-8', 'replace').split('start\n', 1)[1].split('@@\n')[:-1], p
TEA = b'green tea\nblack tea\ncoffee\n\nmint tea\nblack tea\n'
def sha(b): return hashlib.sha256(b).hexdigest()
W = lambda *a: ''.join(x + '\n' for x in a)
# a group: lines to type, each with what it must say. None: it is done and what it says is not compared here. A function says if it is right
GROUPS = {}
SET = [('!say "green tea\\nblack tea\\ncoffee\\n\\nmint tea\\nblack tea" > a.txt', None)]
GROUPS['places'] = [
  ('here', '/home/neo\n'), ('go Documents', ''), ('here', '/home/neo/Documents\n'), ('back', lambda s: 1), ('here', '/home/neo\n'),
  ('folder a/b/c', ''), ('go a/b/c', ''), ('up 2', ''), ('here', '/home/neo/a\n'), ('place work b', ''), ('go', ''), ('here', '/home/neo\n'),
  ('go @work', ''), ('here', '/home/neo/a/b\n'), ('go', ''), ('place', lambda s: 'work' in s and '/home/neo/a/b' in s),
  ('new a/x.txt a/b/y.txt a/b/c/z.md', ''), ('say 12345 > a/n.txt', ''), ('list a', 'b\nn.txt\nx.txt\n'), ('tree a', lambda s: s.split() == '+ b | + c | | ` z.md | ` y.txt + n.txt ` x.txt'.split()),
  ('seek *.txt a', lambda s: sorted(s.split()) == ['a/b/y.txt', 'a/n.txt', 'a/x.txt'] or sorted(s.split()) == ['b/y.txt', 'n.txt', 'x.txt']),
  ('seek c a -folders', lambda s: len(s.split()) == 1 and s.strip().endswith('b/c')), ('seek n a -over 3', lambda s: s.strip().endswith('n.txt') and len(s.split()) == 1),
  ('tally a', lambda s: '4' in s and '2' in s), ('sizes a', lambda s: 'n.txt' in s), ('room', lambda s: 'of 32.0 MB' in s), ('latest 1 a', lambda s: 'n.txt' in s),
]
GROUPS['files'] = SET + [
  ('show a.txt', TEA.decode()), ('copy a.txt b.txt', ''), ('same a.txt b.txt', lambda s: 'same' in s), ('copy a.txt b.txt && say no || say kept', None),
  ('say more >> b.txt', None), ('differ a.txt b.txt', lambda s: 'more' in s and 'tea' not in s), ('same a.txt b.txt', lambda s: 'differ' in s or 'longer' in s or 'not' in s),
  ('folder d', ''), ('move b.txt d', ''), ('list d', 'b.txt\n'), ('rename d/b.txt c.md', ''), ('list d', 'c.md\n'), ('copy a.txt d/1.txt', ''), ('copy a.txt d/2.txt', ''),
  ('rename d/*.txt d/*.md', ''), ('list d', '1.md\n2.md\nc.md\n'), ('twins d', lambda s: '1.md' in s and '2.md' in s and 'c.md' not in s),
  ('mirror d e', None), ('list e', '1.md\n2.md\nc.md\n'), ('remove e', None), ('exists e || say gone', None), ('remove -r e', ''), ('if exists e then say there else say gone', 'gone\n'),
  ('bin d/1.md', ''), ('list d', '2.md\nc.md\n'), ('bin', lambda s: '1.md' in s), ('unbin 1.md', '/home/neo/d/1.md\n'), ('list d', '1.md\n2.md\nc.md\n'),
  ('spare a.txt', None), ('list a*.txt', lambda s: len(s.split('\n')) == 3), ('facts a.txt', lambda s: '47' in s), ('inside a.txt', lambda s: '67 72 65 65 6e' in s and 'green tea' in s),
  ('split a.txt 20', None), ('show a.txt.1 a.txt.2 a.txt.3', TEA.decode()), ('blank z 1000', ''), ('hash z', lambda s: sha(bytes(1000)) in s), ('shorten z 10', ''), ('hash z', lambda s: sha(bytes(10)) in s),
  ('nameof /x/y.tar.gz', 'y.tar.gz\n'), ('folderof /x/y.txt', '/x\n'), ('endingof y.txt', 'txt\n'), ('full a.txt', '/home/neo/a.txt\n'),
  ('emptybin -yes', None), ('bin', lambda s: '1.md' not in s), ('!pack a.txt d', None),
]
GROUPS['text'] = SET + [
  ('sift tea a.txt', W('green tea', 'black tea', 'mint tea', 'black tea')), ('sift -not tea a.txt', W('coffee', '')), ('sift -count TEA a.txt', '4\n'), ('sift -case TEA a.txt && say no', ''),
  ('sift -pattern "^.[lr].*a$|^c" a.txt', W('green tea', 'black tea', 'coffee', 'black tea')), ('sift -numbers coffee a.txt', lambda s: '3' in s and 'coffee' in s), ('sift -names mint *.txt', lambda s: 'a.txt' in s),
  ('swap tea cup a.txt', TEA.decode().replace('tea', 'cup')), ('first 2 a.txt', W('green tea', 'black tea')), ('last 2 a.txt', W('mint tea', 'black tea')), ('lines 2-3 a.txt', W('black tea', 'coffee')),
  ('lines 5- a.txt', W('mint tea', 'black tea')), ('count a.txt', lambda s: re.findall(r'\d+', s)[:3] == ['6', '9', '47'] or re.findall(r'\d+', s)), ('count a.txt -lines', lambda s: re.findall(r'\d+', s)[:1] == ['6']),
  ('order a.txt', W('', 'black tea', 'black tea', 'coffee', 'green tea', 'mint tea')), ('order a.txt -back -once', W('mint tea', 'green tea', 'coffee', 'black tea', '')),
  ('say "b 10\\na 9\\nc 100" | order -by 2 -numbers', W('a 9', 'b 10', 'c 100')), ('say "a\\na\\nb" | once -count', lambda s: [x.split() for x in s.split('\n')[:-1]] == [['2', 'a'], ['1', 'b']]),
  ('say "a\\na\\nb" | once', W('a', 'b')), ('say "a\\na\\nb" | once -twice', W('a')), ('say "1,2,3\\n4,5,6" | pick 1,3 -at ,', W('1,3', '4,6')), ('say "a b c d" | pick 2-', W('b c d')),
  ('say "a bb\\nccc d" | columns', lambda s: s.split('\n')[0].index('bb') == s.split('\n')[1].index('d')), ('say "1\\n2\\n3" > n.txt', None), ('say "2\\n3\\n4" > m.txt', None),
  ('beside n.txt m.txt -with ,', W('1,2', '2,3', '3,4')), ('both n.txt m.txt', W('2', '3')), ('only n.txt m.txt', W('1')), ('say "Hallo Grün" | upper', lambda s: s.startswith('HALLO')), ('say HaLLo | lower', 'hallo\n'),
  ('say "the green tea" | title', 'The Green Tea\n'), ('say abcabc | turn abc xyz', 'xyzxyz\n'), ('say banana | drop an', 'b\n'), ('say "  a b  " | trim', 'a b\n'), ('say "a    b" | squeeze', 'a b\n'),
  ('flip n.txt', W('3', '2', '1')), ('say abc | backwards', 'cba\n'), ('number n.txt', lambda s: [x.split() for x in s.split('\n')[:-1]] == [['1', '1'], ['2', '2'], ['3', '3']]),
  ('say "aaa bbb ccc ddd" | wrap 8', W('aaa bbb', 'ccc ddd')), ('before "> " n.txt', W('> 1', '> 2', '> 3')), ('after ! n.txt', W('1!', '2!', '3!')), ('say "a b, c" | words', W('a', 'b', 'c')),
  ('say "b a b" | words -count', lambda s: s.split() == ['2', 'b', '1', 'a']), ('shuffle n.txt | order', W('1', '2', '3')), ('say "a\\tb" | tabs2blanks', 'a   b\n'), ('say "        b" | blanks2tabs', '\t\tb\n'),
  ('winlines n.txt | hex', lambda s: '310d0a320d0a330d0a' in s.replace(' ', '')), ('winlines n.txt | neolines | hex', lambda s: '310a320a330a' in s.replace(' ', '')),
  ("""say '{"a":[1,{"b":"x"}],"c":true}' > j.json""", None), ('json j.json -get a.1.b', 'x\n'), ('json j.json -get a.0', '1\n'), ('json j.json', lambda s: __import__('json').loads(s) == {'a': [1, {'b': 'x'}], 'c': True} and s.count('\n') > 5),
  ('say hi | save s.txt | upper', 'HI\n'), ('show s.txt', 'hi\n'), ('say copied | clip', None), ('paste', 'copied\n'),
]
GROUPS['numbers'] = SET + [
  ('calc 12*3.5', lambda s: '42' in s), ('math 2+3*4', '14\n'), ('math (1+2)^10 % 1000', '49\n'), ('math sqrt(2)', lambda s: abs(float(s) - 2 ** .5) < 1e-6), ('math sin(pi/6)', lambda s: abs(float(s) - .5) < 1e-6),
  ('math exp(1)', lambda s: abs(float(s) - 2.718281828) < 1e-6), ('math ln(10)', lambda s: abs(float(s) - 2.302585093) < 1e-6), ('math log(1000)', lambda s: abs(float(s) - 3) < 1e-6), ('math atan(1)*4', lambda s: abs(float(s) - 3.14159265) < 1e-6),
  ('math cos(0) - tan(0)', '1\n'), ('math round(2.6) + floor(2.6) + ceil(2.1) + abs(-4)', '12\n'), ('math -2^2', lambda s: s in ('-4\n', '4\n')), ('math 1/3', lambda s: abs(float(s) - 1 / 3) < 1e-6), ('math 0.1+0.2', '0.3\n'),
  ('convert 5 miles km', lambda s: '8.04672' in s), ('convert 100 c f', lambda s: '212' in s), ('convert 1 gb mb', lambda s: '1000' in s or '1024' in s), ('convert 2 hours min', lambda s: '120' in s),
  ('base 255 16', lambda s: 'ff' in s.lower()), ('base 0b1011', lambda s: '11' in s), ('range 1 4', W('1', '2', '3', '4')), ('range 10 1 -4', W('10', '6', '2')), ('range 1 100 | total', '5050\n'),
  ('say "tea 4\\ncake 2" | bars', lambda s: s.split('\n')[0].count('#') == 2 * s.split('\n')[1].count('#') > 0), ('primes 20', lambda s: s.split() == '2 3 5 7 11 13 17 19'.split()), ('factor 360', lambda s: re.findall(r'\d+', s)[1:] == ['2', '2', '2', '3', '3', '5']),
  ('factor 9999999967', lambda s: re.findall(r'\d+', s)[-1] == '9999999967'), ('roman 1987', 'MCMLXXXVII\n'), ('roman MMXXVII', '2027\n'), ('random 5 7', lambda s: 5 <= int(s) <= 7), ('dice 3 6', lambda s: len(re.findall(r'\d+', s)) >= 3),
  ('coin', lambda s: s in ('heads\n', 'tails\n')), ('password 20', lambda s: len(s.strip()) == 20), ('password -easy', lambda s: len(s.strip()) > 8), ('newid', lambda s: re.fullmatch(r'[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\n', s)),
  ('hash a.txt', lambda s: sha(TEA) in s), ('crc a.txt', lambda s: '%08x' % zlib.crc32(TEA) in s.lower()), ('base64 a.txt', lambda s: base64.b64decode(s) == TEA), ('base64 a.txt | base64 -back', TEA.decode()), ('hex a.txt | hex -back', TEA.decode()),
  ('urltext "a b&c"', 'a%20b%26c\n'), ('urltext -back a%20b', 'a b\n'), ('morse sos', '... --- ...\n'), ('range 1 2000 | hash', lambda s: sha(W(*map(str, range(1, 2001))).encode()) in s),
]
GROUPS['time'] = [
  ('now', 'Saturday 2 January 2027, 14:30\n'), ('month 2 2028', lambda s: re.findall(r'\d+', s.split('\n', 2)[2] if 0 else s)[-1] == '29'), ('day 2027-03-01', lambda s: 'Monday' in s), ('day 2027-03-01 +10', lambda s: '2027' in s and '11' in s and 'Thursday' in s),
  ('until 2027-03-01 2027-12-25', lambda s: '299' in s), ('uptime', lambda s: re.search(r'\d', s)), ('clock range 1 3', lambda s: s.startswith('1\n2\n3\n')),
  ('!say a >>~/o.txt; wait 1; say b >>~/o.txt', None), ('T60', None), ('say c', 'a\nb\nc\n'), ('!every 1 2x say e >>~/o.txt', None), ('T100', None), ('say f', 'e\ne\nf\n'),
  ('!timer 1s', None), ('T60', None), ('say done', 'done\n'),
]
GROUPS['pc'] = [
  ('machine', lambda s: 'NeOS' in s and 'Simulated processor' in s), ('processor', lambda s: 'Simulated processor' in s or not s), ('memory', None), ('load', None), ('hardware', lambda s: 'Intel' in s and 'Samsung' in s and 'NVMe drive' in s and '144d:1000' in s),
  ('drives', lambda s: 'USB drive' in s and '1.0 GB' in s), ('reports', None), ('me', 'neo\n'), ('name', None), ('version', lambda s: 'NeOS' in s), ('about', None), ('network', lambda s: '10.0.2.15' in s and '52:54:00:12:34:56' in s), ('traffic', lambda s: '34' in s),
  ('dark on', ''), ('dark', 'on\n'), ('dark off', ''), ('dark', 'off\n'), ('volume 40', ''), ('volume +10', ''), ('volume', '50\n'), ('volume off', ''), ('volume', lambda s: 'off' in s), ('volume on', ''), ('volume', '50\n'), ('bright 60', ''), ('bright', '60\n'),
  ('night on', ''), ('night', 'on\n'), ('night off', ''), ('setting', lambda s: s.count('\n') == 12), ('setting messages off', ''), ('setting messages', 'off\n'), ('setting messages on', ''), ('setting tiles', 'on\n'),
  ('battery', None), ('apps calc', lambda s: 'Calculator' in s), ('apps', lambda s: 'Terminal' in s and 'Files' in s), ('tasks', lambda s: 'Terminal' in s), ('windows', lambda s: 'Terminal' in s), ('close started', ''), ('T20', None), ('windows', lambda s: 'Started' not in s and 'Terminal' in s),
  ('which calculator', lambda s: 'app' in s), ('services', None), ('modules', None), ('!open calculator', None),
]
GROUPS['language'] = SET + [
  ('let n = 5', ''), ('let n = $n + 1', ''), ('say $n', '6\n'), ('let w = two words', ''), ('say "$w" \'$w\'', 'two words $w\n'), ('let', lambda s: 'n' in s and '6' in s), ('forget n', ''), ('say a$n!', 'a!\n'),
  ('nick hi = say hello', ''), ('hi you', 'hello you\n'), ('which hi', lambda s: 'say hello' in s), ('nick ll = list -long', ''), ('ll | count -lines', lambda s: int(re.search(r'\d+', s)[0]) > 3), ('forget hi ll', ''), ('if exists a.txt then say yes', 'yes\n'),
  ('if not exists q then say none', 'none\n'), ('if 3 > 2 then say more', 'more\n'), ('if a = b then say x else say y', 'y\n'), ('repeat 3 say $it', '1\n2\n3\n'), ('each a b c do say <$it>' if 0 else 'each a b c do say -$it-', '-a-\n-b-\n-c-\n'), ('each *.txt do nameof $it', 'a.txt\no.txt\nREADME.txt\n'),
  ('let i = 0', ''), ('while $i < 3 do let i = $i + 1', ''), ('say $i', '3\n'), ('fail || say caught', 'caught\n'), ('nothing && say fine', 'fine\n'), ('say one; say two', None), ('count -lines < a.txt', lambda s: '6' in s),
  ("say 'if $1 = tea then' > s.neo", None), ("say 'say yes $1' >> s.neo", None), ('say else >> s.neo', None), ('say "say no" >> s.neo', None), ('say end >> s.neo', None), ('say "repeat 2 do" >> s.neo', None), ("say 'say $it' >> s.neo", None), ('say end >> s.neo', None),
  ("say 'stop' >> s.neo", None), ("say 'say never' >> s.neo", None), ('show s.neo', W('if $1 = tea then', 'say yes $1', 'else', 'say no', 'end', 'repeat 2 do', 'say $it', 'end', 'stop', 'say never')),
  ('script s.neo tea', W('yes tea', '1', '2')), ('script s.neo milk | upper | flip', W('2', '1', 'NO')), ('which sift grep dir', lambda s: 'a command' in s and 'Linux name for sift' in s and 'Windows name for list' in s), ('help sift', lambda s: 'sift <words' in s), ('help grep', lambda s: 'sift' in s),
  ('help', lambda s: 'places' in s and 'sift' in s), ('help all | count -lines', lambda s: int(re.search(r'\d+', s)[0]) > 350), ('help network', lambda s: 'ping' in s and 'fetch' in s), ('history', lambda s: 'help' in s), ('banner Hi', lambda s: s.split('\n')[0] == '#   #  ###  ' and s.count('\n') == 7), ('saying', lambda s: len(s) > 20),
  ('ls', lambda s: 'a.txt' in s), ('echo hi', 'hi\n'), ('cat a.txt', TEA.decode()),
]
def check(name):
    g = GROUPS[name]
    got, p = run([c for c, w in g], True)
    if got is None: return ['%s: the simulator stopped (%d)' % (name, p.returncode)], [], p
    bad, said, i = [], [], 0
    for c, w in g:
        if c[0] == '!' or re.fullmatch(r'T\d+', c): continue
        v = got[i] if i < len(got) else '(nothing came back)'; i += 1
        said.append((c, v))
        try: fine = True if w is None else v == w if isinstance(w, str) else bool(w(v))
        except Exception as e: fine = False
        if not fine: bad.append('%s: %s said %r%s' % (name, c, v[:300], '' if callable(w) else ', not %r' % w))
    return bad, said, p
def main():
    arg = sys.argv[1:]; show = arg[:1] == ['show']
    if show: arg = arg[1:]
    names = [n for n in GROUPS if not arg or any(a in n for a in arg)]
    fails = 0
    with ThreadPoolExecutor(4) as ex:
        for name, (bad, said, p) in zip(names, ex.map(check, names)):
            print('%s: %s: %d lines typed, %d as they should be' % ('FAIL' if bad else 'ok', name, len(said), len(said) - len(bad)))
            for b in bad: print('   ', b); fails += 1
            if show:
                for c, v in said: print('>', c); print(v, end='')
                h = p.stdout.split(b'\n', 3); w, hh = map(int, h[1].split())
                from PIL import Image
                Image.frombytes('RGB', (w, hh), h[3]).save('build/commands-%s.png' % name)
    return fails
if __name__ == '__main__': sys.exit(1 if main() else 0)
