; shell/tabhand.p (compact P-Type): tabs in the hand: pressed, dragged, torn off into a window, put into another one, brought back; and
; their keys, their menu and the box of a group (docs/TABS.md). shell/tabs.p has the tabs, shell/tabrow.p the row.

; ---------------------------------------------------------------- from one window to another
; the marked tabs of a leave its row and stand in the row of b, before the k-th of its tabs. Only the rows change: what is in the tabs
; stays where it is until ts_commit. A group goes along when all of it does
const TD_HALF 26        ; where a tab held over a Terminal would stand (ts_half)
fn ts_hand a:i64 b:i64 k:i64
  t = static TST
  gs = static TSG
  m = static TGM
  for g 1 TSG_E
    m.u64[g] = 0
    f = ts_gfirst(a, g)
    if tgr(a, g, 0) == 0
      f = 0 - 1
    end
    if f >= 0
      all = 1
      n = tw(a, TW_CNT)
      for p 0 n
        s = to(a, p)
        if tt(a, s, TT_GRP) == g
          all = all & tt(a, s, TT_SEL) >> 1
        end
      end
      if all != 0
        h = 0
        for i 1 TSG_E
          if h == 0
            if tgr(b, i, 0) == 0
              h = i
            end
          end
        end
        if h != 0
          for i 0 16
            gs.u64[(b * TSG_N + h - 1) * 16 + i] = gs.u64[(a * TSG_N + g - 1) * 16 + i]
          end
          m.u64[g] = h
        end
      end
    end
  end
  front = 0 - 1
  p = 0
  while p < tw(a, TW_CNT)
    s = to(a, p)
    if tt(a, s, TT_SEL) & 2 == 0
      p += 1
    else
      from = tt(a, s, TT_FROM)
      if sel(a, s, 3) != 0
        ok = se_wake(a, s)
      end
      d = 0 - 1
      if from != 0
        if (from >> 8) & 255 == b
          ; back where it still is
          d = from & 255
          from = 0
        end
      else
        from = 65536 | a << 8 | s
      end
      if d < 0
        d = ts_free(b)
      end
      if d < 0
        ret
      end
      ts_put(b, d, k)
      k += 1
      for i 0 32
        t.u64[(b * TSN + d) * 32 + i] = t.u64[(a * TSN + s) * 32 + i]
      end
      tt_set(b, d, TT_FROM, from)
      g = tt(a, s, TT_GRP)
      if g != 0
        tt_set(b, d, TT_GRP, m.u64[g])
      end
      if front < 0
        front = d
      end
      if tw(a, TW_ACT) == s
        front = d
      end
      ts_drop(a, s)
    end
  end
  if front >= 0
    tw_set(b, TW_ACT, front)
  end
  tw_set(b, TW_FRZ, 0)
  ts_tidy(a)
endfn
; the transfer that is on its way to slot s of w, or -1
fn ts_coming w:i64 s:i64 -> i64
  for t 0 TX_N
    if txf(t, 0) != 0
      if txf(t, 6) == 0
        if txf(t, 1) == w
          if txf(t, 2) == s
            ret t
          end
        end
      end
    end
  end
  ret 0 - 1
endfn
; what is in the tabs that were handed to window b follows them
fn ts_commit b:i64
  src = 0
  n = tw(b, TW_CNT)
  for p 0 n
    s = to(b, p)
    f = tt(b, s, TT_FROM)
    if f != 0
      src = (f >> 8) & 255
      o = f & 255
      tt_set(b, s, TT_FROM, 0)
      t = ts_coming(src, o)
      go = 1
      if t >= 0
        if txf(t, 0) == 1
          ; it has not even come there yet: it comes here instead
          tw_set(src, TW_WAIT, imax(tw(src, TW_WAIT) - 1, 0))
          tw_set(b, TW_WAIT, tw(b, TW_WAIT) + 1)
          tx_set(t, 1, b)
          tx_set(t, 2, s)
          go = 0
        end
      end
      if go != 0
        t = tx_new(src, b, s)
        tx_set(t, 7, o + 1)
        ts_send(src, 4, o, t)
      end
    end
  end
  if src == 0
    ret
  end
  if tw(src, TW_CNT) == 0
    ; nothing is left there. It goes when its last tab has been packed
    left = 0
    for t 0 TX_N
      if txf(t, 0) == 1
        if txf(t, 3) == src
          left = 1
        end
      end
    end
    if left == 0
      ts_shut(src)
    else
      tw_set(src, TW_END, 1)
      wset(src, W_MIN, 1)
    end
    ret
  end
  a = tw(src, TW_ACT)
  if a >= 0
    if tt(src, a, TT_USED) != 0
      ret
    end
  end
  q = ts_near(src, clamp(td(TD_PLC), 0, tw(src, TW_CNT) - 1))
  tw_set(src, TW_ACT, 0 - 1)
  ts_go(src, to(src, q))
endfn
; what the tab in front of w showed last stands in window d until its program has what is in the tab
fn ts_pic w:i64 d:i64
  if ua_get(w, UA_ST) != US_RUN
    ret
  end
  n = ua_get(w, UA_LEN)
  l = static UAL
  for i 0 8192
    l.u64[d * 8192 + i] = l.u64[w * 8192 + i]
  end
  ua_set(d, UA_LEN, n)
endfn
; the window whose content is seen in window w: while tabs are held over its row that is the content of theirs
fn ts_shown w:i64 -> i64
  if td(TD_K) == 5
    if td(TD_TGT) == w
      ret td(TD_W)
    end
  end
  ret w
