; shell/clips.p: what was copied lately, on Super+V, next to the pointer. Compact P-Type (lowered by `p op`).
;
; The clipboard itself is CLIP (apps/sdk.p): the last thing copied, always as text, and for some things in a second form beside it: text
; with its looks, the paths of files, a picture. This keeps the 25 things before it. Every clip_set of the desktop and of a program counts
; one up (UDCC); once the count has stood still for a moment (a program hands a long text over in pieces), cl_tick takes what is there.
; A picture comes in by itself (shell/clippic.p). A password never gets here, because a secret line never copies (ln_secret, apps/line.p).
;
; The list is in memory only and gone after a restart. Entries a person pinned are written to /clips (shell/clipkeep.p), which is beside
; the home folder, not in it, so no app can open it. No call gives a program this list: it can ask for the clipboard and nothing else.
const OV_CLIPS 11
const CL_MAX 25
const CL_CAP 16384
const CL_W 420
const CL_ROWS 8
const CL_TALL 104           ; a row with a picture in it, and any other
const CL_ROW 60
const CL_TOP 128            ; where the list begins under the panel's top, and how high it is
const CL_LIST 352
const CL_H 524
const UX_CL 3200            ; + row on the screen: paste it
const UX_CLP 3210           ; + row: pin it, or not any more
const UX_CLD 3220           ; + row: delete it
const UX_CLALL 3230
const UX_CLE 3231            ; over to the emoji keyboard
const UX_CLQ 3232            ; what is searched for
const UX_CLG 3240            ; + which things are listed: 0 all, 1 text, 2 pictures, 3 files, 4 links
; what an entry is (CLIPN cell 1 says it of the clipboard)
const CK_TEXT 0
const CK_PIC 1
const CK_FILES 2
const CK_LINK 3
; the texts, a place of CL_CAP bytes each, the second form of each (CLIPR), and eight numbers: 0 the text's length, 1 pinned, 2 what it is,
; 3 the minute it was copied in, 4 the app it came from + 1, 5 the length of the second form, 6 how the text looks (CLIPN cell 3),
; 7 the picture's number (shell/clippic.p)
static CLPT 409600
static CLPR 409600
static CLPX 1600
; which place the newest is in, then the one before it, and so on
static CLPO 200
static CLPB 1024
; the entries that fit what is searched for and the kind that is chosen, in the same order
static CLPF 200
static CLPQ 64
; the caret of the search while an app has the line, and the other way round
static CLPE 128
; 0 how many there are, 1 the one chosen and 2 the first one shown (places in CLPF), 3 the count when last looked at, 4 when it changed,
; 5 something is to be taken, 6 the pinned ones are to be written again, 7 not before this tick, 8 9 where the pointer was when it opened,
; 10 which things are listed, 11 length of what is searched for, 12 how many of them there are, 13 the app that copied last + 1
static CLPS 128
fn cls k:i64 -> i64
  s = static CLPS
  ret s.u64[k]
endfn
fn cls_set k:i64 v:i64
  s = static CLPS
  s.u64[k] = v
endfn
; entry i, the newest is 0: its place, one of its numbers, its length, whether it is pinned
fn cl_at i:i64 -> i64
  o = static CLPO
  ret o.u64[i]
endfn
fn cl_x8 i:i64 k:i64 -> i64
  x = static CLPX
  ret x.u64[cl_at(i) * 8 + k]
endfn
fn cl_x8_set i:i64 k:i64 v:i64
  x = static CLPX
  x.u64[cl_at(i) * 8 + k] = v
endfn
fn cl_len i:i64 -> i64
  ret cl_x8(i, 0)
endfn
fn cl_pinned i:i64 -> i64
  ret cl_x8(i, 1)
endfn
; the minute of now, counted from the day the clock counts from
fn cl_now -> i64
  hm = gget(G_HM)
  if hm == 0
    ret gget(G_TICK) / 3600
  end
  ret gget(G_DAY) * 1440 + (hm - 1) / 100 * 60 + (hm - 1) % 100
