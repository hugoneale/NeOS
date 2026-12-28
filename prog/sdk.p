; prog/sdk.p: what lies under the app SDK in a program outside the kernel. The program is built from the same apps/sdk.p and the same
; app source as the desktop's own copy; the functions here take the place of the desktop's (tools/build_progs.sh keeps the last
; definition of a name). Painting becomes entries of a drawing list, which the desktop checks and paints (docs/PROGRAMS.md); settings,
; the look and the clock come with the state the program fetches before it handles anything (ENV); the rest is a call to the desktop
; (build/prog/desk.p, from prog/desk.txt).
const PL_WORDS 8192
static PL 65536
static PEV 32
; PX: 0 words in the list, 1 the program is to end, 2 a file to open + 1, 3 unsaved as last told
static PX 64
; words: see ud_env in shell/deskcalls.p
static ENV 2048
const ENV_BYTES 1152
static PLT 4096

fn px k:i64 -> i64
  t = static PX
  ret t.u64[k]
endfn

fn px_set k:i64 v:i64
  t = static PX
  t.u64[k] = v
endfn

fn env k:i64 -> i64
  t = static ENV
  ret t.u64[k]
endfn

; the desktop's state as it is now. A file to open is told once, so it is kept until the loop takes it
fn env_load
  r = dcall(0, ENV_BYTES)
  d = static DKB
  e = static ENV
  for i 0 144
    e.u64[i] = d.u64[i]
  end
  s = static SETS
  for i 0 64
    s.u64[i] = e.u64[16 + i]
  end
  if e.u64[13] != 0
    px_set(2, e.u64[13])
  end
endfn

; ---------------------------------------------------------------- the drawing list
fn pl_new
  px_set(0, 0)
endfn

; an entry without text; what may carry the length of one that pl_str adds next
fn pl_put what:i64 x:i64 y:i64 d:i64 c:i64
  l = static PL
  n = px(0)
  if n + 5 + ((what >> 16) & 65535) / 8 + 1 > PL_WORDS
    ret
  end
  l.u64[n] = what
  l.u64[n + 1] = x
  l.u64[n + 2] = y
  l.u64[n + 3] = d
  l.u64[n + 4] = c
  px_set(0, n + 5)
endfn

fn pl_str s:buf
  l = static PL
  n = px(0)
  m = len(s)
  w = (m + 7) / 8
  if n + w > PL_WORDS
    ret
  end
  for i 0 w
    l.u64[n + i] = 0
  end
  for i 0 m
    l[n * 8 + i] = s[i]
  end
  px_set(0, n + w)
endfn

; p = pk(radius, colour, opacity) as apps/sdk.p packs it
fn rrect x:i64 y:i64 w:i64 h:i64 p:i64
  if w <= 0
    ret
  end
  if h <= 0
    ret
  end
  pl_put(2, x, y, (imin(w, 65535) << 16) | imin(h, 65535), (p & 0xffffff) | (((p >> 24) & 0xffff) << 32) | ((p >> 40) << 48))
endfn

fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64
  n = imin(len(s), 2000)
  t = slice s 0 n
  pl_put(3 | (n << 16) | (f << 32), x, y, 0, col & 0xffffff)
  pl_str(t)
  ret dtw(f, t)
endfn

fn tbuf_w f:i64 s:buf -> i64
  ret dtw(f, s)
endfn

