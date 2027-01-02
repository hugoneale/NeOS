; mode.p: the modes of NeOS and the switcher between them (docs/MODES.md). Compact P-Type (lowered by `p op` with the apps).
;
; A mode is a shell that covers the whole screen, bars included: Games, Media, Project. The desktop is mode 0,
; and it is the one that never unloads. Each shell is an app in a folder of its own (pkg/modegames, pkg/modemedia, pkg/modeai), so
; in the system it is a program outside the kernel and its memory comes back whole when it ends. Which apps may be a mode is
; written here and nowhere else: a program cannot make itself one.
;
; A shell is in one of three states: in front (it draws and hears the keys), kept ready (its window is on a screen that never
; shows, so nothing draws it and it hears of nothing: neither keys nor time, but for a song that plays on), or not loaded. At most MDS_KEEP shells are loaded;
; starting one more closes the one used longest ago.
;
; The switcher belongs to the desktop, so it is the same in every mode and a shell that hangs cannot take it away: a logo in
; the top left corner, always in the same place, showing the mode in front; pressed, the five logos hang under it. Super+Space
; opens the list too (in a mode the Super key alone does), the arrows and Enter choose, 1 to 5 go straight there, Esc closes.
;
; MDSW: 0 the mode in front, 1 the list is open, 2 the row the keys are on, 3 the window that had the keys on the desktop,
;      4 a counter of uses, 5 the row the pointer rests on (-1 none), 6 since when (ms), 7 a shell is being opened by us,
;      8 + m the window of mode m, 12 + m when mode m was last used, 16 to 21 the game inside Games (shell/modegame.p), 24 a film
;      plays alone, 25 where the pointer was when a key was last used in a mode, + 1, 26 the desktop's face is the Tablet's
;      (shell/tablet.p): that one is no shell, so mds_cur stays 0 and its number, MDS_TAB, is for the switcher alone
static MDSW 256
const MDS_N 4
const MDS_R 5             ; rows of the list
const MDS_KEEP 2
; the screen no one can go to
const MDS_SCR 99
; the logo in the corner, and the list under it
const MDS_X 30
const MDS_Y 14
; on the desktop it is part of the top bar and comes and goes with it
fn mds_y -> i64
  if mds_cur() != 0
    ret MDS_Y
  end
  if mds_open() != 0
    ret MDS_Y
  end
  ret MDS_Y - BARY0 + bary()
endfn
const MDS_S 40
const MDS_LX 16
const MDS_LY 66
const MDS_ROW 58
; how long the pointer rests before a logo says what it is
const MDS_REST 2000

; the app that is the shell of mode m
fn mds_app m:i64 -> i64
  if m == 1
    ret A_MODEGAMES
  end
  if m == 2
    ret A_MODEMEDIA
  end
  if m == 3
    ret A_MODEAI
  end
  ret 0 - 1
endfn

; the mode app a is the shell of, or 0
fn mds_of a:i64 -> i64
  for m 1 MDS_N
    if mds_app(m) == a
      ret m
    end
  end
  ret 0
endfn

; the window of mode m while its shell is loaded, or 0
fn mds_win m:i64 -> i64
  s = static MDSW
  if m < 1
    ret 0
  end
  w = s.u64[8 + m]
  if w == 0
    ret 0
  end
  ok = 0
  if wget(w, W_USED) != 0
    if wget(w, W_APP) == mds_app(m)
      if wm_dying(w) == 0
        ok = 1
      end
    end
  end
  if ok == 0
    s.u64[8 + m] = 0
    ret 0
  end
  ret w
endfn

; the mode in front: 0 the desktop
fn mds_cur -> i64
  s = static MDSW
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  m = s.u64[0]
  if m != 0
    if mds_win(m) == 0
      ; its shell has gone: the desktop is what is left
      s.u64[0] = 0
      s.u64[1] = 0
      ret 0
    end
  end
  ret m
endfn

; the order of the list, and what the keys 1 to 5 choose: the desktop, the Tablet, then the shells
fn mds_at r:i64 -> i64
  if r == 1
    ret MDS_TAB
  end
  if r == 4
    ret 1
  end
  ret r
endfn
fn mds_row m:i64 -> i64
  for r 0 MDS_R
    if mds_at(r) == m
      ret r
    end
  end
  ret 0
endfn
; the face the desktop wears: 0 its own, or the Tablet's
fn mds_face -> i64
  s = static MDSW
  if s.u64[26] != 0
    ret MDS_TAB
  end
  ret 0