endfn
; entry i becomes the newest
fn cl_top i:i64
  o = static CLPO
  p = o.u64[i]
  while i > 0
    o.u64[i] = o.u64[i - 1]
    i -= 1
  end
  o.u64[0] = p
endfn
; entry i goes. What it held is wiped, and its place is kept behind the last entry for the next one
fn cl_drop i:i64
  o = static CLPO
  x = static CLPX
  t = static CLPT
  f = static CLPR
  p = o.u64[i]
  at = p * CL_CAP
  n = x.u64[p * 8]
  for k 0 n
    t[at + k] = 0
  end
  n = x.u64[p * 8 + 5]
  for k 0 n
    f[at + k] = 0
  end
  if x.u64[p * 8 + 1] != 0
    cls_set(6, 1)
  end
  if x.u64[p * 8 + 7] != 0
    cp_free(p)
  end
  for k 0 8
    x.u64[p * 8 + k] = 0
  end
  n = cls(0) - 1
  while i < n
    o.u64[i] = o.u64[i + 1]
    i += 1
  end
  o.u64[n] = p
  cls_set(0, n)
endfn
; everything that is not pinned goes
fn cl_clear
  i = cls(0) - 1
  while i >= 0
    if cl_pinned(i) == 0
      cl_drop(i)
    end
    i -= 1
  end
  cls_set(1, 0)
  cls_set(2, 0)
endfn
; a place for one more entry, at the top: the oldest one that is not pinned makes room. -1 when all of them are pinned
fn cl_room -> i64
  o = static CLPO
  n = cls(0)
  if n == 0
    ; the first one ever: every place is free
    for i 0 CL_MAX
      o.u64[i] = i
    end
  end
  if n == CL_MAX
    i = n - 1
    while i >= 0
      if cl_pinned(i) == 0
        break
      end
      i -= 1
    end
    if i < 0
      ret 0 - 1
    end
    cl_drop(i)
    n -= 1
  end
  cls_set(0, n + 1)
  cl_top(n)
  ret o.u64[0]
endfn
; 1 when the n bytes of t from at on are an address of the web and nothing else
fn cl_link t:buf at:i64 n:i64 -> i64
  if n < 8
    ret 0
  end
  if n > 2000
    ret 0
  end
  for k 0 n
    if t[at + k] <= 32
      ret 0
    end
  end
  v = t[at] | t[at + 1] << 8 | t[at + 2] << 16 | t[at + 3] << 24
  ; "http", then "://" or "s://"; or "www."
  if v == 0x70747468
    k = at + 4
    if t[k] == 115
      k += 1
    end
    if (t[k] | t[k + 1] << 8 | t[k + 2] << 16) == 0x2f2f3a
      ret 1
    end
  end
  if v == 0x2e777777
    ret 1
  end
  ret 0
endfn
; whether m bytes of a from p on and of b are the same
fn cl_same a:buf p:i64 b:buf m:i64 -> i64
  for k 0 m
    if a[p + k] != b[k]
      ret 0
    end
  end
  ret 1
endfn
; the first n bytes of s are the newest entry, with what CLIPN says of them and the second form in CLIPR. What is there already moves up
; and stays pinned
fn cl_add s:buf n:i64
  n = u8_fit(s, n, CL_CAP)
  if n <= 0
    ret
  end
  c = static CLIPN
  kind = c.u64[1]
  rn = c.u64[2]
  if rn > CL_CAP
    rn = 0
  end
  r = static CLIPR
  t = static CLPT
  f = static CLPR
  m = cls(0)
  p = 0 - 1
  for i 0 m
    if cl_len(i) == n
      if cl_x8(i, 2) % 3 == kind
        at = cl_at(i) * CL_CAP
        if cl_same(t, at, s, n) != 0
          p = cl_at(i)
          cl_top(i)
          break
        end
      end
    end
  end
  if p < 0
    p = cl_room()
    if p < 0
      ret
    end
    at = p * CL_CAP
    for i 0 n
      t[at + i] = s[i]
    end
    cl_x8_set(0, 0, n)
    cl_x8_set(0, 1, 0)
  end
  at = p * CL_CAP
  ; the looks may be others than last time
  for i 0 rn
    f[at + i] = r[i]
  end
  cl_x8_set(0, 5, rn)
  cl_x8_set(0, 6, c.u64[3])
  cl_x8_set(0, 3, cl_now())
  cl_x8_set(0, 4, cls(13))
  if kind == CK_TEXT
    if cl_link(t, at, n) != 0
      kind = CK_LINK
    end
  end
  cl_x8_set(0, 2, kind)
  if ov(0) == OV_CLIPS
    cl_list()
  end
