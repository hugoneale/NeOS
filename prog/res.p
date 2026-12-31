; prog/res.p: System Monitor (apps/panels.p, res_draw) as a program of its own: the processor, memory, network and
; drive with their curves, and everything that runs, which it can end. It may look at other windows and close them (right sy)
; and open the Task Manager.
; What runs comes from the desktop in one answer a picture (d_tasks): the table of apps/tasks.p and the names after it
static TKT 4096
static TMN 64

fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
  res_key(win, c)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  res_click(win, hit)
endfn

; the line it is searched with can be pasted into
fn app_right win:i64 hit:i64
  ctx_field(win, hit, 1)
endfn

fn app_draw win:i64 w:i64 h:i64
  res_draw(win, 0, 0, w, h)
endfn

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
