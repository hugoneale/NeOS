; tablet.p: the Tablet, a second face of the desktop for a screen one touches (docs/MODES.md). Compact P-Type, built with the apps, next
; to shell/mode.p.
;
; It is no shell of its own and loads nothing: the same apps stay open in the same windows. What changes is who places them. Here one
; app fills the screen, or two stand side by side with a handle between them, and the Tablet keeps them there; the others wait behind.
; Under them a dock with large tiles and their names, and behind them a home page with every app. The keyboard on the screen types
; where the real one would. Going back to the desktop puts every window where it was.
;
; TBL: 0 the window at the left, or the only one, 1 the one at the right, 2 how much of the width the left one has (of 256), 3 a side is
;      empty and its app is being chosen: 1 the right one, 2 the left one, 4 the page of the home page, 5 the one of the two that was
;      used last, 6 the handle is held, 7 the keyboard is up, 2 when it came with the search and goes with it, 8 its page, 9 Shift: 1 for
;      one letter, 2 until it is pressed again, 10 the home page is in front, 11 which group of apps it shows, 12 1 once the apps are
;      sorted, 13 the key of the keyboard that is held, + 1, 14 since which tick, 15 how many times it has typed
static TBL 128
; what a window had on the desktop: TBK_N words each
static TBK 2048
const TBK_N 16
const TK_X 0
const TK_Y 1
const TK_W 2
const TK_H 3
const TK_MODE 4
const TK_ZONE 5
const TK_SCR 6
const TK_GRP 7
const TK_RX 8             ; and 9 to 11: the place it goes back to from full size
const TK_ON 12            ; 1 once the rest is written
const TK_AWAY 13          ; 1 while the Tablet hides it, 2 when it came from another of the desktop's screens
; the mode's number, after the three that are shells
const MDS_TAB 4
const TBG 20              ; between two apps
const UX_TBHOME 900
const UX_TBKEYS 901
const UX_TBFIND 902
const UX_TBBACK 903
const UX_TBGRIP 904
const UX_TBHALF 905       ; no control: what the middle button of a window says here (shell/tip.p)
const UX_TBGRP 906        ; to 911
const UX_TBPG 912         ; to 927
const UX_TBK 930          ; to 989: the keys

fn tb k:i64 -> i64
  t = static TBL
  ret t.u64[k]
endfn
fn tb_set k:i64 v:i64
  t = static TBL
  t.u64[k] = v
endfn
fn tbk w:i64 k:i64 -> i64
  t = static TBK
  ret t.u64[w * TBK_N + k]
endfn
fn tbk_set w:i64 k:i64 v:i64
  t = static TBK
  t.u64[w * TBK_N + k] = v
endfn

; 1 while the Tablet is the desktop's face
fn tab_on -> i64
  s = static MDSW
  if s.u64[26] == 0
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  ret 1
endfn

; ---------------------------------------------------------------- measures
; the tiles of the dock, smaller on a low screen
fn tab_tile -> i64
  if gget(G_H) < 860
    ret 44
  end
  ret 56
endfn
fn tab_dockh -> i64
  ret tab_tile() + 40
endfn
fn tab_keyh -> i64
  if gget(G_H) < 860
    ret 42
  end
  ret 54
endfn
fn tab_kbh -> i64
  ret 4 * (tab_keyh() + 8) + 16
endfn
; what the dock, or the keyboard in its place, takes of the screen (taskband in shell/wm.p)
fn tab_band -> i64
  if tb(7) != 0
    ret tab_kbh() + 20
  end
  ret tab_dockh() + 20
endfn
; the two places: 0 the left one, 1 the right one, 2 the whole width
fn tab_lw -> i64
  ret (gget(G_W) - 2 * BARX - TBG) * tb(2) / 256
endfn
fn tab_x p:i64 -> i64
  if p == 1
    ret BARX + tab_lw() + TBG
  end
  ret BARX
endfn
fn tab_w p:i64 -> i64
  if p == 0
    ret tab_lw()
  end
  if p == 1
    ret gget(G_W) - 2 * BARX - TBG - tab_lw()
  end
  ret gget(G_W) - 2 * BARX
endfn

; ---------------------------------------------------------------- which windows are the Tablet's
; a window of an app, not a panel at a side, not the shell of a mode and not a game held in Games
fn tab_mine w:i64 -> i64
  if w <= 0
    ret 0
  end
  if wget(w, W_USED) == 0
    ret 0
  end
  if wm_dying(w) + wm_docked(w) + mds_of(wget(w, W_APP)) + mgh_held(w) != 0
    ret 0
  end
  ret 1
endfn

; write down where it stands on the desktop
fn tab_keep w:i64
  z = static WZN
  tbk_set(w, TK_X, wget(w, W_X))
  tbk_set(w, TK_Y, wget(w, W_Y))
  tbk_set(w, TK_W, wget(w, W_W))
  tbk_set(w, TK_H, wget(w, W_H))
  tbk_set(w, TK_MODE, wget(w, W_MODE))
  tbk_set(w, TK_ZONE, z.u64[w])
  tbk_set(w, TK_SCR, wm_screen_of(w))
  tbk_set(w, TK_GRP, grp_of(w))
  for i 0 4
    tbk_set(w, TK_RX + i, wget(w, W_RX + i))
  end
  if wget(w, W_MODE) == M_NORMAL
    ; whatever takes it out of its place finds a size to go back to
    wm_keep_rect(w)
  end
  tbk_set(w, TK_ON, 1)
  tbk_set(w, TK_AWAY, 0)
  if wget(w, W_MIN) == 2
    tbk_set(w, TK_AWAY, 2)
    wset(w, W_MIN, 1)
  end
  wm_screen_put(w, wm_screen_now())
  grp_set(w, 0)