endfn
fn cl_take
  if cls(5) != 0
    cls_set(5, 0)
    c = static CLIP
    k = static CLIPN
    ; a picture is in the list already
    if k.u64[1] != CK_PIC
      cl_add(c, clip_len())
    end
  end
endfn
fn cl_tick
  cp_rest()
  cc = static UDCC
  if cc.u64[0] != cls(3)
    cls_set(3, cc.u64[0])
    cls_set(4, gget(G_TICK))
    cls_set(5, 1)
    ; whoever has the keys copied it
    a = 0
    if gget(G_START) == 0
      w = gget(G_FOCUS)
      if w u< 16
        a = wget(w, W_APP) + 1
      end
    end
    cls_set(13, a)
    ret
  end
  if gget(G_TICK) - cls(4) >= 3
    cl_take()
  end
endfn
; entry i is the clipboard again. plain: without its second form
fn cl_give i:i64 plain:i64
  t = static CLPT
  f = static CLPR
  at = cl_at(i) * CL_CAP
  n = cl_len(i)
  s = slice t at n
  clip_set(s)
  n = cl_x8(i, 5)
  kind = cl_x8(i, 2)
  if plain == 0
    if n > 0
      s = slice f at n
      clip_form(kind % 3, s, cl_x8(i, 6))
    end
    if kind == CK_PIC
      clip_pic(cl_x8(i, 7))
    end
  end
endfn

; ---------------------------------------------------------------- the panel
; where the pointer is when a panel opens: cl_x and cl_y put it there
fn cl_here
  cls_set(8, gget(G_MX))
  cls_set(9, gget(G_MY))
endfn
fn cl_toggle
  if ov(0) == OV_CLIPS
    ov_close()
    ret
  end
  cl_tick()
  cl_take()
  if ov(0) != OV_EMOJI
    cl_here()
  end
  gset(G_MENU, 0)
  ov_close()
  ov_set(0, OV_CLIPS)
  cls_set(10, 0)
  cls_set(11, 0)
  cl_list()
endfn
; both panels stand beside the pointer, below it and to its right where there is room, else on the other side
fn cl_x -> i64
  x = cls(8) + 12
  if x + CL_W > gget(G_W) - 8
    x = cls(8) - 12 - CL_W
  end
  ret clamp(x, 8, imax(gget(G_W) - CL_W - 8, 8))
endfn
fn cl_y h:i64 -> i64
  y = cls(9) + 12
  top = toph() + 8
  end_ = gget(G_H) - taskband() - 8
  if y + h > end_
    y = cls(9) - 12 - h
    if y < top
      ; no room above it either
      y = end_ - h
    end
  end
  ret imax(y, top)
endfn
; 1 when the letters searched for (small ones, n of them in CLPB from 512 on) are somewhere in entry i
fn cl_finds i:i64 n:i64 -> i64
  t = static CLPT
  q = static CLPB
  at = cl_at(i) * CL_CAP
  m = cl_len(i) - n
  c0 = q[512]
  m += 1
  for k 0 m
    c = t[at + k]
    if c - 65 u< 26
      c += 32
    end
    if c == c0
      j = 1
      while j < n
        c = t[at + k + j]
        if c - 65 u< 26
          c += 32
        end
        if c != q[512 + j]
          break
        end
        j += 1
      end
      if j >= n
        ret 1
      end
    end
  end
  ret 0
