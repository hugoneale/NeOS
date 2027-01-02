; latui.p: Lattice in the desktop. Words as elements, and "Edit layout": the same screen with every element outlined, where things are
; dragged to another place, made wider or narrower, given more room, hidden and brought back, while the rest makes room by itself.
; docs/LATTICE.md. Compact P-Type (lowered by `p op`). Needs lattice.p, latmove.p, latedit.p, ground.p, and the app SDK.
;   lt_text(key, font, text, colour)     words that break into lines when it is narrow. The text is AT_, or T_ | CT_T
;   lt_solve(surface, x, y, w, h)        places everything; then draw with lt_say(i), or EC_X to EC_H and lt_a(i)
;   lt_over(surface, window)             after the drawing: the outlines while editing
const LS_BAR 200         ; the surfaces: 1000 + the app for a window, or one of these
const LS_TOOL 201
const LS_LEFT 202         ; the left side of the top bar
const LS_DOCK 203
const LS_TITLE 205        ; the title bar: one layout for every window, each moving by itself (LS_WT + its number)
const LS_WIN 1000
const LS_WT 3000
; cells: 0 editing, 1 the surface and 2 the key chosen, 3 what the pointer is over (its row in LTR, + 1), 4 the hand holds 1 an element, 2 its
; right edge, 5 6 where it was taken, 7 what it was then, 8 the picture LTR is of, 9 rows in LTR, 10 the press was taken, 11 it has moved,
; 12 the changes were read from the drive (cell 15 + 1), 13 le_ver when they were last read or written, 14 when the file was looked at, 15 which
; file that was and how often written
; 16 the window that was pressed
static LTE 136
const LT_N 384
static LTR 24576         ; what can be edited on the screen: 8 cells each: surface, key, container's row, x, y, w, h, window | flags << 8 | form << 24
const UX_LTON 879         ; Edit layout on and off, beside the switcher of the modes
const UX_LT 880          ; the buttons of the bar below
const LT_B 8
const LT_ALL 18          ; with the choices for the two bars: 888 to 892 the top bar's, 893 to 897 the dock's

fn lte k:i64 -> i64
  s = static LTE
  ret s.u64[k]
endfn
fn lte_set k:i64 v:i64
  s = static LTE
  s.u64[k] = v
endfn
fn ltr i:i64 k:i64 -> i64
  s = static LTR
  ret s.u64[i * 8 + k]
endfn

; ---------------------------------------------------------------- words
; text k into ATB (an app's) or TXT (the shell's); its length, | 1 << 32 when it is the shell's
fn lt_get k:i64 -> i64
  if k & CT_T != 0
    ret text(k ^ CT_T) | 0x100000000
  end
  ret atext(k)
endfn
fn lt_wide f:i64 k:i64 -> i64
  n = lt_get(k)
  b = static ATB
  if n >> 32 != 0
    b = static TXT
  end
  n = n & 0xffffffff
  s = slice b 0 n
  ret tbuf_w(f, s)
endfn
fn lt_line f:i64 -> i64
  ret (fasc(f) * 4 / 3 + 1) & 0xfffffffe
endfn
; the words of text k in lines at most w wide; drawn from x, y in colour col unless that is -1. How many lines
fn lt_break fk:i64 w:i64 x:i64 y:i64 col:i64 -> i64
  f = fk >> 24
  n = lt_get(fk & 0xffffff)
  b = static ATB
  if n >> 32 != 0
    b = static TXT
  end
  n = n & 0xffffffff
  a = 0
  lines = 0
  while a < n
    ; e: the end of what fits, at least one word
    e = 0
    i = a
    loop
      while i < n
        if b[i] == 32 break
        i += 1
      end
      m = i - a
      s = slice b a m
      if tbuf_w(f, s) > w
        if e > 0 break
      end
      e = i
      if i >= n break
      i += 1
    end
    if col >= 0
      m = e - a
      s = slice b a m
      r = dt(f, x, y + lines * lt_line(f), s, col)
    end
    lines += 1
    a = e + 1
  end
  ret imax(lines, 1)