endfn

; and put it back there
fn tab_back w:i64
  z = static WZN
  if tbk(w, TK_ON) == 0
    ret
  end
  tbk_set(w, TK_ON, 0)
  wset(w, W_X, tbk(w, TK_X))
  wset(w, W_Y, tbk(w, TK_Y))
  wm_configure(w, tbk(w, TK_W), tbk(w, TK_H))
  wset(w, W_MODE, tbk(w, TK_MODE))
  z.u64[w] = tbk(w, TK_ZONE)
  grp_set(w, tbk(w, TK_GRP))
  for i 0 4
    wset(w, W_RX + i, tbk(w, TK_RX + i))
  end
  a = tbk(w, TK_AWAY)
  tbk_set(w, TK_AWAY, 0)
  if a == 1
    wset(w, W_MIN, 0)
    anim_win_show(mo_clock(), w)
  end
  if a == 2
    if wget(w, W_MIN) == 1
      wm_screen_put(w, tbk(w, TK_SCR))
      wset(w, W_MIN, 2)
    end
  end
endfn

fn tab_show w:i64 on:i64
  if on != 0
    if wget(w, W_MIN) != 0
      wset(w, W_MIN, 0)
      anim_win_show(mo_clock(), w)
    end
    tbk_set(w, TK_AWAY, 0)
    ret
  end
  if wget(w, W_MIN) == 0
    wset(w, W_MIN, 1)
    if tbk(w, TK_AWAY) == 0
      tbk_set(w, TK_AWAY, 1)
    end
    anim_win_hide(mo_clock(), w)
  end
endfn

; ---------------------------------------------------------------- coming and going (mds_go in shell/mode.p)
fn tab_enter
  for i 2 16
    tb_set(i, 0)
  end
  tb_set(0, 0)
  tb_set(1, 0)
  tb_set(2, 168)
  gset(G_DRAG, 0)
  f = gget(G_FOCUS)
  if tab_mine(f) == 0
    f = 0
    bz = 0
    for i 1 WMAXW
      if tab_mine(i) != 0
        if wget(i, W_MIN) == 0
          if wget(i, W_Z) > bz
            bz = wget(i, W_Z)
            f = i
          end
        end
      end
    end
  end
  if f != 0
    if wget(f, W_MIN) != 0
      f = 0
    end
  end
  ; two that stood side by side stay so
  g = 0
  if f != 0
    m = wget(f, W_MODE)
    want = 0
    if m == M_LEFT
      want = M_RIGHT
    end
    if m == M_RIGHT
      want = M_LEFT
    end
    if want != 0
      for i 1 WMAXW
        if tab_mine(i) != 0
          if wget(i, W_MIN) == 0
            if wget(i, W_MODE) == want
              g = i
            end
          end
        end
      end
    end
    if g != 0
      tb_set(2, 128)
      if m == M_RIGHT
        t = f
        f = g
        g = t
      end
    end
  end
  for i 1 WMAXW
    tbk_set(i, TK_ON, 0)
    if tab_mine(i) != 0
      tab_keep(i)
    end
  end
  tb_set(0, f)
  tb_set(1, g)
  tb_set(5, gget(G_FOCUS))
  ; no window has the number 0: there the size of the screen is kept
  tbk_set(0, 0, gget(G_W) << 16 | gget(G_H))
  if f == 0
    tb_set(10, 1)
  end
endfn

fn tab_leave
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      tab_back(i)
    end
    tbk_set(i, TK_ON, 0)
  end
  for i 0 16
    tb_set(i, 0)
  end
  ; the screen has another size by now: they are brought inside it
  if tbk(0, 0) != (gget(G_W) << 16 | gget(G_H))
    wm_clients()
    wm_fit()
  end
endfn

; a window has just been opened with the place the desktop would give it: that is where it goes later (wm_open in shell/wm.p)
fn tab_new w:i64
  if tab_on() == 0
    ret
  end
  if tab_mine(w) == 0
    ret
  end
  tab_keep(w)
  p = 2
  if tb(1) != 0
    p = 1
    if tb(5) == tb(0)
      p = 0
    end
  end
  if tb(3) != 0
    p = 2 - tb(3)
  end
  if tb(10) != 0
    p = 2
  end
  tab_place(w, p)
  wm_ack(w)
  wm_commit(w)
endfn

; put it at place p, and nothing when it is there
fn tab_place w:i64 p:i64
  x = tab_x(p)
  ww = tab_w(p)
  y = toph()
  h = gget(G_H) - toph() - tab_band()
  m = M_ZONE
  if p == 2
    m = M_MAX
    ; its title and its buttons are in the top bar
    un = win_strip(w)
    y -= un
    h += un
  end
  if wget(w, W_MODE) != m
    wset(w, W_MODE, m)
  end
  if wget(w, W_X) != x
    wset(w, W_X, x)
  end
  if wget(w, W_Y) != y
    wset(w, W_Y, y)
  end
  same = 0
  if wget(w, W_W) == ww
    if wget(w, W_H) == h
      if wget(w, W_PEND) == 0
        same = 1
      end
    end
  end
  if wget(w, W_PEND) == (ww << 16 | h)
    same = 1
  end
  if same == 0
    wm_configure(w, ww, h)
  end
