; modegame.p: a game played inside the mode Games (docs/MODES.md). Compact P-Type, built with the apps, next to shell/mode.p.
;
; A game is an app with a window like any other. NeoGames (pkg/modegames) asks for it with mds_play, and the keeper of the modes
; then holds its window: it fills the screen under a bar of the keeper's own, in place of the shell. The bar names the game and has
; the way back to the library and a menu; both are drawn here and not by the game, so a game that hangs cannot take them away.
;
; Several games may be held at once. One is in front; the others stand still: nothing draws them, and they hear neither keys nor time.
; "Play on the desktop" lets one go: its window goes to the desktop as it was. So does opening the game from there.
;
; MDSH: for each window the app it was held for + 1, and from word 16 on the place and size it had before (x, y, w, h of 16 bits)
static MDSH 256
; the height of the bar; the title bar the window would have lies hidden under it
const MG_BAR 68
; the controls: 0 to the library, 1 the menu; the rows of the menu
const UX_MGB 3500
const UX_MGR 3510
const MG_ROWS 6
const MG_MX 24
const MG_MW 400
const MG_RH 58
; keys a controller sends that no keyboard has: X, Y, and the two shoulders
const K_PADX 232
const K_PADY 233
const K_PADL 234
const K_PADR 235
; MDSW, the part that is about games: 16 the game in front of its shell, 17 its menu is open, 18 the row the keys are on,
; 19 what the controllers held last, 20 since when (ms), 21 how many controllers there are

fn mgh_held w:i64 -> i64
  g = static MDSH
  a = g.u64[w]
  if a == 0
    ret 0
  end
  if wget(w, W_USED) != 0
    if wget(w, W_APP) + 1 == a
      if wm_dying(w) == 0
        ret 1
      end
    end
  end
  g.u64[w] = 0
  ret 0
endfn

; the game that is in front of NeoGames, or 0. When it has ended, its shell has the screen and the keys again
fn mgh_win -> i64
  s = static MDSW
  w = s.u64[16]
  if w == 0
    ret 0
  end
  if mgh_held(w) != 0
    ret w
  end
  s.u64[16] = 0
  s.u64[17] = 0
  if s.u64[0] == 1
    gset(G_FOCUS, s.u64[9])
  end
  ret 0
endfn

; the same while the mode is in front
fn mgh_on -> i64
  s = static MDSW
  if s.u64[0] != 1
    ret 0
  end
  ret mgh_win()
endfn

fn mgh_still w:i64 -> i64
  if mgh_held(w) == 0
    ret 0
  end
  s = static MDSW
  if s.u64[0] == 1
    if s.u64[16] == w
      ret 0
    end
  end
  ret 1
endfn

; the window goes where nothing draws it
fn mgh_rest w:i64
  wm_screen_put(w, MDS_SCR)
  wset(w, W_MIN, 2)
endfn

; window w fills the screen, its title bar under the bar of the mode
fn mgh_fit w:i64
  W = gget(G_W)
  H = gget(G_H) - MG_BAR + TITLEH
  wset(w, W_X, 0)
  wset(w, W_Y, MG_BAR - TITLEH)
  wset(w, W_MODE, M_NORMAL)
  if wget(w, W_W) == W
    if wget(w, W_H) == H
      ret
    end
  end
  if wget(w, W_PEND) == ((W << 16) | H)
    ret
  end
  wm_configure(w, W, H)
endfn

; window w, held, comes in front
fn mgh_front w:i64
  s = static MDSW
  o = s.u64[16]
  if o != 0
    if o != w
      mgh_rest(o)
    end
  end
  wm_screen_put(w, MDS_SCR)
  wset(w, W_MIN, 0)
  s.u64[16] = w
  s.u64[17] = 0
  mgh_fit(w)
  gset(G_FOCUS, w)
  xfade_start()
endfn

; NeoGames asks: play app a. A window it has open already, here or on the desktop, is the one that comes
fn mds_play a:i64
  if mds_cur() != 1
    ret
  end
  if a < 0
    ret
  end
  if mds_of(a) != 0
    ret
  end
  w = wm_find(a)
  if w == 0
    w = wm_open(a)
  end
  if w == 0
    ret
  end
  if mgh_held(w) == 0
    g = static MDSH
    g.u64[w] = a + 1
    g.u64[16 + w] = (wget(w, W_X) << 48) | (wget(w, W_Y) << 32) | (wget(w, W_W) << 16) | wget(w, W_H)
  end
  mgh_front(w)
endfn

