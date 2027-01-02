; shell/tabrow.p (compact P-Type): the row of tabs as it is seen and handled: where each tab stands, how it is drawn, and what the
; pointer and the keys do with it (docs/TABS.md). The tabs themselves are in shell/tabs.p.
; Dragging goes as in Chrome. A tab moves along its row and the others make room. Pulled out of the row it becomes a window that
; hangs at the pointer, and that window snaps like any other. Held over the row of another window of the same app it stands in that row
; at once, but only letting go moves what is in it: until then it can be pulled out again, and Escape brings it back where it came from.
const UX_TAB 3100     ; + slot
const UX_TABX 3140
const UX_TABG 3180
const UX_TABP 3190
const HT_TAB 1000     ; what ts_at finds: a tab, its close button, a group's name, the button for a new tab
const HT_X 2000
const HT_G 3000
const HT_PLUS 4000
const HT_OWN 4005     ; the two buttons of ts_own
const UX_TABO 3195
const HT_VERT 4007    ; the button that puts the tabs at the side, and back on top
const UX_TABV 3197
const TS_VERT 34
const UX_TGI 780      ; the pictures a group can have
const TD_WHOLE 19     ; the tabs in the hand are whole groups: they keep them and go into no other
const TD_FRAC 20      ; how far into the block the pointer holds it, of 256
const TD_PRE 21       ; the group the first of them was in, when that is not a whole one
const OV_GROUP 10     ; the box of a group (shell/snap.p has the other overlays)
const UX_TGB 740
static TGM 128

; ---------------------------------------------------------------- where everything stands
fn tbr_chipw w:i64 g:i64 -> i64
  n = tgr(w, g, 3)
  pic = 0
  if tgr(w, g, 12) != 0
    pic = 20
  end
  if n == 0
    ret 22 + pic / 2
  end
  t = static TSG
  a = ((w * TSG_N + g - 1) * 16 + 4) * 8
  s = slice t a n
  ret tbuf_w(F_SMALL, s) + 18 + pic
endfn
; the room for tabs, from wt_left on (shell/latui.p)
fn tbr_room w:i64 -> i64
  m = vt(w)
  if m != 0
    ret imax(wget(w, W_H) - vt_top(m) - TV_FOOT, 60)
  end
  ww = wget(w, W_W)
  ret imax(ww - wt_right(w) - TS_LIST - ts_vbtn(w) - ts_own(w) - 40 - wt_left(w) - 24, 60)
endfn
; where each tab, group's name and the plus belong, into TT_TX and TT_TW
fn tbr_place w:i64
  n = tw(w, TW_CNT)
  room = tbr_room(w)
  k = 0
  last = 0
  for p 0 n
    s = to(w, p)
    g = tt(w, s, TT_GRP)
    if g != 0
      if g != last
        room -= tbr_chipg(w, g)
      end
    end
    last = g
    if tt(w, s, TT_FLAG) & TF_PIN != 0
      room -= TS_PINW
    else
      if ts_hid(w, s) == 0
        k += 1
      end
    end
  end
  wid = imin(imax(room, 40) * 256 / imax(k, 1), TS_MAXW * 256)
  f = tw(w, TW_FRZ)
  if f != 0
    wid = imin(wid, f)
  end
  if vt(w) != 0
    wid = TV_ROW * 256
  end
  tw_set(w, TW_WID, wid)
  x = tbr_start(w)
  pins = ts_pins(w)
  last = 0
  for p 0 n
    s = to(w, p)
    g = tt(w, s, TT_GRP)
    if g != 0
      if g != last
        c = tbr_chipg(w, g)
        if ts_found(w, g) == 0
          c = 0
        end
        tg_set(w, g, 10, x)
        tg_set(w, g, 11, imax(c * 256 - 1536, 0))
        x += c * 256
      end
    end
    last = g
    v = tbr_wide(w, s)
    tt_set(w, s, TT_TX, x)
    tt_set(w, s, TT_TW, v)
    x += v
    if p + 1 == pins
      x += vt_gap(w, pins)
    end
  end
  tw_set(w, TW_PLUST, x)
endfn
; is a tab of group g to be seen while tabs are searched?
fn ts_found w:i64 g:i64 -> i64
  if td(TD_FIND) != w
    ret 1
  end
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_GRP) == g
      if ts_hid(w, s) == 0
        ret 1
      end
    end
  end
  if td(TD_FLEN) == 0
    ret 1
  end
  ret 0