endfn
; which entries are listed
fn cl_list
  l = static CLPF
  q = static CLPQ
  b = static CLPB
  m = cls(11)
  for i 0 m
    c = q[i]
    if c - 65 u< 26
      c += 32
    end
    b[512 + i] = c
  end
  g = cls(10)
  n = 0
  all = cls(0)
  for i 0 all
    k = cl_x8(i, 2)
    ok = 1
    if g == 1
      if either(k, CK_PIC, CK_FILES) != 0
        ok = 0
      end
    end
    if g > 1
      if k != g - 1
        ok = 0
      end
    end
    if ok != 0
      if m > 0
        ok = cl_finds(i, m)
      end
    end
    if ok != 0
      l.u64[n] = i
      n += 1
    end
  end
  cls_set(12, n)
  cls_set(1, 0)
  cls_set(2, 0)
endfn
; the entry at place r of the list, or -1
fn cl_nth r:i64 -> i64
  if r u>= cls(12)
    ret 0 - 1
  end
  l = static CLPF
  ret l.u64[r]
endfn
; the list is made again with the chosen one where it was
fn cl_again
  a = cls(1)
  f = cls(2)
  cl_list()
  cls_set(1, clamp(a, 0, imax(cls(12) - 1, 0)))
  cls_set(2, f)
endfn
fn cl_rowh r:i64 -> i64
  i = cl_nth(r)
  if i >= 0
    if cl_x8(i, 2) == CK_PIC
      ret CL_TALL + 2
    end
  end
  ret CL_ROW + 2
endfn
; the first row so that place a is the last one that is seen whole
fn cl_first a:i64 -> i64
  h = 0
  while a >= 0
    h += cl_rowh(a)
    if h > CL_LIST + 2
      break
    end
    a -= 1
  end
  ret a + 1
endfn
; the chosen one is among those shown
fn cl_see
  a = cls(1)
  f = clamp(cls(2), imax(cl_first(a), 0), a)
  cls_set(2, clamp(f, 0, imax(cl_first(cls(12) - 1), 0)))
endfn
; one line of entry i, from byte `from` on, at most as wide as wc says (fit): breaks between words where it can. last: 1 says that what does not
; fit is left out, 2 only measures. Where the next line begins
fn cl_line i:i64 from:i64 xy:i64 wc:i64 last:i64 -> i64
  t = static CLPT
  b = static CLPB
  at = cl_at(i) * CL_CAP
  n = cl_len(i)
  w = wc >> 24
  while from < n
    if t[at + from] > 32
      break
    end
    from += 1
  end
  m = 0
  gap = 0
  next = from
  while from < n
    if m > 400
      break
    end
    c = t[at + from]
    if c <= 32
      gap = m
      next = from + 1
      c = 32
    end
    b[m] = c
    k = u8_more(c)
    if from + k >= n
      k = 0
    end
    for j 0 k
      b[m + 1 + j] = t[at + from + 1 + j]
    end
    k += 1
    s = slice b m k
    w -= tbuf_w(F_BODY, s)
    if w < 14
      break
    end
    m += k
    from += k
  end
  if from < n
    if last == 1
      b[m] = 133
      m += 1
    else
      if gap > 0
        m = gap
        from = next
      end
    end
  end
  if last == 2
    ret from
  end
  s = slice b 0 m
  dt(F_BODY, xy >> 16, xy & 0xffff, s, wc & 0xffffff)
  ret from
endfn
; 1 when there is nothing to see in entry i
fn cl_bare i:i64 -> i64
  t = static CLPT
  at = cl_at(i) * CL_CAP
  n = cl_len(i)
  for k 0 n
    if t[at + k] > 32
      ret 0
    end
  end
  ret 1
endfn
; the words k behind byte n of CLPB, or the number v; the new length
fn cl_say n:i64 k:i64 -> i64
  a = static ATB
  b = static CLPB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn
