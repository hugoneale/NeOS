; a small Linux program around shell/fluid.p, for tools/fluid.py. In: pull table and start (fl_start), then rounds of two
; numbers of 32 bits: steps to run, and 1 for all fields or 2 for the picture that is shown, which come out. Compact P-Type.
static FMI 139264
static FMC 8
fn fm_in b:buf !os
  n = len(b)
  o = 0
  while o < n
    m = n - o
    s = slice b o m
    r = syscall 0 0 s
    if r <= 0
      r = syscall 60 0
      ret
    end
    o = o + r
  end
endfn
fn fm_out b:buf !os
  n = len(b)
  o = 0
  while o < n
    m = n - o
    s = slice b o m
    r = syscall 1 1 s
    if r <= 0
      ret
    end
    o = o + r
  end
endfn
fn main -> i64 !os
  b = static FMI
  c = static FMC
  f = static FLU
  v = static FLV
  fm_in(b)
  fl_start(b, 0, 8192)
  loop
    fm_in(c)
    n = c.u32[0]
    for k 0 n
      fl_step(0)
      fl_step(1)
    end
    if c.u32[1] == 1
      fm_out(f)
    end
    if c.u32[1] == 2
      fl_show(0, 0)
      fl_show(1, 0)
      s = slice v 0 131072
      fm_out(s)
    end
  end
  ret 0
endfn