endfn
; how wide the tab in slot s is where it belongs
fn tbr_wide w:i64 s:i64 -> i64
  if tt(w, s, TT_FLAG) & TF_PIN != 0
    m = vt(w)
    if m == 1
      ret TV_PIN * 64
    end
    if m == 2
      ret TV_ROW * 256
    end
    ret TS_PINW * 256
  end
  if ts_hid(w, s) != 0
    ret 0
  end
  ret tw(w, TW_WID)
endfn
; one step of c towards t, dt milliseconds after the last
fn tbr_ease c:i64 t:i64 dt:i64 -> i64
  d = t - c
  if d < 200
    if d > 0 - 200
      ret t
    end
  end
  ret c + d * dt / (dt + 60)
endfn
; is this the window whose row has tabs in the hand?
fn tbr_hand w:i64 -> i64
  if td(TD_K) == 4
    if td(TD_W) == w
      ret 1
    end
  end
  if td(TD_K) == 5
    if td(TD_TGT) == w
      ret 1
    end
  end
  ret 0
endfn
; every picture: each a step nearer to its place
fn tbr_step w:i64
  tbr_place(w)
  now = mo_clock()
  dt = clamp(now - tw(w, TW_LAID), 0, 200)
  if tw(w, TW_LAID) == 0
    dt = 1000000
  end
  room = tbr_room(w) + (vt(w) << 20)
  if tw(w, 13) != room
    ; the window has another width: the tabs keep to it
    dt = 1000000
  end
  tw_set(w, 13, room)
  vt_roll(w, dt)
  tbr_place(w)
  tw_set(w, TW_LAID, imax(now, 1))
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    x = tt(w, s, TT_X)
    if x == 0
      x = tt(w, s, TT_TX)
    end
    tt_set(w, s, TT_X, tbr_ease(x, tt(w, s, TT_TX), dt))
    tt_set(w, s, TT_W, tbr_ease(tt(w, s, TT_W), tt(w, s, TT_TW), dt))
  end
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      x = tgr(w, g, 8)
      if x == 0
        x = tgr(w, g, 10)
      end
      tg_set(w, g, 8, tbr_ease(x, tgr(w, g, 10), dt))
      tg_set(w, g, 9, tbr_ease(tgr(w, g, 9), tgr(w, g, 11), dt))
    end
  end
  x = tw(w, TW_PLUS)
  if x == 0
    x = tw(w, TW_PLUST)
  end
  tw_set(w, TW_PLUS, tbr_ease(x, tw(w, TW_PLUST), dt))
  if tbr_hand(w) != 0
    tbr_held(w)
  end
endfn
; how wide the tabs in the hand are together, px
fn tbr_block w:i64 -> i64
  n = tw(w, TW_CNT)
  r = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      r += tbr_wide(w, s)
    end
  end
  if td(TD_WHOLE) != 0
    for g 1 TSG_E
      if tbr_mine(w, g) != 0
        r += tbr_chipg(w, g) * 256
      end
    end
  end
  ret r / 256
endfn
; does group g lie in the hand?
fn tbr_mine w:i64 g:i64 -> i64
  if tgr(w, g, 0) == 0
    ret 0
  end
  f = ts_gfirst(w, g)
  if f < 0
    ret 0
  end
  if td(TD_WHOLE) == 0
    ret 0
  end
  ret (tt(w, to(w, f), TT_SEL) >> 1) & 1
endfn
; the left end of the tabs in the hand, px from the window's edge
fn tbr_handx w:i64 -> i64
  b = tbr_block(w)
  x = tbr_point(w) - b * td(TD_FRAC) / 256
  lo = tbr_start(w) / 256
  if vt(w) != 0
    ret clamp(x, lo, imax(tw(w, TW_PLUST) / 256 + b, lo))
  end
  ret clamp(x, lo, imax(lo + tbr_room(w) - b, lo))
endfn
; the tabs in the hand are where the pointer is
fn tbr_held w:i64
  n = tw(w, TW_CNT)
  x = tbr_handx(w) * 256
  last = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      g = tt(w, s, TT_GRP)
      if td(TD_WHOLE) != 0
        if g != 0
          if g != last
            tg_set(w, g, 8, x)
            x += tbr_chipg(w, g) * 256
          end
        end
      end
      last = g
      tt_set(w, s, TT_X, x)
      x += tt(w, s, TT_W)
    end
  end
endfn

; one place the tabs in the hand could go: before the k-th of the others at p (1/256 px), inside group g or not. The nearest is kept in TGM:
; 0 how far, 1 k, 2 g, 3 p, 4 the group that ends there
fn tbr_try k:i64 g:i64 p:i64 left:i64 at:i64
  t = static TGM
  d = p - at
  if d < 0
    d = 0 - d
  end
  if d < t.u64[0]
    t.u64[0] = d
    t.u64[1] = k
    t.u64[2] = g
    t.u64[3] = p
    t.u64[4] = left
  end
