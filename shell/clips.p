; shell/clips.p: what was copied lately, on Super+V. Compact P-Type (lowered by `p op`).
;
; The clipboard itself is CLIP (apps/sdk.p): one text, the last one copied. This keeps the 25 texts before it. Every clip_set of the
; desktop and of a program counts one up (UDCC); once the count has stood still for a moment (a program hands a long text over in
; pieces), cl_tick takes what is there. A password never gets here, because a secret line never copies (ln_secret, apps/line.p).
;
; The list is in memory only and gone after a restart. Entries a person pinned are written to /clips (shell/clipkeep.p), which is beside
; the home folder, not in it, so no app can open it. No call gives a program this list: it can ask for the clipboard and nothing else.
const OV_CLIPS 11
const CL_MAX 25
const CL_CAP 16384
const CL_W 420
const CL_ROW 56
const CL_SEE 6
const UX_CL 3200            ; + row on the screen: paste it
const UX_CLP 3210           ; + row: pin it, or not any more
const UX_CLD 3220           ; + row: delete it
const UX_CLALL 3230
const UX_CLE 3231            ; over to the emoji keyboard
; the texts, a place of CL_CAP bytes each, and for each place its length and whether it is pinned
static CLPT 409600
static CLPX 400
; which place the newest is in, then the one before it, and so on
static CLPO 200
static CLPB 512
; 0 how many there are, 1 the one chosen, 2 the first one shown, 3 the count when last looked at, 4 when it changed, 5 something is
; to be taken, 6 the pinned ones are to be written again, 7 not before this tick
static CLPS 64
fn cls k:i64 -> i64
  s = static CLPS
  ret s.u64[k]
endfn
fn cls_set k:i64 v:i64
  s = static CLPS
  s.u64[k] = v
endfn
; entry i, the newest is 0: its place, its length, whether it is pinned
fn cl_at i:i64 -> i64
  o = static CLPO
  ret o.u64[i]
endfn
fn cl_len i:i64 -> i64
  x = static CLPX
  ret x.u64[cl_at(i) * 2]
endfn
fn cl_pinned i:i64 -> i64
  x = static CLPX
  ret x.u64[cl_at(i) * 2 + 1]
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
; entry i goes. Its text is wiped, and its place is kept behind the last entry for the next one
fn cl_drop i:i64
  o = static CLPO
  x = static CLPX
  t = static CLPT
  p = o.u64[i]
  at = p * CL_CAP
  n = x.u64[p * 2]
  for k 0 n
    t[at + k] = 0
  end
  if x.u64[p * 2 + 1] != 0
    cls_set(6, 1)
  end
  x.u64[p * 2] = 0
  x.u64[p * 2 + 1] = 0
  n = cls(0) - 1
  while i < n
    o.u64[i] = o.u64[i + 1]
    i += 1
  end
  o.u64[n] = p
  cls_set(0, n)
  cls_set(1, clamp(cls(1), 0, imax(n - 1, 0)))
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
; the first n bytes of s are the newest entry. A text that is there already moves up and stays pinned
fn cl_add s:buf n:i64
  n = u8_fit(s, n, CL_CAP)
  if n <= 0
    ret
  end
  t = static CLPT
  m = cls(0)
  for i 0 m
    if cl_len(i) == n
      at = cl_at(i) * CL_CAP
      k = 0
      while k < n
        if t[at + k] != s[k]
          break
        end
        k += 1
      end
      if k == n
        cl_top(i)
        ret
      end
    end
  end
  p = cl_room()
  if p < 0
    ret
  end
  at = p * CL_CAP
  for i 0 n
    t[at + i] = s[i]
  end
  x = static CLPX
  x.u64[p * 2] = n
  x.u64[p * 2 + 1] = 0
endfn
fn cl_take
  if cls(5) != 0
    cls_set(5, 0)
    c = static CLIP
    cl_add(c, clip_len())
  end
endfn
fn cl_tick
  cc = static UDCC
  if cc.u64[0] != cls(3)
    cls_set(3, cc.u64[0])
    cls_set(4, gget(G_TICK))
    cls_set(5, 1)
    ret
  end
  if gget(G_TICK) - cls(4) >= 3
    cl_take()
  end
endfn

; ---------------------------------------------------------------- the panel
fn cl_toggle
  if ov(0) == OV_CLIPS
    ov_close()
    ret
  end
  cl_tick()
  cl_take()
  gset(G_MENU, 0)
  ov_close()
  ov_set(0, OV_CLIPS)
  cls_set(1, 0)
  cls_set(2, 0)
endfn
fn cl_h -> i64
  ret 64 + CL_ROW * CL_SEE + 12
endfn
fn cl_x -> i64
  ret (gget(G_W) - CL_W) / 2
endfn
fn cl_y -> i64
  ret imax(gget(G_H) - taskband() - cl_h() - 14, toph() + 8)
endfn
; the chosen one is among those shown
fn cl_see
  a = cls(1)
  f = clamp(cls(2), imax(a - CL_SEE + 1, 0), a)
  cls_set(2, clamp(f, 0, imax(cls(0) - CL_SEE, 0)))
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
fn cl_draw
  was = pm_cover(pm_kind(PK_COPY))
  cl_paint()
  was = pm_cover(was)