endfn
; asked by the solver
fn el_lines i:i64 w:i64 -> i64
  if el_get(i, EC_IW) <= w
    ret 1
  end
  ret lt_break(el_get(i, EC_TAG), w, 0, 0, 0 - 1)
endfn
fn lt_text key:i64 f:i64 k:i64 col:i64 -> i64
  w = lt_wide(f, k)
  i = el_text(key, w, lt_line(f), imin(w, 88))
  el(i, EC_TAG, f << 24 | k)
  el(i, EC_COL, col)
  ret i
endfn
fn lt_a i:i64 -> i64
  ret el_get(i, EC_A)
endfn
; the words of element i where they stand now, in the middle of their height, paler while they come or go
fn lt_say i:i64
  a = lt_a(i)
  if a == 0
    ret
  end
  w = el_get(i, EC_TW)
  n = el_lines(i, w)
  h = n * lt_line(el_get(i, EC_TAG) >> 24)
  col = el_get(i, EC_COL)
  if a < 256
    col = mix(th_card(), col, a)
  end
  r = lt_break(el_get(i, EC_TAG), w, el_get(i, EC_X), el_get(i, EC_Y) + (el_get(i, EC_H) - h) / 2, col)
endfn
; the next one solved goes to its new places at once, unless somebody is editing: for words that change by themselves, which would
; otherwise stand on their neighbours until those have made room
static LTQ 16           ; 1: how tall the bar of Edit layout is
fn lt_quick
  q = static LTQ
  q.u64[0] = 1
endfn
; s: the surface, | the one it moves as << 32 when several are laid out by the same changes
fn lt_solve s:i64 x:i64 y:i64 w:i64 h:i64
  as = s >> 32
  s = s & 0xffffffff
  if as == 0
    as = s
  end
  lt_kept()
  q = static LTQ
  lmo_calm(imin(ss_get(S_REDUCE) + q.u64[0] * (1 - lte(0)), 1))
  q.u64[0] = 0
  le_apply(s)
  lmo_solve(as, x, y, w, h)
endfn

; ---------------------------------------------------------------- kept over a restart
; layout.txt, beside tiles.txt: a line for each change: surface, key, what (LP_), how much + 4096. An empty or broken file is the layout NeOS
; ships, and whatever it holds is solved like a change made by hand
static LTB 6144
bytes LT_NAME "layout.txt"
fn lt_file make:i64 -> i64
  f = lk_file(make)
  if f == 0
    ret 0
  end
  d = vfs_parent(f)
  b = static LTB
  for i 0 10
    b[i] = LT_NAME(i)
  end
  s = slice b 0 10
  r = vfs_find(d, s)
  if r == 0
    if make != 0
      r = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret r
endfn
fn lt_save
  f = lt_file(1)
  if f == 0
    ret
  end
  b = static LTB
  p = 0
  for j 0 LE_N
    r = le_rec(j)
    if r != 0
      if p < 6100
        p = uw_utoa(b, p, r >> 48)
        b[p] = 32
        p = uw_utoa(b, p + 1, (r >> 16) & 0xffffff)
        b[p] = 32
        p = uw_utoa(b, p + 1, (r >> 40) & 255)
        b[p] = 32
        p = uw_utoa(b, p + 1, r & 65535)
        b[p] = 10
        p += 1
      end
    end
  end
  vfs_trunc(f, 0)
  if p > 0
    s = slice b 0 p
    z = afs_write(f, 0, s, p)
  end
endfn
fn lt_load
  le_none()
  f = lt_file(0)
  if f == 0
    ret
  end
  b = static LTB
  s = slice b 0 6144
  n = afs_read(f, 0, s, 6144)
  a0 = 0
  a1 = 0
  a2 = 0
  v = 0
  k = 0
  for p 0 n
    c = b[p]
    if (c - 48) u< 10
      v = imin(v * 10 + c - 48, 99999999)
    else
      if c == 10
        if k == 3
          le_back(a0, a1, a2, v)
        end
        k = 0
      else
        a0 = a1
        a1 = a2
        a2 = v
        k += 1
      end
      v = 0
    end
  end