fn cl_num n:i64 v:i64 -> i64
  b = static CLPB
  ret uw_utoa(b, n, v)
endfn
; what the second line of entry i says: what it is, where it came from and when
fn cl_facts i:i64 -> i64
  b = static CLPB
  k = cl_x8(i, 2)
  n = 0
  if k == CK_PIC
    wh = cp_size(cl_at(i))
    n = cl_num(0, wh >> 16)
    b[n] = 32
    b[n + 1] = 195
    b[n + 2] = 151
    b[n + 3] = 32
    n = cl_num(n + 4, wh & 65535)
  else
    w = AT_CL_K_TEXT
    if cl_x8(i, 5) > 0
      w = AT_CL_K_STYLE
    end
    if k == CK_LINK
      w = AT_CL_K_LINK
    end
    if k == CK_FILES
      w = AT_CL_K_FILES
    end
    n = cl_say(0, w)
  end
  a = cl_x8(i, 4)
  ; a picture says it above, and files come from Files
  if either(k, CK_PIC, CK_FILES) != 0
    a = 0
  end
  if a > 0
    n = cl_say(n, AT_CL_FROM)
    d = slice b n 64
    n += app_name(a - 1, d)
  end
  b[n] = 44
  b[n + 1] = 32
  n += 2
  if cl_pinned(i) != 0
    ret cl_say(n, AT_CL_PINNED)
  end
  m = imax(cl_now() - cl_x8(i, 3), 0)
  if m == 0
    ret cl_say(n, AT_CL_NOW)
  end
  if m < 60
    n = cl_num(n, m)
    ret cl_say(n, AT_CL_MIN)
  end
  if m < 1440
    n = cl_num(n, m / 60)
    ret cl_say(n, AT_CL_HOUR)
  end
  n = cl_num(n, m / 1440)
  ret cl_say(n, AT_CL_DAY)
endfn
; a key and what it does, at the foot of the panel: where the next one begins
fn cl_hint x:i64 y:i64 k:i64 w:i64 -> i64
  kw = dkw(F_TINY, k) + 12
  rrect(x, y, kw, 20, pk(5, th_ink(), 22))
  dk(F_TINY, x + 6, y + 2, k, th_ink())
  dk(F_SMALL, x + kw + 6, y, w, th_muted())
  ret x + kw + 6 + dkw(F_SMALL, w) + 14
endfn
fn cl_draw
  was = pm_cover(pm_kind(PK_COPY))
  cl_paint()
  was = pm_cover(was)