endfn
fn cl_paint
  cl_see()
  x = cl_x()
  y = cl_y()
  h = cl_h()
  desk_panel(x, y, CL_W, h, 245)
  ux_hit(UX_BLOCK, x, y, CL_W, h)
  was = cw()
  cw_set(0)
  ink = th_ink()
  dk(F_ROWT, x + 20, y + 17, AT_CL_TITLE, ink)
  tw = dkw(F_ROWT, AT_CL_TITLE)
  em_draw_key(0, x + 28 + tw, y + 14, 34)
  ux_hit(UX_CLE, x + 28 + tw, y + 14, 34, 34)
  n = cls(0)
  if n == 0
    dkc(F_BODY, x, CL_W, y + 64 + CL_ROW * 2, AT_CL_NONE, ink)
    dkc(F_SMALL, x, CL_W, y + 64 + CL_ROW * 2 + 28, AT_CL_HOW, th_muted())
    cw_set(was)
    ret
  end
  tw = dkw(F_BODY, AT_CL_CLEAR)
  dk(F_BODY, x + CL_W - 26 - tw, y + 20, AT_CL_CLEAR, ink)
  ux_hit(UX_CLALL, x + CL_W - 38 - tw, y + 13, tw + 24, 36)
  f = cls(2)
  for r 0 CL_SEE
    i = f + r
    if i < n
      ry = y + 64 + r * CL_ROW
      if i == cls(1)
        rrect(x + 8, ry, CL_W - 16, CL_ROW - 4, pk(10, ink, 30))
      end
      wc = fit(CL_W - 124, ink)
      ty = ry + 5
      to = cl_line(i, 0, 0, wc, 2)
      if to >= cl_len(i)
        ; one line stands in the middle
        ty = ry + 15
      end
      cl_line(i, 0, ((x + 20) << 16) | ty, wc, 0)
      if to < cl_len(i)
        cl_line(i, to, ((x + 20) << 16) | (ry + 26), wc, 1)
      end
      if cl_bare(i) != 0
        dk(F_BODY, x + 20, ty, AT_CL_BLANK, th_muted())
      end
      ux_hit(UX_CL + r, x + 8, ry, CL_W - 96, CL_ROW - 4)
      bx = x + CL_W - 84
      c = th_muted()
      if cl_pinned(i) != 0
        rrect(bx, ry + 9, 34, 34, pk(17, th_acc(), 70))
        c = ink
      end
      ic(40, bx + 8, ry + 17, 18, c)
      ux_hit(UX_CLP + r, bx, ry + 9, 34, 34)
      ic(31, bx + 44, ry + 17, 18, th_muted())
      ux_hit(UX_CLD + r, bx + 36, ry + 9, 34, 34)
    end
  end
  if n > CL_SEE
    ; where in the list this is
    len = CL_ROW * CL_SEE - 8
    b = imax(len * CL_SEE / n, 24)
    rrect(x + CL_W - 7, y + 64 + (len - b) * f / (n - CL_SEE), 3, b, pk(1, ink, 90))
  end
  cw_set(was)
endfn
; entry i goes on the clipboard, and into whatever has the keys
fn cl_pick i:i64
  if i >= cls(0)
    ret
  end
  t = static CLPT
  at = cl_at(i) * CL_CAP
  n = cl_len(i)
  s = slice t at n
  clip_set(s)
  cl_top(i)
  ov_close()
  shell_key(118, 4)
endfn
fn cl_pin i:i64
  if i >= cls(0)
    ret
  end
  x = static CLPX
  k = cl_at(i) * 2 + 1
  x.u64[k] = 1 - x.u64[k]
  cls_set(6, 1)
endfn
fn cl_click id:i64 -> i64
  f = cls(2)
  if id == UX_BLOCK
    ret 1
  end
  if id == UX_CLE
    em_toggle()
    ret 1
  end
  if id == UX_CLALL
    cl_clear()
    ret 1
  end
  a = id - UX_CL
  if a u< CL_SEE
    cl_pick(f + a)
    ret 1
  end
  a = id - UX_CLP
  if a u< CL_SEE
    cls_set(1, f + a)
    cl_pin(f + a)
    ret 1
  end
  a = id - UX_CLD
  if a u< CL_SEE
    cl_drop(f + a)
    ret 1
  end
  ; beside it: it closes, and nothing else happens
  ov_close()
  ret 1
endfn
fn cl_move by:i64
  cls_set(1, clamp(cls(1) + by, 0, imax(cls(0) - 1, 0)))
endfn
; the wheel, by lines: up is more than 0
fn cl_wheel by:i64
  top = imax(cls(0) - CL_SEE, 0)
  f = clamp(cls(2) - by, 0, top)
  cls_set(2, f)
  cls_set(1, clamp(cls(1), f, f + CL_SEE - 1))
endfn
fn cl_key c:i64 mods:i64 -> i64
  if c == 10
    ; the other code of Enter
    c = 13
  end
  if c == 9
    ; round the controls, as everywhere
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret 1
  end
  if c == 13
    if gget(G_KF) != 0
      ret 0
    end
    cl_pick(cls(1))
    ret 1
  end
  if c == 27
    ov_close()
  end
  if c == 202
    cl_move(0 - 1)
  end
  if c == 203
    cl_move(1)
  end
  if c == 208
    cl_move(0 - CL_MAX)
  end
  if c == 214
    cl_move(CL_MAX)
  end
  if either(c, 127, 8) != 0
    if cls(0) > 0
      cl_drop(cls(1))
    end
  end
  if either(c, 112, 80) != 0
    cl_pin(cls(1))
  end
  ret 1
endfn