endfn
fn lt_kept
  if lte(10) != 0
    ret
  end
  if le_ver() != lte(13)
    if lte(12) != 0
      lte_set(13, le_ver())
      lt_save()
      lte_set(15, tl_stamp(lt_file(0)))
    end
  end
  ; once a second: is it there, has another hand written it
  t = mo_clock()
  if (t - lte(14)) u< 1000
    if lte(12) != 0
      ret
    end
  end
  lte_set(14, t)
  z = tl_stamp(lt_file(0)) + 1
  if z != lte(12)
    if lte(12) == 0
      lt_load()
    else
      if z - 1 != lte(15)
        lt_load()
        for k 0 4
          lmo_kick(LS_BAR + k)
        end
      end
    end
    lte_set(12, z)
    lte_set(15, z - 1)
    lte_set(13, le_ver())
  end
endfn

; what is in window id wants to be this tall at the width the window has: a window that stands free is never lower than that, as far as
; the dock. While its side is dragged it grows and comes back by itself (rsz_move in shell/snap.p), so no line is ever cut off
static LTH 256           ; for each window: how tall it has to be, and when that was worked out
fn lt_tall id:i64 -> i64
  t = static LTH
  if (mo_clock() - t.u64[id * 2 + 1]) u> 500
    ret 0
  end
  ret t.u64[id * 2]
endfn
fn lt_fit id:i64 tall:i64
  t = static LTH
  t.u64[id * 2] = 0
  if wget(id, W_MODE) != M_NORMAL
    ret
  end
  if wm_docked(id) != 0
    ret
  end
  ; who made it lower by hand wants it that low
  if rsz(2) & (E_T | E_B) != 0
    ret
  end
  h = imin(tall, gget(G_H) - taskband() - wget(id, W_Y) - 8)
  t.u64[id * 2] = h
  t.u64[id * 2 + 1] = mo_clock()
  if h > wget(id, W_H)
    wset(id, W_H, h)
  end
endfn

; ---------------------------------------------------------------- editing
fn lt_on -> i64
  ret lte(0)
endfn
fn lt_edit on:i64
  lte_set(0, on)
  lte_set(1, 0)
  lte_set(3, 0)
  lte_set(4, 0)
  gset(G_START, 0)
  gset(G_MENU, 0)
endfn
; an outline k pixels thick
fn lt_frame x:i64 y:i64 w:i64 h:i64 ka:i64
  k = ka >> 40
  p = ka & 0xffffffffff
  rrect(x, y, w, k, p)
  rrect(x, y + h - k, w, k, p)
  rrect(x, y + k, k, h - 2 * k, p)
  rrect(x + w - k, y + k, k, h - 2 * k, p)
endfn
fn lt_over s:i64 win:i64
  if lte(0) == 0
    ret
  end
  t = static LTR
  f = static ANIF
  if lte(8) != f.u64[0] + 1
    lte_set(8, f.u64[0] + 1)
    lte_set(9, 0)
  end
  base = lte(9)
  n = el_count()
  if base + n > LT_N
    ret
  end
  lte_set(9, base + n)
  line = 0x3f6fd8
  if th_dark() != 0
    line = 0x8fb4ff
  end
  for i 0 n
    o = (base + i) * 8
    t.u64[o] = s
    t.u64[o + 1] = el_get(i, EC_KEY)
    t.u64[o + 2] = base + el_get(i, EC_UP)
    for k 0 4
      t.u64[o + 3 + k] = el_get(i, EC_X + k)
    end
    t.u64[o + 7] = win | el_get(i, EC_FLAGS) << 8 | el_leaf(i) << 24 | (el_get(i, EC_UP) & 0x8000000000000000)
    if el_get(i, EC_OFF) != 0
      t.u64[o + 5] = 0
    else
      x = el_get(i, EC_X)
      y = el_get(i, EC_Y)
      w = el_get(i, EC_W)
      h = el_get(i, EC_H)
      if el_leaf(i) == 0
        ; the room a container keeps free inside
        p = el_sp(el_get(i, EC_PX), 0)
        q = el_sp(el_get(i, EC_PY), 0)
        if p * el_ge(h, 8) != 0
          rrect(x, y, p, h, pk(0, 0x3aa676, 34))
          rrect(x + w - p, y, p, h, pk(0, 0x3aa676, 34))
        end
        if q * el_ge(w, 8) != 0
          rrect(x + p, y, w - 2 * p, q, pk(0, 0x3aa676, 34))
          rrect(x + p, y + h - q, w - 2 * p, q, pk(0, 0x3aa676, 34))
        end
      end
      lt_frame(x, y, w, h, 1 << 40 | pk(0, line, 120))
      if lte(3) == base + i + 1
        rrect(x, y, w, h, pk(4, line, 40))
      end
      if lte(1) == s
        if lte(2) == el_get(i, EC_KEY)
          lt_frame(x - 2, y - 2, w + 4, h + 4, 2 << 40 | pk(0, line, 256))
          rrect(x + w - 4, y + h / 2 - 10, 8, 20, pk(4, line, 256))
          rrect(x + w - 2, y + h / 2 - 8, 4, 16, pk(2, 0xffffff, 256))
        end
      end
    end
  end