endfn

fn tab_home on:i64
  if on != 0
    if tb(10) == 0
      tb_set(4, 0)
      tb_set(12, 0)
    end
  end
  if on == 0
    if tb(0) == 0
      ret
    end
  end
  tb_set(10, on)
  tb_set(3, 0)
  if on != 0
    f = gget(G_FOCUS)
    if tab_mine(f) != 0
      gset(G_FOCUS, 0)
    end
  else
    f = tb(5)
    if f != tb(1)
      f = tb(0)
    end
    if f == 0
      f = tb(0)
    end
    ; they were hidden for the page, not put away
    tab_show(tb(0), 1)
    if tb(1) != 0
      tab_show(tb(1), 1)
    end
    gset(G_FOCUS, f)
  end
endfn

; once a frame: who is in front decides who is shown, and those stand where they belong (shell_draw in shell/ui.p)
fn tab_fit
  if tab_on() == 0
    ret
  end
  if tb(7) == 2
    ; the keyboard that came with the search goes with it
    if gget(G_START) == 0
      tb_set(7, 0)
    end
  end
  a = tb(0)
  b = tb(1)
  f = gget(G_FOCUS)
  home = tb(10)
  ; one that was closed, or put away, leaves its place to the other
  for k 0 2
    w = tb(k)
    gone = 0
    if w != 0
      if tab_mine(w) == 0
        gone = 1
      else
        if home == 0
          if wget(w, W_MIN) != 0
            gone = 1
          end
        end
      end
    end
    if gone != 0
      tb_set(k, 0)
    end
  end
  a = tb(0)
  b = tb(1)
  if a == 0
    a = b
    b = 0
  end
  ; something the user has just brought to the front
  fresh = 0
  if tab_mine(f) != 0
    if wget(f, W_MIN) == 0
      fresh = 1
    end
  end
  if fresh != 0
    mine = 0
    if f == a
      mine = 1
    end
    if f == b
      mine = 1
    end
    if mine == 0
      if home != 0
        a = f
        b = 0
      else
        ch = tb(3)
        if ch == 1
          b = f
        end
        if ch == 2
          b = a
          a = f
        end
        if ch == 0
          if b == 0
            a = f
          else
            if tb(5) == b
              b = f
            else
              a = f
            end
          end
        end
      end
      tb_set(3, 0)
    end
    home = 0
    tb_set(5, f)
  end
  if a == 0
    if home == 0
      tb_set(4, 0)
      tb_set(12, 0)
    end
    home = 1
    tb_set(3, 0)
  end
  tb_set(0, a)
  tb_set(1, b)
  tb_set(10, home)
  for i 1 WMAXW
    if tab_mine(i) != 0
      if tbk(i, TK_ON) == 0
        ; a panel that was taken from its side, or a game that came back: the Tablet's from now on
        tab_keep(i)
      end
      p = 0 - 1
      if home == 0
        if i == a
          p = 2
          if b != 0
            p = 0
          end
          if tb(3) != 0
            p = tb(3) - 1
          end
        end
        if i == b
          p = 1
        end
      end
      if p >= 0
        tab_place(i, p)
        tab_show(i, 1)
      else
        tab_show(i, 0)
      end
    end
  end
  f = gget(G_FOCUS)
  if f != 0
    if tab_mine(f) != 0
      if wget(f, W_MIN) != 0
        gset(G_FOCUS, 0)
      end
    end
  end
endfn

; ---------------------------------------------------------------- one or two
; the button that fills the screen on the desktop: here the app gives half of it away, or takes all of it
fn tab_split w:i64
  if tab_mine(w) == 0
    ret
  end
  if tb(1) != 0
    tb_set(0, w)
    tb_set(1, 0)
    ret
  end
  if tb(3) != 0
    tb_set(3, 0)
    ret
  end
  tb_set(3, 1)
  tb_set(4, 0)
  tb_set(12, 0)
endfn

; Super with an arrow: to that side, up for the whole screen, down to put it away
fn tab_arrow w:i64 d:i64
  if tab_mine(w) == 0
    ret
  end
  if d == 3
    wm_minimise(w)
    ret
  end
  a = tb(0)
  b = tb(1)
  if d == 2
    tb_set(0, w)
    tb_set(1, 0)
    tb_set(3, 0)
    ret
  end
  if b == 0
    tb_set(4, 0)
    tb_set(12, 0)
    tb_set(3, 1 + d)
    if d == 1
      tb_set(3, 2)
    end
    ret
  end
  want = a
  if d == 1
    want = b
  end
  if w != want
    tb_set(0, b)
    tb_set(1, a)
    tb_set(2, 256 - tb(2))
  end
endfn

; ---------------------------------------------------------------- the home page, and the choice of an app for an empty side
; how the page is laid out in the width w and the height h: 0 apps in a row, 1 rows, 2 the size of a picture
fn tab_grid k:i64 w:i64 h:i64 -> i64
  s = 76
  ch = 132
  if h < 560
    s = 56
    ch = 104
  end
  if k == 0
    ret clamp((w - 32) / (s + 72), 2, 10)
  end
  if k == 1
    ret clamp((h - 36) / ch, 1, 6)
  end
  if k == 2
    ret s
  end
  ret ch