endfn
; the tabs in the hand take the place in the row of w that is nearest to where they are held
fn tbr_seek w:i64
  t = static TGM
  t.u64[0] = 1 << 40
  t.u64[1] = 0
  t.u64[2] = 0
  t.u64[3] = 0
  t.u64[4] = 0
  at = tbr_handx(w) * 256
  n = tw(w, TW_CNT)
  whole = td(TD_WHOLE)
  pins = 0
  mypin = 0
  for p 0 n
    s = to(w, p)
    f = tt(w, s, TT_FLAG) & TF_PIN
    if tt(w, s, TT_SEL) & 2 == 0
      pins += f
    else
      mypin = mypin | f
    end
  end
  x = tbr_start(w)
  k = 0
  last = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 == 0
      g = tt(w, s, TT_GRP)
      ok = 1
      if mypin != 0
        if k > pins
          ok = 0
        end
      else
        if k < pins
          ok = 0
        end
      end
      if ok != 0
        if g == 0
          tbr_try(k, 0, x, last, at)
        end
      end
      if g != 0
        if g != last
          if ok != 0
            tbr_try(k, 0, x, last, at)
          end
          x += tbr_chipg(w, g) * 256
        end
        if ok != 0
          if whole + mypin + tgr(w, g, 2) == 0
            tbr_try(k, g, x, 0, at)
          end
        end
      end
      x += tbr_wide(w, s)
      last = g
      k += 1
      if k == pins
        x += vt_gap(w, pins)
      end
    end
  end
  if mypin != 0
    if k > pins
      last = 0 - 1
    end
  end
  if last >= 0
    tbr_try(k, 0, x, last, at)
  end
  ; behind the last tab of a group: in it or not? It stays as it is until it is moved a quarter of a tab the other way
  g = t.u64[2]
  left = t.u64[4]
  if whole + mypin == 0
    if left != 0
      if tgr(w, left, 2) == 0
        q = tw(w, TW_WID) / 4
        in = 0
        first = tbr_first(w)
        if tt(w, first, TT_GRP) == left
          if at - t.u64[3] <= q
            in = 1
          end
        else
          if at - t.u64[3] < 0 - q
            in = 1
          end
        end
        if in != 0
          g = left
        end
      end
    end
  end
  if whole == 0
    for p 0 n
      s = to(w, p)
      if tt(w, s, TT_SEL) & 2 != 0
        tt_set(w, s, TT_GRP, g)
      end
    end
  end
  ts_block(w, t.u64[1])
endfn
; the first tab in the hand: its slot
fn tbr_first w:i64 -> i64
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      ret s
    end
  end
  ret 0
endfn
; do the marked tabs of w make up whole groups (and nothing of a group stays behind)?
fn tbr_whole w:i64 s:i64 -> i64
  g = tt(w, s, TT_GRP)
  if g == 0
    ret 0
  end
  n = tw(w, TW_CNT)
  k = 0
  for p 0 n
    q = to(w, p)
    if tt(w, q, TT_SEL) & 2 != 0
      if tt(w, q, TT_GRP) != g
        ret 0
      end
      k += 1
    end
  end
  if k == ts_gcount(w, g)
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- what is where
; is the close button of a tab shown? It is, unless the tab is pinned or too narrow for more than its picture; the tab in front has it longest
fn tbr_closes w:i64 s:i64 -> i64
  if tt(w, s, TT_FLAG) & TF_PIN != 0
    ret 0
  end
  m = vt(w)
  if m != 0
    ret m & 1
  end
  px = tt(w, s, TT_W) / 256
  if s == tw(w, TW_ACT)
    if px >= 44
      ret 1
    end
    ret 0
  end
  if px >= 84
    ret 1
  end
  ret 0