endfn
; the smallest element at x, y: its row, or -1
fn lt_at x:i64 y:i64 -> i64
  n = lte(9)
  best = 0 - 1
  w = wm_hit(x, y) >> 8
  if ov(0) == OV_MENU
    ; a menu lies over everything
    if (x - ov(4)) u< cm_w()
      if (y - ov(5)) u< cm_h()
        w = 255
      end
    end
  end
  for i 0 n
    if ltr(i, 7) & 255 == w
      if (ltr(i, 7) >> 8) & (EF_LOCK | EF_GONE) == 0
        if (x - ltr(i, 3)) u< ltr(i, 5)
          if (y - ltr(i, 4)) u< ltr(i, 6)
            if ltr(i, 5) != 0
              best = i
            end
          end
        end
      end
    end
  end
  ; part of something that belongs together: all of it
  i = best
  while i >= 0
    if (ltr(i, 7) >> 8) & EF_UNIT != 0
      best = i
    end
    ; the first of a surface has none around it
    if ltr(i, 7) < 0
      break
    end
    i = ltr(i, 2)
  end
  ret best
endfn
fn lt_row -> i64
  n = lte(9)
  r = 0 - 1
  for i 0 n
    if ltr(i, 0) == lte(1)
      if ltr(i, 1) == lte(2)
        r = i
        ; the title bars of all windows are one layout: the one in the window pressed
        if ltr(i, 7) & 255 == lte(16)
          ret i
        end
      end
    end
  end
  ret r
endfn
; a press while editing: 1 when it is taken here
fn lt_down x:i64 y:i64 -> i64
  lte_set(10, 0)
  if lte(0) == 0
    ret 0
  end
  k = ux_key(x, y) - UX_LT
  if k u< LT_ALL
    ret 0
  end
  ; the right edge of what is chosen
  i = lt_row()
  how = 1
  if i >= 0
    ex = ltr(i, 3) + ltr(i, 5)
    if (x - ex + 6) u< 13
      if (y - ltr(i, 4)) u< ltr(i, 6)
        how = 2
      end
    end
  end
  if how == 1
    i = lt_at(x, y)
  end
  if i < 0
    ret 0
  end
  s = ltr(i, 0)
  lte_set(1, s)
  lte_set(2, ltr(i, 1))
  lte_set(16, ltr(i, 7) & 255)
  lte_set(4, how)
  lte_set(5, x)
  lte_set(6, y)
  lte_set(7, le_get(s, ltr(i, 1), LP_WIDE))
  lte_set(10, 1)
  le_hold(1)
  lte_set(11, 0)
  ret 1