endfn

; the letters of string k in TXT, centred in w from x and cut to it
fn tab_word f:i64 x:i64 y:i64 w:i64 k:i64 col:i64
  t = static TXT
  n = text(k)
  s = slice t 0 n
  while dtw(f, s) > w
    n -= 1
    if n < 2
      break
    end
    t[n - 1] = 133
    s = slice t 0 n
  end
  dt(f, x + (w - dtw(f, s)) / 2, y, s, col)
endfn

fn tab_per w:i64 h:i64 -> i64
  ret tab_grid(0, w, h) * tab_grid(1, w, h)
endfn

; the apps of group tb(11) on page tb(4), in x y w h
fn tab_apps x:i64 y:i64 w:i64 h:i64
  if tb(12) == 0
    dr_sort()
    tb_set(12, 1)
  end
  z = static DRZ
  zn = static DRZN
  cols = tab_grid(0, w, h)
  s = tab_grid(2, w, h)
  ch = tab_grid(3, w, h)
  per = tab_per(w, h)
  g = tb(11)
  pages = imin((dr_count(g) + per - 1) / per, 16)
  tb_set(4, clamp(tb(4), 0, imax(pages - 1, 0)))
  from = tb(4) * per
  cw = (w - 32) / cols
  ink = th_ink()
  at = 0
  for i 0 zn.u64[0]
    a = z.u64[i]
    ok = 1
    if g != 0
      if app_group(a) != g
        ok = 0
      end
    end
    if ok != 0
      p = at - from
      at += 1
      if p >= 0
        if p < per
          cx = x + 16 + p % cols * cw
          cy = y + 14 + p / cols * ch
          app_tile(a, cx + (cw - s) / 2, cy, s)
          tab_word(F_SMALL, cx + 3, cy + s + 8, cw - 6, app_short(a), ink)
          ux_hit(UX_PIN + a, cx + 2, cy - 6, cw - 4, s + 36)
        end
      end
    end
  end
  if pages > 1
    dx = x + w / 2 - pages * 20
    for i 0 pages
      al = 70
      if i == tb(4)
        al = 256
      end
      rrect(dx + i * 40 + 15, y + h - 24, 10, 10, pk(5, ink, al))
      ux_hit(UX_TBPG + i, dx + i * 40, y + h - 39, 40, 40)
    end
  end
endfn

; what the apps are for, in one row from x; returns where it ends
fn tab_groups x:i64 y:i64 -> i64
  w = 8
  for i 0 6
    if dr_count(i) != 0
      w += dkw(F_BTN, AT_DG_0 + i) + 34
    end
  end
  track(x, y, w, 44, 12)
  px = x + 4
  for i 0 6
    if dr_count(i) != 0
      cw = dkw(F_BTN, AT_DG_0 + i) + 34
      if i == tb(11)
        pill(px, y + 4, cw, 36, 9)
      end
      dkc(F_BTN, px, cw, y + 12, AT_DG_0 + i, th_ink())
      ux_hit(UX_TBGRP + i, px, y, cw, 44)
      px += cw
    end
  end
  ret x + w
endfn

fn tab_homepage
  a = ani(AK_ONE | 30, tb(10) * 256, 240)
  if a <= 0
    ret
  end
  W = gget(G_W)
  H = gget(G_H) - tab_band()
  w = imin(W - 2 * BARX, 1560)
  x = (W - w) / 2
  ani_fade(0, toph(), W, H - toph(), a)
  y = toph() + (256 - a) * 24 / 256
  ink = on_wall(0xffffff)
  hh = 0
  if H >= 700
    ; the time and the day
    hh = 118
    n = clock_str()
    c = static TBC
    s = slice c 0 n
    udyn(F_TITLE, x + 20, y + 84, s, ink)
    tw = tbuf_w(F_TITLE, s)
    if gget(G_DAY) != 0
      day = gget(G_DAY) - 1
      v = cal_to_ymd(day)
      z = dk(F_ROWT, x + 44 + tw, y + 34, AT_DAY0 + cal_weekday(day), ink)
      b = static NB2
      n = uw_utoa(b, 0, v % 100)
      s = slice b 0 n
      z = dt(F_ROWT, x + 44 + tw, y + 62, s, ink)
      z = dk(F_ROWT, x + 51 + tw + dtw(F_ROWT, s), y + 62, AT_MON1 + v / 100 % 100 - 1, ink)
    end
    ; the one search line there is: a press opens Start with it, and while that is open it is down there
    f = 256 - ani(AK_ONE | 34, imin(gget(G_START), 1) * 256, 200)
    if f > 0
      sw = imin(420, w / 3)
      sx = x + w - sw
      sy = y + 38
      if a >= 256
        ani_fade(sx, sy, sw, 52, f)
      end
      rrect(sx, sy, sw, 52, pk(26, mix(th_card(), th_ink(), 40), 256))
      rrect(sx + 1, sy + 1, sw - 2, 50, pk(25, th_card(), 256))
      ic(19, sx + 20, sy + 16, 20, th_muted())
      dk(F_BODY, sx + 54, sy + 14, AT_DS_HINT, th_muted())
      ux_hit(UX_TBFIND, sx, sy, sw, 52)
      if a >= 256
        ani_fade_end()
      end
    end
  end
  desk_panel(x, y + hh, w, H - y - hh, 224)
  ux_hit(UX_BLOCK, x, y + hh, w, H - y - hh)
  z = tab_groups(x + 20, y + hh + 16)
  bx = x + w - 20
  if tb(0) != 0
    ; back to what was open
    bw = utw(F_BTN, T_TB_BACK) + 40
    lifted(x + w - bw - 20, y + hh + 16, bw, 44, 12)
    utc(F_BTN, F_BTN_ASC, x + w - bw / 2 - 20, y + hh + 28, T_TB_BACK, th_ink())
    ux_hit(UX_TBBACK, x + w - bw - 20, y + hh + 16, bw, 44)
    bx = x + w - bw - 28
  end
  if hh == 0
    ; no room for the time and the line: a button in its place
    lifted(bx - 44, y + 16, 44, 44, 12)
    ic(19, bx - 32, y + 28, 20, th_ink())
    ux_hit(UX_TBFIND, bx - 44, y + 16, 44, 44)
  end
  tab_apps(x + 4, y + hh + 74, w - 8, H - y - hh - 74)
  ani_fade_end()