endfn
; what the row of w has at dx, dy from the window's corner, 0 nothing
fn ts_at w:i64 dx:i64 dy:i64 -> i64
  if dy u< TITLEH
    if ts_own(w) != 0
      if ts_has(w) != 0
        b = dx - wget(w, W_W) + wt_right(w) + ts_own(w)
        if b u< 68
          ret HT_OWN + b / 34
        end
      end
    end
  end
  if dy u< TITLEH
    if ts_vbtn(w) != 0
      if dx - wget(w, W_W) + wt_right(w) + ts_own(w) + TS_VERT u< 32
        ret HT_VERT
      end
    end
  end
  if ts_side(w) != 0
    ret vt_at(w, dx, dy)
  end
  if dy u>= TITLEH
    ret 0
  end
  if ts_has(w) == 0
    ret 0
  end
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    x = tt(w, s, TT_X) / 256
    v = tt(w, s, TT_W) / 256
    if dx - x u< v
      if tbr_closes(w, s) != 0
        if dx >= x + v - 28
          if dx < x + v - 4
            ret HT_X + s
          end
        end
      end
      ret HT_TAB + s
    end
  end
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if ts_gfirst(w, g) >= 0
        if dx - tgr(w, g, 8) / 256 u< tgr(w, g, 9) / 256
          ret HT_G + g
        end
      end
    end
  end
  if dx - tw(w, TW_PLUS) / 256 - 4 u< 30
    ret HT_PLUS
  end
  if dx - wget(w, W_W) + wt_right(w) + TS_LIST + ts_vbtn(w) + ts_own(w) u< 30
    ret HT_LIST
  end
  ret 0
endfn
; the window under the pointer whose row could take the n tabs in the hand, 0 for none. d: the window that hangs at the pointer
fn ts_over d:i64 x:i64 y:i64 n:i64 -> i64
  best = 0
  bz = 0
  for i 1 WMAXW
    ok = wget(i, W_USED)
    if i == d
      ok = 0
    end
    if ok != 0
      if wm_dying(i) + wget(i, W_MIN) != 0
        ok = 0
      end
    end
    if ok != 0
      if x - wget(i, W_X) u< wget(i, W_W)
        ; the row reaches a little further than it is drawn
        if y - wget(i, W_Y) + 8 u< wget(i, W_H) + 8
          if wget(i, W_Z) > bz
            bz = wget(i, W_Z)
            best = i
          end
        end
      end
    end
  end
  if best == 0
    ret 0
  end
  if ts_has(best) == 0
    ret 0
  end
  if wget(best, W_APP) != wget(d, W_APP)
    ret 0
  end
  side = ts_side(best)
  if side != 0
    if x - wget(best, W_X) > side + 16
      ret 0
    end
  else
    if y - wget(best, W_Y) + 8 u>= TITLEH + 8
      ret 0
    end
    if x - wget(best, W_X) > wt_left(best) + tbr_room(best) + 40
      ret 0
    end
  end
  if best != td(TD_TGT)
    if tw(best, TW_CNT) + n > TSN
      ret 0
    end
  end
  ret best
endfn

; ---------------------------------------------------------------- drawing
fn tc_card -> i64
  if th_dark() != 0
    ret mix(ui_glass(), 0xffffff, 12)
  end
  ret mix(ui_glass(), th_card(), 40)
endfn
; the row: in the colour of the window in use (apps/winbtn.p). tc_side: the column of tabs at the side, without it
fn tc_row -> i64
  ret wl_row(tc_side())
endfn
fn tc_side -> i64
  if th_dark() != 0
    ret mix(ui_glass(), 0x000000, 96)
  end
  ret mix(th_card(), lc_tint(0xc4a4ac), 74)
endfn
; a shape that is round above and square below, y from the top of a tab down to the end of the row
fn tbr_shape x:i64 y:i64 v:i64 c:i64
  h = TITLEH - TS_TOP
  rrect(x, y, v, 24, pk(10, c, 256))
  rrect(x, y + 12, v, h - 12, pk(0, c, 256))
endfn
; the curves with which the tab in front stands on the page
fn tbr_feet x:i64 y:i64 v:i64 c:i64
  b = y + TITLEH - TS_TOP
  ; a quarter of a circle of radius 8, from the lowest line up: how wide, 1/256 px
  for i 0 6
    m = 1331
    if i == 1
      m = 845
    end
    if i == 2
      m = 563
    end
    if i == 3
      m = 358
    end
    if i == 4
      m = 205
    end
    if i == 5
      m = 102
    end
    n = m >> 8
    rrect(x - n, b - 1 - i, n, 1, pk(0, c, 256))
    rrect(x - n - 1, b - 1 - i, 1, 1, pk(0, c, m & 255))
    rrect(x + v, b - 1 - i, n, 1, pk(0, c, 256))
    rrect(x + v + n, b - 1 - i, 1, 1, pk(0, c, m & 255))
  end
endfn
; something is being fetched: eight points going round
fn tbr_spin x:i64 y:i64 c:i64
  t = mo_real() / 90
  for i 0 8
    dx = tbr_ring(i)
    dy = tbr_ring(i + 6)
    a = 40 + ((i - t) & 7) * 28
    rrect(x + dx - 1, y + dy - 1, 3, 3, pk(1, c, a))
  end
