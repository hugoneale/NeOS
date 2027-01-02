; apps/tabs.p (compact P-Type): the app's end of the tabs (docs/TABS.md; the desktop's end is shell/tabs.p). An app is written as if it
; had one document. This keeps the others: before another tab is shown the app packs what it has into bytes (ap_pack), and it
; unpacks them when the tab comes back (ap_unpack). The same bytes go to another window when a tab is dragged there.
; An app brings:   ap_pack(win, o) -> bytes, -1 when o is too small; tk_short(n) says how many of them another window needs
;                  ap_unpack(win, s)     ap_fresh(win): an empty tab     ap_dirty(win): 1 while the tab that shows is not saved
;                  ap_tell(win, o) -> bytes: its name, 0, its path or address; tk_look(meta) says the rest
;                  ap_keep(win, b) -> bytes: what of a packed tab is kept for after a restart (0: nothing); it takes out what is secret
;                  ap_file(win, b, k) -> the word of b that has the number of its kth file or folder, -1 when there are no more: numbers
;                  are handed out anew at every start, so those are kept as paths. tk_drove() is 1 while ap_unpack gets such a tab
;                  ap_ask(win) -> 1 when the tab that shows may close, 0 when the app asks first (then it calls tabs_close)
; and tabs_tell after it has drawn.
; The store (TKS) is in apps/tabbig.p, with room for 32 of the biggest texts the Editor takes, or in apps/tabsmall.p.
; per window and slot: where, bytes (0: nothing kept), bytes another window needs. The first eight bytes: TKF_
const TKF_DIRTY 1    ; it is not saved
const TKF_PATHS 256  ; files stand in it as paths, in a list behind it (tk_drive); never so in the store
const TKF_DROVE 512  ; it stood so until just now
static TKR 16384
; per window 4 words: 0 the slot that shows, -1 none; 1 what the desktop was told of it; 2 the window has been set up
static TKC 512
; 0 used of TKS, 1 the short length, 2 the look, 3 the window whose text the desktop's one Editor holds, 4 1: see tk_drove
static TKV 64
static TKB 2048
static TKN 1024

fn tk_cur win:i64 -> i64
  c = static TKC
  ret c.u64[win * 4]
endfn
fn tk_rec win:i64 s:i64 k:i64 -> i64
  r = static TKR
  ret r.u64[(win * 32 + s) * 4 + k]
endfn
fn tk_free win:i64 s:i64
  r = static TKR
  r.u64[(win * 32 + s) * 4 + 1] = 0
endfn
fn tk_short n:i64
  v = static TKV
  v.u64[1] = n
endfn
; flags (2 not saved, 4 loading, 8 private) | picture << 8 | purpose << 24
fn tk_look m:i64
  v = static TKV
  v.u64[2] = m
endfn
; cells a to b of the window, from byte o of b on
fn tk_put win:i64 a:i64 z:i64 b:buf at:i64 -> i64
  for k a z
    b.u64[at / 8] = as_get(win, k)
    at += 8
  end
  ret at
endfn
fn tk_got win:i64 a:i64 z:i64 b:buf at:i64 -> i64
  for k a z
    v = 0
    if at + 8 <= len(b)
      v = b.u64[at / 8]
    end
    as_set(win, k, v)
    at += 8
  end
  ret at
endfn

fn tabs_init win:i64
  c = static TKC
  c.u64[win * 4] = 0
  c.u64[win * 4 + 1] = 0
  for s 0 32
    tk_free(win, s)
  end
endfn

; everything kept moves to the front of the store, in the order it lies there
fn tk_pack
  b = static TKS
  r = static TKR
  v = static TKV
  to_ = 0
  from = 0
  loop
    best = 0 - 1
    bo = 1 << 40
    for i 0 512
      if r.u64[i * 4 + 1] != 0
        o = r.u64[i * 4]
        if o >= from
          if o < bo
            bo = o
            best = i
          end
        end
      end
    end
    if best < 0
      break
    end
    n = (r.u64[best * 4 + 1] + 7) / 8
    if bo != to_
      f = bo / 8
      d = to_ / 8
      for k 0 n
        b.u64[d + k] = b.u64[f + k]
      end
      r.u64[best * 4] = to_
    end
    from = bo + 8
    to_ += n * 8
  end
  v.u64[0] = to_