endfn
; the mode in front as the switcher counts them
fn mds_front -> i64
  m = mds_cur()
  if m == 0
    m = mds_face()
  end
  ret m
endfn

; 2 in front, 1 kept ready, 0 not loaded
fn mds_state m:i64 -> i64
  if m == mds_front()
    ret 2
  end
  if m == 0
    ret 1
  end
  if m == MDS_TAB
    ret 1
  end
  if mds_win(m) != 0
    ret 1
  end
  ret 0
endfn

fn mds_open -> i64
  s = static MDSW
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  ret s.u64[1]
endfn

; 1 while the desktop's own windows and bars are covered or the list is over them: presses belong to the switcher or the shell
fn mds_busy -> i64
  if mds_cur() != 0
    ret 1
  end
  ret mds_open()
endfn

; 1 for a window that is a shell and not in front: nothing is drawn of it and it hears of nothing
fn mds_still w:i64 -> i64
  ; a game held in the mode Games stands still while it is not in front (shell/modegame.p)
  if mgh_still(w) != 0
    ret 1
  end
  m = mds_of(wget(w, W_APP))
  if m == 0
    ret 0
  end
  s = static MDSW
  if s.u64[8 + m] != w
    ret 0
  end
  if m == 1
    ; its game covers it
    if mgh_on() != 0
      ret 1
    end
  end
  if s.u64[0] == m
    ret 0
  end
  ret 1
endfn

; 1 for a window that hears of no time: those above, and a game whose menu is open over it. Media hears of it behind another
; mode too: a song goes on while one works, and a film rests (pkg/modemedia/g_hand.p)
fn mds_hush w:i64 -> i64
  if mds_of(wget(w, W_APP)) == 2
    ret 0
  end
  if mds_still(w) != 0
    ret 1
  end
  ; while its menu or the messages are open over it
  if mgh_open() + gget(G_MENU) != 0
    if mgh_on() == w
      ret 1
    end
  end
  ret 0
endfn

; 1 when the window manager may open app a as an ordinary window; a shell is opened by going to its mode
fn mds_may_open a:i64 -> i64
  s = static MDSW
  if mds_of(a) == 0
    ret 1
  end
  ret s.u64[7]
endfn

; the shell fills the screen
fn mds_fit w:i64
  W = gget(G_W)
  H = gget(G_H)
  if wget(w, W_X) != 0
    wset(w, W_X, 0)
  end
  if wget(w, W_Y) != 0
    wset(w, W_Y, 0)
  end
  same = 0
  if wget(w, W_W) == W
    if wget(w, W_H) == H
      same = 1
    end
  end
  if wget(w, W_PEND) == ((W << 16) | H)
    same = 1
  end
  if same == 0
    wm_configure(w, W, H)
  end
endfn

; put a shell where nothing draws it
fn mds_hide w:i64
  wm_screen_put(w, MDS_SCR)
  wset(w, W_MIN, 2)
endfn

; end the shell of mode m: all it had comes back
fn mds_unload m:i64
  s = static MDSW
  w = mds_win(m)
  if w != 0
    wm_close(w)
  end
  s.u64[8 + m] = 0
endfn

fn mds_loaded -> i64
  n = 0
  for m 1 MDS_N
    if mds_win(m) != 0
      n += 1
    end
  end
  ret n
endfn

fn mds_list on:i64
  s = static MDSW
  s.u64[1] = on
  s.u64[2] = mds_row(mds_front())
  s.u64[5] = 0 - 1
  if on != 0
    gset(G_START, 0)
    gset(G_MENU, 0)
  end
endfn