endfn
; where in its container what is held belongs now: how many of its neighbours have their middle before the pointer
fn lt_drop i:i64 x:i64 y:i64 -> i64
  up = ltr(i, 2)
  n = lte(9)
  p = 0
  for j 0 n
    if ltr(j, 2) == up
      if ltr(j, 0) == ltr(i, 0)
        if ltr(j, 5) * (j ^ i) != 0
          my = ltr(j, 4) + ltr(j, 6) / 2
          ; a line above is before; in the same line what is further left is
          if y > ltr(j, 4) + ltr(j, 6)
            p += 1
          else
            if y >= ltr(j, 4)
              if ltr(j, 5) * 2 > ltr(up, 5)
                if y > my
                  p += 1
                end
              else
                if x > ltr(j, 3) + ltr(j, 5) / 2
                  p += 1
                end
              end
            end
          end
        end
      end
    end
  end
  ret p
endfn
fn lt_move x:i64 y:i64 -> i64
  if lte(0) == 0
    ret 0
  end
  lte_set(3, lt_at(x, y) + 1)
  h = lte(4)
  if h == 0
    ret 0
  end
  if iabs(x - lte(5)) + iabs(y - lte(6)) > 5
    lte_set(11, 1)
  end
  i = lt_row()
  if i * lte(11) <= 0
    ret 1
  end
  if h == 2
    le_put(lte(1), lte(2), LP_WIDE, clamp(lte(7) + (x - lte(5)) / 16, 0 - 40, 40))
  else
    ; only once the others have made room for the last step: they travel, and would be passed twice
    m = lte(1)
    if m == LS_TITLE
      m = LS_WT + lte(16)
    end
    if lmo_busy(m) == 0
      lt_put_at(i, lt_drop(i, x, y))
    end
  end
  ret 1
endfn
; row i becomes number p among its neighbours
fn lt_put_at i:i64 p:i64
  if p != lt_drop(i, ltr(i, 3) + ltr(i, 5) / 2, ltr(i, 4) + ltr(i, 6) / 2)
    le_put(lte(1), lte(2), LP_PLACE, p + 1)
  end
endfn
fn lt_up x:i64 y:i64 -> i64
  if lte(10) == 0
    ret 0
  end
  if lte(4) * lte(11) == 1
    i = lt_row()
    if i >= 0
      lt_put_at(i, lt_drop(i, x, y))
    end
  end
  lte_set(4, 0)
  lte_set(10, 0)
  le_hold(0)
  ret 1
endfn
; what the buttons of the bar and the keys do to what is chosen
fn lt_do k:i64
  s = lte(1)
  c = lte(2)
  if k == 0
    le_undo()
  end
  if k == 1
    n = lte(9)
    for i 0 n
      if ltr(i, 7) < 0
        le_reset(ltr(i, 0))
      end
    end
  end
  if k == 1
    le_reset(LS_BARS)
    le_reset(LS_TITLE)
    for i 0 LE_N
      s = le_rec(i) >> 48
      if (s - LS_MENU) u< 700
        le_reset(s)
      end
    end
  end
  if k == 7
    lt_edit(0)
    ret
  end
  if k >= LT_B
    b = (k - LT_B) / 5
    k = (k - LT_B) % 5
    if k < 2
      le_put(LS_BARS, b + 1, LP_PLACE, k)
    else
      le_put(LS_BARS, b + 1, LP_HIDE, k - 2)
    end
    ret
  end
  if s == 0
    ret
  end
  if k == 2
    le_put(s, c, LP_WIDE, le_get(s, c, LP_WIDE) - 1)
  end
  if k == 3
    le_put(s, c, LP_WIDE, le_get(s, c, LP_WIDE) + 1)
  end
  if k >> 1 == 2
    ; less or more room: of a container itself, else of the one it is in
    i = lt_row()
    if i >= 0
      if (ltr(i, 7) >> 24) & 1 != 0
        c = ltr(ltr(i, 2), 1)
      end
      le_put(s, c, LP_ROOM, clamp(le_get(s, c, LP_ROOM) + (k & 1) * 2 - 1, 0 - 3, 4))
    end
  end
  if k == 6
    if s == LS_TITLE
      if c == WT_CLOSE
        ; a window can always be closed
        ret
      end
    end
    le_put(s, c, LP_HIDE, 1)
    lte_set(1, 0)
  end