endfn
; what shows is packed into its slot; 0 when there is no room for it, then it stays as it is
fn tabs_out win:i64 -> i64
  s = tk_cur(win)
  if s < 0
    ret 1
  end
  b = static TKS
  v = static TKV
  tk_free(win, s)
  if TKS_MAX - v.u64[0] < TKS_LOW
    tk_pack()
  end
  at = v.u64[0]
  room = TKS_MAX - at - 8
  if room < 64
    ret 0
  end
  a = at + 8
  o = slice b a room
  v.u64[1] = 0
  n = ap_pack(win, o)
  if n < 0
    ret 0
  end
  b.u64[at / 8] = ap_dirty(win)
  m = v.u64[1]
  if m == 0
    m = n
  end
  r = static TKR
  i = (win * 32 + s) * 4
  r.u64[i] = at
  r.u64[i + 1] = n + 8
  r.u64[i + 2] = m + 8
  v.u64[0] = at + (n + 15) / 8 * 8
  ret 1
endfn
; slot s shows
fn tabs_in win:i64 s:i64
  c = static TKC
  c.u64[win * 4] = s
  c.u64[win * 4 + 1] = 0
  n = tk_rec(win, s, 1)
  if n == 0
    ap_fresh(win)
    ret
  end
  b = static TKS
  v = static TKV
  a = tk_rec(win, s, 0) + 8
  n -= 8
  t = slice b a n
  v.u64[4] = b.u64[a / 8 - 1] & TKF_DROVE
  ap_unpack(win, t)
  v.u64[4] = 0
  tk_free(win, s)
endfn
fn tabs_show win:i64 s:i64 -> i64
  if tk_cur(win) == s
    ret 1
  end
  if tabs_out(win) == 0
    tk_on(win, tk_cur(win))
    ret 0
  end
  tabs_in(win, s)
  ret 1
endfn
; the app itself brings slot s to the front
fn tabs_go win:i64 s:i64
  if tabs_show(win, s) != 0
    tk_on(win, s)
  end
endfn
; the app opens a tab of its own: 1 when it has an empty one now, 0 when there is no room for another
fn tabs_new win:i64 -> i64
  if tabs_out(win) == 0
    ret 0
  end
  was = tk_cur(win)
  s = tk_new(win)
  if s < 0
    if was >= 0
      tabs_in(win, was)
    end
    ret 0
  end
  tk_free(win, s)
  tabs_in(win, s)
  ret 1
endfn
; the slot whose first word is v, or -1 (the Editor: the file)
fn tabs_find win:i64 v:i64 -> i64
  b = static TKS
  for s 0 32
    if tk_rec(win, s, 1) > 8
      if s != tk_cur(win)
        if b.u64[tk_rec(win, s, 0) / 8 + 1] == v
          ret s
        end
      end
    end
  end
  ret 0 - 1
endfn
; the tab that shows closes: it was asked, or has nothing to lose
fn tabs_close win:i64
  s = tk_cur(win)
  if s < 0
    ret
  end
  c = static TKC
  c.u64[win * 4] = 0 - 1
  tk_free(win, s)
  tk_gone(win, s)
endfn
; a tab with unsaved work that does not show, or -1
fn tabs_unsaved win:i64 -> i64
  b = static TKS
  for s 0 32
    if tk_rec(win, s, 1) != 0
      if s != tk_cur(win)
        if b.u64[tk_rec(win, s, 0) / 8] & TKF_DIRTY != 0
          ret s
        end
      end
    end
  end
  ret 0 - 1
endfn
fn tabs_dirty win:i64 -> i64
  if tabs_unsaved(win) >= 0
    ret 1
  end
  if tk_cur(win) < 0
    ret 0
  end
  ret ap_dirty(win)
endfn

; what is kept of slot s goes to the desktop as transfer t; 0 when it did not take it
fn tk_giveall win:i64 s:i64 t:i64 -> i64
  n = tk_rec(win, s, 2)
  if tk_rec(win, s, 1) == 0
    n = 0
  end
  if n == 0
    tk_given(win, t, 0)
    ret 1
  end
  ret tk_send(win, t, tk_rec(win, s, 0), n)