endfn
; the marked tabs of w become a window of their own, its corner at x, y; 0 when there is no room for one more window
fn ts_tear w:i64 x:i64 y:i64 -> i64
  td_set(TD_RECV, 1)
  d = wm_open(wget(w, W_APP))
  td_set(TD_RECV, 0)
  if d == 0
    ret 0
  end
  tw_set(d, TW_VERT, tw(w, TW_VERT))
  ww = wget(w, W_W)
  wh = wget(w, W_H)
  if wget(w, W_MODE) != M_NORMAL
    if wget(w, W_RW) > 100
      ww = wget(w, W_RW)
      wh = wget(w, W_RH)
    end
  end
  wset(d, W_X, x)
  wset(d, W_Y, y)
  wset(d, W_W, ww)
  wset(d, W_H, wh)
  wm_keep_rect(d)
  ; it was there already, as a tab: it does not arrive
  win_slid(d, x, y, ww, wh)
  if tt(w, tw(w, TW_ACT), TT_SEL) & 2 != 0
    ts_pic(w, d)
  end
  ts_hand(w, d, 0)
  ts_commit(d)
  ret d
endfn
; 1 while window w waits for what is in its tab in front: a program's new picture is not shown before it has that (shell/usrwin.p)
fn ts_waits w:i64 -> i64
  if tw(w, TW_ON) == 0
    ret 0
  end
  if tw(w, TW_WAIT) == 0
    ret 0
  end
  if tw(w, TW_ACT) < 0
    ret 0
  end
  if ts_coming(w, tw(w, TW_ACT)) < 0
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- the pointer
; how far into the tabs in the hand the pointer is, of 256. x from the window's edge
fn ts_frac w:i64 x:i64
  n = tw(w, TW_CNT)
  lo = 1 << 40
  hi = 0
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_SEL) & 2 != 0
      lo = imin(lo, tt(w, s, TT_TX))
      hi = imax(hi, tt(w, s, TT_TX) + tt(w, s, TT_TW))
      if td(TD_WHOLE) != 0
        lo = imin(lo, tgr(w, tt(w, s, TT_GRP), 10))
      end
    end
  end
  b = tbr_block(w) * 256
  f = 128
  ; the block starts at its first tab; what lies between tabs that do not stand together does not count
  if hi - lo <= b + 512
    f = clamp((x * 256 - lo) * 256 / imax(b, 256), 0, 256)
  else
    s = td(TD_HIT) % 1000
    a = 0
    for p 0 n
      q = to(w, p)
      if tt(w, q, TT_SEL) & 2 != 0
        if q == s
          break
        end
        a += tbr_wide(w, q)
      end
    end
    f = clamp((a + x * 256 - tt(w, s, TT_TX)) * 256 / imax(b, 256), 0, 256)
  end
  td_set(TD_FRAC, f)
endfn
fn ts_all w:i64 -> i64
  n = tw(w, TW_CNT)
  for p 0 n
    if tt(w, to(w, p), TT_SEL) & 2 == 0
      ret 0
    end
  end
  ret 1
endfn
; the button goes down in the title bar of window w: 1 when it is on a tab or a button of the row
fn ts_down w:i64 x:i64 y:i64 -> i64
  dx = x - wget(w, W_X)
  k = ts_at(w, dx, y - wget(w, W_Y))
  if k == 0
    ret 0
  end
  td_set(TD_CARD, 0)
  td_set(TD_CSEEN, 0)
  td_set(TD_W, w)
  td_set(TD_HIT, k)
  td_set(TD_X, x)
  td_set(TD_Y, y)
  td_set(TD_TGT, 0)
  td_set(TD_ORG, 0)
  td_set(TD_K, 1)
  gset(G_PRESS, 0)
  if k >= HT_G
    if k < HT_PLUS
      td_set(TD_K, 3)
    end
    ret 1
  end
  if k >= HT_X
    ret 1
  end
  s = k - HT_TAB
  td_set(TD_K, 2)
  md = gget(G_CMODS)
  a = tw(w, TW_ACT)
  if md & 8 != 0
    ; from the tab in front to this one
    p = ts_place(w, a)
    q = ts_place(w, s)
    ts_unsel(w)
    lo = imin(p, q)
    hi = imax(p, q) + 1
    for i lo hi
      tt_set(w, to(w, i), TT_SEL, 1)
    end
    ret 1
  end
  if md & 4 != 0
    if ts_sels(w) == 0
      tt_set(w, a, TT_SEL, 1)
    end
    v = tt(w, s, TT_SEL) ^ 1
    if s == a
      v = 1
    end
    tt_set(w, s, TT_SEL, v)
    if v != 0
      ts_go(w, s)
    end
    ret 1
  end
  if tt(w, s, TT_SEL) == 0
    ts_unsel(w)
  end
  ts_go(w, s)
  ret 1