endfn
; a step among its neighbours
fn lt_step d:i64
  i = lt_row()
  if i < 0
    ret
  end
  p = lt_drop(i, ltr(i, 3) + ltr(i, 5) / 2, ltr(i, 4) + ltr(i, 6) / 2)
  le_put(lte(1), lte(2), LP_PLACE, imax(0, p + d) + 1)
endfn
fn lt_key c:i64 mods:i64 -> i64
  if lte(0) == 0
    ret 0
  end
  if c == 27
    lt_edit(0)
    ret 1
  end
  if c == 122
    if mods & 4 != 0
      lt_do(0)
      ret 1
    end
  end
  if lte(1) == 0
    ret 0
  end
  if c == 200
    lt_step(0 - 1)
    ret 1
  end
  if c == 201
    lt_step(1)
    ret 1
  end
  if c == 43
    lt_do(3)
    ret 1
  end
  if c == 45
    lt_do(2)
    ret 1
  end
  if c == 208
    lt_do(6)
    ret 1
  end
  ret 0
endfn
fn lt_click id:i64 -> i64
  if id == UX_LTON
    lt_edit(1 - lt_on())
    ret 1
  end
  k = id - UX_LT
  if k u< LT_ALL
    lt_do(k)
    ret 1
  end
  ret 0
endfn
; the bar with what can be done, over the dock. It is laid out by Lattice too, and locked
fn lt_bar
  if lte(0) == 0
    ret
  end
  if gget(G_START) != 0
    ret
  end
  ; what is held finds its place also while the hand rests
  if lte(4) != 0
    used = lt_move(gget(G_MX), gget(G_MY))
  end
  was = cw()
  cw_set(0)
  W = gget(G_W)
  el_begin(0, 32)
  r = el_open(EK_COL, 1)
  el_pad(r, 4, 3, 3)
  el_flag(r, EF_LOCK)
  r1 = el_open(EK_ROW, 3)
  el_pad(r1, 0, 0, 2)
  k = AT_LT_HOW
  if brs(3) + brs(4) != 0
    k = AT_LT_BACK
  end
  t = lt_text(2, F_SMALL, k, th_ink())
  el(t, EC_GROW, 1)
  el(t, EC_RANK, 7)
  el(t, EC_MW, el_get(t, EC_IW))
  for i 0 LT_B
    bw = lt_wide(F_BTN, AT_LT_B0 + i) + 28
    b = el_box(10 + i, bw, bw, 36)
    el_flag(b, EF_HIT)
  end
  el_close()
  ; the two bars: beside each other, or below on a narrow screen
  g = el_open(EK_GRID, 4)
  el_pad(g, 0, 0, 3)
  el(g, EC_COLS, 2)
  sw = imax(lt_wide(F_BTN, AT_LT_S0), lt_wide(F_BTN, AT_LT_S1)) + 24
  pw = lt_wide(F_BTN, AT_LT_P0) + 24
  for i 0 2
    q = el_open(EK_ROW, 30 + i)
    el_pad(q, 0, 0, 2)
    n = lt_text(40 + i, F_BTN, AT_LT_N0 + i, th_ink())
    el(n, EC_MW, lt_wide(F_BTN, AT_LT_N0))
    b = el_box(50 + i, 2 * sw, 2 * sw, 36)
    b = el_box(60 + i, 3 * pw, 3 * pw, 36)
    el_close()
  end
  el_close()
  el_close()
  el_up_all()
  w = imin(W - 48, el_get(r, EC_LW))
  e = static LTQ
  h = imax(e.u64[1], 100)
  x = (W - w) / 2
  y = gget(G_H) - dock_full() - 12 - h
  lt_solve(LS_TOOL, x, y, w, h)
  e.u64[1] = el_likes_h()
  desk_panel(x, y, w, h, 248)
  ux_hit(UX_BLOCK, x, y, w, h)
  n = el_count()
  for i 0 n
    k = el_get(i, EC_KEY)
    if (k - 40) u< 2
      lt_say(i)
    end
    if (k - 50) u< 2
      segs(UX_LT + LT_B + (k - 50) * 5, el_get(i, EC_X), el_get(i, EC_Y), 2 << 32 | sw, AT_LT_S0 << 8 | brs(k - 49))
    end
    if (k - 60) u< 2
      segs(UX_LT + LT_B + 2 + (k - 60) * 5, el_get(i, EC_X), el_get(i, EC_Y), 3 << 32 | pw, AT_LT_P0 << 8 | brs(k - 57))
    end
  end
  lt_say(t)
  for i 0 LT_B
    b = t + 1 + i
    if i == 7
      hot_set(1)
    end
    btn(UX_LT + i, el_get(b, EC_X), el_get(b, EC_Y), el_get(b, EC_W), AT_LT_B0 + i)
    why = 0
    if i == 0
      if le_undos() == 0
        why = 512 + AT_LT_NONE
      end
    end
    if i >= 2
      if i <= 6
        if lte(1) == 0
          why = 512 + AT_LT_PICK
        end
      end
    end
    if why != 0
      ux_off(el_get(b, EC_X), el_get(b, EC_Y), el_get(b, EC_W), 36, why)
    end
  end
  cw_set(was)