endfn
fn tbr_ring i:i64 -> i64
  i = i & 7
  if i == 0
    ret 7
  end
  if i == 1
    ret 5
  end
  if i == 7
    ret 5
  end
  if i == 4
    ret 0 - 7
  end
  if i == 3
    ret 0 - 5
  end
  if i == 5
    ret 0 - 5
  end
  ret 0
endfn
; what stands on the tab of slot s, whose left edge is x and whose top is y; bg the colour under it
fn tbr_words w:i64 s:i64 x:i64 y:i64 bg:i64
  v = tt(w, s, TT_W) / 256
  f = tt(w, s, TT_FLAG)
  on = 0
  if s == tw(w, TW_ACT)
    on = 1
  end
  ink = ts_ink(w)
  if on == 0
    ink = mix(th_ink(), th_muted(), 150)
  end
  if f & TF_PRIV != 0
    ink = 0xffffff
  end
  cy = y + (TITLEH - TS_TOP) / 2
  ink = wl_read(ink, bg)
  close = tbr_closes(w, s)
  ix = x + 12
  if f & TF_PIN != 0
    ix = x + (v - 18) / 2
  end
  if v < 44
    ix = x + (v - 18) / 2
  end
  pic = 1
  if v < 24
    pic = 0
  end
  if close != 0
    if v < 60
      pic = 0
    end
  end
  if pic != 0
    if f & TF_LOAD != 0
      tbr_spin(ix + 9, cy, ink)
    else
      tbr_pic(w, s, ix, cy - 9)
    end
    ix += 26
  end
  if f & TF_PIN != 0
    if f & TF_DIRTY != 0
      rrect(x + v - 15, y + 7, 7, 7, pk(3, th_acc(), 256))
    end
    ret
  end
  room = x + v - 12 - ix
  if close != 0
    room = x + v - 30 - ix
  end
  if f & TF_SND != 0
    if room > 40
      room -= 20
      ic(11, ix + room + 4, cy - 7, 14, ink)
    end
  end
  if f & (TF_DONE | TF_BAD) != 0
    if room > 40
      room -= 16
      rrect(ix + room + 6, cy - 4, 8, 8, pk(4, tbr_dot(f), 256))
    end
  end
  tbr_name(w, s, ix, cy - 9, room, ink | bg << 24)
  if close == 0
    ret
  end
  hot = tw(w, TW_HOT)
  cx = x + v - 16
  if hot == HT_X + s
    if td(TD_K) <= 1
      a = 34
      if td(TD_K) == 1
        a = 60
      end
      rrect(cx - 10, cy - 10, 20, 20, pk(10, ink, a))
    end
  else
    if f & TF_DIRTY != 0
      ; not saved: a point where the cross is, until the pointer comes
      if hot != HT_TAB + s
        rrect(cx - 4, cy - 4, 8, 8, pk(4, th_acc(), 256))
        ret
      end
    end
  end
  ic(54, cx - 7, cy - 7, 14, ink)
endfn
; the colour of the point that says how what ran behind another tab has ended
fn tbr_dot f:i64 -> i64
  if f & TF_BAD != 0
    ret pu_bar(PU_ROSE)
  end
  ret pu_bar(PU_GREEN)
endfn
; the pictures a group can have, 1 to 16
fn tg_pic i:i64 -> i64
  if i <= 8
    ret 0x02a6081c052d2103 >> ((i - 1) * 8) & 255
  end
  ret 0x201023151127062b >> ((i - 9) * 8) & 255
endfn
fn tc_priv on:i64 -> i64
  if on != 0
    ret 0x5a4a86
  end
  ret 0x3a3150
endfn
fn tbr_front w:i64 s:i64 x:i64 y:i64 up:i64
  c = ts_ground(w)
  if tt(w, s, TT_FLAG) & TF_PRIV != 0
    c = tc_priv(1)
  end
  v = tt(w, s, TT_W) / 256
  tx = x + tt(w, s, TT_X) / 256
  g = tt(w, s, TT_GRP)
  if up != 0
    ; in the hand it is lifted a little
    rrect(tx - 1, y + 2, v + 2, TITLEH - TS_TOP - 2, pk(10, 0x30121a, 34))
  else
    tbr_feet(tx, y, v, c)
  end
  if g != 0
    tbr_shape(tx - 2, y - 2, v + 4, pu_bar(tgr(w, g, 1)))
    rrect(tx - 2, y + TITLEH - TS_TOP - 3, v + 4, 3, pk(0, pu_bar(tgr(w, g, 1)), 256))
  end
  tbr_shape(tx, y, v, c)
  tbr_words(w, s, tx, y, c)