endfn
; the first movement: what is taken
fn ts_pick
  w = td(TD_W)
  k = td(TD_HIT)
  ts_unmark(w)
  td_set(TD_WHOLE, 0)
  n = tw(w, TW_CNT)
  if td(TD_K) == 3
    g = k - HT_G
    for p 0 n
      s = to(w, p)
      v = 0
      if tt(w, s, TT_GRP) == g
        v = 2
      end
      tt_set(w, s, TT_SEL, v)
    end
    td_set(TD_WHOLE, 1)
  else
    s = k - HT_TAB
    r = ts_mark(w, s)
    if r > 1
      td_set(TD_WHOLE, tbr_whole(w, s))
    end
  end
  tbr_place(w)
  ts_frac(w, tbr_point(w))
  ; how it was, for Escape
  b = static TSB
  for p 0 32
    s = to(w, p) & 31
    b.u64[p] = s
    b.u64[32 + s] = tt(w, s, TT_GRP)
  end
  td_set(TD_PLC, ts_place(w, tbr_first(w)))
  td_set(TD_K, 4)
  if ts_all(w) != 0
    ; every tab of the window: the window itself is moved, by its title bar
    td_set(TD_K, 5)
    td_set(TD_ORG, 0)
    if wget(w, W_MODE) == M_NORMAL
      wm_keep_rect(w)
    end
    gset(G_DRAG, w)
    gset(G_DKIND, 1)
    gset(G_DOX, td(TD_X) - wget(w, W_X))
    gset(G_DOY, gget(G_PY) - wget(w, W_Y))
    shake_start(td(TD_X))
  end
endfn
; how many are in the hand
fn ts_held w:i64 -> i64
  n = tw(w, TW_CNT)
  r = 0
  for p 0 n
    r += tt(w, to(w, p), TT_SEL) >> 1
  end
  ret r
endfn
; window d with what is in the hand hangs at the pointer again
fn ts_hang d:i64
  tbr_place(d)
  b = tbr_block(d)
  side = ts_side(d)
  if side != 0
    gset(G_DOX, side / 2)
    gset(G_DOY, tbr_start(d) / 256 + b * td(TD_FRAC) / 256)
    ret
  end
  gset(G_DOX, wt_left(d) + b * td(TD_FRAC) / 256)
  gset(G_DOY, 24)
endfn
; a maximised or snapped window of tabs came off with its old size: the tabs stay under the pointer
fn ts_loose d:i64
  if td(TD_K) == 5
    if td(TD_W) == d
      ts_hang(d)
    end
  end
endfn
; a window that is shown as tabs of another is not seen itself
fn ts_hide d:i64 on:i64
  v = 255
  if on != 0
    v = 0
  end
  wset(d, W_MIN, on)
  mo_set(mo.win_a + d, v)
endfn
; the pointer moves with the button down: 1 when that is all there is to it, 0 when the desktop goes on (a window hangs at the pointer)
; the one tab of window d, a Terminal, is held over the page of another Terminal, near its left or right edge: let go there it
; stands beside what that one shows. window << 1 | 1 on the right; 0: nowhere like that
fn ts_half d:i64 x:i64 y:i64 -> i64
  if wget(d, W_APP) != A_TERM
    ret 0
  end
  if tw(d, TW_CNT) != 1
    ret 0
  end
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
        if y - wget(i, W_Y) u< wget(i, W_H)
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
  if wget(best, W_APP) != A_TERM
    ret 0
  end
  if tw(best, TW_CNT) >= TSN
    ret 0
  end
  if y - wget(best, W_Y) < TITLEH + 20
    ret 0
  end
  w = wget(best, W_W)
  dx = x - wget(best, W_X)
  if dx < w * 3 / 10
    ret best << 1
  end
  if dx > w * 7 / 10
    ret best << 1 | 1
  end
  ret 0
endfn
; and there it is let go: it goes over to window o as any tab does, which is then told to put it beside what it shows
fn ts_beside w:i64 o:i64 side:i64 -> i64
  if ts_has(o) == 0
    ret 0
  end
  a = tw(o, TW_ACT)
  ts_mark1(w)
  n = tw(o, TW_CNT)
  ts_hand(w, o, n)
  if tw(o, TW_CNT) == n
    ts_unsel(w)
    ret 0
  end
  s = tw(o, TW_ACT)
  ts_unsel(o)
  ts_tidy(o)
  tw_set(o, TW_ACT, a)
  ts_commit(o)
  ts_send(o, 9, s, side)
  gset(G_DRAG, 0)
  gset(G_PREVIEW, 0)
  gset(G_FOCUS, o)
  wm_raise(o)
  ret 1
endfn
; every tab of window w is in the hand
fn ts_mark1 w:i64
  n = tw(w, TW_CNT)
  for p 0 n
    tt_set(w, to(w, p), TT_SEL, 2)
  end
endfn
; where it would stand, over the page of window w
fn ts_halfdraw w:i64 x:i64 y:i64 ww:i64 h:i64
  v = td(TD_HALF)
  if v == 0
    ret
  end
  if v >> 1 != w
    ret
  end
  hx = x + 8
  if v & 1 != 0
    hx = x + ww / 2 + 4
  end
  rrect(hx, y + TITLEH + 8, ww / 2 - 12, h - TITLEH - 16, pk(12, th_acc(), 150))
  rrect(hx + 2, y + TITLEH + 10, ww / 2 - 16, h - TITLEH - 20, pk(10, th_card(), 190))
