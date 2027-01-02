; shell/tabside.p (compact P-Type): the same tabs down the left side of the window (docs/TABS.md). Which tabs there are, their groups,
; dragging, tearing off and joining are those of shell/tabs.p and shell/tabhand.p: a place along the row (TT_X, TT_W) is here a place
; from the window's top down. The app gets a narrower window: the desktop moves what it draws and what it hears by ts_side.
const TW_VERT 14      ; what was chosen: 0 on top, 1 at the side, 2 at the side and folded to the pictures
const TW_SCR 15       ; how far the list is rolled, px, and where it is drawn, 1/256 px
const TW_SCRX 16
const TW_SEEN 17      ; the tab in front the list was last rolled to, + 1
const TV_W 264
const TV_F 58
const TV_ROW 38
const TV_PIN 42       ; a row of pinned tabs, four to a row
const TV_FOOT 46      ; what was closed last
const HT_FOLD 4001
const HT_FIND 4002
const HT_OLD 4003
const HT_LIST 4004
const UX_TABF 3191    ; the same with the keys
const TD_Y 22
const TD_FIND 23      ; the window whose tabs are searched, 0 none; how many letters
const TD_FLEN 24
const TD_LAT 25        ; which row of the list of all tabs the keys are on
const VT_ALL 255      ; the box that is open lists every tab, it is not a group's
const VT_LN 16         ; so many rows at a time
const VT_LW 320
static TVF 64
static TVM 256

; how the tabs of w stand: 0 on top, 1 at the side, 2 folded. A narrow window has no room for names, a very narrow one for no column
fn vt w:i64 -> i64
  m = tw(w, TW_VERT)
  if m == 0
    ret 0
  end
  if tw(w, TW_ON) == 0
    ret 0
  end
  ww = wget(w, W_W)
  if ww < 440
    ret 0
  end
  if ww < 760
    ret 2
  end
  ret m
endfn
; every tick: the choice is the app's, so all its windows follow it wherever it was made. How far the column is folded is each window's
fn vt_follow
  for w 1 WMAXW
    if ts_has(w) != 0
      p = vt_last(wget(w, W_APP))
      m = tw(w, TW_VERT)
      if imin(p, 1) != imin(m, 1)
        if td(TD_K) == 0
          vt_set(w, p)
        end
      end
    end
  end
endfn
; how much of the window's left side they take
fn ts_side w:i64 -> i64
  m = vt(w)
  if m == 1
    ret TV_W
  end
  if m == 2
    ret TV_F
  end
  ret 0
endfn
fn vt_bit a:i64 -> i64
  if a == A_FILES
    ret 2
  end
  if a == A_SET
    ret 4
  end
  if a == A_BROWSER
    ret 6
  end
  if a == A_TERM
    ret 8
  end
  ret 0
endfn
; a new window of app a has its tabs where they were put last
fn vt_last a:i64 -> i64
  m = (ss_get(S_TABSIDE) >> vt_bit(a)) & 3
  if m > 2
    ret 0
  end
  ret m
endfn
fn vt_set w:i64 m:i64
  tw_set(w, TW_VERT, m)
  tw_set(w, TW_LAID, 0)
  tw_set(w, TW_SCR, 0)
  tw_set(w, TW_SCRX, 0)
  tw_set(w, TW_SEEN, 0)
  tw_set(w, TW_FRZ, 0)
  if td(TD_FIND) == w
    td_set(TD_FIND, 0)
  end
endfn
; the app asks (or the menu): m as in TW_VERT, anything else only asks
fn ts_vert w:i64 m:i64 -> i64
  if ts_has(w) == 0
    ret 0
  end
  if m >= 0
    if m <= 2
      vt_set(w, m)
      b = vt_bit(wget(w, W_APP))
      ss_put(S_TABSIDE, (ss_get(S_TABSIDE) & (0xffffff ^ (3 << b))) | m << b)
    end
  end
  ret tw(w, TW_VERT)
endfn

; ---------------------------------------------------------------- where everything stands
; from the window's top to the first row
fn vt_top m:i64 -> i64
  if m == 1
    ret TITLEH + 44
  end
  ret TITLEH + 86
endfn
; what lies between the pinned tabs and the others, 1/256 px. n: how many are pinned
fn vt_gap w:i64 n:i64 -> i64
  m = vt(w)
  if n * m == 0
    ret 0
  end
  if m == 2
    ret 11 * 256
  end
  ; the last row of them is filled up
  ret ((4 - (n & 3)) & 3) * (TV_PIN * 64) + 6 * 256
endfn
; where the first tab begins
fn tbr_start w:i64 -> i64
  m = vt(w)
  if m == 0
    ret wt_left(w) * 256
  end
  ret vt_top(m) * 256 - tw(w, TW_SCRX)
