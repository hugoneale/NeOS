#!/usr/bin/env python3
"""prog/desk.txt -> the two ends of system call 21, "ask the desktop" (docs/PROGRAMS.md), in core P-Type.
  gendesk.py prog  > build/prog/desk.p    one function for each line, under the name an app's source already calls: it packs the
                                          arguments, makes the call and unpacks the answer
  gendesk.py shell > build/deskgen.p      ud_call: checks the right, every number and every file against what the program was given,
                                          then calls the desktop's own function
  gendesk.py doc                          the table for docs/PROGRAMS.md
A line of the table:   name  desktop-function  right  arguments...  -> i|v      (=> i for a call that only reads)
  right       one of prog/PROGS' rights, - for none, or a|b when either is enough (what the agents do may be seen with av, and
              with ag, which also acts on them)
  arguments   i      a number the desktop's function takes as it comes
              i<N    a number from 0 to N-1; anything else is refused
              n      one of the user's files or folders by number; refused unless it lies in what the program was given
              s      bytes for the desktop (at most 4032)
              o      room for bytes from the desktop (at most 4032)
              p w    the asking program and its window: filled in by the desktop, the program does not send them
What is refused answers 0.
A call that only reads (`=>`) is remembered by the program: what it asked while it drew its last picture it asks again in one request
before the next (`d_many`), so a window that shows forty numbers costs one request a picture and not forty. The desktop takes each
question of that request through ud_call like one that comes alone, and takes none that does more than read.
The words of a request: 0 to 5 the numbers, 6 room for the answer, 7 bytes sent; the bytes themselves from byte 64, either way."""
import os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIGHTS = {'-': 0, 'fr': 2, 'fw': 4, 'st': 8, 'sy': 16, 'op': 32, 'ag': 64, 'ac': 128, 'nx': 256, 'px': 512, 'ab': 1024, 'tm': 2048, 'nw': 4096, 'av': 8192, 'bx': 16384,
          'sn': 32768, 'tw': 65536, 'rd': 131072, 'gm': 262144, 'br': 524288, 'mi': 1048576, 'bk': 2097152, 'se': 4194304}
def mask(right):
    """the bits that allow a call: a|b in the table is either right"""
    return sum(RIGHTS[r] for r in right.split('|'))
ROOM = 4032
DQ_MAX, DQ_CAP, DQ_WORDS = 96, 256, 500      # questions remembered, the most bytes one may bring back, words for all answers
ops, READS = [], set()
for l in open(os.path.join(root, 'prog', 'desk.txt')):
    l = l.split('#')[0].split()
    if not l: continue
    assert l[-2] in ('->', '=>') and all(r in RIGHTS for r in l[2].split('|')) and l[-1] in 'iv', l
    # what takes an app's number takes every app there is: a plain number here would shut out the next app that is added
    assert l[0] not in ('app_name', 'wm_find', 'wm_open', 'app_open_file', 'launch') or 'i<NAPPS' in l, l
    ops.append((l[0], l[1], l[2], l[3:-2], l[-1]))
    if l[-2] == '=>':
        assert l[-1] == 'i' and 's' not in l[3:-2] and l[3:-2].count('o') <= 1 and len([a for a in l[3:-2] if a not in 'pwo']) <= 3, l
        READS.add(l[0])
# number 0 is the state every program reads before it draws (shell/usrwin.p, ud_env)
def sent(args): return [a for a in args if a not in 'pw']