; window w is the desktop's from now on, as it was (shell/wm.p asks before it shows a window again)
fn mgh_let w:i64
  if mgh_held(w) == 0
    ret
  end
  g = static MDSH
  p = g.u64[16 + w]
  g.u64[w] = 0
  s = static MDSW
  if s.u64[16] == w
    s.u64[16] = 0
    s.u64[17] = 0
  end
  wset(w, W_X, (p >> 48) & 65535)
  wset(w, W_Y, (p >> 32) & 65535)
  wm_configure(w, (p >> 16) & 65535, p & 65535)
  wm_screen_put(w, wm_screen_now())
  wset(w, W_MIN, 0)
endfn

; back to the library: the game stays open
fn mgh_lib
  s = static MDSW
  w = mgh_win()
  if w != 0
    mgh_rest(w)
  end
  s.u64[16] = 0
  s.u64[17] = 0
  gset(G_FOCUS, s.u64[9])
  xfade_start()
endfn

; to the desktop, and the game with it
fn mgh_desk
  s = static MDSW
  w = mgh_win()
  if w == 0
    ret
  end
  mgh_let(w)
  wm_raise(w)
  s.u64[3] = w
  mds_go(0)
endfn

fn mgh_end
  s = static MDSW
  w = mgh_win()
  if w != 0
    mgh_lib()
    wm_close(w)
  end
endfn

; what the shells may know: 0 how many controllers there are, 1 + a whether app a has a window (1 on the desktop, 2 held here),
; 399 the mode in front
fn mds_info k:i64 -> i64
  s = static MDSW
  if k == 399
    ret mds_cur()
  end
  if k <= 0
    ret s.u64[21]
  end
  w = wm_find(k - 1)
  if w == 0
    ret 0
  end
  ret 1 + mgh_held(w)
endfn

fn mgh_menu on:i64
  s = static MDSW
  s.u64[17] = on
  s.u64[18] = 0
endfn
fn mgh_open -> i64
  s = static MDSW
  ret s.u64[17]
endfn

fn mgh_do r:i64
  if r == 0
    mgh_menu(0)
  end
  if r == 1
    mgh_lib()
  end
  if r == 2
    mgh_desk()
  end
  if r == 3
    mgh_end()
  end
  if r == 5
    ; the messages (shell/notelist.p)
    mgh_menu(0)
    nl_toggle()
  end
endfn

fn mgh_vol d:i64
  ss_put(S_VOL, clamp(ss_get(S_VOL) + d, 0, 100))
endfn

; ---------------------------------------------------------------- drawing
; the button of the menu stands beside the way back, and the menu hangs under it at the left
fn mgh_lx -> i64
  ret MDS_X + MDS_S + 24 + utw(F_BTN, T_MG_LIB) + 62 + 10
endfn
fn mgh_px -> i64
  ret MG_MX
endfn
fn mgh_my -> i64
  ret MG_BAR + 16
endfn

fn mgh_bar w:i64
  fb = static FB
  W = gget(G_W)
  s = static MDSW
  sty(0, 0x1a0c11, 256)
  flat(fb, 0, 0, W, MG_BAR)
  sty(0, 0xffffff, 26)
  flat(fb, 0, MG_BAR - 1, W, 1)
  ; back to the library
  x = MDS_X + MDS_S + 24
  bw = utw(F_BTN, T_MG_LIB) + 62
  sty(19, 0xffffff, 30)
  flat(fb, x, 15, bw, 38)
  ic(85, x + 16, 25, 18, 0xffffff)
  r = t_btn(x + 42, 23, T_MG_LIB, 0xffffff)
  ux_hit(UX_MGB, x, 15, bw, 38)
  ; the menu
  lx = mgh_lx()
  al = 30
  if s.u64[17] != 0
    al = 70
  end
  sty(19, 0xffffff, al)
  flat(fb, lx, 15, 118, 38)
  for k 0 3
    sty(1, 0xffffff, 256)
    flat(fb, lx + 20, 27 + k * 6, 18, 2)
  end
  r = t_btn(lx + 50, 23, T_MG_MENU, 0xffffff)
  ux_hit(UX_MGB + 1, lx, 15, 118, 38)
  ; the game
  a = wget(w, W_APP)
  nw = utw(F_SUB, app_tk(a)) + 42
  nx = (W - nw) / 2
  icon(app_glyph(a), nx, 19, 30, app_purpose(a))
  r = utx(F_SUB, F_SUB_ASC, nx + 42, 18, app_tk(a), 0xffffff)
endfn

fn mgh_row_text r:i64 -> i64
  if r == 0
    ret T_MG_BACK
  end
  if r == 1
    ret T_MG_LIB
  end
  if r == 2
    ret T_MG_LEAVE
  end
  if r == 3
    ret T_MG_END
  end
  if r == 5
    ret T_MG_NOTES
  end
  ret T_MG_VOL
endfn