endfn
; the name of a group and what follows it, px
fn tbr_chipg w:i64 g:i64 -> i64
  m = vt(w)
  if m == 0
    ret tbr_chipw(w, g) + 6
  end
  if m == 1
    ret 38
  end
  ret 30
endfn
; the pointer along the row, px from the window's corner
fn tbr_along w:i64 dx:i64 dy:i64 -> i64
  m = vt(w)
  if m == 0
    ret dx
  end
  if m == 1
    n = ts_pins(w)
    y0 = tbr_start(w) / 256
    if n != 0
      if dy >= y0
        if dy < y0 + (n + 3) / 4 * TV_PIN
          r = (dy - y0) / TV_PIN
          ret y0 + r * TV_PIN + clamp((dx - 10) * TV_PIN / (TV_W - 20), 0, TV_PIN - 1)
        end
      end
    end
  end
  ret dy
endfn
; the pointer that holds tabs, along the row of w
fn tbr_point w:i64 -> i64
  ret tbr_along(w, td(TD_X) - wget(w, W_X), td(TD_Y) - wget(w, W_Y))
endfn
; the list is rolled so far that the tab in front is seen, and no further than it is long
fn vt_roll w:i64 dt:i64
  m = vt(w)
  if m == 0
    ret
  end
  top = vt_top(m) * 256
  room = tbr_room(w) * 256
  scr = tw(w, TW_SCR) * 256
  off = tbr_start(w)
  all = tw(w, TW_PLUST) - off
  a = tw(w, TW_ACT)
  if a >= 0
    if tw(w, TW_SEEN) != a + 1
      tw_set(w, TW_SEEN, a + 1)
      p = tt(w, a, TT_TX) - off
      if p < scr
        scr = p
      end
      if p + TV_ROW * 256 > scr + room
        scr = p + TV_ROW * 256 - room
      end
    end
  end
  if tbr_hand(w) != 0
    ; held at an end of the list: it rolls on
    y = td(TD_Y) - wget(w, W_Y)
    if y < vt_top(m) + 14
      scr -= dt * 60
    end
    if y > wget(w, W_H) - TV_FOOT - 14
      scr += dt * 60
    end
  end
  scr = clamp(scr, 0, imax(all - room, 0))
  tw_set(w, TW_SCR, scr / 256)
  old = tw(w, TW_SCRX)
  new_ = tbr_ease(old, scr / 256 * 256, dt)
  if new_ == old
    ret
  end
  ; the tabs go with it at once: only the list glides
  tw_set(w, TW_SCRX, new_)
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_X) != 0
      tt_set(w, s, TT_X, tt(w, s, TT_X) + old - new_)
    end
  end
  for g 1 TSG_E
    if tgr(w, g, 8) != 0
      tg_set(w, g, 8, tgr(w, g, 8) + old - new_)
    end
  end
endfn
; the wheel over the list: 1 when it is there
fn ts_wheel w:i64 x:i64 n:i64 -> i64
  if x - wget(w, W_X) u>= ts_side(w)
    ret 0
  end
  tw_set(w, TW_SCR, imax(tw(w, TW_SCR) - n * 57, 0))
  ret 1
endfn
; the box of slot s in window w, into TVM 0 to 3, px from the window's corner
fn vt_box w:i64 s:i64
  b = static TVM
  p = tt(w, s, TT_X)
  h = tt(w, s, TT_W) / 256
  if vt(w) == 2
    b.u64[0] = 9
    b.u64[1] = p / 256
    b.u64[2] = 40
    b.u64[3] = h - 2
    ret
  end
  if tt(w, s, TT_FLAG) & TF_PIN != 0
    y0 = tbr_start(w)
    r = imax(p - y0, 0) / (TV_PIN * 256)
    c = (p - y0 - r * TV_PIN * 256) * (TV_W - 20) / (TV_PIN * 256)
    b.u64[0] = 10 + c
    b.u64[1] = y0 / 256 + r * TV_PIN
    b.u64[2] = (TV_W - 20) / 4 - 4
    b.u64[3] = TV_PIN - 4
    ret
  end
  in = 0
  if tt(w, s, TT_GRP) != 0
    in = 10
  end
  b.u64[0] = 10 + in
  b.u64[1] = p / 256
  b.u64[2] = TV_W - 20 - in
  b.u64[3] = h - 2