endfn
; a tab that is not in front
fn tbr_back w:i64 s:i64 x:i64 y:i64 up:i64
  v = tt(w, s, TT_W) / 256
  if v < 3
    ret
  end
  tx = x + tt(w, s, TT_X) / 256
  bg = tc_row()
  hot = tw(w, TW_HOT) % 1000
  if tw(w, TW_HOT) == 0
    hot = 0 - 1
  end
  if tw(w, TW_HOT) >= HT_G
    hot = 0 - 1
  end
  lit = 0
  if hot == s
    lit = 1
  end
  if tt(w, s, TT_SEL) != 0
    lit = 2
  end
  if tt(w, s, TT_FLAG) & TF_PRIV != 0
    bg = tc_priv(0)
    rrect(tx + 2, y + 2, v - 4, TITLEH - TS_TOP - 6, pk(8, bg, 256))
  end
  if lit != 0
    bg = mix(bg, tc_card(), 70 + lit * 60)
    rrect(tx + 2, y + 2, v - 4, TITLEH - TS_TOP - 6, pk(8, bg, 256))
  end
  tbr_words(w, s, tx, y, bg)
endfn
; under the page's first line: the row's ground, then every tab. x y where the window is drawn, ww how wide
; the button for tabs at the side stands after the arrow, in every app with tabs. A window too narrow for the column has none
fn ts_vbtn w:i64 -> i64
  if ts_has(w) == 0
    ret 0
  end
  if wget(w, W_W) < 440
    ret 0
  end
  ret TS_VERT
endfn
; x: the right edge of the window. A window with a column at its left, or, when the tabs are there already, with a row along its top
fn ts_vdraw w:i64 x:i64 y:i64
  if ts_vbtn(w) == 0
    ret
  end
  bx = x - wt_right(w) - ts_own(w) - TS_VERT
  if tw(w, TW_HOT) == HT_VERT
    rrect(bx + 1, y + 7, 32, 30, pk(8, th_ink(), 30))
  end
  rrect(bx + 8, y + 14, 18, 16, pk(4, th_ink(), 256))
  rrect(bx + 10, y + 16, 14, 12, pk(2, tc_row(), 256))
  if tw(w, TW_VERT) == 0
    rrect(bx + 10, y + 16, 5, 12, pk(1, th_ink(), 256))
  else
    rrect(bx + 10, y + 16, 14, 4, pk(1, th_ink(), 256))
  end
  ux_hit(w << 12 | UX_TABV, bx + 1, y + 7, 32, 30)
endfn
fn ts_owndraw w:i64 x:i64 y:i64
  ts_vdraw(w, x, y)
  if ts_own(w) == 0
    ret
  end
  x -= wt_right(w) + ts_own(w)
  for i 0 2
    bx = x + i * 34
    if tw(w, TW_HOT) == HT_OWN + i
      rrect(bx + 1, y + 7, 32, 30, pk(8, th_ink(), 30))
    end
    if i == 0
      ; a window with a line down its middle
      rrect(bx + 8, y + 14, 18, 16, pk(4, th_ink(), 256))
      rrect(bx + 10, y + 16, 14, 12, pk(2, tc_row(), 256))
      rrect(bx + 16, y + 15, 2, 14, pk(0, th_ink(), 256))
    else
      ic(47, bx + 8, y + 13, 18, th_ink())
    end
    ux_hit(w << 12 | UX_TABO + i, bx + 1, y + 7, 32, 30)
  end