# what a program asked while it drew its last picture, and the answers that came in one request for this one
DQ = """
; DQK: word 0 how many questions, then five words each: the call's number, three arguments, the bytes it may bring back
; DQA: the answers, for each a word and then its bytes filled up to a whole word; DQO: the word of DQA where each starts
; DQF: 1 answered for this picture, 2 asked since the last one; DQN: 0 words of DQA in use, 1 the place the last search found
;      without an answer, plus 1
static DQK 3848
static DQA 4096
static DQO 776
static DQF 776
static DQN 16
; the place + 1 of a question that has its answer for this picture; 0 when it has to be asked
fn dq_find op:i64 a0:i64 a1:i64 a2:i64 cap:i64 -> i64
  k = static DQK
  f = static DQF
  m = static DQN
  st64 m 1 0
  n = ld64 k 0
  for i 0 n
    q = mul i 5
    q = add q 1
    x = ld64 k q
    if eq x op
      q = add q 1
      x = ld64 k q
      if eq x a0
        q = add q 1
        x = ld64 k q
        if eq x a1
          q = add q 1
          x = ld64 k q
          if eq x a2
            q = add q 1
            x = ld64 k q
            if eq x cap
              h = add i 1
              v = ld64 f i
              x = and v 1
              if eq x 0
                st64 m 1 h
                ret 0
              end
              v = or v 2
              st64 f i v
              ret h
            end
          end
        end
      end
    end
  end
  ret 0
endfn
fn dq_val h:i64 -> i64
  a = static DQA
  o = static DQO
  i = sub h 1
  p = ld64 o i
  r = ld64 a p
  ret r
endfn
fn dq_out h:i64 dst:buf cap:i64
  a = static DQA
  o = static DQO
  i = sub h 1
  p = ld64 o i
  p = add p 1
  p = shl p 3
  for j 0 cap
    q = add p j
    c = ld8 a q
    st8 dst j c
  end
endfn
; an answer that came by a request of its own (it stands in DKB): kept, and its question goes with the others from now on
fn dq_put op:i64 a0:i64 a1:i64 a2:i64 cap:i64 r:i64
  k = static DQK
  f = static DQF
  m = static DQN
  a = static DQA
  o = static DQO
  d = static DKB
  w = add cap 7
  w = shr w 3
  h = ld64 m 1
  st64 m 1 0
  if eq h 0
    n = ld64 k 0
    if uge n DQ_MAX
      ret
    end
    u = ld64 m 0
    e = add u 1
    e = add e w
    if ugt e DQ_WORDS
      ret
    end
    q = mul n 5
    q = add q 1
    st64 k q op
    q = add q 1
    st64 k q a0
    q = add q 1
    st64 k q a1
    q = add q 1
    st64 k q a2
    q = add q 1
    st64 k q cap
    st64 o n u
    st64 m 0 e
    h = add n 1
    st64 k 0 h
  end
  i = sub h 1
  p = ld64 o i
  st64 a p r
  p = add p 1
  p = shl p 3
  for j 0 cap
    q = add j 64
    c = ld8 d q
    q = add p j
    st8 a q c
  end
  st64 f i 3
endfn
; a call that changes something was made, or time has passed: no answer is good any more
fn dq_stale
  k = static DQK
  f = static DQF
  n = ld64 k 0
  for i 0 n
    v = ld64 f i
    v = and v 2
    st64 f i v
  end
endfn
; before a picture: what the last one did not ask is forgotten, the rest is asked in one request
fn dq_load
  k = static DQK
  f = static DQF
  m = static DQN
  a = static DQA
  o = static DQO
  n = ld64 k 0
  j = 0
  u = 0
  for i 0 n
    v = ld64 f i
    v = and v 2
    if ne v 0
      for t 0 5
        q = mul i 5
        q = add q 1
        q = add q t
        y = ld64 k q
        q = mul j 5
        q = add q 1
        q = add q t
        st64 k q y
      end
      st64 f j 0
      st64 o j u
      q = mul j 5
      q = add q 5
      w = ld64 k q
      w = add w 7
      w = shr w 3
      u = add u 1
      u = add u w
      j = add j 1
    end
  end
  st64 k 0 j
  st64 m 0 u
  st64 m 1 0
  if eq j 0
    ret
  end
  x = mul j 40
  x = add x 8
  s = slice k 0 x
  x = shl u 3
  ans = slice a 0 x
  r = call d_many s ans
  if ne r j
    ret
  end
  for i 0 j
    st64 f i 1
  end
endfn
"""

