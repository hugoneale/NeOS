; shell/ground.p as a Linux program, for tests/test_ground.py. Standard input, numbers of 8 bytes, for each case: ink, want, how many sheets,
; for each sheet its tint and how solid it is; the ground begins black to white. Standard output: lo, hi, the ratio, the least solid last sheet for want, the ink for want
static HIN 4194304
static HOUT 4194304
; nothing is written down here before it is painted (shell/part.p)
fn rp_on -> i64
  ret 0
endfn
fn rp_sum x:i64 y:i64 w:i64 h:i64 -> i64
  ret 0
endfn
fn rp_known n:i64 at:i64 -> i64
  ret 0
endfn
fn rp_show x:i64 y:i64 w:i64 h:i64
endfn
fn rp_learn n:i64 at:i64
endfn
fn main -> i64 !os
  s = static HIN
  d = static HOUT
  n = 0
  loop
    left = 4194304 - n
    if left == 0 break
    t = slice s n left
    r = syscall 0 0 t
    if r <= 0 break
    n += r
  end
  a = 0
  o = 0
  while a < n / 8
    ink = s.u64[a]
    want = s.u64[a + 1]
    m = s.u64[a + 2]
    a += 3
    gnd_set(0, 0xffffff)
    need = 0
    for i 0 m
      if i == m - 1
        need = gnd_need(s.u64[a], ink, want)
      end
      gnd_layer(s.u64[a], s.u64[a + 1])
      a += 2
    end
    d.u64[o] = gnd_lo()
    d.u64[o + 1] = gnd_hi()
    d.u64[o + 2] = gnd_ratio(ink)
    d.u64[o + 3] = need
    d.u64[o + 4] = gnd_ink(ink, want)
    o += 5
  end
  k = o * 8
  t = slice d 0 k
  r = syscall 1 1 t
  ret 0
endfn