; go to mode m
fn mds_go m:i64
  s = static MDSW
  s.u64[24] = 0
  gset(G_MENU, 0)
  cur = mds_cur()
  s.u64[1] = 0
  if m == mds_front()
    ret
  end
  if m < 0
    ret
  end
  if m > MDS_TAB
    ret
  end
  if cur == 0
    s.u64[3] = gget(G_FOCUS)
  end
  if cur == 1
    ; the game in front waits where it is
    w = mgh_win()
    if w != 0
      mgh_rest(w)
    end
    s.u64[17] = 0
  end
  tab = 0
  if m == MDS_TAB
    m = 0
    tab = 1
    if s.u64[26] == 0
      tab_enter()
      s.u64[26] = 1
    end
  end
  if m != 0
    w = mds_win(m)
    if w == 0
      s.u64[7] = 1
      w = wm_open(mds_app(m))
      s.u64[7] = 0
      if w == 0
        ret
      end
      s.u64[8 + m] = w
    end
    mds_hide(w)
    mds_fit(w)
    s.u64[4] = s.u64[4] + 1
    s.u64[12 + m] = s.u64[4]
    ; no more than MDS_KEEP shells stay loaded: the one used longest ago goes
    for round 0 MDS_N
      if mds_loaded() > MDS_KEEP
        old = 0
        for k 1 MDS_N
          if k != m
            if mds_win(k) != 0
              if old == 0
                old = k
              end
              if s.u64[12 + k] < s.u64[12 + old]
                old = k
              end
            end
          end
        end
        if old != 0
          mds_unload(old)
        end
      end
    end
    s.u64[0] = m
    gset(G_FOCUS, w)
    if m == 1
      w = mgh_win()
      if w != 0
        mgh_front(w)
      end
    end
  else
    s.u64[0] = 0
    if tab == 0
      if s.u64[26] != 0
        s.u64[26] = 0
        tab_leave()
      end
    end
    f = s.u64[3]
    ok = 0
    if f != 0
      if wget(f, W_USED) != 0
        if wget(f, W_MIN) == 0
          ok = 1
        end
      end
    end
    if ok == 0
      f = wm_top_visible()
    end
    gset(G_FOCUS, f)
  end
  gset(G_START, 0)
  gset(G_MENU, 0)
  xfade_start()
endfn

; a shell has opened an app's window and goes to the desktop with it (prog/desk.txt): the window on top gets the keys
fn mds_leave
  s = static MDSW
  if mds_cur() == 0
    ret
  end
  s.u64[3] = wm_top_visible()
  mds_go(mds_face())
endfn

; the lock, or signing out: the desktop is what one comes back to. The shells stay as they are
fn mds_home
  s = static MDSW
  w = mgh_on()
  if w != 0
    mgh_rest(w)
  end
  s.u64[0] = 0
  s.u64[1] = 0
  s.u64[17] = 0
endfn

; ---------------------------------------------------------------- drawing
; the logo of mode m at x, y, s wide
fn mds_logo m:i64 x:i64 y:i64 s:i64
  if m == 0
    fb = static FB
    sty(s / 4, 0xfff4f2, 256)
    flat(fb, x, y, s, s)
    brand(x + (s - 44) / 2, y + (s - 34) / 2, 0)
    ret
  end
  if m == MDS_TAB
    mds_slate(x, y, s)
    ret
  end
  a = mds_app(m)
  tile(app_glyph(a), x, y, s, app_purpose(a))
endfn

; the Tablet's: a white slate on teal
fn mds_slate x:i64 y:i64 s:i64
  fb = static FB
  n = 10
  for k 0 n
    d = s * k / 14
    sty(imin(s / 4, (s - d) / 2), mix(0x58cfc4, 0x1f9c98, k * 256 / (n - 1)), 256)
    flat(fb, x, y + d, s, s - d)
  end
  w = s * 30 / 64 * 2
  h = s * 22 / 64 * 2
  px = x + (s - w) / 2
  py = y + (s - h) / 2
  sty(s / 9, 0x0c4f50, 70)
  flat(fb, px - 1, py + 2, w + 2, h)
  sty(s / 9, 0xffffff, 256)
  flat(fb, px, py, w, h)
  sty(s / 14, 0xbfeeea, 256)
  flat(fb, px + 3, py + 3, w - 6, h - 6)
  sty(1, 0xffffff, 256)
  flat(fb, px + w * 62 / 100, py + 3, 2, h - 6)
endfn

fn mds_name m:i64 -> i64
  if m == 1
    ret T_MD_GAMES
  end
  if m == 2
    ret T_MD_MEDIA
  end
  if m == 3
    ret T_MD_AI
  end
  if m == MDS_TAB
    ret T_MD_TAB
  end
  ret T_MD_DESK
endfn

; the row of the list under the pointer, or -1
fn mds_row_at x:i64 y:i64 -> i64
  if mds_open() == 0
    ret 0 - 1
  end
  dx = x - MDS_LX
  dy = y - MDS_LY - 6
  if dx < 0
    ret 0 - 1
  end
  if dx >= MDS_ROW + 12
    ret 0 - 1
  end
  if dy < 0
    ret 0 - 1
  end
  r = dy / MDS_ROW
  if r >= MDS_R
    ret 0 - 1
  end
  ret r