def prog():
    o = ['; generated by tools/gendesk.py from prog/desk.txt. Do not edit.', 'static DKB 4096']
    o += ['fn dcall op:i64 m:i64 -> i64 !os', '  d = static DKB', '  s = slice d 0 m', '  r = syscall 21 op s', '  ret r', 'endfn']
    o += DQ.replace('DQ_MAX', str(DQ_MAX)).replace('DQ_WORDS', str(DQ_WORDS)).strip('\n').split('\n')
    for k, (name, fn, right, args, ret) in enumerate(ops, 1):
        ps, body, ni, m = [], ['  d = static DKB'], 0, None
        reads = name in READS
        ints = [a for a in sent(args) if a not in 'so']
        key = ' '.join(['%d' % k] + ['a%d' % i for i in range(len(ints))] + ['0'] * (3 - len(ints)))
        for a in sent(args):
            if a == 's':
                ps.append('s:buf')
                body += ['  n = len s', '  if ugt n %d' % ROOM, '    n = %d' % ROOM, '  end', '  for j 0 n', '    c = ld8 s j', '    q = add j 64', '    st8 d q c', '  end', '  st64 d 7 n']
            elif a == 'o':
                ps.append('o:buf')
                body += ['  cap = len o', '  if ugt cap %d' % ROOM, '    cap = %d' % ROOM, '  end', '  st64 d 6 cap']
            else:
                ps.append('a%d:i64' % ni); body.append('  st64 d %d a%d' % (ni, ni)); ni += 1
        if reads:
            # asked for the last picture too: the answer is here already
            if 'o' in args: body += ['  if ult cap %d' % (DQ_CAP + 1), '    h = call dq_find %s cap' % key, '    if ne h 0', '      r = call dq_val h', '      call dq_out h o cap', '      ret r', '    end', '  end']
            else: body += ['  h = call dq_find %s 0' % key, '  if ne h 0', '    r = call dq_val h', '    ret r', '  end']
        if 's' not in args: body.append('  st64 d 7 0')
        if 'o' not in args: body.append('  st64 d 6 0')
        body.append('  m = 64')
        if 's' in args: body += ['  m = add m n']
        if 'o' in args: body += ['  x = add cap 64', '  if ugt x m', '    m = x', '  end']
        body.append('  r = call dcall %d m' % k)
        if 'o' in args: body += ['  for j 0 cap', '    q = add j 64', '    c = ld8 d q', '    st8 o j c', '  end']
        if reads:
            if 'o' in args: body += ['  if ult cap %d' % (DQ_CAP + 1), '    call dq_put %s cap r' % key, '  end']
            else: body.append('  call dq_put %s 0 r' % key)
        elif name != 'd_many':
            # something may have changed: what was remembered is asked afresh
            body.append('  call dq_stale')
        # the program's copy of the file tree follows every change it makes itself (prog/sdk.p); d_ calls are parts of one
        if right == 'fw' and not name.startswith('d_'): body.append('  call env_load')
        if ret == 'i': body.append('  ret r')
        o += ['fn %s %s%s' % (name, ' '.join(ps), ' -> i64' if ret == 'i' else '')] + body + ['endfn']
    return o

def shell():
    o = ['; generated by tools/gendesk.py from prog/desk.txt. Do not edit.', 'static UDS 4096',
         '; what program pid asks of the desktop: request and answer in b, n bytes of it sent',
         'fn ud_call pid:i64 op:i64 b:buf n:i64 -> i64 !hw',
         '  if eq op 0', '    r = call ud_env pid b', '    ret r', '  end',
         '  may = call uv_get pid UV_MAY', '  cap = ld64 b 6', '  ni = ld64 b 7',
         '  if ugt cap %d' % ROOM, '    ret 0', '  end', '  x = sub n 64', '  if ugt ni x', '    ret 0', '  end',
         '  sc = static UDS', '  for j 0 ni', '    q = add j 64', '    c = ld8 b q', '    st8 sc j c', '  end',
         '  s = slice sc 0 ni', '  o = slice b 64 %d' % ROOM, '  w = call uw_of pid']
    for k, (name, fn, right, args, ret) in enumerate(ops, 1):
        o.append('  if eq op %d' % k)
        if mask(right): o += ['    m = and may %d' % mask(right), '    if eq m 0', '      ret 0', '    end']
        # what every program may ask, but not the one that shares its memory with a stranger's (prog/box.p)
        if name.startswith('d_clip_') or name == 'd_carry_clip' or name == 'd_acct_name': o += ['    m = and may %d' % RIGHTS['bx'], '    if ne m 0', '      ret 0', '    end']
        call, ni = [], 0
        for a in args:
            if a == 's': call.append('s')
            elif a == 'o': call.append('o')
            elif a == 'p': call.append('pid')
            elif a == 'w': call.append('w')
            else:
                o.append('    a%d = ld64 b %d' % (ni, ni))
                if a == 'n': o += ['    ok = call ud_ino pid a%d' % ni, '    if eq ok 0', '      ret 0', '    end']
                elif a.startswith('i<'): o += ['    if uge a%d %s' % (ni, a[2:]), '      ret 0', '    end']
                else: assert a == 'i', (name, a)
                call.append('a%d' % ni); ni += 1
        assert ni <= 6 and len(call) + call.count('s') + call.count('o') <= 6, name
        if ret == 'i': o += ['    r = call %s %s' % (fn, ' '.join(call)), '    ret r']
        else: o += ['    call %s %s' % (fn, ' '.join(call)), '    ret 0']
        o.append('  end')
    o += ['  ret 0', 'endfn', '; 1 for a call that only reads', 'fn ud_reads op:i64 -> i64']
    for k, (name, fn, right, args, ret) in enumerate(ops, 1):
        if name in READS: o += ['  if eq op %d' % k, '    ret 1', '  end']
    o += ['  ret 0', 'endfn']
    return o + MANY.replace('DQ_MAX', str(DQ_MAX)).replace('DQ_CAP', str(DQ_CAP)).strip('\n').split('\n')

