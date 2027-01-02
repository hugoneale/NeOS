; prog/ptasks.p: what the System Monitor and the Task Manager share when they are programs: everything that runs, in one answer of the
; desktop (d_tasks: the table of apps/tasks.p and the names after it), the performance monitor, and a curve of values of their own
static TKT 4096

; the list is fetched when it is counted, as the desktop's own makes it then
fn tk_count -> i64
  t = static TKT
  if d_tasks(t) < 64
    t.u64[0] = 0
  end
  t.u64[0] = imin(t.u64[0], TK_MAX)
  ret t.u64[0]
endfn

fn tk_get i:i64 f:i64 -> i64
  t = static TKT
  if i < 0
    ret 0
  end
  if i >= t.u64[0]
    ret 0
  end
  ret t.u64[8 + i * 8 + f]
endfn

fn tk_name i:i64 dst:buf -> i64
  t = static TKT
  n = t.u64[0]
  if i < 0
    ret 0
  end
  if i >= n
    ret 0
  end
  l = imin(imin(t.u64[8 + i * 8 + 7], 32), len(dst))
  base = (8 + n * 8) * 8 + i * 32
  for j 0 l
    dst[j] = t[base + j]
  end
  ret l
endfn

; end row i: its window is closed by the desktop, which asks first when the app holds unsaved work
fn tk_end i:i64 -> i64
  if tk_get(i, TK_END) == 0
    ret 0
  end
  d_wm_close(tk_get(i, TK_WIN))
  ret 1
endfn

; the performance monitor is asked through the desktop
fn prf_get k:i64 a:i64 o:buf -> i64
  n = imin(len(o), 4032)
  s = slice o 0 n
  ret d_prf(k, a, s)
endfn
fn prf_do op:i64 a:i64 -> i64
  ret d_prf_do(op, a)
endfn

; a curve through the first n values of GRV, 2 to 60 of them, as high as top: wh = width << 16 | height
static GRO 128
fn graph x:i64 y:i64 wh:i64 col:i64 n:i64 top:i64
  v = static GRV
  o = static GRO
  n = imin(n, 60)
  if n < 2
    ret
  end
  for i 0 n
    o.u16[i] = clamp(v.u64[i], 0, top) * 1000 / top
  end
  m = n * 2
  s = slice o 0 m
  pl_put(38 | (m << 16), x, y, wh, col)
  pl_str(s)
endfn

; the curve in the top bar (1) and the strip (2): the desktop shows them (shell/perfbar.p)
fn pfb_show bits:i64
  r = d_prf_do(5, bits & 3)
endfn
fn pfb_rows m:i64
  r = d_prf_do(6, m & 63)
endfn
