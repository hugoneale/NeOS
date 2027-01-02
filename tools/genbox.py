#!/usr/bin/env python3
"""Writes the source of user/wintest (to stdout, compact P-Type): the kernel's test of the Windows side of the sealed box.
It carries box/win.p and the small Windows programs of tests/win, runs each in a box of its own and checks how it ended.
Exit status: 42 when all is as it must be; 9 when this process may not keep a box; else the number of the check that failed."""
import os, subprocess, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W = os.path.join(root, 'tests', 'win')

def fnv(b):
    h = 0xcbf29ce484222325
    for c in b: h = ((h ^ c) * 0x100000001b3) & (2**64 - 1)
    return h

progs = []
for n in ('hello', 'wild', 'lost', 'spin', 'fp', 'teb', 'mem', 'cprog'):
    progs.append(open(os.path.join(W, n + '.exe'), 'rb').read())
pe = int.from_bytes(progs[0][0x3c:0x40], 'little')
imp = pe + 24 + 112 + 8
assert imp % 4 == 0
size = max(len(p) for p in progs)
assert size <= 65536, size

o = []
o.append("static WBF 65536")
o.append("fn wb_idle -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("; files are the desktop's, which is not there yet: tests/test_box.py tries them")
o.append("fn wb_file f:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wb_net f:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wh_stream f:i64 -> i64")
o.append("  ret -1")
o.append("endfn")
o.append("fn wb_in f:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("; mathematics, the environment, keys: tests/test_winmath.py and tests/test_box.py try them; this program has no room for more")
o.append("fn wb_mathput a:i64 !hw")
o.append("endfn")
o.append("fn wb_mathat f:i64 -> i64")
o.append("  ret -1")
o.append("endfn")
o.append("fn wb_env f:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wb_envinit -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wy_ready a:i64 -> i64")
o.append("  ret 1")
o.append("endfn")
o.append("fn wh_argn -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wh_arg i:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wh_now -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("fn wh_putc k:i64 v:i64 -> i64")
o.append("  ret 0")
o.append("endfn")
o.append("static OUT 520")
o.append("; what the programs write goes to the kernel's log, and is kept here to be checked")
o.append("fn wb_out a:i64 n:i64 !hw !os")
o.append("  w = phys a n")
o.append("  r = syscall 1 1 w n")
o.append("  t = static OUT")
o.append("  k = t.u64[64]")
o.append("  for i 0 n")
o.append("    if k u< 512")
o.append("      t[k] = w[i]")
o.append("      k += 1")
o.append("    end")
o.append("  end")
o.append("  t.u64[64] = k")
o.append("endfn")
o.append(subprocess.run([sys.executable, os.path.join(root, 'tools', 'genwin.py')], check=True, capture_output=True, text=True).stdout)
o.append(open(os.path.join(root, 'box', 'win.p')).read())
o.append(open(os.path.join(root, 'box', 'win_crt.p')).read())
o.append(open(os.path.join(root, 'box', 'win_thr.p')).read())
o.append(open(os.path.join(root, 'box', 'win_text.p')).read())
o.append("fn wb_limit n:i64")
o.append("  s = static WB")
o.append("  s.u64[WB_LIMIT] = n")
o.append("endfn")
o.append("fn put_file k:i64")
o.append("  f = static WBF")
o.append("  s = static WB")
o.append("  t = static OUT")
o.append("  t.u64[64] = 0")
o.append("  for i 0 8192")
o.append("    f.u64[i] = 0")
o.append("  end")
for i, d in enumerate(progs):
    o.append("  if k == %d" % i)
    o.append("    s.u64[WB_FSIZE] = %d" % len(d))
    d = d + b'\0' * (-len(d) % 8)
    for j in range(0, len(d), 8):
        v = int.from_bytes(d[j:j + 8], 'little')
        if v: o.append("    st64 f %d 0x%x" % (j // 8, v))
    o.append("  end")
o.append("  ; the first program again, spoilt: cut off in the middle of its code, with a first byte that is not Windows',")
o.append("  ; and saying that it imports from a place far outside itself")
o.append("  if k == 13")
o.append("    put_file(0)")
o.append("    s.u64[WB_FSIZE] = 1500")
o.append("  end")
o.append("  if k == 14")
o.append("    put_file(0)")
o.append("    f[0] = 0x7f")
o.append("  end")
o.append("  if k == 15")
o.append("    put_file(0)")
o.append("    f.u32[%d] = 0x7ffff000" % (imp // 4))
o.append("  end")
o.append("endfn")
o.append("; FNV-1a of what was written")
o.append("fn out_hash -> i64")
o.append("  t = static OUT")
o.append("  h = 0xcbf29ce484222325")
o.append("  n = t.u64[64]")
o.append("  for i 0 n")
o.append("    h = (h ^ t[i]) * 0x100000001b3")
o.append("  end")
o.append("  ret h")
o.append("endfn")
hello = b"Hello from a Windows program. fib(20) = 6765\r\n"
wild = b"about to go wrong\r\n"
cprog = b"Hello from printf: 1 3.14 program.exe|ff    |z\n"
o.append("""fn main -> i64 !hw !os
  ; a program that is in order: it is moved, asks five things, writes its line and leaves with 7
  put_file(0)
  r = wb_run()
  if wb_get(WB_WHY) == WBW_LOAD
    if wb_get(WB_DETAIL) == WBL_NOBOX
      ret 9
    end
    ret 1
  end
  if r != 7
    ret 2
  end
  if wb_get(WB_WHY) != WBW_EXIT
    ret 3
  end
  if out_hash() != 0x%x
    ret 4
  end
  if wb_get(WB_CALLS) != 5
    ret 5
  end
  ; a program that writes where nothing is: the box hears of it, with the address, and this host lives on
  put_file(1)
  r = wb_run()
  if r != WBX_ACCESS
    ret 6
  end
  if wb_get(WB_WHY) != WBW_FAULT
    ret 7
  end
  if wb_get(WB_DETAIL) != 14
    ret 8
  end
  if wb_get(WB_ADDR) != 8
    ret 10
  end
  if out_hash() != 0x%x
    ret 11
  end
  ; a program that calls what the box does not have: closed, and the name of the function is known (Beep)
  put_file(2)
  r = wb_run()
  if r != WBX_NOFN
    ret 12
  end
  if wb_get(WB_WHY) != WBW_MISSING
    ret 13
  end
  a = wb_get(WB_DETAIL)
  if wg32(a) != 0x70656542
    ret 14
  end
  if wg8(a + 4) != 0
    ret 15
  end
  ; a file cut off in the middle, one that is no Windows program, and one whose numbers point far outside it: none is started
  put_file(13)
  r = wb_run()
  if wb_get(WB_WHY) != WBW_LOAD
    ret 16
  end
  if wb_get(WB_DETAIL) != WBL_DAMAGED
    ret 17
  end
  put_file(14)
  r = wb_run()
  if wb_get(WB_DETAIL) != WBL_FORM
    ret 18
  end
  put_file(15)
  r = wb_run()
  if wb_get(WB_WHY) != WBW_LOAD
    ret 19
  end
  if wb_get(WB_DETAIL) != WBL_DAMAGED
    ret 20
  end
  ; a program that never ends and never asks: the processor comes back at every turn, and after 20 ticks it is closed
  put_file(3)
  wb_limit(20)
  r = wb_run()
  if r != WBX_TIME
    ret 23
  end
  if wb_get(WB_WHY) != WBW_TIME
    ret 24
  end
  if wb_get(WB_CALLS) != 0
    ret 25
  end
  ; a program that counts in the floating-point registers and checks its own answer: right only if those registers stayed
  ; its own all the while (the kernel's test runs two of these hosts at once)
  put_file(4)
  wb_limit(0)
  r = wb_run()
  if r != 7
    ret 26
  end
  ; a program that reads its thread block through GS, as every C library does first
  put_file(5)
  r = wb_run()
  if r != 7
    ret 27
  end
  ; a program that asks for memory, gives it back, asks for the time and sleeps
  put_file(6)
  r = wb_run()
  if r != 7
    ret 100 + r
  end
  ; a program written the ordinary way, with the C library: main, malloc, printf with numbers of every kind
  put_file(7)
  r = wb_run()
  if r != 7
    ret 200 + (r & 31)
  end
  if out_hash() != 0x%x
    ret 28
  end
  ; and the first program runs again, in a new box, as if nothing had happened
  put_file(0)
  r = wb_run()
  if r != 7
    ret 21
  end
  p = syscall 4
  if p <= 0
    ret 22
  end
  ret 42
endfn""" % (fnv(hello), fnv(wild), fnv(cprog)))
print("\n".join(o))