endfn
fn ts_move x:i64 y:i64 -> i64
  k = td(TD_K)
  if k == 0
    ret 0
  end
  w = td(TD_W)
  if ts_has(w) == 0
    td_set(TD_K, 0)
    ret 0
  end
  if k == 1
    ret 1
  end
  if k <= 3
    dx = x - gget(G_PX) + 4
    dy = y - gget(G_PY) + 4
    if dx u< 9
      if dy u< 9
        ret 1
      end
    end
    ts_pick()
    k = td(TD_K)
  end
  td_set(TD_X, x)
  td_set(TD_Y, y)
  if k == 4
    out = 0
    low = TITLEH + 14
    wide = wget(w, W_W) + 40
    if vt(w) != 0
      low = wget(w, W_H) + 40
      wide = ts_side(w) + 60
    end
    dy = y - wget(w, W_Y)
    if dy < 0 - 16
      out = 1
    end
    if dy > low
      out = 1
    end
    dx = x - wget(w, W_X)
    if dx < 0 - 40
      out = 1
    end
    if dx > wide
      out = 1
    end
    if out == 0
      tbr_seek(w)
      ret 1
    end
    d = ts_tear(w, x - 60, imax(y - 24, toph()))
    if d == 0
      ; fifteen windows are open already
      tbr_seek(w)
      ret 1
    end
    ts_unsel(w)
    td_set(TD_K, 5)
    td_set(TD_ORG, w)
    td_set(TD_W, d)
    ts_hang(d)
    gset(G_DRAG, d)
    gset(G_DKIND, 1)
    shake_start(x)
    ret 0
  end
  ; a window of tabs hangs at the pointer: over another row it goes in there
  g = td(TD_TGT)
  h = w
  if g != 0
    h = g
  end
  o = ts_over(w, x, y, ts_held(h))
  if o == g
    if g == 0
      td_set(TD_HALF, ts_half(w, x, y))
      ret 0
    end
    tbr_seek(g)
    ret 1
  end
  if g != 0
    ; out of that row again
    ts_hand(g, w, 0)
    ts_left(g)
    td_set(TD_TGT, 0)
    ts_hang(w)
    ts_hide(w, 0)
    wm_raise(w)
    wset(w, W_X, x - gget(G_DOX))
    wset(w, W_Y, y - gget(G_DOY))
  end
  td_set(TD_HALF, 0)
  if o == 0
    td_set(TD_HALF, ts_half(w, x, y))
    ret 0
  end
  b = static TSB
  b.u64[64] = tw(o, TW_ACT)
  if td(TD_WHOLE) == 0
    if tw(w, TW_CNT) > 1
      ; a window with groups of its own keeps them when it goes in
      for q 1 TSG_E
        if tgr(w, q, 0) != 0
          td_set(TD_WHOLE, 1)
        end
      end
    end
  end
  tbr_place(o)
  ts_hand(w, o, tw(o, TW_CNT))
  td_set(TD_TGT, o)
  ts_hide(w, 1)
  gset(G_PREVIEW, 0)
  wm_raise(o)
  tbr_seek(o)
  ret 1
endfn
; row g no longer shows the tabs that were held over it: its own is in front again
fn ts_left g:i64
  b = static TSB
  a = b.u64[64]
  if a >= 0
    if a < TSN
      if tt(g, a, TT_USED) != 0
        tw_set(g, TW_ACT, a)
        ret
      end
    end
  end
  if tw(g, TW_CNT) > 0
    tw_set(g, TW_ACT, to(g, 0))
  end
endfn
; the button comes up: 1 when nothing else is to happen
fn ts_up x:i64 y:i64 -> i64
  k = td(TD_K)
  if k == 0
    ret 0
  end
  w = td(TD_W)
  td_set(TD_K, 0)
  if ts_has(w) == 0
    ret 1
  end
  hit = td(TD_HIT)
  if k == 1
    if ts_at(w, x - wget(w, W_X), y - wget(w, W_Y)) == hit
      ts_press(w, hit)
    end
    ret 1
  end
  if k == 2
    if gget(G_CMODS) & 12 == 0
      ts_unsel(w)
    end
    ret 1
  end
  if k == 3
    ts_press(w, hit)
    ret 1
  end
  if k == 4
    ts_unmark(w)
    ts_unsel(w)
    ts_tidy(w)
    ret 1
  end
  g = td(TD_TGT)
  v = td(TD_HALF)
  td_set(TD_HALF, 0)
  if g == 0
    if v != 0
      if ts_beside(w, v >> 1, v & 1) != 0
        ret 1
      end
    end
    ts_unsel(w)
    ts_tidy(w)
    ret 0
  end
  td_set(TD_TGT, 0)
  ts_unsel(g)
  ts_tidy(g)
  ts_pic(w, g)
  ts_commit(g)
  gset(G_DRAG, 0)
  gset(G_PREVIEW, 0)
  gset(G_FOCUS, g)
  ret 1
endfn
; Escape: everything as it was before the drag. 1 when there was one
fn ts_escape -> i64
  k = td(TD_K)
  if k == 0
    ret 0
  end
  w = td(TD_W)
  td_set(TD_K, 0)
  td_set(TD_HALF, 0)
  b = static TSB
  if k == 4
    n = tw(w, TW_CNT)
    for p 0 n
      s = b.u64[p]
      to_set(w, p, s)
      tt_set(w, s, TT_GRP, b.u64[32 + s])
    end
    ts_unmark(w)
    ts_tidy(w)
    ret 1
  end
  if k < 4
    ret 1
  end
  gset(G_DRAG, 0)
  gset(G_PREVIEW, 0)
  g = td(TD_TGT)
  if g != 0
    ts_hand(g, w, 0)
    ts_left(g)
    td_set(TD_TGT, 0)
    ts_hide(w, 0)
    wm_raise(w)
  end
  o = td(TD_ORG)
  back = 0
  if ts_has(o) != 0
    if tw(o, TW_CNT) + tw(w, TW_CNT) <= TSN
      back = 1
    end
  end
  if back != 0
    ts_unmark(w)
    n = tw(w, TW_CNT)
    for p 0 n
      tt_set(w, to(w, p), TT_SEL, 2)
    end
    ts_hand(w, o, imin(td(TD_PLC), tw(o, TW_CNT)))
    ts_unsel(o)
    ts_tidy(o)
    ts_commit(o)
    wm_raise(o)
    ret 1
  end
  ts_unsel(w)
  ret 1