endfn
fn cl_paint
  cl_see()
  x = cl_x()
  y = cl_y(CL_H)
  desk_panel(x, y, CL_W, CL_H, 252)
  ux_hit(UX_BLOCK, x, y, CL_W, CL_H)
  was = cw()
  cw_set(0)
  ink = th_ink()
  dk(F_ROWT, x + 20, y + 11, AT_CL_TITLE, ink)
  tw = dkw(F_ROWT, AT_CL_TITLE)
  em_draw_key(0, x + 26 + tw, y + 8, 34)
  ux_hit(UX_CLE, x + 26 + tw, y + 8, 34, 34)
  all = cls(0)
  if all > 0
    tw = dkw(F_BODY, AT_CL_CLEAR)
    dk(F_BODY, x + CL_W - 26 - tw, y + 14, AT_CL_CLEAR, ink)
    ux_hit(UX_CLALL, x + CL_W - 38 - tw, y + 7, tw + 24, 36)
  end
  q = static CLPQ
  m = cls(11)
  s = slice q 0 m
  cl_swap()
  sfield(x + 12, y + 46, CL_W - 24, s, 1)
  cl_swap()
  if m == 0
    dk(F_SMALL, x + 54, y + 55, AT_CL_FIND, th_muted())
  end
  ux_hit(UX_CLQ, x + 12, y + 46, CL_W - 24, 36)
  gx = x + 12
  for g 0 5
    tw = dkw(F_SMALL, AT_CL_G_ALL + g) + 20
    c = ink
    if g == cls(10)
      rrect(gx, y + 91, tw, 28, pk(8, th_acc(), 256))
      c = 0xffffff
    else
      rrect(gx, y + 91, tw, 28, pk(8, ink, 20))
    end
    dk(F_SMALL, gx + 10, y + 95, AT_CL_G_ALL + g, c)
    ux_hit(UX_CLG + g, gx, y + 91, tw, 28)
    gx += tw + 6
  end
  n = cls(12)
  if n == 0
    if all == 0
      dkc(F_BODY, x, CL_W, y + CL_TOP + 120, AT_CL_NONE, ink)
      dkc(F_SMALL, x, CL_W, y + CL_TOP + 148, AT_CL_HOW, th_muted())
    else
      dkc(F_BODY, x, CL_W, y + CL_TOP + 120, AT_EM_NONE, th_muted())
    end
  end
  f = cls(2)
  ry = y + CL_TOP
  r = 0
  while r < CL_ROWS
    i = cl_nth(f + r)
    if i < 0
      break
    end
    rh = cl_rowh(f + r) - 2
    if ry + rh > y + CL_TOP + CL_LIST
      break
    end
    cl_row(i, r, x, ry)
    ry += rh + 2
    r += 1
  end
  if r < n
    ; where in the list this is
    len = CL_LIST - 8
    b = imax(len * r / n, 24)
    rrect(x + CL_W - 7, y + CL_TOP + (len - b) * f / (n - r), 3, b, pk(1, ink, 90))
  end
  fy = y + CL_H - 32
  rrect(x + 12, fy - 9, CL_W - 24, 1, pk(0, th_line(), 256))
  gx = cl_hint(x + 16, fy, AT_CL_H1, AT_CL_H2)
  gx = cl_hint(gx, fy, AT_CL_H3, AT_CL_H4)
  gx = cl_hint(gx, fy, AT_CL_H5, AT_CL_H6)
  cw_set(was)
endfn
; entry i as row r of the panel, at x y
fn cl_row i:i64 r:i64 x:i64 y:i64
  ink = th_ink()
  k = cl_x8(i, 2)
  rh = CL_ROW
  tx0 = x + 68
  if k == CK_PIC
    rh = CL_TALL
    tx0 = x + 160
  end
  if i == cl_nth(cls(1))
    rrect(x + 8, y, CL_W - 16, rh, pk(10, ink, 30))
  end
  if k == CK_PIC
    cp_draw(cl_at(i), r, x + 20, y + 12)
  else
    rrect(x + 20, y + 12, 36, 36, pk(9, th_acc(), 34))
    g = 84
    if cl_x8(i, 5) > 0
      g = 136
    end
    if k == CK_FILES
      g = 29
    end
    if k == CK_LINK
      g = 162
    end
    ic(g, x + 29, y + 21, 18, th_acc_text())
  end
  ty = y + rh / 2 - 21
  w = x + CL_W - 92 - tx0
  c = ink
  look = cl_x8(i, 6)
  if look & 0xffffff != 0
    ; in its own colour, as far as that can be read here
    c = lc_ink(look & 0xffffff, th_card())
  end
  if cl_bare(i) != 0
    dk(F_BODY, tx0, ty, AT_CL_BLANK, th_muted())
  else
    cl_line(i, 0, (tx0 << 16) | ty, fit(w, c), 1)
  end
  b = static CLPB
  n = cl_facts(i)
  s = slice b 0 n
  dtf(F_SMALL, tx0, ty + 23, s, fit(w, th_muted()))
  ux_hit(UX_CL + r, x + 8, y, CL_W - 96, rh)
  bx = x + CL_W - 84
  by = y + rh / 2 - 17
  c = th_muted()
  if cl_pinned(i) != 0
    rrect(bx, by, 34, 34, pk(9, th_acc(), 70))
    c = ink
  end
  ic(40, bx + 8, by + 8, 18, c)
  ux_hit(UX_CLP + r, bx, by, 34, 34)
  ic(31, bx + 44, by + 8, 18, th_muted())
  ux_hit(UX_CLD + r, bx + 36, by, 34, 34)