endfn

; the empty side while its app is being chosen
fn tab_choose
  if tb(3) == 0
    ret
  end
  p = 2 - tb(3)
  x = tab_x(p)
  w = tab_w(p)
  y = toph()
  h = gget(G_H) - toph() - tab_band()
  v = ani_from(AK_ONE | 31, 0, 256, 240)
  ani_fade(x - 16, y - 8, w + 32, h + 16, v)
  desk_panel(x, y, w, h, 224)
  ux_hit(UX_BLOCK, x, y, w, h)
  tab_word(F_ROWT, x + 16, y + 20, w - 90, T_TB_CHOOSE, th_ink())
  lifted(x + w - 60, y + 12, 44, 44, 12)
  ic(54, x + w - 48, y + 24, 20, th_ink())
  ux_hit(UX_TBBACK, x + w - 60, y + 12, 44, 44)
  tab_apps(x + 4, y + 66, w - 8, h - 66)
  ani_fade_end()
endfn

; the handle between two apps
fn tab_grip
  if tb(10) != 0
    ret
  end
  if tb(1) + tb(3) == 0
    ret
  end
  x = BARX + tab_lw()
  h = gget(G_H) - toph() - tab_band()
  m = toph() + h / 2
  al = 150
  if tb(6) + ux_over(x - 6, toph(), TBG + 12, h) != 0
    al = 256
  end
  rrect(x + 7, m - 34, 6, 68, pk(3, on_wall(0xffffff), al))
  ux_hit(UX_TBGRIP, x - 6, toph(), TBG + 12, h)
  cur_area(x - 6, toph(), TBG + 12, h, CU_EW)
endfn

; ---------------------------------------------------------------- the bars
fn tab_top
  fb = static FB
  bar_is(PT_TOP)
  ink = bar_ink()
  W = gget(G_W)
  desk_bar(BARX, bary(), W - 2 * BARX, BARH)
  bar_light(0, BARX, bary(), W - 2 * BARX, BARH)
  mx = static MX
  mx.u64[0] = BARX
  ; the name of the app in front, or of both
  k = T_TB_HOME
  if tb(10) == 0
    if tb(0) != 0
      k = app_tk(wget(tb(0), W_APP))
    end
  end
  x = BARX + 80
  r = t_btn(x, bary() + 12, k, ink)
  x += utw(F_BTN, k)
  ux_hit(UX_MENUT, BARX, bary(), x - BARX + 12, BARH)
  if tb(10) == 0
    if tb(1) != 0
      rrect(x + 14, bary() + 14, 1, 20, pk(0, ink, 90))
      k = app_tk(wget(tb(1), W_APP))
      r = t_btn(x + 28, bary() + 12, k, ink)
      x += 28 + utw(F_BTN, k)
    end
  end
  if wm_barwin() != 0
    x += 18
    rrect(x, bary() + 4, 104, 40, pk(10, th_card(), 200))
    draw_winbtns(fb, x, bary() + 2, 99, 1)
    ux_hit(UX_WMAX, x + 4, bary() + 2, 48, 44)
    ux_hit(UX_WCLOSE, x + 52, bary() + 2, 48, 44)
  end
  desk_topright()
endfn