endfn
; what is at dx, dy from the window's corner (ts_at)
fn vt_at w:i64 dx:i64 dy:i64 -> i64
  m = vt(w)
  side = ts_side(w)
  if dx u>= side
    ret 0
  end
  if dy < TITLEH
    ret 0
  end
  if dy >= wget(w, W_H)
    ret 0
  end
  if dy < vt_top(m)
    if m == 1
      if dx - 8 u< 38
        ret HT_FOLD
      end
      if dx - side + 46 u< 38
        ret HT_PLUS
      end
      if dx - 50 u< side - 100
        ret HT_FIND
      end
      ret 0
    end
    if dy < TITLEH + 38
      ret HT_FOLD
    end
    if dy < TITLEH + 76
      ret HT_PLUS
    end
    ret 0
  end
  if dy >= wget(w, W_H) - TV_FOOT
    ret HT_OLD
  end
  if dx < 4
    ret 0
  end
  if dx >= side - 6
    ret 0
  end
  a = tbr_along(w, dx, dy) * 256 + 128
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    if a - tt(w, s, TT_X) u< tt(w, s, TT_W)
      if tbr_closes(w, s) != 0
        if dx >= side - 40
          ret HT_X + s
        end
      end
      ret HT_TAB + s
    end
  end
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if ts_gfirst(w, g) >= 0
        if a - tgr(w, g, 8) u< tgr(w, g, 9)
          ret HT_G + g
        end
      end
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- searching
; is slot s not to be seen: folded away in its group, or not what is searched?
fn ts_hid w:i64 s:i64 -> i64
  n = td(TD_FLEN)
  if td(TD_FIND) != w
    ret ts_folded(w, s)
  end
  if n == 0
    ret ts_folded(w, s)
  end
  if vt_match(w, s, TT_NAME, tt(w, s, TT_NLEN)) != 0
    ret 0
  end
  if vt_match(w, s, TT_SUB, tt(w, s, TT_SLEN)) != 0
    ret 0
  end
  ret 1
endfn
fn vt_low c:i64 -> i64
  if c - 65 u< 26
    ret c + 32
  end
  ret c
endfn
fn vt_match w:i64 s:i64 k:i64 m:i64 -> i64
  t = static TST
  f = static TVF
  a = ((w * TSN + s) * 32 + k) * 8
  n = td(TD_FLEN)
  i = 0
  while i + n <= m
    j = 0
    while j < n
      if vt_low(t[a + i + j]) != f[j]
        break
      end
      j += 1
    end
    if j == n
      ret 1
    end
    i += 1
  end
  ret 0
endfn
; a key while tabs are searched: 1 when it was for the search
fn ts_fkey c:i64 mods:i64 -> i64
  w = td(TD_FIND)
  if w == 0
    ret 0
  end
  if gget(G_FOCUS) != w
    td_set(TD_FIND, 0)
    ret 0
  end
  if vt(w) != 1
    td_set(TD_FIND, 0)
    ret 0
  end
  if mods & 7 != 0
    td_set(TD_FIND, 0)
    ret 0
  end
  n = td(TD_FLEN)
  if c == 27
    td_set(TD_FIND, 0)
    ret 1
  end
  if c == 8
    td_set(TD_FLEN, imax(n - 1, 0))
    ret 1
  end
  ok = 0
  if c == 13
    ok = 1
  end
  if c == 10
    ok = 1
  end
  if ok != 0
    m = tw(w, TW_CNT)
    for p 0 m
      s = to(w, p)
      if ts_hid(w, s) == 0
        td_set(TD_FIND, 0)
        ts_go(w, s)
        ret 1
      end
    end
    ret 1
  end
  if c - 32 u< 95
    if n < 40
      f = static TVF
      f[n] = vt_low(c)
      td_set(TD_FLEN, n + 1)
    end
    ret 1
  end
  ; an arrow or another key of the desktop's: the search is over
  td_set(TD_FIND, 0)
  ret 0
endfn
; a click anywhere ends it
fn ts_fend
  td_set(TD_FIND, 0)
endfn

; ---------------------------------------------------------------- drawing
; the picture of a tab, or that it is being fetched
fn vt_pic w:i64 s:i64 x:i64 y:i64 ink:i64
  if tt(w, s, TT_FLAG) & TF_LOAD != 0
    tbr_spin(x + 9, y + 9, ink)
    ret
  end
  tbr_pic(w, s, x, y)
endfn
; a name in a room of m px; its end fades when it goes on. at: where it is in TST, n bytes
fn tbr_name w:i64 s:i64 x:i64 y:i64 m:i64 look:i64
  ink = look & 0xffffff
  bg = look >> 24
  n = tt(w, s, TT_NLEN)
  if m < 12
    ret
  end
  if n == 0
    b = static TXT
    n = text(app_tk(wget(w, W_APP)))
    q = slice b 0 n
    r = dtfk(F_SMALL, x, y, q, fit(m, ink))
    ret
  end
  t = static TST
  a = ((w * TSN + s) * 32 + TT_NAME) * 8
  q = slice t a n
  r = dtf(F_SMALL, x, y, q, fit(m, ink))
  if tbuf_w(F_SMALL, q) > m
    for i 0 5
      rrect(x + m - 20 + i * 4, y + 1, 4, 20, pk(0, bg, 60 + i * 45))
    end
  end