endfn
; what a click (or Enter on the ring) on a part of the row does
fn ts_press w:i64 k:i64
  if k > HT_PLUS
    vt_press(w, k)
    ret
  end
  if k == HT_PLUS
    r = ts_add(w, tw(w, TW_CNT), 0)
    ret
  end
  if k >= HT_G
    ts_fold(w, k - HT_G)
    ret
  end
  if k >= HT_X
    ; the others keep their width, so the next close button comes under the pointer
    if ts_place(w, k - HT_X) < tw(w, TW_CNT) - 1
      tw_set(w, TW_FRZ, tw(w, TW_WID))
    end
    ts_close(w, k - HT_X)
    ret
  end
  if k >= HT_TAB
    ts_go(w, k - HT_TAB)
  end
endfn
; a control of the row by its number (shell/ux.p)
fn ts_pressed w:i64 id:i64 -> i64
  if ts_has(w) == 0
    ret 0
  end
  if id == UX_TABP
    ts_press(w, HT_PLUS)
    ret 1
  end
  if id - UX_TABO u< 2
    vt_press(w, HT_OWN + id - UX_TABO)
    ret 1
  end
  if id == UX_TABV
    vt_press(w, HT_VERT)
    ret 1
  end
  if id - UX_TABF u< 4
    vt_press(w, HT_FOLD + id - UX_TABF)
    ret 1
  end
  if id > UX_TABG
    if id < UX_TABP
      ts_press(w, HT_G + id - UX_TABG)
      ret 1
    end
  end
  if id - UX_TAB u< TSN
    ts_press(w, HT_TAB + id - UX_TAB)
    ret 1
  end
  ret 0
endfn
; fold a group or unfold it. The tab in front is never folded away: the next one outside comes forward, a new one when there is none
fn ts_fold w:i64 g:i64
  if tgr(w, g, 0) == 0
    ret
  end
  if tgr(w, g, 2) != 0
    tg_set(w, g, 2, 0)
    ret
  end
  tg_set(w, g, 2, 1)
  a = tw(w, TW_ACT)
  if tt(w, a, TT_GRP) != g
    ret
  end
  q = ts_near(w, ts_place(w, a))
  s = to(w, q)
  if ts_folded(w, s) == 0
    ts_go(w, s)
    ret
  end
  r = ts_add(w, tw(w, TW_CNT), 0)
endfn
; the middle button closes the tab it is pressed on
fn ts_middle x:i64 y:i64
  h = wm_hit(x, y)
  w = h >> 8
  if h & 255 != H_TITLE
    ret
  end
  k = ts_at(w, x - wget(w, W_X), y - wget(w, W_Y))
  if k == 0
    ret
  end
  if k >= HT_G
    ret
  end
  ts_press(w, HT_X + k % 1000)
endfn
; files that are carried rest on a tab: it comes forward, so that they can be put down in it. And over a tab they go into its folder
fn ts_tabat x:i64 y:i64 -> i64
  h = wm_hit(x, y)
  w = h >> 8
  if h & 255 != H_TITLE
    ret 0
  end
  k = ts_at(w, x - wget(w, W_X), y - wget(w, W_Y))
  if k < HT_TAB
    ret 0
  end
  if k >= HT_G
    ret 0
  end
  ret w << 12 | (k % 1000) + 1
endfn
fn ts_tick
  c = 0
  if cy(0) == 2
    c = ts_tabat(gget(G_MX), gget(G_MY))
  end
  now = mo_real()
  if c != td(TD_SPR)
    td_set(TD_SPR, c)
    td_set(TD_SPRT, now)
  end
  if c != 0
    if now - td(TD_SPRT) > 600
      ts_go(c >> 12, (c & 4095) - 1)
    end
  end
  ts_hover()
  vt_follow()
  ; a program that does not answer for twenty seconds keeps its tab
  b = static TXW
  for t 0 TX_N
    if txf(t, 0) == 1
      if now - b.u64[t] > 20000
        ts_back(t)
      end
    end
  end
endfn
; let go over a tab: 1 when there is one that takes files
fn ts_files x:i64 y:i64 from:i64 n:i64 -> i64
  c = ts_tabat(x, y)
  w = c >> 12
  if c == 0
    ret 0
  end
  if wget(w, W_APP) != A_FILES
    ret 0
  end
  ts_go(w, (c & 4095) - 1)
  fop_offer(from, n)
  apps_drop(w, 99, gget(G_CMODS))
  ret 1
endfn