endfn
; n bytes of the store from a on, as transfer t
fn tk_send win:i64 t:i64 a:i64 n:i64 -> i64
  if tk_room(win, t, n) == 0
    ret 0
  end
  b = static TKS
  i = 0
  while i < n
    m = imin(n - i, 3968)
    o = a + i
    p = slice b o m
    if tk_give(win, t, i, p) == 0
      ret 0
    end
    i += m
  end
  tk_given(win, t, n)
  ret 1
endfn
; ---------------------------------------------------------------- a tab that is to be read after a restart
fn tk_drove -> i64
  v = static TKV
  if v.u64[4] != 0
    ret 1
  end
  ret 0
endfn
; the same for what is kept of a tab, as transfer t. Behind it: how many files, then for each its word, the bytes of its path and the
; path; the last word says where that list begins. 0 when the desktop did not take it
fn tk_drive win:i64 s:i64 t:i64 -> i64
  n = tk_rec(win, s, 2)
  if tk_rec(win, s, 1) == 0
    n = 0
  end
  if n == 0
    tk_given(win, t, 0)
    ret 1
  end
  ; it is made behind everything in the store
  v = static TKV
  if TKS_MAX - v.u64[0] < n + 12288
    tk_pack()
  end
  if TKS_MAX - v.u64[0] < n + 12288
    ret 0
  end
  b = static TKS
  f = tk_rec(win, s, 0)
  a = v.u64[0]
  w = (n + 7) / 8
  for i 0 w
    b.u64[a / 8 + i] = b.u64[f / 8 + i]
  end
  ba = a + 8
  bn = n - 8
  o = slice b ba bn
  m = ap_keep(win, o)
  if m <= 0
    tk_given(win, t, 0)
    ret 1
  end
  e = a + 8 + (m + 7) / 8 * 8
  list = e - a
  c = 0
  e += 8
  p = static TKN
  k = 0
  while k < 32
    i = ap_file(win, o, k)
    if i < 0
      break
    end
    k += 1
    ino = o.u64[i]
    if ino > 1
      o.u64[i] = 0
      q = vfs_path(ino, p)
      if q > 0
        if q < 1000
          if e + q + 40 <= TKS_MAX
            b.u64[e / 8] = i
            b.u64[e / 8 + 1] = q
            b.u64[e / 8 + 2 + q / 8] = 0
            for j 0 q
              b[e + 16 + j] = p[j]
            end
            e += 16 + (q + 7) / 8 * 8
            c += 1
          end
        end
      end
    end
  end
  b.u64[(a + list) / 8] = c
  b.u64[e / 8] = list
  e += 8
  b.u64[a / 8] = (b.u64[a / 8] & TKF_DIRTY) | TKF_PATHS
  ret tk_send(win, t, a, e - a)
endfn
; and what came back that way, n bytes at a: the files have their numbers of today again. Returns its bytes without the list
fn tk_undrive a:i64 n:i64 -> i64
  b = static TKS
  if b.u64[a / 8] & TKF_PATHS == 0
    ret n
  end
  b.u64[a / 8] = (b.u64[a / 8] & TKF_DIRTY) | TKF_DROVE
  n = n / 8 * 8
  if n < 24
    ret 8
  end
  list = b.u64[(a + n) / 8 - 1]
  if list u> n - 16
    ret 8
  end
  c = b.u64[(a + list) / 8]
  e = list + 8
  for k 0 c
    if e + 24 > n
      break
    end
    i = b.u64[(a + e) / 8]
    q = b.u64[(a + e) / 8 + 1]
    if q u> n - e - 24
      break
    end
    pa = a + e + 16
    p = slice b pa q
    if i u< list / 8 - 1
      b.u64[a / 8 + 1 + i] = afs_resolve(1, p)
    end
    e += 16 + (q + 7) / 8 * 8
  end
  ret list
endfn
; this program ends: what is new in its tabs goes to the desktop first
fn tabs_bye win:i64
  for s 0 32
    t = tk_ask(win, s)
    if t >= 0
      tabs_ev(win, 10, s, t)
    end
  end