fn mgh_panel w:i64
  fb = static FB
  s = static MDSW
  W = gget(G_W)
  H = gget(G_H)
  sty(0, 0x08040a, 120)
  flat(fb, 0, MG_BAR, W, H - MG_BAR)
  x = mgh_px()
  y = mgh_my()
  h = 112 + MG_ROWS * MG_RH + 44
  sty(28, 0x000000, 70)
  flat(fb, x - 2, y + 3, MG_MW + 4, h + 4)
  sty(26, 0x2c141b, 252)
  flat(fb, x, y, MG_MW, h)
  ux_hit(UX_BLOCK, x, y, MG_MW, h)
  ; what is being played
  a = wget(w, W_APP)
  sty(18, 0xffffff, 24)
  flat(fb, x + 16, y + 16, MG_MW - 32, 76)
  tile(app_glyph(a), x + 28, y + 28, 52, app_purpose(a))
  r = t_small(x + 96, y + 26, T_MG_NOW, 0xd9c3c9)
  r = utx(F_ROWT, F_ROWT_ASC, x + 96, y + 48, app_tk(a), 0xffffff)
  ry = y + 104
  over = mgh_row_at(gget(G_MX), gget(G_MY))
  for k 0 MG_ROWS
    ink = 0xffffff
    sub = 0xd9c3c9
    if k == over
      if k != s.u64[18]
        sty(14, 0xffffff, 22)
        flat(fb, x + 16, ry, MG_MW - 32, MG_RH - 4)
      end
    end
    if k == s.u64[18]
      sty(14, 0xffffff, 256)
      flat(fb, x + 16, ry, MG_MW - 32, MG_RH - 4)
      ink = 0x1a0c10
      sub = 0x5a3a42
    end
    gy = (MG_RH - 4 - 22) / 2
    k2 = 0
    if k == 1
      k2 = T_MG_LIBN
    end
    if k == 2
      k2 = T_MG_LEAVEN
    end
    if k2 != 0
      gy = 6
      r = t_small(x + 34, ry + 29, k2, sub)
    end
    r = t_btn(x + 34, ry + gy, mgh_row_text(k), ink)
    if k == 4
      v = clamp(ss_get(S_VOL), 0, 100)
      sty(4, ink, 60)
      flat(fb, x + 130, ry + 23, 220, 8)
      if v > 0
        sty(4, ink, 256)
        flat(fb, x + 130, ry + 23, imax(220 * v / 100, 8), 8)
      end
      sty(8, ink, 256)
      disc(fb, x + 130 + 220 * v / 100, ry + 27, 8)
    end
    ux_hit(UX_MGR + k, x + 16, ry, MG_MW - 32, MG_RH - 4)
    ry += MG_RH
  end
  r = t_small(x + (MG_MW - utw(F_SMALL, T_MG_HOW)) / 2, ry + 8, T_MG_HOW, 0xd9c3c9)
endfn

; the row of the menu at x, y, or -1
fn mgh_row_at x:i64 y:i64 -> i64
  if mgh_open() == 0
    ret 0 - 1
  end
  dx = x - mgh_px() - 16
  dy = y - mgh_my() - 104
  if dx < 0
    ret 0 - 1
  end
  if dx >= MG_MW - 32
    ret 0 - 1
  end
  if dy < 0
    ret 0 - 1
  end
  r = dy / MG_RH
  if r >= MG_ROWS
    ret 0 - 1
  end
  ret r
endfn

; the whole screen while a game is in front of its shell
fn mgh_draw w:i64
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  mgh_fit(w)
  sty(0, th_field(), 256)
  flat(fb, 0, MG_BAR, W, H - MG_BAR)
  r = apps_draw(w, 0, MG_BAR - TITLEH, W, H - MG_BAR + TITLEH, wget(w, W_APP))
  mgh_bar(w)
  if mgh_open() != 0
    mgh_panel(w)
  end
endfn

; ---------------------------------------------------------------- keys, presses, controllers
; a key while game w is in front. The Super key is the menu's here; everything else the game's
fn mgh_key w:i64 c:i64 mods:i64
  s = static MDSW
  if c == K_SUPER
    mgh_menu(1 - mgh_open())
    ret
  end
  if c >= 253
    ret
  end
  if (mods & 1) != 0
    ret
  end
  if c == 204
    if (mods & 2) != 0
      mgh_end()
      ret
    end
  end
  if mgh_open() == 0
    apps_key(w, c, mods)
    ret
  end
  r = s.u64[18]
  if c == 27
    mgh_menu(0)
  end
  if c == 202
    s.u64[18] = (r + MG_ROWS - 1) % MG_ROWS
  end
  if c == 203
    s.u64[18] = (r + 1) % MG_ROWS
  end
  if c == 9
    s.u64[18] = (r + 1) % MG_ROWS
  end
  if r == 4
    if c == 200
      mgh_vol(0 - 5)
    end
    if c == 201
      mgh_vol(5)
    end
  end
  ; Enter is 10 from a keyboard and 13 from the simulator's script
  if c == 10
    c = 13
  end
  if c == 13
    mgh_do(r)
  end