; ---------------------------------------------------------------- the keys: Chrome's. 1 when the key was one of them
fn ts_key w:i64 c:i64 mods:i64 -> i64
  if ts_has(w) == 0
    ret 0
  end
  if mods & 7 != 4
    ret 0
  end
  sh = mods & 8
  a = tw(w, TW_ACT)
  n = tw(w, TW_CNT)
  p = ts_place(w, a)
  if c >= 65
    if c <= 90
      c += 32
      sh = 8
    end
  end
  if c == 116
    if sh != 0
      ts_reopen(w)
    else
      r = ts_add(w, n, 0)
    end
    ret 1
  end
  if c == 119
    if sh != 0
      wm_close(w)
    else
      ts_close(w, a)
    end
    ret 1
  end
  if c == 110
    if sh == 0
      r = wm_open(wget(w, W_APP))
      ret 1
    end
    ret 0
  end
  if c == 9
    if n < 2
      ret 0
    end
    if gget(G_KF) != 0
      ret 0
    end
    if sh != 0
      ts_step(w, 0 - 1)
    else
      ts_step(w, 1)
    end
    ret 1
  end
  d = 0
  if c == 210
    d = 0 - 1
  end
  if c == 211
    d = 1
  end
  if d != 0
    if sh == 0
      ts_step(w, d)
      ret 1
    end
    ; with Shift the tab itself moves
    ts_nudge(w, a, d)
    ret 1
  end
  if sh != 0
    ret 0
  end
  if c >= 49
    if c <= 56
      if c - 49 < n
        ts_go(w, to(w, c - 49))
      end
      ret 1
    end
    if c == 57
      ts_go(w, to(w, n - 1))
      ret 1
    end
  end
  ret 0
endfn
; the next tab that is not folded away, round and round
fn ts_step w:i64 d:i64
  n = tw(w, TW_CNT)
  p = ts_place(w, tw(w, TW_ACT))
  for i 0 n
    p = (p + d + n) % n
    if ts_folded(w, to(w, p)) == 0
      ts_unsel(w)
      ts_go(w, to(w, p))
      ret
    end
  end
endfn
; one place along the row; at the edge of a group first out of it, or into it
fn ts_nudge w:i64 s:i64 d:i64
  p = ts_place(w, s)
  n = tw(w, TW_CNT)
  q = p + d
  g = tt(w, s, TT_GRP)
  h = 0
  if q u< n
    h = tt(w, to(w, q), TT_GRP)
    if tt(w, to(w, q), TT_FLAG) & TF_PIN != tt(w, s, TT_FLAG) & TF_PIN
      ret
    end
  end
  if g != h
    if g != 0
      tt_set(w, s, TT_GRP, 0)
    else
      if tgr(w, h, 2) != 0
        ; past a folded group in one step
        ts_unmark(w)
        tt_set(w, s, TT_SEL, 2)
        k = ts_gfirst(w, h)
        if d > 0
          k = k + ts_gcount(w, h) - 1
        end
        ts_block(w, k)
        tt_set(w, s, TT_SEL, 0)
      else
        tt_set(w, s, TT_GRP, h)
      end
    end
    ts_tidy(w)
    ret
  end
  if q u>= n
    ret
  end
  to_set(w, p, to(w, q))
  to_set(w, q, s)
endfn

; ---------------------------------------------------------------- the menu of a tab, and of the empty part of the row
const CK_TAB 23      ; a deed of the shell (shell/ctx.p): slot << 8 | which
fn ts_item k:i64 g:i64 s:i64 i:i64 why:i64
  ctx_put(k | CT_T, g, CK_TAB << 32 | s << 8 | i, why)
endfn
; where the tabs stand, the last entry of both menus
fn ts_sideitem w:i64
  ctx_sep()
  if tw(w, TW_VERT) == 0
    ts_item(T_TAB_SIDE, 76, tw(w, TW_ACT), 10, 0)
  else
    ts_item(T_TAB_TOP, 142, tw(w, TW_ACT), 10, 0)
  end
endfn
fn ts_right w:i64 x:i64 y:i64 -> i64
  k = ts_at(w, x - wget(w, W_X), y - wget(w, W_Y))
  if ts_has(w) == 0
    ret 0
  end
  if k == 0
    ret 0
  end
  if k >= HT_PLUS
    ret 0
  end
  if k >= HT_G
    ts_bopen(w, k - HT_G)
    ret 1
  end
  s = k % 1000
  if tt(w, s, TT_SEL) == 0
    ts_unsel(w)
  end
  ctx_new()
  n = tw(w, TW_CNT)
  one = 0
  if n < 2
    one = T_W_ONETAB
  end
  full = 0
  if n >= TSN
    full = T_W_FULLTAB
  end
  p = ts_place(w, s)
  ts_item(T_TAB_NEW, 83, s, 0, full)
  ts_item(T_TAB_DUP, 57, s, 1, full)
  ts_item(T_TAB_OUT, 0, s, 2, one)
  if wget(w, W_APP) == A_TERM
    k = T_TAB_BESIDE
    if s == tw(w, TW_ACT)
      k = T_TAB_BESIDE1
    end
    ts_item(k, 76, s, 11, one)
  end
  ctx_sep()
  f = tt(w, s, TT_FLAG)
  if f & TF_PIN != 0
    ts_item(T_TAB_UNPIN, 0, s, 3, 0)
  else
    ts_item(T_TAB_PIN, 0, s, 3, 0)
  end
  g = tt(w, s, TT_GRP)
  ts_item(T_TAB_GNEW, 0, s, 4, 0)
  ; the groups there are, by their colours; the menu has room for four
  left = 4
  for i 1 TSG_E
    if tgr(w, i, 0) != 0
      if i != g
        if left > 0
          ts_item(T_TAB_C0 + tgr(w, i, 1), 0, s, 16 + i, 0)
          left -= 1
        end
      end
    end
  end
  if g != 0
    ts_item(T_TAB_GOUT, 0, s, 5, 0)
  end
  ctx_sep()
  ts_item(T_TAB_CLOSE, 54, s, 6, 0)
  ts_item(T_TAB_OTHERS, 0, s, 7, one)
  r = 0
  if p >= n - 1
    r = T_W_LASTTAB
  end
  k = T_TAB_RIGHT
  if vt(w) != 0
    k = T_TAB_BELOW
  end
  ts_item(k, 0, s, 8, r)
  r = 0
  if ts_last(wget(w, W_APP)) < 0
    r = T_W_NOCLOSED
  end
  ts_item(T_TAB_BACK, 56, s, 9, r)
  ts_sideitem(w)
  ctx_open(w, x, y)
  ret 1