; one place of the dock: app a, or 0 for Home and -1 for the keyboard; control k
fn tab_item a:i64 k:i64 x:i64 y:i64 cw:i64
  ts = tab_tile()
  ink = bar_ink()
  on = 0
  front = 0
  if a > 0
    w = wm_find(a)
    if w != 0
      on = 1
      if w == gget(G_FOCUS)
        front = 1
      end
    end
  end
  if a == 0
    front = tb(10)
  end
  al = front * 30
  if ux_over(x, y, cw, tab_dockh()) != 0
    al = imax(al, 18)
    if gget(G_BTN) != 0
      ; a finger is on it
      if gget(G_PRESS) == k
        al = 64
      end
    end
  end
  al = ani(AK_DOCKF | (a + 2048), al, 200)
  if al != 0
    rrect(x + 2, y + 3, cw - 4, tab_dockh() - 6, pk(12, ink, al))
  end
  px = x + (cw - ts) / 2
  nm = T_TB_HOME
  if a > 0
    lf = static TLIFT
    lf.u64[1] = dock_hop(a, on)
    app_tile(a, px, y + 8, ts)
    nm = app_short(a)
  end
  if a == 0
    for i 0 9
      rrect(x + cw / 2 - 5 + (i % 3 - 1) * 17, y + 8 + ts / 2 - 5 + (i / 3 - 1) * 17, 10, 10, pk(4, ink, 250))
    end
  end
  if a < 0
    ; a keyboard: its case, two rows of keys and the long one
    kx = x + cw / 2 - 22
    ky = y + 8 + ts / 2 - 15
    rrect(kx, ky, 44, 30, pk(7, ink, 250))
    for i 0 10
      rrect(kx + 6 + i % 5 * 7, ky + 6 + i / 5 * 7, 4, 4, pk(1, bar_paper(), 256))
    end
    rrect(kx + 11, ky + 21, 22, 4, pk(2, bar_paper(), 256))
    nm = T_TB_KEYS
  end
  tab_word(F_TINY, x + 3, y + ts + 11, cw - 6, nm, ink)
  mw = ani(AK_DOCKM | (a + 2048), on * (8 + front * 16), 220)
  if mw > 1
    if front != 0
      rrect(x + (cw - mw) / 2, y + ts + 31, mw, 4, pk(2, dock_mark(), 256))
    else
      rrect(x + (cw - mw) / 2, y + ts + 31, mw, 4, pk(2, ink, 180))
    end
  end
  ux_hit(k, x, y, cw, tab_dockh())
endfn

fn tab_dock
  bar_is(PT_DOCK)
  W = gget(G_W)
  dh = tab_dockh()
  cw = tab_tile() + 36
  y = gget(G_H) - dh - 10 + fl_bar_dy()
  ; Home, those that are always there, those that are open beside them, the keyboard
  wid = (PINS + 2) * cw + 24 + 2 * 17
  n = dock_sync((W - 2 * BARX - wid - 17) / cw)
  run = 0
  if n != 0
    run = 17 + n * cw
  end
  run = ani(AK_ONE | 32, run, 260)
  wid += run
  x = (W - wid) / 2
  desk_bar(x, y, wid, dh)
  bar_light(1, x, y, wid, dh)
  ink = bar_ink()
  x += 12
  tab_item(0, UX_TBHOME, x, y, cw)
  x += cw
  rrect(x + 8, y + 18, 1, dh - 36, pk(0, ink, 56))
  x += 17
  for i 0 PINS
    a = dock_pin(i)
    tab_item(a, UX_DOCK + a, x, y, cw)
    x += cw
  end
  if n != 0
    rrect(x + 8, y + 18, 1, dh - 36, pk(0, ink, 56))
    d = static DRUN
    for i 0 n
      a = d.u64[1 + i]
      v = ani_from(AK_DOCKN | (a + 2048), 0, 256, 300)
      ani_fade(x + 17 + i * cw, y + 1, cw, dh - 2, v)
      tab_item(a, UX_DRUN + i, x + 17 + i * cw, y, cw)
      ani_fade_end()
    end
  end
  x += run
  rrect(x + 8, y + 18, 1, dh - 36, pk(0, ink, 56))
  tab_item(0 - 1, UX_TBKEYS, x + 17, y, cw)
endfn

; ---------------------------------------------------------------- the keyboard
; its letters are words of NeOS (shell/text.p), three rows a page, so that each language can have its own
const TBK_BACK 8
const TBK_ENTER 10
const TBK_SHIFT 1
const TBK_PAGE 2
const TBK_HIDE 3
; what each key types, as it was last drawn: how many, then code << 8 | 0
static TBKY 512
fn tab_keyat i:i64 -> i64
  t = static TBKY
  if i >= t.u64[0]
    ret 0
  end
  ret t.u64[1 + i]
endfn

; a key: c what it types or does, x from the left and w across in quarters of a letter's key
fn tab_key1 c:i64 x:i64 y:i64 w:i64 dark:i64
  t = static TBKY
  i = t.u64[0]
  if i > 58
    ret
  end
  t.u64[1 + i] = c
  t.u64[0] = i + 1
  kh = tab_keyh()
  ink = th_ink()
  held = 0
  if gget(G_BTN) != 0
    if gget(G_PRESS) == UX_TBK + i
      held = 1
    end
  end
  hot = 0
  if c == TBK_SHIFT
    hot = tb(9)
  end
  rrect(x, y + 2, w, kh, pk(10, 0x30121a, 40))
  if hot != 0
    rrect(x, y, w, kh, pk(10, th_acc(), 256))
    ink = 0xffffff
  else
    col = th_field()
    if dark + held == 1
      col = mix(th_field(), ink, 34)
    end
    rrect(x, y + held, w, kh, pk(10, col, 256))
  end
  cy = y + held + kh / 2
  b = static NB2
  b[0] = c
  if c > 32
    if c < 127
      s = slice b 0 1
      dt(F_ROWT, x + (w - dtw(F_ROWT, s)) / 2, cy - 14, s, ink)
    end
  end
  nm = 0
  if c == TBK_BACK
    nm = T_TB_DEL
  end
  if c == TBK_ENTER
    nm = T_TB_ENTER
  end
  if c == 9
    nm = T_TB_TAB
  end
  if c == 27
    nm = T_TB_ESC
  end
  if c == TBK_HIDE
    nm = T_TB_HIDE
  end
  if c == TBK_PAGE
    nm = T_TB_NUM
    if tb(8) != 0
      nm = T_TB_ABC
    end
  end
  if c == TBK_SHIFT
    nm = T_TB_SHIFT
    if hot == 2
      rrect(x + w / 2 - 12, y + kh - 9, 24, 3, pk(1, 0xffffff, 256))
    end
  end
  if nm != 0
    tab_word(F_BTN, x + 4, cy - 11, w - 8, nm, ink)
  end
  if c == 200
    ic(85, x + (w - 20) / 2, cy - 10, 20, ink)
  end
  if c == 201
    ic(86, x + (w - 20) / 2, cy - 10, 20, ink)
  end
  ux_hit(UX_TBK + i, x - 4, y - 4, w + 8, kh + 8)
