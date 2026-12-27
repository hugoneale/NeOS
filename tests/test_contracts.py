#!/usr/bin/env python3
"""Engram contracts (roadmap E.1, apps/contracts.p): a value without a source or a confidence does not compile.
  1  the memory file read as claims: every line that is a memory becomes a claim with its time, source, confidence and status,
     and written back from the claim it is the same line, byte for byte, so nothing is lost by reading it that way
  2  the graph, intent and audit forms: written and read back; and what must stop the program does
  3  the compiler: apps/contracts.p with a source, a confidence, a time or a status taken out, or a plain number put in its
     place, is refused, with the line
Run: python3 tests/test_contracts.py     (seconds; needs P-Language with contract types next to this repository)"""
import os, re, subprocess, sys, tempfile, calendar
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
PTYPE = os.environ.get('PTYPE', '../P-Language')
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)[:600]), flush=True)
    if not ok: fails += 1

subprocess.run(['tools/build_contracts.sh'], check=True, env=dict(os.environ, PTYPE=PTYPE), stdout=subprocess.DEVNULL)
def run(mode, text=''):
    p = subprocess.run(['build/contract-test'], input=(mode + text).encode(), capture_output=True)
    return p.returncode, p.stdout.decode(errors='replace')
def claims(text):
    """[(line is a memory, it is a claim, {id: value}, the line written back)] for each line of text"""
    rc, out = run('M', text); res = []
    for block in re.split(r'^(?=L )', out, flags=re.M)[1:]:
        m = re.match(r'L (\d) (\d)\n', block)
        res.append((int(m[1]), int(m[2]), {int(a): int(b) for a, b in re.findall(r'^V (\d+) (-?\d+)$', block, re.M)}, (re.search(r'^T (.*)$', block, re.M) or [None, None])[1]))
    return rc, res
def day(s): return calendar.timegm((int(s[:4]), int(s[5:7]), int(s[8:10]), 0, 0, 0))
TOLD, NOTICED, STATED, INFERRED, SUPERSEDED = 1, 2, 1, 3, 5

# ---------------------------------------------------------------- 1
HEAD = re.search(r'^EG_HEAD\|(.*)$', open('apps/strings.txt').read(), re.M).group(1).replace('\\n', '\n')
FILE = HEAD + ('1 told 2026-12-27 | my name is Hugo\n'
               '2 old 2026-12-27 | I prefer the dark look\n'
               '2 told 2026-12-28 | I prefer the light look\n'
               '3 told 2026-12-23 | a | b\n'
               '10 told 2024-02-29 | ' + 'z' * 150 + '\n'
               '9999 told 2031-01-01 | I write P-Type\n')
rc, c = claims(FILE)
lines = FILE.split('\n')[:-1]; nhead = HEAD.count('\n')
check('memory: the heading is not a claim, and every memory of the file is one', rc == 0 and [x[:2] for x in c] == [(0, 0)] * nhead + [(1, 1)] * 6, c)
check('memory: each claim written back is the line it was read from, byte for byte', [x[3] for x in c[nhead:]] == lines[nhead:], [x[3] for x in c])
v = [x[2] for x in c[nhead:]]
check('memory: what the user told is source told with the memory\'s number, stated, 1000 of 1000, at its date',
      v[0] == {1: day('2026-12-27'), 2: TOLD, 3: 1, 4: 1000, 5: STATED} and v[5][3] == 9999 and v[4][1] == day('2024-02-29'), v)
check('memory: the old version of a corrected memory is the same claim, superseded', v[1] == {1: day('2026-12-27'), 2: TOLD, 3: 2, 4: 1000, 5: SUPERSEDED} and v[2][5] == STATED, v[1:3])

rc, c = claims('7 noticed 2026-12-30 620 | opens the editor first\n7 old 2026-12-30 620 | opened the terminal first\n8 noticed 2026-12-30 | no number\n'
               '8 noticed 2026-12-30 1001 | too sure\n4 noticed 2026-12-30 0 | not sure at all\n')
check('noticed: a line worked out from use is source noticed, inferred, with the confidence it carries', c[0][2] == {1: day('2026-12-30'), 2: NOTICED, 3: 7, 4: 620, 5: INFERRED} and c[4][2][4] == 0, c)
check('noticed: its old version keeps the source and the confidence', c[1][2] == {1: day('2026-12-30'), 2: NOTICED, 3: 7, 4: 620, 5: SUPERSEDED}, c[1])
check('noticed: with no confidence, or one over 1000, it is not a claim', [x[:2] for x in c[2:4]] == [(1, 0), (1, 0)], c[2:4])
check('noticed: written back, the confidence is in the line', c[0][3] == '7 noticed 2026-12-30 620 | opens the editor first' and c[1][3] == '7 old 2026-12-30 620 | opened the terminal first', c[:2])