endfn

; ---------------------------------------------------------------- the title bar of a window
; The app's icon, its name, and the buttons. In a window with tabs their row takes the place of icon and name. What is pressed asks here where
; things are (wm_hit in shell/wm.p), so a button dragged to the left is pressed on the left
const WT_ICON 1
const WT_NAME 2
const WT_PIN 3
const WT_MIN 4
const WT_MAX 5
const WT_CLOSE 6
const WT_ROW 7           ; the room between, or the tabs
static WTB 1024          ; for each window 8 cells: how far from its left side a thing stands << 16 | how wide + 1, 0 when it is not there
fn wt_at id:i64 k:i64 -> i64
  t = static WTB
  ret t.u64[(id & 15) * 8 + k]
endfn
fn wt_set id:i64 k:i64 x:i64 w:i64
  t = static WTB
  t.u64[(id & 15) * 8 + k] = imax(x, 0) << 16 | (w + 1)
endfn
fn wt_clear id:i64
  t = static WTB
  for k 0 8
    t.u64[(id & 15) * 8 + k] = 0
  end
endfn
; the middle of thing k, from the window's left side
fn wt_mid id:i64 k:i64 -> i64
  a = wt_at(id, k)
  if a == 0
    ret wget(id, W_W) / 2
  end
  ret (a >> 16) + ((a & 0xffff) - 1) / 2
endfn
; the room before and behind the tabs
fn wt_left id:i64 -> i64
  a = wt_at(id, WT_ROW)
  if a == 0
    ret TS_LEFT
  end
  ret a >> 16
endfn
fn wt_right id:i64 -> i64
  a = wt_at(id, 0)
  if a == 0
    ret 138
  end
  ret a >> 16
endfn
; what a press dx from the left side of a title bar is on. A window not drawn yet has its buttons where they ship
fn wt_reg id:i64 dx:i64 w:i64 -> i64
  if wget(id, W_MODE) == M_MAX
    if win_strip(id) != 0
      ret H_TITLE
    end
  end
  if wt_at(id, 0) == 0
    k = (w - dx) / 46
    if k == 0
      ret H_CLOSE
    end
    if k == 1
      ret H_MAX
    end
    if k == 2
      ret H_MIN
    end
    ret H_TITLE
  end
  ; made wider or narrower since it was drawn: what stands right of the room between has moved by as much
  mid = wt_at(id, WT_ROW) >> 16
  by = w - (wt_at(id, 0) & 0xffff) + 1
  for k WT_PIN WT_ROW
    a = wt_at(id, k)
    if a != 0
      if a >> 16 > mid
        a += by << 16
      end
      if (dx - (a >> 16)) u< (a & 0xffff) - 1
        if k == WT_PIN
          ret H_PIN
        end
        ret H_CLOSE + WT_CLOSE - k
      end
    end
  end
  ret H_TITLE