endfn
; one tab at x, y. up: it is in the hand
fn vt_tab w:i64 s:i64 x:i64 y:i64 up:i64
  b = static TVM
  vt_box(w, s)
  bx = b.u64[0]
  by = b.u64[1]
  bw = b.u64[2]
  bh = b.u64[3]
  m = vt(w)
  if bh < 6
    ret
  end
  ; what is rolled away is not drawn; a row that is half away is covered by the head or the foot
  if by + bh <= vt_top(m) - 2
    ret
  end
  if by >= wget(w, W_H) - TV_FOOT
    ret
  end
  f = tt(w, s, TT_FLAG)
  hot = tw(w, TW_HOT)
  bg = tc_side()
  ink = mix(th_ink(), th_muted(), 150)
  lit = 0
  if hot == HT_TAB + s
    lit = 1
  end
  if hot == HT_X + s
    lit = 1
  end
  if tt(w, s, TT_SEL) != 0
    lit = 2
  end
  pin = f & TF_PIN
  fill = lit
  if pin != 0
    if m == 1
      ; a pinned tab has a ground of its own
      bg = mix(bg, th_ink(), 14)
      fill = 1
    end
  end
  if lit != 0
    bg = mix(bg, tc_card(), 70 + lit * 60)
  end
  if f & TF_PRIV != 0
    bg = tc_priv(0)
    ink = 0xffffff
    fill = 1
  end
  on = 0
  if s == tw(w, TW_ACT)
    on = 1
    fill = 1
    bg = tc_card()
    if f & TF_PRIV != 0
      bg = tc_priv(1)
    else
      ink = th_ink()
    end
  end
  x += bx
  y += by
  if on + up != 0
    rrect(x, y + 1, bw, bh, pk(10, 0x30121a, 22 + up * 20))
  end
  if fill + up != 0
    rrect(x, y, bw, bh, pk(9, bg, 256))
  end
  if bh < 20
    ret
  end
  cy = y + bh / 2
  if m == 2
    vt_pic(w, s, x + 11, cy - 9, ink)
    vt_mark(w, s, x + 28, cy - 14)
    ret
  end
  if pin != 0
    vt_pic(w, s, x + bw / 2 - 9, cy - 9, ink)
    vt_mark(w, s, x + bw - 14, y + 5)
    ret
  end
  vt_pic(w, s, x + 10, cy - 9, ink)
  room = bw - 38 - 10
  e = x + bw - 28
  close = lit & 1
  if on != 0
    close = 1
  end
  if td(TD_K) > 3
    close = on
  end
  if close != 0
    room -= 24
  end
  if f & TF_SND != 0
    room -= 22
    ic(11, e - close * 22 + 4, cy - 7, 14, th_acc_text())
  end
  if f & (TF_DONE | TF_BAD) != 0
    room -= 18
    rrect(x + 38 + room + 5, cy - 4, 8, 8, pk(4, tbr_dot(f), 256))
  end
  if f & TF_DIRTY != 0
    if hot != HT_X + s
      if close == 0
        room -= 18
      end
      if lit == 0
        close = 0
        rrect(e + 7, cy - 4, 8, 8, pk(4, th_acc(), 256))
      end
    end
  end
  tbr_name(w, s, x + 38, cy - 9, room, ink | bg << 24)
  if close != 0
    if hot == HT_X + s
      rrect(e, cy - 11, 22, 22, pk(7, ink, 34))
    end
    ic(54, e + 4, cy - 7, 14, ink)
  end
endfn
; what a tab without its name still tells: not saved, or that it plays
fn vt_mark w:i64 s:i64 x:i64 y:i64
  f = tt(w, s, TT_FLAG)
  if f & TF_DIRTY != 0
    rrect(x, y + 2, 7, 7, pk(3, th_acc(), 256))
    ret
  end
  if f & TF_SND != 0
    rrect(x - 3, y - 1, 14, 14, pk(7, tc_card(), 256))
    ic(11, x - 2, y, 12, th_acc_text())
  end