endfn

fn tab_keys
  if tb(7) == 0
    ret
  end
  W = gget(G_W)
  h = tab_kbh()
  w = imin(W - 2 * BARX, 1240)
  x = (W - w) / 2
  up = 256 - ani_from(AK_ONE | 33, 0, 256, 220)
  y = gget(G_H) - h - 10 + h * up / 256
  desk_panel(x, y, w, h, 236)
  ux_hit(UX_BLOCK, x, y, w, h)
  t = static TBKY
  t.u64[0] = 0
  ; eleven and a half keys across; u is a quarter of one and its gap
  q = (w - 24 + 8) * 64 / 46
  kh = tab_keyh()
  g = static TXT
  ld = static KLT
  rk = T_TB_L0
  if tb(8) != 0
    rk = T_TB_N0
  end
  y += 12
  for r 0 3
    n = imin(text(rk + r), 12)
    for i 0 n
      ld[i] = g[i]
    end
    at = 0
    if r == 1
      at = 2
    end
    if r == 2
      if tb(8) == 0
        tab_key1(TBK_SHIFT, x + 12, y, 5 * q / 64 - 8, 1)
      else
        tab_key1(9, x + 12, y, 5 * q / 64 - 8, 1)
      end
      at = 5
    end
    for i 0 n
      c = ld[i]
      if tb(9) != 0
        if c >= 97
          if c <= 122
            c -= 32
          end
        end
      end
      tab_key1(c, x + 12 + at * q / 64, y, 4 * q / 64 - 8, 0)
      at += 4
    end
    if r == 0
      tab_key1(TBK_BACK, x + 12 + at * q / 64, y, (46 - at) * q / 64 - 8, 1)
    end
    if r == 1
      tab_key1(TBK_ENTER, x + 12 + at * q / 64, y, (46 - at) * q / 64 - 8, 1)
    end
    if r == 2
      if tb(8) != 0
        tab_key1(27, x + 12 + at * q / 64, y, (46 - at) * q / 64 - 8, 1)
      else
        tab_key1(63, x + 12 + at * q / 64, y, (46 - at) * q / 64 - 8, 0)
      end
    end
    y += kh + 8
  end
  tab_key1(TBK_PAGE, x + 12, y, 6 * q / 64 - 8, 1)
  tab_key1(32, x + 12 + 6 * q / 64, y, 26 * q / 64 - 8, 0)
  tab_key1(200, x + 12 + 32 * q / 64, y, 4 * q / 64 - 8, 1)
  tab_key1(201, x + 12 + 36 * q / 64, y, 4 * q / 64 - 8, 1)
  tab_key1(TBK_HIDE, x + 12 + 40 * q / 64, y, 6 * q / 64 - 8, 1)
endfn
static KLT 16

; key i of it was pressed
fn tab_type i:i64
  c = tab_keyat(i)
  if c == 0
    ret
  end
  if c == TBK_HIDE
    tb_set(7, 0)
    ret
  end
  if c == TBK_PAGE
    tb_set(8, 1 - tb(8))
    tb_set(9, 0)
    ret
  end
  if c == TBK_SHIFT
    tb_set(9, (tb(9) + 1) % 3)
    ret
  end
  if tb(9) == 1
    tb_set(9, 0)
  end
  shell_key(c, 0)
endfn

; a key that is held types again
fn tab_tick
  if tab_on() == 0
    ret
  end
  tab_fit()
  k = gget(G_PRESS) - UX_TBK
  if gget(G_BTN) == 0
    k = 0 - 1
  end
  if k >= 58
    k = 0 - 1
  end
  if k < 0
    tb_set(13, 0)
    ret
  end
  if tb(13) != k + 1
    tb_set(13, k + 1)
    tb_set(14, tick_real())
    tb_set(15, 0)
    ret
  end
  c = tab_keyat(k)
  if c < 8
    ret
  end
  d = tick_real() - tb(14)
  if d >= 14 + tb(15) * 2
    tb_set(15, tb(15) + 1)
    tab_type(k)
  end
endfn

; ---------------------------------------------------------------- everything over the wallpaper (shell_draw)
fn tab_draw fb:buf
  tab_homepage()
  draw_windows(fb)
  if tb(10) == 0
    tab_choose()
  end
  tab_grip()
endfn
fn tab_bars
  a = fl_bar_a()
  if a <= 0
    ret
  end
  bars_now()
  W = gget(G_W)
  H = gget(G_H)
  fl_group(0, 0, W, toph() + 16, a)
  tab_top()
  fl_group_end()
  if mo_px(mo.st_g) > 0
    ; Start stands where it does on the desktop: its sheet is the desktop's bar grown tall (shell/desk.p)
    desk_bottom()
  else
    if tb(7) == 0
      fl_group(0, H - tab_dockh() - 26, W, tab_dockh() + 26, a)
      tab_dock()
      fl_group_end()
    end
  end
  tab_keys()