endfn
; what the desktop wants (shell/tabs.p): 1 show, 2 close, 3 new, 4 hand over, 5 take, 6 hand over a copy, 10 a copy to read after a restart
fn tabs_ev win:i64 op:i64 s:i64 t:i64
  if s u>= 32
    ret
  end
  c = static TKC
  cur = tk_cur(win)
  if op == 1
    r = tabs_show(win, s)
  end
  if op == 3
    if tabs_out(win) != 0
      tk_free(win, s)
      tabs_in(win, s)
    else
      tk_on(win, cur)
      tk_gone(win, s)
    end
  end
  if op == 2
    b = static TKS
    if s != cur
      if tk_rec(win, s, 1) != 0
        if b.u64[tk_rec(win, s, 0) / 8] & TKF_DIRTY != 0
          ; it is not saved: the question is asked with the text in sight
          tabs_go(win, s)
          cur = tk_cur(win)
        end
      end
    end
    if s == cur
      if ap_ask(win) == 0
        if t >= 0
          tk_given(win, t, 0)
        end
        ret
      end
      r = tabs_out(win)
      c.u64[win * 4] = 0 - 1
    end
    if t >= 0
      if tk_drive(win, s, t) == 0
        tk_given(win, t, 0)
      end
    end
    tk_free(win, s)
    tk_gone(win, s)
  end
  if op == 4
    ok = 1
    if s == cur
      ok = tabs_out(win)
    end
    if ok != 0
      ok = tk_giveall(win, s, t)
    end
    if ok == 0
      ; it stays here
      if s == cur
        if tk_rec(win, s, 1) != 0
          tabs_in(win, s)
        end
      end
      tk_given(win, t, 0 - 1)
      ret
    end
    tk_free(win, s)
    if s == cur
      c.u64[win * 4] = 0 - 1
    end
  end
  if op == 6
    if s == cur
      r = tabs_out(win)
    end
    if tk_giveall(win, s, t) == 0
      tk_given(win, t, 0)
    end
    if s == cur
      if tk_rec(win, s, 1) != 0
        tabs_in(win, s)
      end
    end
  end
  if op == 10
    ; the tab stays as it is, also the one that shows: it is packed and not unpacked
    if s == cur
      if tabs_out(win) == 0
        tk_given(win, t, 0 - 1)
        ret
      end
    end
    if tk_drive(win, s, t) == 0
      tk_given(win, t, 0 - 1)
    end
    if s == cur
      v = static TKV
      v.u64[0] = tk_rec(win, s, 0)
      tk_free(win, s)
    end
  end
  if op == 5
    tk_takeall(win, s, t)
    if s == cur
      tabs_in(win, s)
    end
  end
endfn
fn tk_takeall win:i64 s:i64 t:i64
  n = tk_size(win, t)
  tk_free(win, s)
  if n < 8
    tk_took(win, t)
    ret
  end
  v = static TKV
  if TKS_MAX - v.u64[0] < n + 8
    tk_pack()
  end
  if TKS_MAX - v.u64[0] < n + 8
    tk_took(win, t)
    ret
  end
  b = static TKS
  a = v.u64[0]
  i = 0
  while i < n
    m = imin(n - i, 3968)
    o = a + i
    p = slice b o m
    g = tk_take(win, t, i, p)
    if g <= 0
      break
    end
    i += g
  end
  n = tk_undrive(a, n)
  r = static TKR
  k = (win * 32 + s) * 4
  r.u64[k] = a
  r.u64[k + 1] = n
  r.u64[k + 2] = n
  v.u64[0] = a + (n + 7) / 8 * 8
  tk_took(win, t)
endfn

; the desktop hears the name of the tab when it is another one
fn tabs_tell win:i64
  s = tk_cur(win)
  if s < 0
    ret
  end
  b = static TKB
  v = static TKV
  v.u64[2] = 0
  n = ap_tell(win, b)
  m = v.u64[2]
  h = 0xcbf29ce484222325 ^ m
  for i 0 n
    h = (h ^ b[i]) * 0x100000001b3
  end
  h = h | 1
  c = static TKC
  if c.u64[win * 4 + 1] == h
    ret
  end
  c.u64[win * 4 + 1] = h
  o = slice b 0 n
  tk_say(win, s, m, o)
endfn

; word k of the app's strings into o; its length
fn tk_text k:i64 o:buf -> i64
  b = static ATB
  n = atext(k)
  for i 0 n
    o[i] = b[i]
  end
  ret n
endfn
; the folder of file ino, from byte at of o on; where it ends
fn tk_path ino:i64 o:buf at:i64 -> i64
  b = static TKN
  n = vfs_path(vget(ino, V_PARENT), b)
  for i 0 n
    o[at + i] = b[i]
  end
  ret at + n
endfn