endfn
; the name of a group, how many are in it, whether it is folded; and the line of its colour beside its tabs
fn vt_group w:i64 g:i64 x:i64 y:i64
  m = vt(w)
  col = tgr(w, g, 1)
  a = tgr(w, g, 8) / 256
  top = vt_top(m) - 2
  end_ = wget(w, W_H) - TV_FOOT
  k = ts_gcount(w, g)
  l = to(w, ts_gfirst(w, g) + k - 1)
  z = a + tbr_chipg(w, g) - 6
  if tgr(w, g, 2) == 0
    z = imax(z, (tt(w, l, TT_X) + tt(w, l, TT_W)) / 256 - 2)
  end
  ; its line, cut to what is seen
  la = imax(a + 3, top)
  lz = imin(z, end_)
  lx = x + 10
  if m == 2
    lx = x + 3
  end
  if lz > la
    rrect(lx, y + la, 3, lz - la, pk(1, pu_bar(col), 256))
  end
  if a + 30 < top
    ret
  end
  if a >= end_
    ret
  end
  n = tgr(w, g, 3)
  t = static TSG
  at = ((w * TSG_N + g - 1) * 16 + 4) * 8
  y += a
  if m == 2
    if tw(w, TW_HOT) == HT_G + g
      rrect(x + 9, y + 1, 40, 26, pk(8, th_ink(), 24))
    end
    ; its first letter, or how many are folded away
    rrect(x + 14, y + 4, 30, 20, pk(6, pu_tint(col), 256))
    if tgr(w, g, 12) != 0
      ic(tg_pic(tgr(w, g, 12)), x + 21, y + 6, 16, pu_ink(col))
      ret
    end
    if n != 0
      n = 1
      while n < tgr(w, g, 3)
        if t[at + n] & 192 != 128
          break
        end
        n += 1
      end
      s = slice t at n
      r = dtf(F_SMALL, x + 29 - tbuf_w(F_SMALL, s) / 2, y + 5, s, fit(28, pu_ink(col)))
    else
      rrect(x + 25, y + 10, 8, 8, pk(4, pu_ink(col), 256))
    end
    ret
  end
  if tw(w, TW_HOT) == HT_G + g
    rrect(x + 18, y + 2, TV_W - 28, 34, pk(9, th_ink(), 16))
  end
  v = 24
  pic = 0
  if tgr(w, g, 12) != 0
    pic = 20
  end
  if n != 0
    s = slice t at n
    v = imin(tbuf_w(F_SMALL, s) + 18 + pic, 150)
  else
    v = 24 + pic / 2
  end
  rrect(x + 21, y + 7, v, 23, pk(7, pu_tint(col), 256))
  if pic != 0
    ic(tg_pic(tgr(w, g, 12)), x + 29, y + 10, 16, pu_ink(col))
  end
  if n != 0
    s = slice t at n
    r = dtf(F_SMALL, x + 30 + pic, y + 9, s, fit(v - 14 - pic, pu_ink(col)))
  end
  if n + pic == 0
    rrect(x + 29, y + 14, 8, 8, pk(4, pu_ink(col), 256))
  end
  b = static TVM
  c = 0
  if k > 9
    b[128] = 48 + k / 10
    c = 1
  end
  b[128 + c] = 48 + k % 10
  c += 1
  s = slice b 128 c
  r = dtf(F_SMALL, x + 21 + v + 8, y + 9, s, fit(30, th_muted()))
  i = 147
  if tgr(w, g, 2) != 0
    i = 129
  end
  ic(i, x + TV_W - 36, y + 11, 14, th_muted())
endfn
; a button of the column
fn vt_btn w:i64 hit_:i64 x:i64 y:i64 g:i64
  if tw(w, TW_HOT) == hit_
    rrect(x, y, 32, 32, pk(9, th_ink(), 26))
  end
  ic(g, x + 8, y + 8, 16, th_ink())
endfn
fn vt_head w:i64 x:i64 y:i64
  m = vt(w)
  side = ts_side(w)
  base = w << 12
  if m == 1
    vt_btn(w, HT_FOLD, x + 11, y + TITLEH + 4, 76)
    vt_btn(w, HT_PLUS, x + side - 43, y + TITLEH + 4, 83)
    fx_ = x + 50
    fw = side - 100
    e = 256
    if td(TD_FIND) == w
      rrect(fx_, y + TITLEH + 3, fw, 34, pk(17, th_soft(), 256))
    end
    rrect(fx_ + 2, y + TITLEH + 5, fw - 4, 30, pk(15, tc_card(), e))
    ic(19, fx_ + 12, y + TITLEH + 13, 14, th_muted())
    if td(TD_FIND) == w
      cx = fx_ + 34
      k = td(TD_FLEN)
      if k != 0
        q = static TVF
        q = slice q 0 k
        cx += dtf(F_SMALL, cx, y + TITLEH + 11, q, fit(fw - 48, th_ink()))
      end
      if (mo_real() / 500) & 1 == 0
        rrect(cx + 1, y + TITLEH + 11, 2, 18, pk(1, th_acc(), 256))
      end
    else
      r = t_small(fx_ + 34, y + TITLEH + 9, T_TAB_FIND, th_muted())
    end
    ux_hit(base | UX_TABF + 1, fx_, y + TITLEH + 4, fw, 32)
    ux_hit(base | UX_TABF, x + 11, y + TITLEH + 4, 32, 32)
    ux_hit(base | UX_TABP, x + side - 43, y + TITLEH + 4, 32, 32)
  else
    if wget(w, W_W) >= 760
      vt_btn(w, HT_FOLD, x + 13, y + TITLEH + 4, 76)
    else
      ; no room to open it
      ic(76, x + 21, y + TITLEH + 12, 16, mix(tc_side(), th_muted(), 110))
    end
    vt_btn(w, HT_PLUS, x + 13, y + TITLEH + 40, 83)
    rrect(x + 14, y + TITLEH + 78, 30, 1, pk(0, th_ink(), 40))
    ux_hit(base | UX_TABF, x + 13, y + TITLEH + 4, 32, 32)
    ux_hit(base | UX_TABP, x + 13, y + TITLEH + 40, 32, 32)
  end
