; tip.p: what a thing does, shown when the pointer has rested on it for two seconds, everywhere in NeOS. Compact P-Type (lowered by `p op`).
; Nobody draws a tip of their own. Every control is in the table of ux.p already; what each does stands in tips/*.txt (the shell and
; the desktop's own apps) and pkg/<name>/tips.txt (the apps in folders), which tools/gentips.py packs into build/tipgen.p. Three calls
; of the SDK add what a table cannot know: tip_page (which of its screens an app shows: the same number may mean another thing there),
; tip and tips (this control's words, from the app), and tip_area (something to read that is no control: a curve, a number).
;   * It waits TIP_WAIT from the moment the pointer stands still, and shows as long as the pointer stays on the thing.
;   * A press, a key or the wheel puts it away until the pointer has been somewhere else: it never comes up under someone's work.
;   * On something large (a page of text, a picture) it also goes by itself after TIP_READ.
;   * The keyboard's focus ring counts as a pointer.
;   * A control that cannot be used says what it is for, and then why not.
;   * tests/test_tips.py walks the system and fails for every control without words.
const TIP_WAIT 2000
const TIP_READ 6000
const TIP_FADE 120
const TIP_W 300
; things to read start at this number, above every control of a window (apps/sdk.p: tip_area)
const TIP_AREA 3584
; parts of the table that belong to no app: the shell's controls are app 0
const TD_MENU 300     ; an entry of a menu, by its words (AT_)
const TD_MENUT 301    ; the same for the shell's words (T_)
const TD_ABOUT 302    ; what an app is for, by its number: the dock, All apps, the title bar
; the shell's own places
const TA_TITLE 3999
const TA_EDGE 3998
; 0 what the pointer is on (key + 1), 1 since when it stands still, 2 3 where, 4 waiting 0, showing 1, put away 2, 5 letters in TIPB,
; 6 since when it shows, 7 to 10 the thing's place, 11 letters of what its app says (this picture), 12 the keyboard leads, 13 it is large,
; 14 the words have been looked up, 15 lines, 16 the widest, 17 the name's letters (0: no name), 18 what was looked up,
; 19 where something was pressed, until the pointer moves
static TIPS 160
static TIPB 512
; what an app says itself about the thing under the pointer
static TIPD 512
; which screen each window shows
static TIPG 128
; where the lines begin, and from word 16 on where they end
static TIPL 256
; things to read: how many, then key x y w h and how many controls were there before it
static TIPA 6152
const TIPA_MAX 128

fn tp k:i64 -> i64
  s = static TIPS
  ret s.u64[k]
endfn
fn tp_set k:i64 v:i64
  s = static TIPS
  s.u64[k] = v
endfn

; a new picture: nothing has been said for it yet
fn tip_clear
  tp_set(11, 0)
  a = static TIPA
  a.u64[0] = 0
  g = static TIPG
  for i 0 16
    g.u64[i] = 0
  end
endfn

; ---------------------------------------------------------------- what the SDK calls (cw() is the window that draws)
fn tip_page p:i64
  g = static TIPG
  g.u64[cw() & 15] = p
endfn

fn tips id:i64 s:buf
  if tp(0) != ((cw() << 12) | id) + 1
    ret
  end
  ; an app's own words about a thing may hold a name
  if pm_now() != 0
    ret
  end
  d = static TIPD
  n = imin(len(s), 500)
  for i 0 n
    d[i] = s[i]
  end
  tp_set(11, n)
endfn

fn tip id:i64 k:i64
  if tp(0) != ((cw() << 12) | id) + 1
    ret
  end
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  was = pm_raw(1)
  tips(id, s)
  was = pm_raw(was)
endfn

fn tip_area n:i64 x:i64 y:i64 w:i64 h:i64
  a = static TIPA
  c = a.u64[0]
  if c >= TIPA_MAX
    ret
  end
  o = c * 6 + 1
  a.u64[o] = (cw() << 12) | (TIP_AREA + n)
  a.u64[o + 1] = x
  a.u64[o + 2] = y
  a.u64[o + 3] = w
  a.u64[o + 4] = h
  a.u64[o + 5] = ux_mark()
  a.u64[0] = c + 1
endfn

; ---------------------------------------------------------------- the table (tools/gentips.py)
; The words are one run of bytes, packed by pairs, read through once when a tip comes up. In it: 1 app app screen, then the entries of that
; screen: 2 id id (one number), 3 from from to to (a row of them), as many as share the words, then the words. Numbers are two letters of
; six bits each, from 33 on. A name and what it does are parted by a line end.
; The words for number id of screen pg of app a into TIPB: how many letters, 0 for none. What a screen says comes before what holds for all
fn tip_find a:i64 pg:i64 id:i64 -> i64
  tip_open()
  o = static TIPB
  r = 0
  ; st: what the next letters are: 0 words, 1 the head of a screen, 2 one number, 3 a row; have: letters of it so far
  st = 0
  have = 0
  v1 = 0
  v2 = 0
  here = 0
  hit = 0
  words = 0
  n = 0
  loop
    c = tip_next()
    if st == 0
      if c < 4
        if words != 0
          ; the end of an entry's words
          if hit != 0
            r = n
            if here == 2
              ret r
            end
          end
          hit = 0
          words = 0
          n = 0
        end
        if c == 0
          break
        end
        st = c
        have = 0
        v1 = 0
        v2 = 0
      else
        words = 1
        if hit != 0
          if n < 500
            o[n] = c
            n += 1
          end
        end
      end
    else
      c -= 33
      if have < 2
        v1 = v1 << 6 | c
      else
        v2 = v2 << 6 | c
      end
      have += 1
      if st == 1
        if have == 3
          st = 0
          here = 0
          if v1 == a
            if v2 == 0
              here = 1
            else
              if v2 == pg
                here = 2
              end
            end
          end
        end
      else
        if have == st * 2 - 2
          if st == 2
            v2 = v1
          end
          st = 0
          if here != 0
            if id >= v1
              if id <= v2
                hit = 1
              end
            end
          end
        end
      end
    end
  end
  ret r
endfn

; ---------------------------------------------------------------- what the pointer is on
; the thing to read under a point, as its place in TIPA + 1. A window drawn later, or a control in it, hides it
fn tip_area_at x:i64 y:i64 -> i64
  a = static TIPA
  t = static UXT
  n = a.u64[0]
  while n > 0
    n -= 1
    o = n * 6 + 1
    dx = x - a.u64[o + 1]
    dy = y - a.u64[o + 2]
    in = 0
    if dx >= 0
      if dy >= 0
        if dx < a.u64[o + 3]
          if dy < a.u64[o + 4]
            in = 1
          end
        end
      end
    end
    if in != 0
      m = t.u64[0]
      f0 = a.u64[o + 5]
      for i f0 m
        q = i * 5 + 1
        dx = x - t.u64[q + 1]
        dy = y - t.u64[q + 2]
        if dx >= 0
          if dy >= 0
            if dx < t.u64[q + 3]
              if dy < t.u64[q + 4]
                ret 0
              end
            end
          end
        end
      end
      ret n + 1
    end
  end
  ret 0
endfn

fn tip_place x:i64 y:i64 w:i64 h:i64
  tp_set(7, x)
  tp_set(8, y)
  tp_set(9, w)
  tp_set(10, h)
endfn

; the key of the thing at x, y, + 1, or 0; its place goes to TIPS
fn tip_at x:i64 y:i64 -> i64
  k = ux_key(x, y)
  if k != 0
    r = ux_row(k)
    if r != 0
      tip_place(ux_field(r, 1), ux_field(r, 2), ux_field(r, 3), ux_field(r, 4))
      ret k + 1
    end
  end
  i = tip_area_at(x, y)
  if i != 0
    a = static TIPA
    o = (i - 1) * 6 + 1
    tip_place(a.u64[o + 1], a.u64[o + 2], a.u64[o + 3], a.u64[o + 4])
    ret a.u64[o] + 1
  end
  ; the edges of a window reach a little outside it
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if gget(G_START) + gget(G_MENU) + ov(0) != 0
    ret 0
  end
  h = wm_hit(x, y)
  if h & 255 >= H_EDGE
    tip_place(x - 8, y - 8, 16, 16)
    ret (((h >> 8) << 12) | TA_EDGE) + 1
  end
  ret 0
endfn

; the control that lies under a dimmed place, or 0
fn tip_under k:i64 -> i64
  t = static UXT
  n = t.u64[0]
  cx = tp(7) + tp(9) / 2
  cy = tp(8) + tp(10) / 2
  r = 0
  for i 0 n
    o = i * 5 + 1
    q = t.u64[o]
    if q >> 12 == k >> 12
      if ux_live(q) != 0
        dx = cx - t.u64[o + 1]
        dy = cy - t.u64[o + 2]
        if dx >= 0
          if dy >= 0
            if dx < t.u64[o + 3]
              if dy < t.u64[o + 4]
                r = q
              end
            end
          end
        end
      end
    end
  end
  ret r
endfn

; ---------------------------------------------------------------- its words
; put a name before what TIPB holds (n letters)
fn tip_name k:i64 n:i64 -> i64
  b = static TIPB
  t = static TXT
  m = text(k)
  i = n
  while i > 0
    i -= 1
    b[i + m + 1] = b[i]
  end
  for i 0 m
    b[i] = t[i]
  end
  b[m] = 10
  ret n + m + 1
endfn

fn tip_app a:i64 -> i64
  ret tip_name(app_tk(a), tip_find(TD_ABOUT, 0, a))
endfn

; what the control or thing k says, into TIPB: how many letters
fn tip_text k:i64 -> i64
  id = k & 4095
  win = k >> 12
  if win != 0
    a = wget(win, W_APP)
    if id == TA_TITLE
      ret tip_app(a)
    end
    if id == TA_EDGE
      ret tip_find(0, 0, id)
    end
    if id >= UX_WINBTN
      if id < TIP_AREA
        if id == UX_WINBTN + 1
          if tab_on() != 0
            id = UX_TBHALF
          end
        end
        ret tip_find(0, 0, id)
      end
    end
    ; a program that has stopped, or a window with nothing of its own yet
    if ua_get(win, UA_ST) == US_DEAD
      ret tip_find(0, 0, 4000 + id)
    end
    g = static TIPG
    ret tip_find(a, g.u64[win & 15], id)
  end
  if gget(G_STAGE) == ST_DESK
    if id == UX_WMAX
      if tab_on() != 0
        id = UX_TBHALF
      end
    end
    a = dock_of(id)
    if a > 0
      ret tip_app(a)
    end
    a = id - UX_PIN
    if a > 0
      if a < APP_MAX
        ret tip_app(a)
      end
    end
    i = id - UX_MI
    if i >= 0
      if i < CTX_MAX
        if ov(0) == OV_MENU
          w = cm(i, 0)
          if w & CT_T == 0
            ret tip_find(TD_MENU, 0, w & 0x7ffff)
          end
          if w & 0x7ffff > T_APP0
            if w & 0x7ffff < T_APP0 + APP_FIRST_PKG
              ret tip_find(TD_ABOUT, 0, (w & 0x7ffff) - T_APP0)
            end
          end
          ret tip_find(TD_MENUT, 0, w & 0x7ffff)
        end
      end
    end
  end
  g = static TIPG
  pg = g.u64[0]
  if pg == 0
    pg = gget(G_STAGE) + 1
  end
  ret tip_find(0, pg, id)
endfn

; for tests/test_tips.py: does control k say what it does? What only covers others (the ground of a panel) counts as said
fn tip_said k:i64 -> i64
  id = k & 4095
  if id == 0
    ret 1
  end
  if id == UX_BLOCK
    ret 1
  end
  if ux_live(k) == 0
    ret 1
  end
  if tip_text(k) != 0
    ret 1
  end
  ret 0
endfn

; the words of the thing under the pointer, laid out in lines
fn tip_make k:i64
  b = static TIPB
  n = 0
  id = k & 4095
  if tp(11) != 0
    d = static TIPD
    n = tp(11)
    for i 0 n
      b[i] = d[i]
    end
  else
    dim = 0
    if ux_live(k) == 0
      dim = ux_why(id - UX_OFF)
      k = tip_under(k)
    end
    if k != 0
      n = tip_text(k)
    end
    if dim > 0
      ; then why it cannot be used, on a line of its own
      if n > 0
        b[n] = 10
        n += 1
      end
      t = static TXT
      m = 0
      if dim < 512
        m = text(dim)
      else
        t = static ATB
        m = atext(dim - 512)
      end
      for i 0 m
        b[n + i] = t[i]
      end
      n += m
    end
  end
  tp_set(5, n)
  tip_lines(n)
endfn

; where the lines begin: at a line end, or at the last space that fits
fn tip_lines n:i64
  b = static TIPB
  l = static TIPL
  c = 0
  at = 0
  most = 0
  while at < n
    if c >= 14
      break
    end
    l.u64[c] = at
    c += 1
    e = at
    good = at
    loop
      if e >= n
        good = e
        break
      end
      ch = b[e]
      if ch == 10
        good = e
        break
      end
      if ch == 32
        good = e
      end
      e += 1
      m = e - at
      s = slice b at m
      if tbuf_w(F_SMALL, s) > TIP_W
        if good == at
          good = e - 1
        end
        break
      end
    end
    m = good - at
    s = slice b at m
    m = tbuf_w(F_SMALL, s)
    if c == 1
      ; a name is written a little stronger
      if good < n
        if b[good] == 10
          m = tbuf_w(F_BTN, s)
        end
      end
    end
    most = imax(most, m)
    l.u64[15 + c] = good
    at = good
    if at < n
      if b[at] == 10
        at += 1
      else
        if b[at] == 32
          at += 1
        end
      end
    end
  end
  tp_set(15, c)
  tp_set(16, most)
endfn

; ---------------------------------------------------------------- when
; put it away until the pointer has been somewhere else
; where it was pressed is kept (19): what comes under a pointer that has not moved since stays quiet too, like the desktop after signing in
fn tip_away
  tp_set(4, 2)
  tp_set(19, 1 << 40 | (gget(G_MX) & 0xffff) << 16 | (gget(G_MY) & 0xffff))
endfn
; the pointer moved: where the keyboard was no longer counts
fn tip_moved x:i64 y:i64
  if x != gget(G_MX)
    tp_set(12, 0)
  end
  if y != gget(G_MY)
    tp_set(12, 0)
  end
endfn
fn tip_keyed
  tp_set(12, 1)
  tip_away()
endfn
; 1 while it shows: the short names at once under the pointer (ux.p, desk.p) leave the place to it
fn tip_on -> i64
  if tp(4) == 1
    if tp(5) != 0
      ret 1
    end
  end
  ret 0
endfn

; the installer (install/screen.p) draws only when something changed: the time now, and whether a tip wants to be drawn
fn tip_due now:i64 -> i64
  c = static MOCLK
  c.u64[1] = now
  if tp(0) == 0
    ret 0
  end
  if tp(4) == 0
    if now - tp(1) >= TIP_WAIT
      ret 1
    end
  end
  if tp(4) == 1
    if now - tp(6) < TIP_FADE * 2
      ret 1
    end
  end
  ret 0
endfn
; the screen of the installer that is shown: its words are under `== 10` and on in tips/install.txt
fn tip_screen p:i64
  g = static TIPG
  g.u64[0] = p
endfn

; after everything else is drawn
fn tip_draw
  now = mo_real()
  x = gget(G_MX)
  y = gget(G_MY)
  ; while a button is down nothing is at rest, and what is pressed stays quiet afterwards (tip_away)
  if gget(G_DRAG) + gget(G_BTN) != 0
    tip_away()
    ret
  end
  k = 0
  kb = 0
  f = gget(G_KF)
  if tp(12) != 0
    r = 0
    if f != 0
      r = ux_row(f)
    end
    if r != 0
      tip_place(ux_field(r, 1), ux_field(r, 2), ux_field(r, 3), ux_field(r, 4))
      k = f + 1
      kb = 1
      x = tp(7)
      y = tp(8)
    end
  end
  if k == 0
    k = tip_at(x, y)
  end
  p = tp(19)
  if p != 0
    if iabs(gget(G_MX) - (p >> 16 & 0xffff)) + iabs(gget(G_MY) - (p & 0xffff)) > 3
      p = 0
      tp_set(19, 0)
    end
  end
  if k != tp(0)
    ; another thing: it all begins again
    tp_set(0, k)
    tp_set(4, imin(p, 2))
    if kb != 0
      ; the keyboard went there: that is somewhere else
      tp_set(4, 0)
    end
    tp_set(5, 0)
    tp_set(1, now)
    tp_set(2, x)
    tp_set(3, y)
  end
  if k == 0
    ret
  end
  st = tp(4)
  if st == 2
    ret
  end
  big = 0
  if tp(10) > 80
    if tp(9) > 160
      big = 1
    end
  end
  dx = x - tp(2)
  dy = y - tp(3)
  far = dx * dx + dy * dy
  if st == 0
    if far > 9
      tp_set(1, now)
      tp_set(2, x)
      tp_set(3, y)
      ret
    end
    if now - tp(1) < TIP_WAIT
      ret
    end
    tp_set(4, 1)
    tp_set(6, now)
    tip_make(k - 1)
  else
    if big != 0
      if far > 400
        tip_away()
        ret
      end
      if now - tp(6) > TIP_READ
        tip_away()
        ret
      end
    end
    if tp(11) != 0
      ; its app may say another thing now (a clock, a count)
      tip_make(k - 1)
    end
  end
  if tp(5) == 0
    ret
  end
  sty_on(0, 0, OF_MENU)
  tip_show(now, big)
  sty_off()
endfn

fn tip_show now:i64 big:i64
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  b = static TIPB
  l = static TIPL
  c = tp(15)
  named = 0
  if c > 1
    if b[l.u64[16]] == 10
      named = 1
    end
  end
  w = tp(16) + 28
  h = c * 21 + 17 + named * 3
  x = 0
  y = 0
  cx = tp(7) + tp(9) / 2
  if tp(9) > 480
    cx = tp(2)
  end
  if big != 0
    ; beside the pointer
    x = tp(2) + 14
    y = tp(3) + 24
    if y + h > H - 6
      y = tp(3) - h - 10
    end
  else
    ; it hangs on what it is about: under it in the upper half of the screen, else over it, or where there is room (shell/lattice.p)
    side = 0
    if tp(8) + tp(10) / 2 > H / 2
      side = 1
    end
    el_bounds(6, 6, W - 12, H - 12)
    el_anchor(cx, tp(8), 0, tp(10))
    el_float(w, h, side, 0, 0)
    x = el_at(0)
    y = el_at(1)
    if ov(0) == OV_PEEK
      ; over the small pictures of an app's windows
      r = ux_row(UX_BLOCK)
      if r != 0
        y = ux_field(r, 2) - h - 8
      end
    end
  end
  x = clamp(x, 6, W - w - 6)
  y = clamp(y, 6, H - h - 6)
  al = 256
  if ss_get(S_REDUCE) == 0
    al = clamp((now - tp(6)) * 256 / TIP_FADE, 0, 256)
  end
  if al < 256
    snap_rect(x - 24, y - 24, w + 48, h + 56)
  end
  ; the glass the menus are made of
  desk_panel(x, y, w, h, 250)
  ink = th_ink()
  mut = th_muted()
  ty = y + 9 + named * 3
  for i 0 c
    at = l.u64[i]
    m = l.u64[16 + i] - at
    s = slice b at m
    if named == 0
      r = tbuf(F_SMALL, x + 14, ty + i * 21 + F_SMALL_ASC, s, ink)
    else
      if i == 0
        r = tbuf(F_BTN, x + 14, y + 9 + F_BTN_ASC, s, ink)
      else
        r = tbuf(F_SMALL, x + 14, ty + i * 21 + F_SMALL_ASC, s, mut)
      end
    end
  end
  if al < 256
    blend_rect(x - 24, y - 24, w + 48, h + 56, al)
  end
endfn