rc, c = claims('9 told | no date\n3 told 1970-01-01 | no clock\n5 told 2026-13-01 | no such month\n6 told yesterday | words\n2 xyz 2026-01-02 | another kind\nmy own note\n')
check('time: no date, the date of a machine with no clock, and a date that is not one are all "time unknown", never a made-up time',
      [x[2].get(1) for x in c[:4]] == [0, 0, 0, 0] and all(x[1] == 1 for x in c[:4]), c)
check('time: a line of a kind that is not known, and a line that is not a memory, are not claims', [x[:2] for x in c[4:]] == [(1, 0), (0, 0)], c[4:])
check('time: a line with no date written back has none', c[0][3] == '9 told | no date', c[0])

# ---------------------------------------------------------------- 2
rc, out = run('g'); V = {int(a): int(b) for a, b in re.findall(r'^V (\d+) (-?\d+)$', out, re.M)}
check('graph: a node keeps the source and confidence it was stamped with, an edge its status and its ends', rc == 0 and V.get(10) == 1000 and V.get(11) == TOLD and V.get(12) == INFERRED and V.get(13) == 77, (rc, out))
check('intent: it is live before it expires and not at or after', V.get(14) == 1 and V.get(15) == 0 and V.get(16) == 5, V)
check('audit: who did what to which memory, and when', V.get(17) == 6000 and V.get(18) == 4, V)
for mode, what in (('a', 'a graph node written with no stamp'), ('b', 'an intent stamped as the user\'s statement'), ('c', 'an intent whose source is the user\'s own words'),
                   ('d', 'an intent that expires before it starts'), ('e', 'a second claim written on one stamp'), ('f', 'a claim read from memory that never held one')):
    rc, out = run(mode)
    check('stops the program: ' + what, rc == -4 and 'V 99' not in out, (rc, out))

# ---------------------------------------------------------------- 3
SRC = open('apps/contracts.p').read()
def refused(name, old, new, needle):
    assert SRC.count(old) == 1, old
    d = tempfile.mkdtemp(); f = os.path.join(d, 'contracts.p'); open(f, 'w').write(SRC.replace(old, new))
    p = subprocess.run([sys.executable, PTYPE + '/bin/p', 'op', f], capture_output=True); o = p.stdout.decode()
    line = SRC.replace(old, new)[:SRC.index(old)].count('\n') + 1
    check('does not compile: ' + name, p.returncode != 0 and 'contract:' in o and needle in o and re.search(r'line (\d+):', o) and abs(int(re.search(r'line (\d+):', o)[1]) - line) <= 20, o)
p = subprocess.run([sys.executable, PTYPE + '/bin/p', 'op', 'apps/contracts.p'], capture_output=True)
check('apps/contracts.p as it is compiles, and no type is left in what the kernel compiler is given', p.returncode == 0 and not re.search(rb':(conf|time|src|epi)\b|__as|conchk|^know |^claim ', p.stdout, re.M), p.stdout[-300:])
K = 'know m Memory 0 at=at src=s conf=c epi=e num=num kind=kind words=ts len=n'
refused('a memory with no source', K, K.replace(' src=s', ''), 'without a source')
refused('a memory with no confidence', K, K.replace(' conf=c', ''), 'without a confidence')
refused('a memory with no time', K, K.replace(' at=at', ''), 'without a time')
refused('a memory with no epistemic status', K, K.replace(' epi=e', ''), 'without an epistemic status')
refused('a memory whose confidence is a plain number', K, K.replace('conf=c', 'conf=sure'), 'Memory.conf needs a confidence')
refused('a memory whose source is the bare number of the memory', K, K.replace('src=s', 'src=num'), 'Memory.src needs a source')
refused('a memory whose time is a plain number of days', '  ret time(days * CT_DAY)\n', '  ret days * CT_DAY\n', 'returns a time')
refused('a confidence changed after the claim is written', '  ret 1\nendfn\n\nfn ct_putc', '  put m Memory.conf 0 c\n  ret 1\nendfn\n\nfn ct_putc', 'written whole')
refused('a confidence compared with a bare number', '  if c != conf(Conf.max)\n', '  if c != 1000\n', 'both sides must be the same kind')
refused('an intent whose expiry is a plain number', 'fn ct_intent b:buf base kind target expires:time\n', 'fn ct_intent b:buf base kind target expires\n', 'compares')
refused('an audit line whose "who" is a plain number', 'fn ct_audit b:buf base at:time who:src what\n', 'fn ct_audit b:buf base at:time who what\n', 'Audit.who needs a source')
refused('a stamp with the confidence where the time goes', '  put g Stamp.at 0 at\n', '  put g Stamp.at 0 c\n', 'Stamp.at needs a time')

print('contracts: %s' % ('all passed' if fails == 0 else '%d failed' % fails))
sys.exit(1 if fails else 0)