endfn
fn vt_ends w:i64 x:i64 y:i64 ww:i64 h:i64
  m = vt(w)
  side = ts_side(w)
  c = tc_side()
  act = tw(w, TW_ACT)
  ; the head and the foot lie over a list that is rolled
  top = vt_top(m)
  rrect(x + 1, y + TITLEH, side - 1, top - TITLEH - 2, pk(0, c, 256))
  fy = y + h - TV_FOOT
  rrect(x + 1, fy, side - 1, TV_FOOT - 18, pk(0, c, 256))
  rrect(x + 1, fy + 4, side - 1, TV_FOOT - 5, pk(imax(th_wr() - 1, 0), c, 256))
  rrect(x + side - 20, y + h - 21, 20, 20, pk(0, c, 256))
  if tw(w, TW_PLUST) - tbr_start(w) > tbr_room(w) * 256
    rrect(x + 12, fy, side - 24, 1, pk(0, th_ink(), 34))
  end
  base = w << 12
  if act >= 0
    if tt(w, act, TT_USED) != 0
      vt_pic(w, act, x + 8 + wt_left(w), y + 13, th_ink())
      tbr_name(w, act, x + 36 + wt_left(w), y + 11, ww - 36 - wt_left(w) - wt_right(w) - ts_vbtn(w) - ts_own(w) - 20, wl_read(th_ink(), tc_row()) | tc_row() << 24)
    end
  end
  ts_owndraw(w, x + ww, y)
  vt_head(w, x, y)
  ; the tab closed last can come back
  col = th_muted()
  if ts_last(wget(w, W_APP)) < 0
    col = mix(c, th_muted(), 110)
  else
    if tw(w, TW_HOT) == HT_OLD
      rrect(x + 9, fy + 5, side - 18, 34, pk(9, th_ink(), 20))
    end
    ux_hit(base | UX_TABF + 2, x + 9, fy + 5, side - 18, 34)
  end
  if m == 1
    ic(157, x + 21, fy + 14, 16, col)
    r = t_small(x + 48, fy + 11, T_TAB_BACK, col)
  else
    ic(157, x + 21, fy + 14, 16, col)
  end
endfn
; every tab and group can be reached with the keys
fn vt_keys w:i64 x:i64 y:i64 h:i64
  top = vt_top(vt(w))
  side = ts_side(w)
  base = w << 12
  n = tw(w, TW_CNT)
  b = static TVM
  for p 0 n
    s = to(w, p)
    vt_box(w, s)
    if b.u64[3] > 20
      if b.u64[1] >= top - 4
        if b.u64[1] + b.u64[3] <= h - TV_FOOT + 4
          ux_hit(base | UX_TAB + s, x + b.u64[0], y + b.u64[1], b.u64[2], b.u64[3])
        end
      end
    end
  end
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if tgr(w, g, 9) > 2560
        gy = tgr(w, g, 8) / 256
        if gy >= top - 4
          if gy + 34 <= h - TV_FOOT
            ux_hit(base | UX_TABG + g, x + 9, y + gy, side - 18, tgr(w, g, 9) / 256 - 2)
          end
        end
      end
    end
  end
endfn
; the whole: the title row with the name of the tab in front, the column with its head, the tabs and its foot
fn vt_draw w:i64 x:i64 y:i64 ww:i64 h:i64
  m = vt(w)
  side = ts_side(w)
  c = tc_row()
  wl_set(0, c + 1)
  rrect(x + 1, y + 1, ww - 2, 40, pk(imax(th_wr() - 1, 0), c, 256))
  rrect(x + 1, y + 20, ww - 2, TITLEH - 20, pk(0, c, 256))
  c = tc_side()
  rrect(x + 1, y + TITLEH, side - 1, h - TITLEH - 20, pk(0, c, 256))
  rrect(x + 1, y + h - 40, side - 1, 39, pk(imax(th_wr() - 1, 0), c, 256))
  rrect(x + side - 20, y + h - 21, 20, 20, pk(0, c, 256))
  n = tw(w, TW_CNT)
  act = tw(w, TW_ACT)
  hand = tbr_hand(w)
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if ts_gfirst(w, g) >= 0
        if tgr(w, g, 9) > 2560
          vt_group(w, g, x, y)
        end
      end
    end
  end
  for p 0 n
    s = to(w, p)
    if hand * (tt(w, s, TT_SEL) >> 1) == 0
      vt_tab(w, s, x, y, 0)
    end
  end
  if hand != 0
    for p 0 n
      s = to(w, p)
      if tt(w, s, TT_SEL) & 2 != 0
        vt_tab(w, s, x, y, 1)
      end
    end
  end
  if m == 2
    np = ts_pins(w)
    if np != 0
      ly = tbr_start(w) / 256 + np * TV_ROW + 4
      if ly > vt_top(m)
        rrect(x + 14, y + ly, 30, 1, pk(0, th_ink(), 40))
      end
    end
  end
  vt_ends(w, x, y, ww, h)
  vt_keys(w, x, y, h)