endfn
; entry i of the menu of slot s was chosen
fn ts_deed w:i64 a:i64
  i = a & 255
  s = a >> 8
  if s >= TSN
    ret
  end
  if ts_has(w) == 0
    ret
  end
  if tt(w, s, TT_USED) == 0
    ret
  end
  p = ts_place(w, s)
  if i == 0
    r = ts_add(w, imax(p + 1, ts_pins(w)), tt(w, s, TT_GRP))
  end
  if i == 1
    ts_copy(w, s)
  end
  if i == 2
    r = ts_mark(w, s)
    td_set(TD_PLC, p)
    if ts_all(w) == 0
      d = ts_tear(w, clamp(wget(w, W_X) + 48, 0, imax(gget(G_W) - wget(w, W_W), 0)), wget(w, W_Y) + 48)
      if d != 0
        ts_unsel(d)
        ts_tidy(d)
        wm_raise(d)
      end
    end
    ts_unsel(w)
  end
  if i == 3
    ts_pin(w, s)
  end
  if i == 4
    ts_group(w, s)
  end
  if i == 5
    r = ts_mark(w, s)
    ts_into(w, 0)
    ts_unsel(w)
  end
  if i > 16
    if i < 25
      r = ts_mark(w, s)
      ts_into(w, i - 16)
      ts_unsel(w)
    end
  end
  if i == 6
    if tt(w, s, TT_SEL) & 1 == 0
      ts_close(w, s)
    else
      r = ts_mark(w, s)
      ts_closes(w, 2)
    end
  end
  if i == 7
    ts_unsel(w)
    tt_set(w, s, TT_SEL, 2)
    ts_go(w, s)
    ts_closes(w, 0)
  end
  if i == 8
    ts_unsel(w)
    n = tw(w, TW_CNT)
    q = p + 1
    for j q n
      tt_set(w, to(w, j), TT_SEL, 2)
    end
    ts_closes(w, 2)
  end
  if i == 9
    ts_reopen(w)
  end
  if i == 11
    a = tw(w, TW_ACT)
    if s == a
      ; the one in front was pressed: the other one that is chosen, or its neighbour
      n = tw(w, TW_CNT)
      q = p + 1
      if q >= n
        q = p - 1
      end
      for j 0 n
        o = to(w, j)
        if o != a
          if tt(w, o, TT_SEL) != 0
            q = j
          end
        end
      end
      if q < 0
        ret
      end
      s = to(w, q)
    end
    ts_unsel(w)
    ts_send(w, 9, s, 1)
  end
  if i == 10
    m = 1
    if tw(w, TW_VERT) != 0
      m = 0
    end
    r = ts_vert(w, m)
  end
endfn
; close the tabs that are marked (2) or the ones that are not (0); pinned ones stay unless they were chosen
fn ts_closes w:i64 which:i64
  l = static TGM
  k = 0
  if which == 2
    if ts_all(w) != 0
      wm_close(w)
      ret
    end
  end
  ; the list first: closing changes the row
  bits = 0
  for s 0 TSN
    if tt(w, s, TT_USED) != 0
      if tt(w, s, TT_SEL) & 2 == which
        ok = 1
        if which == 0
          if tt(w, s, TT_FLAG) & TF_PIN != 0
            ok = 0
          end
        end
        bits = bits | ok << s
      end
    end
  end
  ts_unsel(w)
  sev_set(2, 1)
  sev_set(11, sev(11) + 1)
  for s 0 TSN
    if (bits >> s) & 1 != 0
      ts_close(w, s)
    end
  end
  sev_set(2, 0)
endfn
; the same tab once more, beside it
fn ts_copy w:i64 s:i64
  d = ts_free(w)
  if d < 0
    ret
  end
  t = tx_new(w, w, d)
  if t < 0
    ret
  end
  p = ts_place(w, s)
  ts_put(w, d, p + 1)
  r = static TST
  for k 0 TT_TX
    r.u64[(w * TSN + d) * 32 + k] = r.u64[(w * TSN + s) * 32 + k]
  end
  tt_set(w, d, TT_W, 0)
  tt_set(w, d, TT_X, 0)
  tt_set(w, d, TT_SEL, 0)
  ts_unsel(w)
  tw_set(w, TW_ACT, d)
  ts_send(w, 6, s, t)
endfn

; ---------------------------------------------------------------- the box of a group: its name, its colour, what can be done with it
fn ts_bopen w:i64 g:i64
  ov_close()
  gset(G_MENU, 0)
  ov_set(0, OV_GROUP)
  td_set(TD_BGRP, w << 8 | g)
  td_set(TD_BKEY, 1)
endfn
fn ts_bclose
  td_set(TD_BGRP, 0)
  if ov(0) == OV_GROUP
    ov_close()
  end