endfn

; ---------------------------------------------------------------- presses and keys
; 1 when the press is the Tablet's: the handle is taken, or a key of the keyboard goes down
fn tab_down key:i64 -> i64
  if tab_on() == 0
    ret 0
  end
  if key == UX_TBGRIP
    tb_set(6, 1)
    gset(G_PRESS, 0)
    ret 1
  end
  if key >= UX_TBK
    if key < UX_TBK + 59
      ret 1
    end
  end
  ret 0
endfn
fn tab_move x:i64 -> i64
  if tab_on() == 0
    ret 0
  end
  if tb(6) == 0
    ret 0
  end
  tb_set(2, clamp((x - BARX - TBG / 2) * 256 / (gget(G_W) - 2 * BARX - TBG), 24, 232))
  ret 1
endfn
; the handle is let go: at a third, the middle or two thirds, and near an edge the app there gives way
fn tab_up -> i64
  if tb(6) == 0
    ret 0
  end
  tb_set(6, 0)
  r = tb(2)
  a = tb(0)
  b = tb(1)
  if r < 58
    tb_set(2, 128)
    if b != 0
      tb_set(0, b)
      tb_set(1, 0)
      gset(G_FOCUS, b)
      tb_set(5, b)
    end
    tb_set(3, 0)
    ret 1
  end
  if r > 198
    tb_set(2, 128)
    tb_set(1, 0)
    tb_set(3, 0)
    if a != 0
      gset(G_FOCUS, a)
      tb_set(5, a)
    end
    ret 1
  end
  v = 128
  if r < 107
    v = 86
  end
  if r > 149
    v = 170
  end
  tb_set(2, v)
  ret 1
endfn

fn tab_click key:i64 -> i64
  if tab_on() == 0
    ret 0
  end
  if key == UX_TBHOME
    gset(G_START, 0)
    gset(G_MENU, 0)
    tab_home(1 - tb(10))
    ret 1
  end
  if key == UX_TBKEYS
    tb_set(7, 1)
    tb_set(8, 0)
    tb_set(9, 0)
    ret 1
  end
  if key == UX_TBFIND
    ; whoever presses the line, and does not type, gets the keyboard with it
    start_toggle()
    if tb(7) == 0
      tb_set(7, 2)
      tb_set(8, 0)
      tb_set(9, 0)
    end
    ret 1
  end
  if key == UX_TBBACK
    if tb(3) != 0
      tb_set(3, 0)
    else
      tab_home(0)
    end
    ret 1
  end
  i = key - UX_TBGRP
  if i >= 0
    if i < 6
      tb_set(11, i)
      tb_set(4, 0)
      ret 1
    end
  end
  i = key - UX_TBPG
  if i >= 0
    if i < 16
      tb_set(4, i)
      ret 1
    end
  end
  i = key - UX_TBK
  if i >= 0
    if i < 59
      if tb(15) == 0
        tab_type(i)
      end
      ret 1
    end
  end
  ret 0
endfn

; a key on the desktop (key_desk in shell/input.p): 1 when it was the Tablet's
fn tab_hear c:i64 mods:i64 -> i64
  if tab_on() == 0
    ret 0
  end
  if gget(G_START) != 0
    ret 0
  end
  if c == K_SUPER
    tab_home(1 - tb(10))
    ret 1
  end
  if mods & 7 != 0
    ret 0
  end
  if c == 27
    if tb(3) != 0
      tb_set(3, 0)
      ret 1
    end
    if tb(10) != 0
      tab_home(0)
      ret 1
    end
    ret 0
  end
  if tb(10) == 0
    ret 0
  end
  if c == 200
    tb_set(4, imax(tb(4) - 1, 0))
    ret 1
  end
  if c == 201
    tb_set(4, tb(4) + 1)
    ret 1
  end
  if c > 32
    if c < 127
      ; what is typed on the home page is looked for
      start_toggle()
      key_start(c)
      ret 1
    end
  end
  ret 0
endfn

; the wheel over the apps turns their pages
fn tab_wheel n:i64 -> i64
  if tab_on() == 0
    ret 0
  end
  if tb(10) + tb(3) == 0
    ret 0
  end
  if tb(10) == 0
    p = 2 - tb(3)
    if ux_over(tab_x(p), toph(), tab_w(p), gget(G_H)) == 0
      ret 0
    end
  end
  if n < 0
    tb_set(4, tb(4) + 1)
  else
    tb_set(4, imax(tb(4) - 1, 0))
  end
  ret 1
endfn

; what the tests ask for (E 39 24 and on)
fn tab_say k:i64 -> i64
  if k == 0
    ret tab_on()
  end
  if k == 1
    if tb(0) == 0
      ret 0
    end
    ret wget(tb(0), W_APP)
  end
  if k == 2
    if tb(1) == 0
      ret 0
    end
    ret wget(tb(1), W_APP)
  end
  if k == 3
    ret tb(10)
  end
  if k == 4
    ret tb(3)
  end
  if k == 5
    ret tb(7)
  end
  if k == 6
    ret tb(2)
  end
  if k == 7
    ret tb(4)
  end
  ret 0
endfn