endfn
; the buttons only the column has
fn vt_press w:i64 k:i64
  if k - HT_OWN u< 2
    ts_send(w, 7 + k - HT_OWN, 0, 0)
    ret
  end
  if k == HT_VERT
    m = 1
    if tw(w, TW_VERT) != 0
      m = 0
    end
    r = ts_vert(w, m)
    ret
  end
  if k == HT_LIST
    ts_bopen(w, VT_ALL)
    td_set(TD_FLEN, 0)
    td_set(TD_LAT, 0)
  end
  if k == HT_FOLD
    if wget(w, W_W) >= 760
      r = ts_vert(w, 3 - vt(w))
    end
  end
  if k == HT_FIND
    td_set(TD_FIND, w)
    td_set(TD_FLEN, 0)
  end
  if k == HT_OLD
    ts_reopen(w)
  end
endfn

; ---------------------------------------------------------------- the list of all tabs, under the arrow at the end of a row
; the k-th tab the search finds, -1 for none; k = -1: how many there are
fn vt_nth w:i64 k:i64 -> i64
  n = tw(w, TW_CNT)
  c = 0
  for p 0 n
    s = to(w, p)
    ok = vt_match(w, s, TT_NAME, tt(w, s, TT_NLEN))
    if ok == 0
      ok = vt_match(w, s, TT_SUB, tt(w, s, TT_SLEN))
    end
    if td(TD_FLEN) == 0
      ok = 1
    end
    if ok != 0
      if c == k
        ret s
      end
      c += 1
    end
  end
  if k < 0
    ret c
  end
  ret 0 - 1
endfn
; the first row that is drawn
fn vt_lfrom -> i64
  ret imax(td(TD_LAT) - VT_LN + 1, 0)
endfn
fn vt_list w:i64
  n = vt_nth(w, 0 - 1)
  m = clamp(n, 1, VT_LN)
  h = 58 + m * 36 + 8
  x = clamp(wget(w, W_X) + wget(w, W_W) - wt_right(w) - VT_LW + 10, 8, gget(G_W) - VT_LW - 8)
  y = clamp(wget(w, W_Y) + TITLEH + 6, toph(), gget(G_H) - h - 8)
  raise(x, y, VT_LW, h, 14, 4)
  edged(x, y, VT_LW, h, 14)
  ux_hit(UX_BLOCK, x, y, VT_LW, h)
  rrect(x + 12, y + 12, VT_LW - 24, 36, pk(18, th_soft(), 256))
  rrect(x + 14, y + 14, VT_LW - 28, 32, pk(16, th_field(), 256))
  ic(19, x + 26, y + 23, 14, th_muted())
  cx = x + 50
  k = td(TD_FLEN)
  if k != 0
    q = static TVF
    q = slice q 0 k
    cx += dtf(F_SMALL, cx, y + 21, q, fit(VT_LW - 80, th_ink()))
  else
    r = t_small(cx + 4, y + 19, T_TAB_FIND, th_muted())
  end
  if (mo_real() / 500) & 1 == 0
    rrect(cx + 1, y + 21, 2, 18, pk(1, th_acc(), 256))
  end
  f = vt_lfrom()
  for i 0 m
    s = vt_nth(w, f + i)
    if s >= 0
      vt_lrow(w, s, x + 8, y + 56 + i * 36, f + i)
      ux_hit(UX_TGB + 16 + i, x + 8, y + 56 + i * 36, VT_LW - 16, 36)
    end
  end
endfn
fn vt_lrow w:i64 s:i64 x:i64 y:i64 i:i64
  if td(TD_LAT) == i
    rrect(x, y + 1, VT_LW - 16, 34, pk(8, th_ink(), 22))
  end
  vt_pic(w, s, x + 12, y + 9, th_ink())
  room = VT_LW - 16 - 40 - 12
  g = tt(w, s, TT_GRP)
  if g != 0
    room -= 20
    rrect(x + VT_LW - 16 - 22, y + 13, 10, 10, pk(5, pu_bar(tgr(w, g, 1)), 256))
  end
  n = imin(tt(w, s, TT_NLEN), 64)
  if n == 0
    ret
  end
  t = static TST
  a = ((w * TSN + s) * 32 + TT_NAME) * 8
  q = slice t a n
  r = dtf(F_SMALL, x + 40, y + 7, q, fit(room, th_ink()))