endfn

fn mgh_click w:i64 x:i64 y:i64
  s = static MDSW
  if y < MG_BAR
    if y >= 15
      if y < 53
        if x >= mgh_lx()
          if x < mgh_lx() + 118
            mgh_menu(1 - mgh_open())
            ret
          end
        end
        bx = MDS_X + MDS_S + 24
        if x >= bx
          if x < bx + utw(F_BTN, T_MG_LIB) + 62
            mgh_lib()
            ret
          end
        end
      end
    end
    mgh_menu(0)
    ret
  end
  if mgh_open() == 0
    apps_click(w, x, y)
    ret
  end
  r = mgh_row_at(x, y)
  if r < 0
    ; beside the panel: it goes
    if x > mgh_px() + MG_MW
      mgh_menu(0)
    end
    ret
  end
  s.u64[18] = r
  if r == 4
    v = (x - mgh_px() - 130) * 100 / 220
    if v >= 0 - 6
      if v <= 106
        ss_put(S_VOL, clamp(v, 0, 100))
      end
    end
    ret
  end
  mgh_do(r)
endfn

; one key of a controller for what is in front: g is the game, or 0 for a shell or the list of modes
fn mgh_pad_key g:i64 c:i64
  mds_typed()
  if gget(G_MENU) == 9
    g = 0
  end
  if g != 0
    if mgh_open() == 0
      ; the games know a keyboard: H is a hint, U takes a move back (docs/GAMES.md)
      if c == K_PADX
        c = 104
      end
      if c == K_PADY
        c = 117
      end
      if c == K_PADL
        ret
      end
      if c == K_PADR
        c = 9
      end
    end
  end
  shell_key(c, 0)
endfn

; what one controller holds, as kernel/pad.p lays it out, as buttons alone: the left stick counts as the cross
fn mgh_cross st:i64 -> i64
  k = st & 0xffff
  sx = ((st >> 32) & 255 ^ 128) - 128
  sy = ((st >> 40) & 255 ^ 128) - 128
  if sx < 0 - 70
    k = k | 0x1000
  end
  if sx > 70
    k = k | 0x2000
  end
  if sy < 0 - 70
    k = k | 0x400
  end
  if sy > 70
    k = k | 0x800
  end
  ret k
endfn

; the buttons all controllers together hold now, and how many controllers there are. In a mode they move about as the arrow keys do;
; on the desktop, and in a game that reads them itself, they do nothing here but the middle button
fn mds_pads k:i64 n:i64
  s = static MDSW
  s.u64[21] = n
  was = s.u64[19]
  now = mo_clock()
  s.u64[19] = k
  if gget(G_STAGE) != ST_DESK
    ret
  end
  new = k & (was ^ 0xffff)
  if new != 0
    s.u64[20] = now + 420
  else
    ; a direction that is held goes on
    if (k & 0x3c00) != 0
      if now >= s.u64[20]
        new = k & 0x3c00
        s.u64[20] = now + 110
      end
    end
  end
  if new == 0
    ret
  end
  g = mgh_on()
  if (new & 0x4080) != 0
    ; the middle button or Start: the menu of the game, or the list of modes
    if gf_win() == 0
      gset(G_MENU, 0)
      if g != 0
        mgh_menu(1 - mgh_open())
      else
        if (new & 0x4000) != 0
          mds_list(1 - mds_open())
        end
      end
    end
    ret
  end
  if mds_busy() == 0
    ret
  end
  if g != 0
    if mgh_open() + mds_open() + gget(G_MENU) == 0
      if gf_slot(g) != 0
        ret
      end
    end
  end
  if (new & 0x400) != 0
    mgh_pad_key(g, 202)
  end
  if (new & 0x800) != 0
    mgh_pad_key(g, 203)
  end
  if (new & 0x1000) != 0
    mgh_pad_key(g, 200)
  end
  if (new & 0x2000) != 0
    mgh_pad_key(g, 201)
  end
  if (new & 1) != 0
    mgh_pad_key(g, 10)
  end
  if (new & 2) != 0
    mgh_pad_key(g, 27)
  end
  if (new & 4) != 0
    mgh_pad_key(g, K_PADX)
  end
  if (new & 8) != 0
    mgh_pad_key(g, K_PADY)
  end
  if (new & 16) != 0
    mgh_pad_key(g, K_PADL)
  end
  if (new & 32) != 0
    mgh_pad_key(g, K_PADR)
  end
endfn