endfn
fn cl_swap
  l = static LN
  e = static CLPE
  for i 0 16
    v = l.u64[i]
    l.u64[i] = e.u64[i]
    e.u64[i] = v
  end
endfn
; the entry at place r goes on the clipboard, and into whatever has the keys
fn cl_pick r:i64 plain:i64
  i = cl_nth(r)
  if i < 0
    ret
  end
  cl_give(i, plain)
  cl_top(i)
  ov_close()
  shell_key(118, 4)
endfn
fn cl_pin r:i64
  i = cl_nth(r)
  if i < 0
    ret
  end
  cl_x8_set(i, 1, 1 - cl_pinned(i))
  cls_set(6, 1)
endfn
fn cl_out r:i64
  i = cl_nth(r)
  if i < 0
    ret
  end
  cl_drop(i)
  cl_again()
endfn
fn cl_click id:i64 -> i64
  f = cls(2)
  if either(id, UX_BLOCK, UX_CLQ) != 0
    ret 1
  end
  if id == UX_CLE
    em_toggle()
    ret 1
  end
  if id == UX_CLALL
    cl_clear()
    cl_list()
    ret 1
  end
  a = id - UX_CLG
  if a u< 5
    cls_set(10, a)
    cl_list()
    ret 1
  end
  a = id - UX_CL
  if a u< CL_ROWS
    cl_pick(f + a, 0)
    ret 1
  end
  a = id - UX_CLP
  if a u< CL_ROWS
    cls_set(1, f + a)
    cl_pin(f + a)
    ret 1
  end
  a = id - UX_CLD
  if a u< CL_ROWS
    cl_out(f + a)
    ret 1
  end
  ; beside it: it closes, and nothing else happens
  ov_close()
  ret 1
endfn
fn cl_move by:i64
  cls_set(1, clamp(cls(1) + by, 0, imax(cls(12) - 1, 0)))
endfn
; the wheel, by lines: up is more than 0
fn cl_wheel by:i64
  top = imax(cl_first(cls(12) - 1), 0)
  f = clamp(cls(2) - by, 0, top)
  cls_set(2, f)
  a = imax(cls(1), f)
  while cl_first(a) > f
    a -= 1
  end
  cls_set(1, a)
endfn
fn cl_key c:i64 mods:i64 -> i64
  if c == 10
    ; the other code of Enter
    c = 13
  end
  if c == 13
    if gget(G_KF) != 0
      ret 0
    end
    cl_pick(cls(1), mods & 8)
    ret 1
  end
  if c == 27
    ov_close()
    ret 1
  end
  if c == 9
    if mods & 4 != 0
      ; round the controls, as everywhere
      if mods & 8 != 0
        ux_prev()
      else
        ux_next()
      end
      ret 1
    end
    ; the next kind of things, or with Shift the one before
    g = cls(10) + 1
    if mods & 8 != 0
      g = cls(10) + 4
    end
    cls_set(10, g % 5)
    cl_list()
    ret 1
  end
  if c == 202
    cl_move(0 - 1)
    ret 1
  end
  if c == 203
    cl_move(1)
    ret 1
  end
  if c == 127
    cl_out(cls(1))
    ret 1
  end
  if mods & 4 != 0
    if either(c, 112, 80) != 0
      cl_pin(cls(1))
      ret 1
    end
  end
  q = static CLPQ
  n = cls(11)
  if n == 0
    if c == 208
      cl_move(0 - CL_MAX)
      ret 1
    end
    if c == 214
      cl_move(CL_MAX)
      ret 1
    end
  end
  cl_swap()
  ln_mods(mods)
  was = ln_sum(q, n)
  m = ln_edit(q, n, 40, c)
  new = ln_sum(q, m)
  cl_swap()
  cls_set(11, m)
  if new != was
    cl_list()
  end
  ret 1
endfn