endfn
fn vt_lgo w:i64 i:i64
  s = vt_nth(w, i)
  if s < 0
    ret
  end
  ts_bclose()
  ts_unsel(w)
  ts_go(w, s)
endfn
fn vt_lclick w:i64 id:i64 -> i64
  if id == UX_BLOCK
    ret 1
  end
  i = id - UX_TGB - 16
  if i u< VT_LN
    vt_lgo(w, vt_lfrom() + i)
    ret 1
  end
  ts_bclose()
  ret 1
endfn
fn vt_lkey w:i64 c:i64 mods:i64 -> i64
  n = td(TD_FLEN)
  a = td(TD_LAT)
  if mods & 7 != 0
    ts_bclose()
    ret 0
  end
  if c == 27
    ts_bclose()
    ret 1
  end
  if c == 13
    vt_lgo(w, a)
    ret 1
  end
  if c == 10
    vt_lgo(w, a)
    ret 1
  end
  if c == 202
    td_set(TD_LAT, imax(a - 1, 0))
    ret 1
  end
  if c == 203
    td_set(TD_LAT, clamp(a + 1, 0, imax(vt_nth(w, 0 - 1) - 1, 0)))
    ret 1
  end
  if c == 8
    td_set(TD_FLEN, imax(n - 1, 0))
    td_set(TD_LAT, 0)
  end
  if c - 32 u< 95
    if n < 40
      f = static TVF
      f[n] = vt_low(c)
      td_set(TD_FLEN, n + 1)
      td_set(TD_LAT, 0)
    end
  end
  ret 1
endfn

; ---------------------------------------------------------------- a site's own picture
; 64 of them, 16 x 16 pixels; a tab names one by its number + 1 above its icon (TT_ICON >> 32). The same picture is kept once
const TSP_N 64
static TSPB 65536
; whether each is used; made anew when one is asked for
static TSPU 64
fn tsp_mark v:i64
  u = static TSPU
  k = v >> 32
  if k > 0
    if k <= TSP_N
      u[k - 1] = 1
    end
  end
endfn
; b: 256 pixels 0xAARRGGBB of slot s, nothing: none
fn ts_site w:i64 s:i64 b:buf
  if ts_has(w) == 0
    ret
  end
  if s u>= TSN
    ret
  end
  if tt(w, s, TT_USED) == 0
    ret
  end
  old = tt(w, s, TT_ICON) & 0xffffffff
  tt_set(w, s, TT_ICON, old)
  if len(b) < 1024
    ret
  end
  p = static TSPB
  u = static TSPU
  for k 0 TSP_N
    u[k] = 0
  end
  for i 1 WMAXW
    if tw(i, TW_ON) != 0
      for j 0 TSN
        if tt(i, j, TT_USED) != 0
          tsp_mark(tt(i, j, TT_ICON))
        end
      end
    end
  end
  c = static TSC
  for i 0 TC_N
    if c.u64[i * 40] != 0
      tsp_mark(c.u64[i * 40 + 8 + TT_ICON])
    end
  end
  at = 0 - 1
  for k 0 TSP_N
    if u[k] == 0
      if at < 0
        at = k
      end
    else
      d = 0
      for i 0 128
        d = d | (p.u64[k * 128 + i] ^ b.u64[i])
      end
      if d == 0
        tt_set(w, s, TT_ICON, old | (k + 1) << 32)
        ret
      end
    end
  end
  if at < 0
    ret
  end
  for i 0 128
    p.u64[at * 128 + i] = b.u64[i]
  end
  tt_set(w, s, TT_ICON, old | (at + 1) << 32)
endfn
; the picture of slot s at x, y, 18 px: the site's own, or the app's
fn tbr_pic w:i64 s:i64 x:i64 y:i64
  i = tt(w, s, TT_ICON)
  k = i >> 32
  if k == 0
    icon(i & 0xffff, x, y, 18, (i >> 16) & 0xffff)
    ret
  end
  p = static TSPB
  o = (k - 1) * 256
  x += 1
  y += 1
  ; what is one colour in a line is drawn at once
  for r 0 16
    q = 0
    while q < 16
      c = p.u32[o + r * 16 + q]
      n = 1
      while q + n < 16
        if p.u32[o + r * 16 + q + n] != c
          break
        end
        n += 1
      end
      a = c >> 24
      if a > 7
        rrect(x + q, y + r, n, 1, pk(0, c & 0xffffff, a + (a >> 7)))
      end
      q += n
    end
  end
endfn