endfn
const TBX_W 268
const TBX_H 326
fn ts_bdraw
  v = td(TD_BGRP)
  w = v >> 8
  g = v & 255
  if v == 0
    ret
  end
  if ts_has(w) == 0
    ts_bclose()
    ret
  end
  if g == VT_ALL
    vt_list(w)
    ret
  end
  x = clamp(wget(w, W_X) + tgr(w, g, 8) / 256 - 8, 8, gget(G_W) - TBX_W - 8)
  y = clamp(wget(w, W_Y) + TITLEH + 6, toph(), gget(G_H) - TBX_H - 8)
  side = ts_side(w)
  if side != 0
    x = clamp(wget(w, W_X) + side + 8, 8, gget(G_W) - TBX_W - 8)
    y = clamp(wget(w, W_Y) + tgr(w, g, 8) / 256, toph(), gget(G_H) - TBX_H - 8)
  end
  raise(x, y, TBX_W, TBX_H, 14, 4)
  edged(x, y, TBX_W, TBX_H, 14)
  ux_hit(UX_BLOCK, x, y, TBX_W, TBX_H)
  col = tgr(w, g, 1)
  ; the name, typed at once
  rrect(x + 14, y + 14, TBX_W - 28, 36, pk(8, pu_bar(col), 256))
  rrect(x + 16, y + 16, TBX_W - 32, 32, pk(6, th_field(), 256))
  n = tgr(w, g, 3)
  if n != 0
    b = static TSG
    a = ((w * TSG_N + g - 1) * 16 + 4) * 8
    s = slice b a n
    field_text(x + 26, y + 12, TBX_W - 56, s, 1)
  else
    r = t_body(x + 26, y + 20, T_TAB_GNAME, th_muted())
  end
  if n == 0
    if (mo_real() / 500) & 1 == 0
      rrect(x + 27, y + 22, 2, 20, pk(1, th_acc(), 256))
    end
  end
  for i 0 8
    cx = x + 18 + i * 30
    if i == col
      rrect(cx - 3, y + 61, 28, 28, pk(14, pu_bar(i), 256))
      rrect(cx - 1, y + 63, 24, 24, pk(12, th_field(), 256))
    end
    rrect(cx + 2, y + 66, 18, 18, pk(9, pu_bar(i), 256))
    ux_hit(UX_TGB + i, cx - 3, y + 61, 28, 28)
  end
  ; its picture: pressed again it goes
  for i 0 16
    cx = x + 15 + i % 8 * 30
    cy = y + 99 + i / 8 * 34
    k = pu_ink(col)
    if tgr(w, g, 12) == i + 1
      rrect(cx, cy, 28, 30, pk(8, pu_tint(col), 256))
    else
      k = th_ink()
    end
    ic(tg_pic(i + 1), cx + 5, cy + 6, 18, k)
    ux_hit(UX_TGI + i, cx, cy, 28, 30)
  end
  rrect(x + 14, y + 174, TBX_W - 28, 1, pk(0, th_line(), 256))
  for i 0 4
    ry = y + 181 + i * 34
    r = t_body(x + 26, ry + 4, T_TAB_B0 + i, th_ink())
    ux_hit(UX_TGB + 8 + i, x + 10, ry, TBX_W - 20, 32)
  end
endfn
; 1: the box took the click
fn ts_bclick id:i64 -> i64
  v = td(TD_BGRP)
  w = v >> 8
  g = v & 255
  if g == VT_ALL
    ret vt_lclick(w, id)
  end
  i = id - UX_TGB
  if id == UX_BLOCK
    ret 1
  end
  if id - UX_TGI u< 16
    k = id - UX_TGI + 1
    if tgr(w, g, 12) == k
      k = 0
    end
    tg_set(w, g, 12, k)
    ret 1
  end
  ok = 1
  if i < 0
    ok = 0
  end
  if i > 11
    ok = 0
  end
  if ok == 0
    ts_bclose()
    ret 1
  end
  if i < 8
    tg_set(w, g, 1, i)
    ret 1
  end
  ts_bclose()
  f = ts_gfirst(w, g)
  if f < 0
    ret 1
  end
  if i == 8
    tg_set(w, g, 2, 0)
    r = ts_add(w, f + ts_gcount(w, g), g)
    ret 1
  end
  ts_unmark(w)
  n = tw(w, TW_CNT)
  for p 0 n
    s = to(w, p)
    if tt(w, s, TT_GRP) == g
      tt_set(w, s, TT_SEL, 2)
      if i == 9
        tt_set(w, s, TT_GRP, 0)
      end
    end
  end
  if i == 10
    if ts_all(w) == 0
      td_set(TD_PLC, f)
      d = ts_tear(w, clamp(wget(w, W_X) + 48, 0, imax(gget(G_W) - wget(w, W_W), 0)), wget(w, W_Y) + 48)
      if d != 0
        ts_unsel(d)
        wm_raise(d)
      end
    end
  end
  if i == 11
    ts_closes(w, 2)
  end
  ts_unsel(w)
  ts_tidy(w)
  ret 1
endfn
fn ts_bkey c:i64 mods:i64 -> i64
  v = td(TD_BGRP)
  w = v >> 8
  g = v & 255
  if g == VT_ALL
    ret vt_lkey(w, c, mods)
  end
  if mods & 7 != 0
    ts_bclose()
    ret 0
  end
  if c == 13
    ts_bclose()
    ret 1
  end
  if c == 10
    ts_bclose()
    ret 1
  end
  if c == 27
    ts_bclose()
    ret 1
  end
  n = tgr(w, g, 3)
  b = static TSG
  a = ((w * TSG_N + g - 1) * 16 + 4) * 8
  s = slice b a 24
  tg_set(w, g, 3, ln_edit(s, n, 24, c))
  ret 1
endfn