endfn
fn ts_draw w:i64 x:i64 y:i64 ww:i64 h:i64
  tbr_step(w)
  if vt(w) != 0
    vt_draw(w, x, y, ww, h)
    ret
  end
  c = tc_row()
  rrect(x + 1, y + 1, ww - 2, 32, pk(imax(th_wr() - 1, 0), c, 256))
  rrect(x + 1, y + 20, ww - 2, TITLEH - 20, pk(0, c, 256))
  wl_set(0, c + 1)
  ic_ = wl_read(th_ink(), c)
  y0 = y + TS_TOP
  n = tw(w, TW_CNT)
  act = tw(w, TW_ACT)
  hand = tbr_hand(w)
  base = w << 12
  last = 0 - 1
  hot = tw(w, TW_HOT)
  for p 0 n
    s = to(w, p)
    up = hand * (tt(w, s, TT_SEL) >> 1)
    if s != act
      if up == 0
        tbr_back(w, s, x, y0, 0)
        ; a thin line between two that are both at rest
        if last >= 0
          if last != act
            if tt(w, s, TT_GRP) == tt(w, last, TT_GRP)
              if hot % 1000 != s
                if hot % 1000 != last
                  rrect(x + tt(w, s, TT_X) / 256, y0 + 9, 1, 17, pk(0, th_ink(), 46))
                end
              end
            end
          end
        end
      end
    end
    last = s
    if up != 0
      last = act
    end
  end
  for g 1 TSG_E
    if tgr(w, g, 0) != 0
      if ts_gfirst(w, g) >= 0
        tbr_chip(w, g, x, y0)
      end
    end
  end
  if act >= 0
    up = hand * (tt(w, act, TT_SEL) >> 1)
    if up == 0
      if tt(w, act, TT_W) > 768
        tbr_front(w, act, x, y0, 0)
      end
    end
  end
  if hand != 0
    for p 0 n
      s = to(w, p)
      if tt(w, s, TT_SEL) & 2 != 0
        if s != act
          tbr_back(w, s, x, y0, 1)
        end
      end
    end
    if act >= 0
      if tt(w, act, TT_SEL) & 2 != 0
        tbr_front(w, act, x, y0, 1)
      end
    end
  end
  px = x + tw(w, TW_PLUS) / 256 + 5
  if n < TSN
    if hot == HT_PLUS
      rrect(px, y0 + 4, 28, 28, pk(14, ic_, 30))
    end
    ic(83, px + 6, y0 + 10, 16, ic_)
  end
  ; the list of all of them, for a row that is full
  lx = x + ww - wt_right(w) - TS_LIST - ts_vbtn(w) - ts_own(w)
  if hot == HT_LIST
    rrect(lx + 1, y0 + 4, 28, 28, pk(14, ic_, 30))
  end
  ic(147, lx + 8, y0 + 11, 14, ic_)
  ; every tab can be reached with the keys, as any control can (shell/ux.p)
  for p 0 n
    s = to(w, p)
    v = tt(w, s, TT_W) / 256
    if v > 8
      ux_hit(base | UX_TAB + s, x + tt(w, s, TT_X) / 256, y0, v, TITLEH - TS_TOP - 2)
    end
  end
  ux_hit(base | UX_TABP, px, y0 + 4, 28, 28)
  ux_hit(base | UX_TABF + 3, lx + 1, y0 + 4, 28, 28)
  ts_owndraw(w, x + ww, y)
endfn
; a group's name, and the line of its colour under its tabs
fn tbr_chip w:i64 g:i64 x:i64 y:i64
  col = tgr(w, g, 1)
  cx = x + tgr(w, g, 8) / 256
  cw_ = tgr(w, g, 9) / 256
  rrect(cx, y + 8, cw_, 21, pk(7, pu_bar(col), 256))
  rrect(cx + 1, y + 9, cw_ - 2, 19, pk(6, pu_tint(col), 256))
  if tw(w, TW_HOT) == HT_G + g
    rrect(cx, y + 8, cw_, 21, pk(7, pu_ink(col), 40))
  end
  n = tgr(w, g, 3)
  pic = tgr(w, g, 12)
  tx = cx + 9
  if pic != 0
    if cw_ > 24
      ic(tg_pic(pic), tx - 1, y + 11, 16, pu_ink(col))
    end
    tx += 20
  end
  if n != 0
    t = static TSG
    a = ((w * TSG_N + g - 1) * 16 + 4) * 8
    s = slice t a n
    r = dtf(F_SMALL, tx, y + 9, s, fit(imax(cx + cw_ - 3 - tx, 1), pu_ink(col)))
  else
    if pic == 0
      rrect(cx + cw_ / 2 - 4, y + 14, 8, 8, pk(4, pu_ink(col), 256))
    end
  end
  f = ts_gfirst(w, g)
  l = to(w, f + ts_gcount(w, g) - 1)
  e = x + (tt(w, l, TT_X) + tt(w, l, TT_W)) / 256
  if tgr(w, g, 2) != 0
    e = cx + cw_
  end
  rrect(cx, y + TITLEH - TS_TOP - 3, imax(e - cx, cw_), 3, pk(1, pu_bar(col), 256))
  ux_hit(w << 12 | UX_TABG + g, cx, y + 8, cw_, 21)