# the request that carries the questions of a program's last picture (prog/desk.txt, d_many)
MANY = """
; many questions in one request: s holds how many and five words for each (the call's number, three arguments, the bytes it may
; bring back); o gets a word and those bytes for each. Every one goes through ud_call like a question that comes alone, with
; every check, and a call that does more than read ends the request there. Answers how many were answered
static UDM 4096
fn ud_many pid:i64 s:buf o:buf -> i64 !hw
  n = len s
  if ult n 8
    ret 0
  end
  k = ld64 s 0
  if ugt k DQ_MAX
    ret 0
  end
  x = mul k 40
  x = add x 8
  if ult n x
    ret 0
  end
  sc = static UDM
  room = len o
  p = 0
  for i 0 k
    q = mul i 5
    q = add q 1
    op = ld64 s q
    y = call ud_reads op
    if eq y 0
      ret i
    end
    t = add q 4
    cap = ld64 s t
    if ugt cap DQ_CAP
      ret i
    end
    w = add cap 7
    w = shr w 3
    e = add p 1
    e = add e w
    x = shl e 3
    if ugt x room
      ret i
    end
    for j 0 8
      st64 sc j 0
    end
    t = add q 1
    a = ld64 s t
    st64 sc 0 a
    t = add q 2
    a = ld64 s t
    st64 sc 1 a
    t = add q 3
    a = ld64 s t
    st64 sc 2 a
    st64 sc 6 cap
    for j 0 w
      t = add j 8
      st64 sc t 0
    end
    x = shl w 3
    x = add x 64
    r = call ud_call pid op sc x
    st64 o p r
    for j 0 w
      t = add j 8
      a = ld64 sc t
      t = add p 1
      t = add t j
      st64 o t a
    end
    p = e
  end
  ret k
endfn
"""

def doc():
    names = {'-': 'none', 'fr': 'read files', 'fw': 'change files', 'st': 'change settings', 'sy': 'system', 'op': 'open apps',
             'ag': 'agents', 'ac': 'account and drive', 'nx': 'looks, devices and chats', 'px': 'show a picture', 'ab': 'an agent\'s process',
             'tm': 'the system\'s commands', 'nw': 'ask for pages', 'av': 'see the agents', 'bx': 'the box of a stranger\'s program', 'rd': 'read a USB stick',
             'br': 'the online AI service', 'gm': 'play full screen', 'bk': 'backup drives', 'se': 'see the screen, when the person agrees'}
    o = ['| Number | Call | Right |', '|---|---|---|', '| 0 | the state a program draws from: its window, the settings, the colours of the look, the clock | none |']
    return o + ['| %d | `%s(%s)`%s | %s |' % (k, n, ', '.join(sent(a)), ', only reads' if n in READS else '', ' or '.join(names[x] for x in r.split('|'))) for k, (n, f, r, a, t) in enumerate(ops, 1)]

def facts():
    """two branches that each add a system fact (SYS_... in shell/pstbump.p) merge without a conflict and may have taken the same number"""
    import re, os
    seen = {}
    for n, v in re.findall(r'^const (SYS_[A-Z0-9_]+) (\d+)[ \t]*$', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'shell', 'pstbump.p')).read(), re.M):
        if v in seen: sys.exit('shell/pstbump.p: %s and %s both have the number %s; give one of them a free one' % (seen[v], n, v))
        if int(v) > 63: sys.exit('shell/pstbump.p: %s is %s, and there are 64 places' % (n, v))
        seen[v] = n

if __name__ == '__main__': facts(); print('\n'.join({'prog': prog, 'shell': shell, 'doc': doc}[sys.argv[1]]()))
