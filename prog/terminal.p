; prog/terminal.p: the Terminal (apps/terminal.p) as a program of its own. The command line, its history, the file commands and the
; arithmetic run here. What a command asks of the system goes to the desktop by name (prog/desk.txt), which checks every request.
; look, devices and chat are the desktop's own: the line that was typed goes to it, and the lines it answers with come back.
static TSY 4096
; what runs (d_tasks): the table of apps/tasks.p and the names after it
static TKT 4096

; for testing (`crash line`): a byte that is not in the buffer. P-Type's check stops the program here
fn term_past i:i64
  b = static TSY
  c = b[i * 100]
  b[0] = c
endfn

fn app_init win:i64
  tabs_init(win)
  term_init(win)
endfn

fn app_key win:i64 c:i64 mods:i64
  term_keys(win, c, mods)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  term_click(win, hit, x, y)
endfn

fn app_tick win:i64
  term_ticks(win)
endfn

fn app_draw win:i64 w:i64 h:i64
  term_draw(win, 0, 0, w, h)
  tabs_tell(win)
endfn

; kind: 0 look, 1 devices, 2 chat. Each line comes as its kind, its length and its letters
fn term_sys win:i64 kind:i64
  in = static ATIN
  n = as_get(win, T_ILEN)
  _so = win * 128
  s = slice in _so n
  o = static TSY
  m = imin(d_term_sys(kind, as_get(win, T_CWD), s, o), 4032)
  p = 0
  while p + 2 <= m
    a = o[p]
    l = o[p + 1]
    q = p + 2
    if q + l > m
      break
    end
    t = slice o q l
    term_print(win, t, a)
    p = q + l
  end
endfn

fn term_look win:i64
  term_sys(win, 0)
endfn

fn term_devices win:i64
  term_sys(win, 1)
endfn

fn term_chat win:i64
  term_sys(win, 2)
endfn

; every app's name, fetched once and kept: `open` looks through all of them
static TAN 12288
static TANX 8
fn app_name a:i64 dst:buf -> i64
  x = static TANX
  t = static TAN
  if x.u64[0] == 0
    ; in parts: each answer holds as many names as fit, the next one starts after them
    m = 0
    from = 0
    while from < NAPPS
      if m + 4032 > 12288
        break
      end
      s = slice t m 4032
      g = d_app_part(from, s)
      if g == 0
        break
      end
      q = 0
      while q < g
        q += 1 + t[m + q]
        from += 1
      end
      m += g
    end
    x.u64[0] = m + 1
  end
  m = x.u64[0] - 1
  p = 0
  for i 0 a
    if p >= m
      ret 0
    end
    p += 1 + t[p]
  end
  if p >= m
    ret 0
  end
  n = imin(t[p], len(dst))
  if p + 1 + n > m
    ret 0
  end
  for k 0 n
    dst[k] = t[p + 1 + k]
  end
  ret n
endfn

; the open windows, fetched in one request when `ps` starts
static TWN 64
fn tw_load
  t = static TWN
  for i 0 64
    t[i] = 0
  end
  d_wins(t)
endfn

fn tw_get i:i64 f:i64 -> i64
  t = static TWN
  if i < 0
    ret 0
  end
  if i > 20
    ret 0
  end
  if f == W_USED
    ret t[i * 3]
  end
  if f == W_APP
    ret t[i * 3 + 1]
  end
  if f == W_MIN
    ret t[i * 3 + 2]
  end
  ret 0
endfn

fn app_right win:i64 hit:i64
  term_right(win, hit)
endfn

; its tabs (apps/tabs.p, apps/termwin.p)
fn app_tab win:i64 op:i64 s:i64 t:i64
  term_tab(win, op, s, t)
endfn
fn ap_pack win:i64 o:buf -> i64
  ret term_pack(win, o)
endfn
fn ap_unpack win:i64 s:buf
  term_unpack(win, s)
endfn
fn ap_fresh win:i64
  term_fresh(win)
endfn
fn ap_tell win:i64 o:buf -> i64
  ret term_tabname(win, o)
endfn
fn ap_ask win:i64 -> i64
  ret 1
endfn
fn ap_dirty win:i64 -> i64
  ret 0
endfn
; what of a tab is kept after a restart, and where files are named in it; and the last moment before this program ends
fn ap_keep win:i64 b:buf -> i64
  ret term_keep(win, b)
endfn
fn ap_file win:i64 b:buf k:i64 -> i64
  ret term_file(b, k)
endfn
fn app_leave win:i64
  tabs_bye(win)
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

; memory for one of the large rooms of the commands (nsh_need in apps/neosh.p), from the first byte of s to the last of e. 0: there is none
fn mc_room s:buf e:buf -> i64
  n = 1
  while n > 0
    n = syscall 4096 s e
    if n < 0
      ret 0
    end
  end
  ret 1
endfn
; for its commands (apps/cm_sys.p, apps/cm_text.p): whose account this is, and what was copied
fn mc_me o:buf -> i64
  ret imin(d_acct_name(o), 64)
endfn
fn cm_clipout
  clip_fetch()
  c = static CLIP
  n = clip_len()
  for i 0 n
    out_c(c[i])
  end
  if n > 0
    if c[n - 1] != 10
      out_nl()
    end
  end
endfn