endfn
; over the page: the tab in front has no line under it
fn ts_seam w:i64 x:i64 y:i64
  if vt(w) != 0
    ret
  end
  a = tw(w, TW_ACT)
  if a < 0
    ret
  end
  if tt(w, a, TT_USED) == 0
    ret
  end
  v = tt(w, a, TT_W) / 256
  if v < 3
    ret
  end
  if tbr_hand(w) * (tt(w, a, TT_SEL) >> 1) != 0
    ret
  end
  c = ts_ground(w)
  if tt(w, a, TT_FLAG) & TF_PRIV != 0
    c = tc_priv(1)
  end
  rrect(x + tt(w, a, TT_X) / 256 - 5, y + TITLEH, v + 10, 1, pk(0, c, 256))
endfn

; ---------------------------------------------------------------- the card under a tab
fn ts_hover
  x = gget(G_MX)
  y = gget(G_MY)
  h = 0
  if gget(G_START) + gget(G_MENU) + ov(0) == 0
    h = wm_hit(x, y)
  end
  w = h >> 8
  if h & 255 != H_TITLE
    w = 0
  end
  k = 0
  if w != 0
    k = ts_at(w, x - wget(w, W_X), y - wget(w, W_Y))
  end
  for i 1 WMAXW
    if tw(i, TW_ON) != 0
      v = 0
      if i == w
        v = k
      else
        ; the pointer has left: after a close with the mouse the tabs may now take the room again
        tw_set(i, TW_FRZ, 0)
      end
      tw_set(i, TW_HOT, v)
    end
  end
  c = 0
  if k >= HT_TAB
    if k < HT_G
      if td(TD_K) == 0
        c = w << 12 | (k % 1000) + 1
      end
    end
  end
  now = mo_real()
  if c != td(TD_CARD)
    ; the first card waits, the next ones come at once
    if now - td(TD_CSEEN) > 400
      td_set(TD_CSINCE, now)
      td_set(TD_CX, 0)
    end
    td_set(TD_CARD, c)
  end
endfn
fn ts_card
  c = td(TD_CARD)
  if c == 0
    ret
  end
  was = pm_cover(pm_names(c >> 12))
  ts_cardp(c)
  was = pm_cover(was)
endfn
fn ts_cardp c:i64
  now = mo_real()
  if now - td(TD_CSINCE) < 550
    ret
  end
  w = c >> 12
  s = (c & 4095) - 1
  if ts_has(w) == 0
    ret
  end
  if tt(w, s, TT_USED) == 0
    ret
  end
  td_set(TD_CSEEN, now)
  n = tt(w, s, TT_NLEN)
  m = tt(w, s, TT_SLEN)
  if n == 0
    ret
  end
  ; it glides from tab to tab, along the row or down the column
  side = ts_side(w)
  x = wget(w, W_X) + tt(w, s, TT_X) / 256
  x = clamp(x, 8, gget(G_W) - 308)
  y = wget(w, W_Y) + TITLEH + 6
  if side != 0
    vt_box(w, s)
    b = static TVM
    x = clamp(wget(w, W_X) + side + 8, 8, gget(G_W) - 308)
    y = clamp(wget(w, W_Y) + b.u64[1], toph(), gget(G_H) - 110)
  end
  p = x
  if side != 0
    p = y
  end
  o = td(TD_CX)
  if o == 0
    o = p * 256
  end
  o = tbr_ease(o, p * 256, 33)
  td_set(TD_CX, o)
  if side != 0
    y = o / 256
  else
    x = o / 256
  end
  h = 44
  if m != 0
    h = 68
  end
  g = tt(w, s, TT_GRP)
  if g != 0
    h += 24
  end
  raise(x, y, 300, h, 12, 2)
  edged(x, y, 300, h, 12)
  t = static TST
  a = ((w * TSN + s) * 32 + TT_NAME) * 8
  q = slice t a n
  r = dtf(F_BTN, x + 16, y + 10, q, fit(268, th_ink()))
  yy = y + 34
  if m != 0
    a = ((w * TSN + s) * 32 + TT_SUB) * 8
    q = slice t a m
    r = dtf(F_SMALL, x + 16, yy, q, fit(268, th_muted()))
    yy += 24
  end
  if g != 0
    col = tgr(w, g, 1)
    rrect(x + 16, yy + 6, 10, 10, pk(5, pu_bar(col), 256))
    k = tgr(w, g, 3)
    if k != 0
      b = static TSG
      a = ((w * TSG_N + g - 1) * 16 + 4) * 8
      q = slice b a k
      r = dtf(F_SMALL, x + 34, yy, q, fit(240, pu_ink(col)))
    end
  end
endfn