endfn

; 1 when x, y is on the logo in the corner
fn mds_corner x:i64 y:i64 -> i64
  dx = x - MDS_X + 8
  dy = y - mds_y() + 8
  if dx < 0
    ret 0
  end
  if dy < 0
    ret 0
  end
  if dx >= MDS_S + 16
    ret 0
  end
  if dy >= MDS_S + 12
    ret 0
  end
  ret 1
endfn

; Media: on 1 a film plays and nobody touches anything, so the corner is empty too. The keys still open the list, and the
; shell takes it back with the next move of the pointer (pkg/modemedia/g_hand.p)
fn mds_bare on:i64
  s = static MDSW
  if mds_cur() == 3
    ; the mode Project says which folder is open, for the messages (np_project in shell/notepop.p)
    np_set(9, on)
    ret
  end
  on = imin(on, 1)
  s.u64[24] = on
  if on != 0
    mds_typed()
  end
endfn

; in a mode the pointer is put away when a key is used, and comes back when it moves or a button of the mouse goes down
fn mds_spot -> i64
  ret (gget(G_MX) << 16) + gget(G_MY) + 1
endfn
fn mds_typed
  s = static MDSW
  s.u64[25] = mds_spot()
endfn
fn mds_away -> i64
  s = static MDSW
  if s.u64[0] == 0
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  if s.u64[25] == mds_spot()
    ret 1
  end
  ret 0
endfn

; the corner and, when it is open, the list. Drawn last, over whatever mode is in front
fn mds_over
  s = static MDSW
  if s.u64[24] != 0
    if s.u64[0] == 2
      if mds_open() == 0
        ret
      end
    end
  end
  fb = static FB
  cur = mds_front()
  if mds_open() != 0
    sty(MDS_S / 4 + 3, 0xff8fa0, 256)
    flat(fb, MDS_X - 3, mds_y() - 3, MDS_S + 6, MDS_S + 6)
  end
  if mds_y() > 0 - MDS_S
    mds_logo(cur, MDS_X, mds_y(), MDS_S)
  end
  if mds_open() == 0
    ret
  end
  ph = MDS_R * MDS_ROW + 12
  pw = MDS_ROW + 12
  sty(22, 0x10060a, 60)
  flat(fb, MDS_LX - 2, MDS_LY, pw + 4, ph + 6)
  sty(20, 0x2a1219, 250)
  flat(fb, MDS_LX, MDS_LY, pw, ph)
  mx = gget(G_MX)
  my = gget(G_MY)
  over = mds_row_at(mx, my)
  now = mo_clock()
  if over != s.u64[5]
    s.u64[5] = over
    s.u64[6] = now
  end
  for r 0 MDS_R
    m = mds_at(r)
    ry = MDS_LY + 6 + r * MDS_ROW
    rx = MDS_LX + 6
    st = mds_state(m)
    if st == 2
      sty(16, 0xff8fa0, 256)
      flat(fb, rx, ry, MDS_ROW, MDS_ROW - 2)
      sty(14, 0x5a2a38, 256)
      flat(fb, rx + 2, ry + 2, MDS_ROW - 4, MDS_ROW - 6)
    end
    if r == s.u64[2]
      if st != 2
        sty(16, 0xffffff, 70)
        flat(fb, rx, ry, MDS_ROW, MDS_ROW - 2)
      end
    end
    mds_logo(m, rx + (MDS_ROW - 44) / 2, ry + 6, 44)
    if st == 1
      sty(7, 0x2a1219, 256)
      disc(fb, rx + MDS_ROW - 9, ry + MDS_ROW - 11, 7)
      sty(5, 0x4fd69a, 256)
      disc(fb, rx + MDS_ROW - 9, ry + MDS_ROW - 11, 5)
    end
  end
  ; a logo says what it is once the pointer has rested on it
  if over >= 0
    if now - s.u64[6] >= MDS_REST
      mds_tip(over)
    end
  end
endfn

; which row's name is showing: the row and one more, 0 while none is
fn mds_tipped -> i64
  s = static MDSW
  if mds_open() == 0
    ret 0
  end
  if s.u64[5] < 0
    ret 0
  end
  if s.u64[5] >= MDS_R
    ret 0
  end
  if mo_clock() - s.u64[6] < MDS_REST
    ret 0
  end
  ret s.u64[5] + 1