fn hit id:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(6 | (id << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn

fn cur_area x:i64 y:i64 w:i64 h:i64 k:i64
  pl_put(11 | (k << 32), x, y, (imin(w, 65535) << 16) | imin(h, 65535), 0)
endfn

; k = window << 12 | id, as apps/sdk.p passes it
fn ux_slider k:i64 x:i64 y:i64 w:i64 h:i64
  pl_put(12 | ((k & 4095) << 32), x, y, (w << 16) | h, 0)
endfn

; a control that cannot be used yet, with the desktop's own words for why
fn ux_off x:i64 y:i64 w:i64 h:i64 why:i64
  pl_put(13 | (why << 32), x, y, (w << 16) | h, 0)
endfn

; the desktop's pictures: a line icon, a filled icon, a tile
fn ic a:i64 x:i64 y:i64 s:i64 col:i64
  pl_put(8 | (a << 32), x, y, s, col & 0xffffff)
endfn

fn icon g:i64 x:i64 y:i64 s:i64 p:i64
  pl_put(9 | (g << 32), x, y, s, p)
endfn

fn tile g:i64 x:i64 y:i64 s:i64 p:i64
  pl_put(10 | (g << 32), x, y, s, p)
endfn

fn ic_at x:i64 y:i64 s:i64 col:i64
  pl_put(14, x, y, s, col & 0xffffff)
endfn

fn ic_l u:i64 v:i64 p:i64 q:i64
  pl_put(15, u, v, (p << 16) | q, 0)
endfn

; ---------------------------------------------------------------- what the SDK reads from the desktop
fn lk k:i64 -> i64
  if k < 0
    ret 0 - 1
  end
  if k >= 32
    ret 0 - 1
  end
  ret env(80 + k)
endfn

fn lk_acc_off
endfn

fn ss_put k:i64 v:i64
  d_ss_put(k, v)
  env_load()
endfn

fn sys_get i:i64 -> i64
  if i < 0
    ret 0
  end
  if i >= 32
    ret 0
  end
  ret env(112 + i)
endfn

fn gget k:i64 -> i64
  if k == G_TICK
    ret env(4)
  end
  if k == G_HM
    ret env(5)
  end
  if k == G_DAY
    ret env(6)
  end
  if k == G_W
    ret env(7)
  end
  if k == G_H
    ret env(8)
  end
  ret d_gget(k)
endfn

; its own window from what it was told, any other from the desktop (for a program that may ask)
fn wget id:i64 f:i64 -> i64
  if id == env(0)
    if f == W_USED
      ret 1
    end
    if f == W_W
      ret env(1)
    end
    if f == W_H
      ret env(2)
    end
    if f == W_X
      ret env(9)
    end
    if f == W_Y
      ret env(10)
    end
  end
  ret d_wget(id, f)
endfn

; closing its own window is ending
fn wm_close id:i64
  if id == env(0)
    px_set(1, 1)
    ret
  end
  d_wm_close(id)
endfn

fn mix c1:i64 c2:i64 a:i64 -> i64
  na = 256 - a
  rb = (((c1 & 0xff00ff) * na + (c2 & 0xff00ff) * a) >> 8) & 0xff00ff
  g = (((c1 & 0xff00) * na + (c2 & 0xff00) * a) >> 8) & 0xff00
  ret rb | g
endfn

fn clamp x:i64 lo:i64 hi:i64 -> i64
  if x < lo
    ret lo
  end
  if x > hi
    ret hi
  end
  ret x
endfn

; ---------------------------------------------------------------- the user's files: more than one request holds goes in parts
fn afs_read i:i64 off:i64 dst:buf n:i64 -> i64
  got = 0
  while got < n
    m = imin(n - got, 4032)
    t = slice dst got m
    r = d_afs_read(i, off + got, t, m)
    if r <= 0
      break
    end
    got += r
    if r < m
      break
    end
  end
  ret got
endfn

fn afs_write i:i64 off:i64 src:buf n:i64 -> i64
  put = 0
  while put < n
    m = imin(n - put, 4032)
    t = slice src put m
    r = d_afs_write(i, off + put, t, m)
    if r <= 0
      break
    end
    put += r
  end
  ret put
endfn

fn afs_put i:i64 src:buf n:i64 -> i64
  if n <= 4032
    t = slice src 0 n
    ret d_afs_put(i, t, n)
  end
  put = 0
  while put < n
    m = imin(n - put, 4032)
    t = slice src put m
    if d_put_part(put, t) == 0
      ret 0
    end
    put += m
  end
  ret d_put_end(i, n)
endfn

fn vfs_list dir:i64 out:buf64 -> i64
  cap = len(out) / 8
  t = static PLT
  n = 0
  off = 0
  loop
    all = d_vfs_list(dir, off, t)
    n = imin(all, cap)
    k = 0
    while off < n
      if k >= 504
        break
      end
      out[off] = t.u64[k]
      off += 1
      k += 1
    end
    if off >= n
      break
    end
  end
  ret n
endfn