endfn
fn wt_lay id:i64 x:i64 y:i64 w:i64
  a = wget(id, W_APP)
  tabs = ts_has(id)
  el_begin(0, 32)
  r = el_open(EK_ROW, 20)
  el_pad(r, 0, 0, 0)
  lead = 16
  if tabs != 0
    lead = TS_LEFT
  end
  first = el_box(21, lead, lead, 40)
  el_flag(first, EF_LOCK)
  ; what a window has not is there without any width: a number in the row means the same place in every window
  n = utw(F_BTN, app_tk(a)) + 8
  m = 30
  if tabs != 0
    n = 0
    m = 0
  end
  i = el_box(WT_ICON, m, m, 40)
  el(i, EC_RANK, 6)
  i = el_box(WT_NAME, n, n, 40)
  el(i, EC_RANK, 7)
  i = el_box(WT_ROW, 8, 8, 40)
  el(i, EC_GROW, 1)
  el_flag(i, EF_LOCK)
  m = imin(pn_is(a), 1) * 46
  i = el_box(WT_PIN, m, m, 40)
  for k WT_MIN WT_ROW
    m = wb_room()
    if k == WT_MIN
      if tab_on() != 0
        m = 0
      end
    end
    i = el_box(k, m, m, 40)
  end
  el_close()
  lt_quick()
  lt_solve(LS_WT + id << 32 | LS_TITLE, x, y + 2, w, 40)
  e = x + w
  n = el_count()
  for i 0 n
    k = el_get(i, EC_KEY)
    if (k - 1) u< WT_ROW * el_ge(el_get(i, EC_W), 1)
      if el_get(i, EC_OFF) | (el_get(i, EC_FLAGS) & EF_GONE) == 0
        wt_set(id, k, el_get(i, EC_X) - x, el_get(i, EC_W))
        if k == WT_ROW
          wt_set(id, 0, e - el_get(i, EC_X) - el_get(i, EC_W), w)
        end
      end
    end
  end
  lt_over(LS_TITLE, id)
endfn
; what stands in it, and where it is pressed
fn wt_draw id:i64 x:i64 y:i64 col:i64
  if wt_at(id, 0) == 0
    ret
  end
  a = wget(id, W_APP)
  p = wt_at(id, WT_ICON)
  if p != 0
    icon(app_glyph(a), x + (p >> 16), y + 10, 24, app_purpose(a))
  end
  p = wt_at(id, WT_NAME)
  if p != 0
    r = t_btn(x + (p >> 16), y + 11, app_tk(a), col)
  end
  fr = 0
  if win_lead() == id
    fr = 1
  end
  ; from Close on: the order Ctrl+Tab goes round in
  for j 0 4
    k = WT_CLOSE - j
    if wt_at(id, k) != 0
      cx = x + wt_mid(id, k)
      if k == WT_PIN
        pn_pin(id, cx, y)
      end
      if k == WT_MIN
        draw_min(cx, y + 22)
      end
      if k == WT_MAX
        draw_max(cx, y + 22)
      end
      if k == WT_CLOSE
        draw_close(cx, y + 22, fr)
      end
      ux_hit(id << 12 | UX_WINBTN + wt_ux(k), cx - wb_room() / 2 + 2, y + 2, wb_room() - 4 + 2 * el_ge(5, k), 40)
    end
  end
endfn
; close, maximise, minimise, pin: 0 to 3
fn wt_ux k:i64 -> i64
  ret WT_CLOSE - k
endfn
; a docked panel has its own header, with the four at its right
fn wt_dock id:i64 x:i64 y:i64 w:i64
  m = 3 + imin(pn_is(wget(id, W_APP)), 1)
  for j 0 m
    k = WT_CLOSE - j
    wt_set(id, k, w - 46 * (j + 1), 46)
    ux_hit(id << 12 | UX_WINBTN + j, x + w - 44 - 46 * j, y + 2, 42 + 2 * el_ge(j, 1), 40)
  end
  wt_set(id, 0, 138, w)
endfn
