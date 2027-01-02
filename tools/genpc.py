#!/usr/bin/env python3
"""P-Type's own compiler as a NeOS program (roadmap 5.14): selfhost/pc.p with the three places that talk to the system written for NeOS.
  usage: genpc.py P-TYPE/selfhost/pc.p > build/prog/pc.all.p
On the build machine pc reads its standard input and writes its standard output. A NeOS program has neither: it asks the desktop (system
call 21, prog/desk.txt) for the next piece of the one source it was started for and hands it the pieces of the one result; it can
name no file and reach no other (shell/pcrun.p). Messages go to the one output a program has,
which NeOS shows in the Terminal that started it. Everything else is the same source, so both make the same bytes."""
import os, re, sys

READALL = '''fn readall !os
  s = static SRC
  d = static PCRQ
  rq = slice d 0 4096
  p = 0
  loop
    room = sub SRCROOM p
    if eq room 0
      call die 80
    end
    if ugt room 4032
      room = 4032
    end
    st64 d 0 p
    st64 d 1 room
    st64 d 6 room
    st64 d 7 0
    r = syscall 21 PC_READ rq
    if lt r 0
      call die 81
    end
    if ugt r room
      call die 81
    end
    if eq r 0
      break
    end
    for i 0 r
      j = add i 64
      c = ld8 d j
      j = add p i
      st8 s j c
    end
    p = add p r
  end
  call vset VSRCLEN p
endfn
'''
WRITEOUT = '''fn writeout !os
  o = static OUT
  d = static PCRQ
  n = call vget VCODE
  p = 0
  while ult p n
    m = sub n p
    if ugt m 4032
      m = 4032
    end
    st64 d 0 p
    st64 d 1 m
    st64 d 6 0
    st64 d 7 m
    for i 0 m
      j = add p i
      c = ld8 o j
      j = add i 64
      st8 d j c
    end
    k = add m 64
    rq = slice d 0 k
    r = syscall 21 PC_WRITE rq
    if ne r m
      call die 93
    end
    p = add p m
  end
endfn
'''

# `map N` (P-Type 1.2) writes the list of functions to a file the build opened. A NeOS program has no such file, so the list is given
# up there as it is on the build machine when nothing is open: the compiled program is the same bytes with and without it
MAPFLUSH = '''fn mapflush n:i64 -> i64 !os
  call vset VMAPFD 0
  ret 0
endfn
'''

def fn(src, name, new):
    m = re.search(r'^fn %s\b.*?^endfn\n' % name, src, re.M | re.S)
    assert m, 'pc.p has no function ' + name
    return src[:m.start()] + new + src[m.end():]

src = open(sys.argv[1]).read()
room = re.search(r'^static SRC (\d+)$', src, re.M).group(1)                 # as much source as the compiler has room for
READALL = READALL.replace('SRCROOM', room)
src = fn(fn(src, 'readall', READALL), 'writeout', WRITEOUT)
if re.search(r'^fn mapflush\b', src, re.M): src = fn(src, 'mapflush', MAPFLUSH)
# and no room is kept for the lines of `map N lines`, which nobody could read there either
src = re.sub(r'^static LNS \d+$', 'static LNS 16', src, flags=re.M)
assert src.count('  syscall 60 1\n') == 1, 'pc.p ends somewhere else than expected'
src = src.replace('  syscall 60 1\n', '  syscall 0 1\n')                 # exit(1) is call 0 in NeOS
src = src.replace('  syscall 1 2 w\n', '  syscall 1 1 w\n')               # and a program has one output
left = [l for l in re.findall(r'^\s*(?:\w+ = )?syscall .*$', src, re.M) if not re.search(r'syscall (1 1 w|0 1|21 PC_(READ|WRITE) rq)$', l)]
assert not left, 'pc.p asks the system for something this file does not know: %r' % left
# the numbers of the two calls, as tools/gendesk.py counts the lines of prog/desk.txt
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
names = [l.split()[0] for l in open(os.path.join(root, 'prog', 'desk.txt')) if l.split('#')[0].split()]
head = 'target user\nstatic PCRQ 4096\n' + ''.join('const PC_%s %d\n' % (k, names.index('d_pc_' + k.lower()) + 1) for k in ('READ', 'WRITE'))
sys.stdout.write(head + src)