endfn

fn mds_tip r:i64
  fb = static FB
  m = mds_at(r)
  st = mds_state(m)
  k2 = T_MD_COLD
  if st == 1
    k2 = T_MD_READY
  end
  if st == 2
    k2 = T_MD_HERE
  end
  nm = mds_name(m)
  tw = imax(utw(F_BODY, nm), utw(F_SMALL, k2)) + 28
  tx = MDS_LX + MDS_ROW + 20
  ty = MDS_LY + 6 + r * MDS_ROW + 2
  sty(12, 0x10060a, 70)
  flat(fb, tx - 1, ty + 1, tw + 2, 52)
  sty(12, 0xffffff, 256)
  flat(fb, tx, ty, tw, 50)
  r = t_body(tx + 14, ty + 6, nm, 0x1c0d12)
  r = t_small(tx + 14, ty + 28, k2, 0x5a3a42)
endfn

; the whole screen while a mode is in front: its shell, then the switcher. 0 when there is none and the desktop is to be drawn
fn mds_draw -> i64
  m = mds_cur()
  if m == 0
    ret 0
  end
  w = mds_win(m)
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  mds_fit(w)
  if m == 1
    g = mgh_win()
    if g != 0
      mgh_draw(g)
      mds_over()
      ret 1
    end
  end
  sty(0, 0x14090d, 256)
  flat(fb, 0, 0, W, H)
  r = apps_draw(w, 0, 0, W, H, wget(w, W_APP))
  mds_over()
  ret 1
endfn

; ---------------------------------------------------------------- keys and presses
; a key: 1 when the switcher or the shell in front took it
fn mds_key c:i64 mods:i64 -> i64
  s = static MDSW
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  cur = mds_cur()
  mds_typed()
  if mods == 1
    if c == 32
      mds_list(1 - mds_open())
      ret 1
    end
  end
  if mds_open() != 0
    if c == 27
      mds_list(0)
    end
    if c == K_SUPER
      mds_list(0)
    end
    if c == 202
      s.u64[2] = (s.u64[2] + MDS_R - 1) % MDS_R
    end
    if c == 200
      s.u64[2] = (s.u64[2] + MDS_R - 1) % MDS_R
    end
    if c == 203
      s.u64[2] = (s.u64[2] + 1) % MDS_R
    end
    if c == 201
      s.u64[2] = (s.u64[2] + 1) % MDS_R
    end
    if c == 9
      s.u64[2] = (s.u64[2] + 1) % MDS_R
    end
    ; Enter is 10 from a keyboard and 13 from the simulator's script
    if c == 10
      c = 13
    end
    if c == 13
      mds_go(mds_at(s.u64[2]))
    end
    if c == 32
      if mods == 0
        mds_go(mds_at(s.u64[2]))
      end
    end
    if c >= 49
      if c < 49 + MDS_R
        mds_go(mds_at(c - 49))
      end
    end
    ret 1
  end
  if cur == 0
    ret 0
  end
  if cur == 1
    g = mgh_win()
    if g != 0
      mgh_key(g, c, mods)
      ret 1
    end
  end
  ; in a mode there is no Start and there are no windows to go through: the Super key is the switcher's
  if c == K_SUPER
    mds_list(1)
    ret 1
  end
  if c >= 253
    ret 1
  end
  if (mods & 1) != 0
    ret 1
  end
  if c == 9
    if (mods & 2) != 0
      ret 1
    end
  end
  apps_key(mds_win(cur), c, mods)
  ret 1
endfn

; a press: 1 when the switcher or the shell in front took it
fn mds_click x:i64 y:i64 -> i64
  if gget(G_STAGE) != ST_DESK
    ret 0
  end
  s = static MDSW
  s.u64[25] = 0
  cur = mds_cur()
  if mds_open() != 0
    r = mds_row_at(x, y)
    if r >= 0
      mds_go(mds_at(r))
      ret 1
    end
    mds_list(0)
    ret 1
  end
  if mds_corner(x, y) != 0
    mds_list(1)
    ret 1
  end
  if cur == 0
    ret 0
  end
  if cur == 1
    g = mgh_win()
    if g != 0
      mgh_click(g, x, y)
      ret 1
    end
  end
  apps_click(mds_win(cur), x, y)
  ret 1
endfn
