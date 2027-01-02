; apps/sdk.p: the NeOS app SDK, written in compact P-Type (lowered by `p op`, see tools/build_sim.sh).
; An app is four handlers the shell calls, dispatched by app id in apps/apps.p:
;     <app>_draw  win x y w h     draw into the frame; register hit regions while drawing
;     <app>_click win hit x y     a click landed on region `hit` (0 = background) at window-relative x y
;     <app>_key   win c mods      the focused window got a key
;     <app>_tick  win             once per shell tick, for apps that animate or sample
; State lives in per-window cells (as_get / as_set) or in the app's own static buffers; the framework
; counts on uW (lib/uw.p, the uP widget logic) for hit regions, the line editor, lists and number text,
; and on uP (lib/up.p) for the app lifecycle. Drawing uses lib/fx.p through `sty` and `flat` from the shell.
; See docs/APPS.md.
; NAPPS, one more than the highest app number, is made by tools/genapps.py (build/appreg.p): apps in folders of their own (pkg/) count too
const A_START 0
const A_FILES 1
const A_BROWSER 2
const A_TERM 3
const A_SET 4
const A_EDIT 5
const A_VEGA 6
const A_CALC 7
const A_IMG 8
const A_TASK 9
; the panels (apps/panels.p); VEGA is one too
const A_HIVE 10
const A_RES 11
const A_JEPA 12
const A_DEV 13
const A_PERS 14
const A_CTL 15
const A_NOTE 16
const A_CAL 17
const A_MIX 18
const A_DISK 19
const A_STUDIO 20
const A_CHECK 21
const A_BOX 22
; the window of a long file job (apps/fileop.p). It is not an app to start: the lists of apps end at NAPPS
const A_MOVE 23
; per-window state: 128 cells each, 16 windows
static AST 16384
; persistent settings (Settings app, read by the shell): 64 cells
static SETS 512
const S_DARK 0
const S_ACC 1
const S_BRIGHT 2
const S_VOL 3
; 4 is free: it was a switch for a radio NeOS cannot drive
const S_PRIV 5      ; privacy mode (apps/priv.p): 4096 (so that what an old NeOS kept here means off) | 1 on | 1 << kind for each kind left uncovered
const S_NOTIF 6
const S_WIPE 7
const S_WIPEN 8
const S_TELEM 9
const S_REDUCE 10
const S_VEGA 11
const S_LOCK 12
const S_CONTRAST 13
const S_BIGTEXT 14
const S_NIGHT 15
const S_CLOCK24 16
const S_THEME 17
const S_RES 18
const S_AUTO 19     ; System mode: light by day, dark by night
const S_PANEL 20    ; 20..26: how each panel was left (pn_cell in panels.p)
const S_MUTE 27     ; no sound at all
const S_SYSVOL 28   ; how loud the sounds of NeOS itself are, 0 to 100
const S_TABSIDE 39  ; where the tabs of an app stand (shell/tabside.p): 0 on top, 1 at the side, 2 there and folded; two bits each for Text Editor, Files, Settings, Browser
const S_WALLPIC 40  ; the picture file shown as the desktop's background, 0 for the theme's own (shell/wallpic.p)
const S_WALLNAME 41 ; what that file's path adds up to: file numbers are handed out anew at every start (wall_find)
const S_NOTILES 42  ; 1: no tiles on the desktop (shell/tiles.p)
const S_FOCUS 43    ; Focus: how it stands and until when (shell/notepop.p); S_NOTIF holds the other choices about messages, a bit each (nsrc_opt in shell/notes.p)
const S_SOON 44     ; Settings also shows what waits for something (apps/setpages.p)
const S_PERSIST 45  ; what comes back after something was closed: 0 always, 1 only after a restart, 2 never (shell/session.p)
const S_LEARN 46    ; drivers that learn (shell/smartdrv.p): bit 0 learning is off, above it how often "forget" was asked for
const S_KEPT 47     ; cells 0..46 are kept on the drive
const S_INIT 63
const APP_CARD 8
; widget context (cells in AX): the window being drawn, a one-shot "hot" look and a one-shot key kind
static AX 64
const X_WIN 0
const X_HOT 1
const X_KIND 2
const IC_FILE 0
const IC_DIR 1

fn as_get id:i64 k:i64 -> i64
  t = static AST
  ret t.u64[id * 128 + k]
endfn

fn as_set id:i64 k:i64 v:i64
  t = static AST
  t.u64[id * 128 + k] = v
endfn

fn ss_get k:i64 -> i64
  t = static SETS
  ret t.u64[k]
endfn

; marble is pale stone: dark mode would put pale text on it, so whoever asks (a button, a menu, an agent's look) gets the light one.
; The soda room has both lights (apps/alive.p)
fn ss_put k:i64 v:i64
  t = static SETS
  ; Lava plasma (1) was the lamp with lava in it. The lamp now holds soda, so whoever asks for 1 gets Soda Fluid
  if k == S_THEME
    if v == 1
      v = 3
    end
  end
  if k == S_DARK
    if t.u64[S_THEME] == 2
      v = 0
    end
  end
  t.u64[k] = v
  if k == S_ACC
    lk_acc_off()
  end
  if k == S_THEME
    if v == 2
      t.u64[S_DARK] = 0
    end
  end
endfn

; Soda Fluid (theme 3, docs/DESIGN.md section 0): a pale room, pale frost and dark writing on every screen, also before the desktop
fn th_soda -> i64
  ; in dark mode the same room stands in the dark (apps/alive.p): then glass is smoky and writing pale, as over the lava
  if st_dark() != 0
    ret 0
  end
  if ss_get(S_THEME) == 3
    ret 1
  end
  ; setup, sign-in, the installer and start-up stand in the soda room whatever the theme: the other backgrounds are for the desktop
  if gget(G_STAGE) != ST_DESK
    ret 1
  end
  ret 0
endfn
; what stands behind large writing on the wallpaper to lift it: a dark echo over the lava, a pale one in the room
fn wall_back -> i64
  if th_soda() != 0
    ret lc_tint(0xfffaf9)
  end
  if st_dark() != 0
    ret lc_tint(0x0b0a0a)
  end
  ret lc_tint(0x14050a)
endfn
; writing and glyphs that stand on the wallpaper's shade or on smoky glass: white over the lava, ink in the pale room
fn on_wall c:i64 -> i64
  if th_soda() == 0
    ret c
  end
  if c == 0xffffff
    ret lc_ink(0x300f12, 0xf7f1f1)
  end
  ret lc_ink(0x664850, 0xf7f1f1)
endfn

fn sets_init
  t = static SETS
  if t.u64[S_INIT] != 0
    ret
  end
  t.u64[S_INIT] = 1
  t.u64[S_ACC] = 0
  t.u64[S_THEME] = 3
  t.u64[S_ACC] = 9
  t.u64[S_DARK] = 0
  t.u64[S_BRIGHT] = 100
  t.u64[S_VOL] = 60
  t.u64[S_SYSVOL] = 70
  t.u64[S_NOTIF] = 1
  t.u64[S_WIPE] = 0
  t.u64[S_WIPEN] = 10
  t.u64[S_TELEM] = 0
  t.u64[S_VEGA] = 1
  t.u64[S_SOON] = 1
endfn

; contrast of two colours in tenths: 45 is what text needs
fn lk_contrast a:i64 b:i64 -> i64
  x = lk_lum(a) + 500
  y = lk_lum(b) + 500
  ret imax(x, y) * 10 / imin(x, y)
endfn

; luminance times 10000, with the screen's curve taken as x^2.2 between x^2 and x^3
fn lk_ch c:i64 -> i64
  c = c * 1000 / 255
  s = c * c / 1000
  q = s * c / 1000
  ret (s * 8 + q * 2) / 10
endfn

fn lk_lum c:i64 -> i64
  ret (lk_ch((c >> 16) & 255) * 2126 + lk_ch((c >> 8) & 255) * 7152 + lk_ch(c & 255) * 722) / 1000
endfn

; ---------------------------------------------------------------- theme
fn th_dark -> i64
  ret st_dark()
endfn

fn th_ink -> i64
  v = lk(LK_INK)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret lc_ink(0xf5f1ee, 0x171615)
  end
  ret lc_ink(0x300f12, 0xf7f1f1)
endfn

fn th_muted -> i64
  v = lk(LK_MUTED)
  if v >= 0
    ret v
  end
  if ss_get(S_CONTRAST) != 0
    ret th_ink()
  end
  if st_dark() != 0
    ret lc_ink(0xbdb5b0, 0x171615)
  end
  ret lc_ink(0x664850, 0xf7f1f1)
endfn

fn th_line -> i64
  v = lk(LK_LINE)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret lc_tint(0x3d3936)
  end
  ret lc_tint(0xebd5da)
endfn

; the content card behind every app: light or dark glass
fn th_card -> i64
  v = lk(LK_CARD)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret lc_tint(0x171615)
  end
  ret lc_tint(0xf7f1f1)
endfn

fn th_card_a -> i64
  v = lk(LK_CARD_OPACITY)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret 246
  end
  ret 246
endfn

; the accent as it is now: what was chosen, and fuller while NeOS sounds (apps/alive.p)
fn th_acc -> i64
  ret lc_acc()
endfn
; the accent as it was chosen: a look's, or one of the ten by number
fn th_acc0 -> i64
  v = lk(LK_ACCENT)
  if v >= 0
    ret v
  end
  ret th_acc_n(ss_get(S_ACC))
endfn
fn th_acc_n a:i64 -> i64
  c = 0xc8102e
  if a == 1
    c = 0xa85a00
  end
  if a == 2
    c = 0x1f66c8
  end
  if a == 3
    c = 0x1f7a40
  end
  if a == 4
    c = 0x7b3fc4
  end
  if a == 5
    c = 0x5b6472
  end
  if a == 6
    c = 0x8a6212
  end
  if a == 7
    c = 0xb4471f
  end
  if a == 8
    c = 0xc8102e
  end
  if a == 9
    c = 0xc43d4e
  end
  ret c
endfn

; accent-coloured words: the accent, lifted on dark and deepened on light so it reads as text (docs/DESIGN.md)
fn th_acc_text -> i64
  if st_dark() != 0
    ret mix(th_acc(), 0xffffff, 115)
  end
  ret mix(th_acc(), 0x000000, 40)
endfn

; a colour between the card and the ink of a look that has a card of its own, or -1: then the theme's is used
fn th_from n:i64 -> i64
  v = lk(LK_CARD)
  if v < 0
    ret v
  end
  ret mix(v, th_ink(), n)
endfn
; the look's corners: what is r round by itself (buttons, fields, cards), in a box h high; and a window's sheet, 14 by itself
fn th_r r:i64 h:i64 -> i64
  c = lk(LK_CORNER)
  if c < 0
    ret r
  end
  ret imin(r * c / 8, h / 2)
endfn
fn th_wr -> i64
  ret clamp(th_r(14, 48), 0, 16)
endfn
; the one filled button: the accent, or the look's own colour for it
fn th_btn -> i64
  v = lk(LK_BUTTON)
  if v >= 0
    ret v
  end
  ret th_acc()
endfn

; the edge of an input, 3:1 or better against the card
fn th_outline -> i64
  v = th_from(150)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret lc_tint(0x8c8580)
  end
  ret lc_tint(0x9a7f86)
endfn

; purpose colours (docs/DESIGN.md, section 6): what a thing is for, the same everywhere
const PU_VIOLET 0
const PU_BLUE 1
const PU_GREEN 2
const PU_AMBER 3
const PU_ROSE 4
const PU_SLATE 5
const PU_TEAL 6
const PU_YELLOW 7
; k: 0 tint, 1 bar, 2 ink, 3 tint on dark, 4 ink on dark
fn pu_col p:i64 k:i64 -> i64
  t = static PUT
  if t.u32[0] == 0
    pu_row(0, 0xe8e2f8, 0x8e87ec, 0x5b3fb0)
    pu_dark(0, 0x352c52, 0xc9bbff)
    pu_row(1, 0xd9eaf8, 0x5ea5e0, 0x1d5c9e)
    pu_dark(1, 0x1f3850, 0xa9d2fa)
    pu_row(2, 0xdaf1e3, 0x6db788, 0x1b6b47)
    pu_dark(2, 0x1d3f30, 0x9ee0bd)
    pu_row(3, 0xfae6cc, 0xe5995d, 0x8a4b08)
    pu_dark(3, 0x4a3218, 0xffcb94)
    pu_row(4, 0xf9dad9, 0xda6e77, 0xa3283a)
    pu_dark(4, 0x432a2c, 0xffb3b8)
    pu_row(5, 0xd9dfe6, 0x7a8796, 0x43505f)
    pu_dark(5, 0x323a44, 0xc3ceda)
    pu_row(6, 0xd3ede7, 0x60a496, 0x1f5f57)
    pu_dark(6, 0x1d3d39, 0x9fdcd1)
    pu_row(7, 0xfcebc8, 0xe4ae47, 0x7a5208)
    pu_dark(7, 0x463613, 0xf7d48b)
  end
  ret t.u32[p * 5 + k]
endfn
static PUT 192
fn pu_row p:i64 a:i64 b:i64 c:i64
  t = static PUT
  t.u32[p * 5] = a
  t.u32[p * 5 + 1] = b
  t.u32[p * 5 + 2] = c
endfn
fn pu_dark p:i64 a:i64 b:i64
  t = static PUT
  t.u32[p * 5 + 3] = a
  t.u32[p * 5 + 4] = b
endfn
; the fill of a card or chip, a progress bar or graph, and the words and glyphs on that fill, in the current mode
fn pu_tint p:i64 -> i64
  if st_dark() != 0
    ret pu_col(p, 3)
  end
  ret pu_col(p, 0)
endfn
fn pu_bar p:i64 -> i64
  ret pu_col(p, 1)
endfn
fn pu_ink p:i64 -> i64
  if st_dark() != 0
    ret pu_col(p, 4)
  end
  ret pu_col(p, 2)
endfn
; what each app is for
fn app_purpose a:i64 -> i64
  if a >= APP_FIRST_PKG
    ret pkg_purpose(a)
  end
  if a == A_VEGA
    ret PU_VIOLET
  end
  if a == A_MOVE
    ret PU_AMBER
  end
  if a == A_BROWSER
    ret PU_BLUE
  end
  if a == A_TERM
    ret PU_GREEN
  end
  if a == A_CALC
    ret PU_TEAL
  end
  if a == A_TASK
    ret PU_GREEN
  end
  if a == A_FILES
    ret PU_AMBER
  end
  if a == A_EDIT
    ret PU_YELLOW
  end
  if a == A_NOTE
    ret PU_YELLOW
  end
  if a == A_MIX
    ret PU_VIOLET
  end
  if a == A_DISK
    ret PU_SLATE
  end
  if a == A_STUDIO
    ret PU_GREEN
  end
  if a == A_CHECK
    ret PU_TEAL
  end
  if a == A_BOX
    ret PU_AMBER
  end
  if a == A_SET
    ret PU_SLATE
  end
  if a == A_CTL
    ret PU_SLATE
  end
  if a == A_RES
    ret PU_GREEN
  end
  if a == A_JEPA
    ret PU_GREEN
  end
  if a == A_DEV
    ret PU_BLUE
  end
  ret PU_ROSE
endfn

; the glyph of an app in shell/icons.p
fn app_glyph a:i64 -> i64
  if a >= APP_FIRST_PKG
    ret pkg_glyph(a)
  end
  if a == A_START
    ret 32
  end
  if a == A_MOVE
    ret 1
  end
  if a == A_HIVE
    ret 73
  end
  if a == A_NOTE
    ret 62
  end
  if a == A_CAL
    ret 63
  end
  if a == A_MIX
    ret 67
  end
  if a == A_DISK
    ret 66
  end
  if a == A_STUDIO
    ret 77
  end
  if a == A_CHECK
    ret 109
  end
  if a == A_BOX
    ret 125
  end
  if a >= A_HIVE
    ret a + 33
  end
  ret a
endfn

; the top and bottom colour of a tile, one row for each purpose (docs/DESIGN.md, section 7)
static TLT 64
fn tile_col p:i64 k:i64 -> i64
  t = static TLT
  if t.u32[0] == 0
    t.u32[0] = 0xf3e6fe
    t.u32[1] = 0xe0cbf5
    t.u32[2] = 0xdff1fd
    t.u32[3] = 0xbdd9f3
    t.u32[4] = 0xdff5e9
    t.u32[5] = 0xc2e9d4
    t.u32[6] = 0xfef2e0
    t.u32[7] = 0xfdd9b0
    t.u32[8] = 0xfde2de
    t.u32[9] = 0xf8c4bc
    t.u32[10] = 0xe2e6ec
    t.u32[11] = 0xc3cdd9
    t.u32[12] = 0xd9f1eb
    t.u32[13] = 0xbfded7
    t.u32[14] = 0xfff2dc
    t.u32[15] = 0xfbe0b6
  end
  ret t.u32[p * 2 + k]
endfn

; which of the 3D pictures a box of side s takes: 0 20 px, 1 24, 2 28, 3 34, 4 40, 5 64 (tools/mkassets.py I3D_SIZES)
fn i3d_k s:i64 -> i64
  if s < 22
    ret 0
  end
  if s < 30
    ret 1
  end
  if s < 36
    ret 2
  end
  if s < 42
    ret 3
  end
  if s < 60
    ret 4
  end
  ret 5
endfn

; the side of the pictures of size class k
fn i3d_px k:i64 -> i64
  if k == 0
    ret 20
  end
  if k == 1
    ret 24
  end
  if k == 2
    ret 28
  end
  if k == 3
    ret 34
  end
  if k == 4
    ret 40
  end
  ret 64
endfn

; where glyph g's 3D picture for size class k is in the asset pack, or 0
fn i3d_at g:i64 k:i64 -> i64
  if g < 0
    ret 0
  end
  if g >= I3D_GLYPHS
    ret 0
  end
  if k < 0
    ret 0
  end
  a = static ASSETS
  ret a.u32[I3D_TAB / 4 + k * I3D_GLYPHS + g]
endfn

; glyph g's 3D picture alone, in the middle of a box of side s. Returns 0 and draws nothing when g has none.
fn icon3d g:i64 x:i64 y:i64 s:i64 -> i64
  k = i3d_k(s)
  o = i3d_at(g, k)
  if o == 0
    if k == 5
      k = 4
      o = i3d_at(g, k)
    end
  end
  if o == 0
    ret 0
  end
  px = i3d_px(k)
  img(o, x + (s - px) / 2, y + (s - px) / 2, px, px, 256)
  ret 1
endfn

; the Soda Fluid tile: pale frost with a light edge and a small rose shadow, the 3D picture at nine tenths of it.
; Under 30 px a tile would leave the picture no room, so the picture stands alone. Returns 0 and draws nothing when g has no picture.
fn tile3d_o g:i64 x:i64 y:i64 s:i64 ov:i64 -> i64
  if i3d_at(g, i3d_k(s)) == 0
    if s < 60
      ret 0
    end
    if i3d_at(g, 4) == 0
      ret 0
    end
  end
  if s < 30
    if ov != 0
      px = i3d_px(i3d_k(s))
      img(ov, x + (s - px) / 2, y + (s - px) / 2, px, px, 256)
      ret 1
    end
    ret icon3d(g, x, y, s)
  end
  fb = static FB
  r = s / 4
  drop = lc_tint(0x8c3c46)
  edge = lc_tint(0xe6d3d6)
  face = lc_tint(0xfff8f7)
  lit = 0xfffdfd
  if st_dark() != 0
    ; in the dark a tile is a lighter pane of the same dark glass, so that the picture is what shines and not the tile
    drop = 0x000000
    edge = th_edge()
    face = th_field()
    lit = lc_tint(0x3a3634)
    if lk(LK_CARD) >= 0
      lit = th_from(34)
    end
  end
  sty(r, drop, 26)
  flat(fb, x - 1, y + 1, s + 2, s + 2)
  flat(fb, x, y + 2, s, s)
  sty(r, edge, 256)
  flat(fb, x, y, s, s)
  sty(r - 1, face, 256)
  flat(fb, x + 1, y + 1, s - 2, s - 2)
  sty(r - 1, lit, 256)
  flat(fb, x + 1, y + 1, s - 2, s / 2)
  sty(r - 1, face, 256)
  flat(fb, x + 1, y + 3, s - 2, s - 4)
  if ov != 0
    px = i3d_px(i3d_k(s))
    img(ov, x + (s - px) / 2, y + (s - px) / 2, px, px, 256)
    ret 1
  end
  ret icon3d(g, x, y, s)
endfn

fn tile3d g:i64 x:i64 y:i64 s:i64 -> i64
  ret tile3d_o(g, x, y, s, 0)
endfn


; a soft square with a filled icon: its colour hints at what it is for. Lighter at the top, a light rim, a small shadow
fn tile g:i64 x:i64 y:i64 s:i64 p:i64
  fb = static FB
  top = tile_col(p, 0)
  low = tile_col(p, 1)
  r = s / 4
  if ss_get(S_REDUCE) == 0
    lf = static TLIFT
    h = imax(tile_hover(x, y, s), lf.u64[0])
    up = 0
    if s >= 30
      up = h * 3 / 256
    end
    up += lf.u64[1]
    lf.u64[0] = 0
    lf.u64[1] = 0
    if tile3d_o(g, x, y - up, s, tile_frame(g, glyph_app(g), h, i3d_k(s))) != 0
      ret
    end
  end
  if tile3d(g, x, y, s) != 0
    ret
  end
  sty(r, 0x30121a, 18)
  flat(fb, x - 1, y + 1, s + 2, s + 1)
  flat(fb, x, y + 1, s, s)
  sty(r, mix(top, 0xffffff, 150), 256)
  flat(fb, x, y, s, s)
  if g == 62
    sty(r, 0xf3b06c, 256)
    flat(fb, x, y, s, s)
    top = 0xfeeccd
  end
  at = 1
  if g == 62
    at = s / 4
  end
  n = 12
  for k 0 n
    d = at + (s - at) * k / 16
    sty(imin(r, (s - d) / 2), mix(top, low, k * 256 / (n - 1)), 256)
    flat(fb, x, y + d, s, s - d)
  end
  if g == 62
    sty(0, top, 256)
    flat(fb, x, y + at, s, s / 6)
    g = 74
  end
  if icf(g, x + s / 10, y + s / 10, s * 4 / 5, mix(top, 0xffffff, 60)) == 0
    ic(g, x + s / 5, y + s / 5, s * 3 / 5, pu_col(p, 2))
  end
endfn

; an app's tile, the same everywhere
fn app_tile a:i64 x:i64 y:i64 s:i64
  tile(app_glyph(a), x, y, s, app_purpose(a))
endfn

; the app whose tile shows glyph g, or 0
fn glyph_app g:i64 -> i64
  for a 1 APP_FIRST_PKG
    if app_glyph(a) == g
      ret a
    end
  end
  ret pkg_of_glyph(g)
endfn

; how far the tile at (x, y) has come up under the pointer, 0 to 256: up in about 160 ms, down in about 240, by the motion clock.
; One small table for every tile on the screen, by where the tile is.
static THOV 4096
; for the next tile only: how far it is to look as if the pointer were on it (0 to 256), and how many pixels it is lifted
static TLIFT 16
fn tile_hover x:i64 y:i64 s:i64 -> i64
  t = static THOV
  key = ((x & 0x7fff) << 15) | (y & 0x7fff)
  now = mo_clock() & 0x3fffffff
  ; its own slot: the one that holds this place, else the first of eight that nobody has drawn for a second
  h0 = (x * 31 + y * 131 + (x >> 5)) & 255
  i = 0 - 1
  free = 0 - 1
  for j 0 8
    q = ((h0 + j) & 255) * 4
    if i < 0
      if t.u32[q] == key + 1
        i = q
      end
      if free < 0
        if t.u32[q] == 0
          free = q
        end
        if ((now - t.u32[q + 2]) & 0x3fffffff) > 1000
          free = q
        end
      end
    end
  end
  p = 0
  dt = 0
  if i < 0
    i = free
    if i < 0
      ret 0
    end
  else
    p = t.u32[i + 1]
    dt = (now - t.u32[i + 2]) & 0x3fffffff
    if dt > 400
      dt = 400
      p = 0
    end
  end
  mx = gget(G_MX)
  my = gget(G_MY)
  over = 0
  if mx >= x - 4
    if mx < x + s + 4
      if my >= y - 6
        if my < y + s + 6
          over = 1
        end
      end
    end
  end
  if over != 0
    p = imin(256, p + dt * 256 / 160)
  else
    p = imax(0, p - dt * 256 / 240)
  end
  t.u32[i] = key + 1
  t.u32[i + 1] = p
  t.u32[i + 2] = now
  ret p
endfn

; the moving frame of glyph g at size class k, or 0 for the still picture: two frames as the pointer comes over it (h, 0 to 256),
; then, in the dock (class 3) while app a is the window in front, four frames in a loop, five a second. a 0: no app
fn tile_frame g:i64 a:i64 h:i64 k:i64 -> i64
  if g < 0
    ret 0
  end
  if g >= I3D_GLYPHS
    ret 0
  end
  if k < 1
    ret 0
  end
  if k > 4
    ret 0
  end
  as = static ASSETS
  b = I3D_ATAB / 4 + ((k - 1) * I3D_GLYPHS + g) * I3D_AFRAMES
  if h >= 200
    ret as.u32[b + 1]
  end
  if h >= 70
    ret as.u32[b]
  end
  if a != 0
    if k == 3
      id = wm_find(a)
      if id != 0
        if id == gget(G_FOCUS)
          ret as.u32[b + 2 + ((mo_clock() / 200) & 3)]
        end
      end
    end
  end
  ret 0
endfn

; ---------------------------------------------------------------- text
fn fasc f:i64 -> i64
  if f == F_BODY
    ret F_BODY_ASC
  end
  if f == F_SMALL
    ret F_SMALL_ASC
  end
  if f == F_ROWT
    ret F_ROWT_ASC
  end
  if f == F_MONO
    ret F_MONO_ASC
  end
  if f == F_MONO2
    ret F_MONO2_ASC
  end
  if f == F_TERM13
    ret F_TERM13_ASC
  end
  if f == F_TERM22
    ret F_TERM22_ASC
  end
  if f == F_TERM18
    ret F_TERM18_ASC
  end
  if f == F_H2
    ret F_H2_ASC
  end
  if f == F_H1
    ret F_H1_ASC
  end
  if f == F_BTN
    ret F_BTN_ASC
  end
  if f == F_SUB
    ret F_SUB_ASC
  end
  if f == F_TINY
    ret F_TINY_ASC
  end
  if f == F_SUB2
    ret F_SUB2_ASC
  end
  if f == F_TITLE
    ret F_TITLE_ASC
  end
  if f == F_WORD
    ret F_WORD_ASC
  end
  ret F_BODY_ASC
endfn

; widget context: the window a handler is working for; one-shot hot and kind flags for the next widget
fn cw_set win:i64
  a = static AX
  a.u64[X_WIN] = win
endfn

fn cw -> i64
  a = static AX
  ret a.u64[X_WIN]
endfn

fn hot_set v:i64
  a = static AX
  a.u64[X_HOT] = v
endfn

fn hot_take -> i64
  a = static AX
  v = a.u64[X_HOT]
  a.u64[X_HOT] = 0
  ret v
endfn

fn kind_set v:i64
  a = static AX
  a.u64[X_KIND] = v
endfn

fn kind_take -> i64
  a = static AX
  v = a.u64[X_KIND]
  a.u64[X_KIND] = 0
  ret v
endfn

fn sel_flag a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  ret 0
endfn

; pack width and colour into one argument (fit) and radius, colour and opacity (pk): P-Type calls take 6 argument slots
fn fit w:i64 col:i64 -> i64
  ret (w << 24) | col
endfn

fn pk r:i64 col:i64 a:i64 -> i64
  ret (r << 40) | (a << 24) | col
endfn

; ---------------------------------------------------------------- text
; Privacy mode covers words before they are drawn. NeOS's own words (dk, and what is drawn with pm_raw on) are never covered; all others
; are somebody's: an app that forgets to say which it has hides too much, never too little. apps/priv.p says when.
; 0 words are being covered, 1 these are NeOS's own
static PVMS 16
fn pm_raw v:i64 -> i64
  s = static PVMS
  was = s.u64[1]
  s.u64[1] = v
  ret was
endfn
fn pm_cover v:i64 -> i64
  s = static PVMS
  was = s.u64[0]
  s.u64[0] = v
  ret was
endfn
fn pm_now -> i64
  s = static PVMS
  if s.u64[1] != 0
    ret 0
  end
  ret s.u64[0]
endfn
; a number by itself, a time, a size: 14, 9:41 AM, 62%, 4.1 GB. Nine letters at most, so no telephone number
fn pm_plain s:buf -> i64
  n = len(s)
  if n > 9
    ret 0
  end
  had = 0
  for i 0 n
    c = s[i]
    ok = 0
    if c - 48 u< 10
      ok = 1
      had = 1
    end
    if c >= 32
      if c < 48
        ok = 1
      end
    end
    if c == 58
      ok = 1
    end
    if had != 0
      if c == 65
        ok = 1
      end
      if c == 66
        ok = 1
      end
      if c == 71
        ok = 1
      end
      if c == 75
        ok = 1
      end
      if c == 77
        ok = 1
      end
      if c == 80
        ok = 1
      end
      if c == 84
        ok = 1
      end
    end
    if ok == 0
      ret 0
    end
  end
  ret 1
endfn
; the cover of a line of words that has room for `room` pixels (0: not known). It is as wide for every word, and returns that width
fn pm_bar f:i64 x:i64 y:i64 room:i64 -> i64
  a = fasc(f)
  w = a * 9
  if room > 0
    w = imin(w, room)
  end
  rrect(x, y + a / 4, w, a, pk(imin(a / 3, 6), mix(th_card(), th_ink(), 76), 256))
  ret w
endfn
; draw s with its top at y; returns the width
fn dt f:i64 x:i64 y:i64 s:buf col:i64 -> i64
  if pm_now() != 0
    if pm_plain(s) == 0
      ret pm_bar(f, x, y, 0)
    end
  end
  pc = cw() * 128 + 127
  a = static AST
  a.u64[pc] = a.u64[pc] + len(s) * 140
  yy = y + fasc(f)
  ret tbuf(f, x, yy, s, col)
endfn

fn dtw f:i64 s:buf -> i64
  ret tbuf_w(f, s)
endfn

static DTD 8
; draw at most (wc >> 24) pixels of s in colour wc & 0xffffff: cuts, never wraps
fn dtf f:i64 x:i64 y:i64 s:buf wc:i64 -> i64
  n = len(s)
  maxw = wc >> 24
  if pm_now() != 0
    if pm_plain(s) == 0
      ret pm_bar(f, x, y, maxw)
    end
  end
  if tbuf_w(f, s) > maxw
    ; three dots say that there is more, where there is room for them
    ; (in letters of their own: s may stand in the buffer of atext)
    o = static DTD
    o[0] = 133
    q = slice o 0 1
    dots = tbuf_w(f, q)
    if maxw < dots * 3
      dots = 0
    end
    while n > 0
      t = slice s 0 n
      if tbuf_w(f, t) + dots <= maxw
        break
      end
      n = u8_back(s, n)
    end
    while n > 1
      if s[n - 1] != 32
        break
      end
      n -= 1
    end
    t = slice s 0 n
    w = dt(f, x, y, t, wc & 0xffffff)
    if dots != 0
      w += dt(f, x + w, y, q, wc & 0xffffff)
    end
    ret w
  end
  ret dt(f, x, y, s, wc & 0xffffff)
endfn

; an app string by key
fn dk f:i64 x:i64 y:i64 k:i64 col:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  was = pm_raw(1)
  w = dt(f, x, y, s, col)
  was = pm_raw(was)
  ret w
endfn
; words of NeOS's own, cut to fit
fn dtfk f:i64 x:i64 y:i64 s:buf wc:i64 -> i64
  was = pm_raw(1)
  w = dtf(f, x, y, s, wc)
  was = pm_raw(was)
  ret w
endfn

fn dkw f:i64 k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret tbuf_w(f, s)
endfn

; centred in [x, x+w)
fn dkc f:i64 x:i64 w:i64 y:i64 k:i64 col:i64
  tw = dkw(f, k)
  dk(f, x + (w - tw) / 2, y, k, col)
endfn

; s centred in the width packed in wc (fit)
fn dsc f:i64 x:i64 y:i64 s:buf wc:i64
  if pm_now() != 0
    if pm_plain(s) == 0
      w = imin(fasc(f) * 9, (wc >> 24) - 12)
      w = pm_bar(f, x + ((wc >> 24) - w) / 2, y, w)
      ret
    end
  end
  tw = tbuf_w(f, s)
  dt(f, x + ((wc >> 24) - tw) / 2, y, s, wc & 0xffffff)
endfn

fn dkr f:i64 rx:i64 y:i64 k:i64 col:i64
  tw = dkw(f, k)
  dk(f, rx - tw, y, k, col)
endfn

; what the network's driver has learned (SYS_LEARN), as words into o: what 0 the setting in use, 1 how many were tried, kept and undone.
; Their length
fn lrn_part o:buf n:i64 k:i64 -> i64
  b = static ATB
  m = atext(k)
  for i 0 m
    o[n + i] = b[i]
  end
  ret n + m
endfn

fn lrn_text o:buf what:i64 -> i64
  ; 2 and 3: the same of the sound driver
  v = sys_get(SYS_LEARN)
  if what > 1
    v = sys_get(SYS_LEARNSND)
  end
  if what == 2
    l = (v >> 4) & 15
    k = AT_LRN_S0
    if l == 1
      k = AT_LRN_S1
    end
    if l == 2
      k = AT_LRN_S2
    end
    if l == 3
      k = AT_LRN_S3
    end
    ret lrn_part(o, 0, k)
  end
  if what == 0
    l = (v >> 4) & 15
    k = AT_LRN_L0
    if l == 1
      k = AT_LRN_L1
    end
    if l == 2
      k = AT_LRN_L2
    end
    if l == 3
      k = AT_LRN_L3
    end
    ret lrn_part(o, 0, k)
  end
  n = uw_utoa(o, 0, (v >> 8) & 255)
  n = lrn_part(o, n, AT_LRN_T)
  n = uw_utoa(o, n, (v >> 16) & 255)
  n = lrn_part(o, n, AT_LRN_K)
  n = uw_utoa(o, n, (v >> 24) & 255)
  ret lrn_part(o, n, AT_LRN_U)
endfn

; right edge at rx
fn dsr f:i64 rx:i64 y:i64 s:buf col:i64
  if pm_now() != 0
    if pm_plain(s) == 0
      w = pm_bar(f, rx - fasc(f) * 9, y, 0)
      ret
    end
  end
  tw = tbuf_w(f, s)
  dt(f, rx - tw, y, s, col)
endfn

; ---------------------------------------------------------------- hit regions (window id in the high bits)
fn hit id:i64 x:i64 y:i64 rw:i64 rh:i64
  ux_hit((cw() << 12) | id, x, y, rw, rh)
endfn

; the region id under (x, y) that belongs to window w, or 0
fn hit_at w:i64 x:i64 y:i64 -> i64
  h = ux_at(x, y)
  if h >> 12 != w
    ret 0
  end
  ret h & 4095
endfn

; ---------------------------------------------------------------- letters an app draws itself (apps/sheet.p, type/tt.p)
; pictures of letters into this window's sheet; 0 when it has none and none is free
fn sheet_put off:i64 s:buf -> i64
  ret sh_put(cw(), off, s)
endfn

; what the runs that follow may paint on; w = 0: the whole content of the window
fn sheet_clip x:i64 y:i64 w:i64 h:i64
  if w == 0
    sh_clip(0, 0, 0, 0)
    ret
  end
  sh_clip(x, y, x + w, y + h)
endfn

; paint pictures from the sheet in colour col, the pen starting at x on the line y; recs: 4 bytes each, see apps/sheet.p
fn sheet_run x:i64 y:i64 col:i64 recs:buf
  sh_run(cw(), x, y, col, recs)
endfn

; ---------------------------------------------------------------- widgets
; a rounded rectangle; p = pk(radius, colour, opacity 0..256)
fn rrect x:i64 y:i64 w:i64 h:i64 p:i64
  fb = static FB
  ; paint accounting for the Task Manager: pixels filled by the window being drawn
  pc = cw() * 128 + 127
  a = static AST
  a.u64[pc] = a.u64[pc] + w * h
  ; a part of a control that is on its way (glide in shell/live.p)
  gl = static GLP
  if gl.u64[0] != 0
    x = glide_x(x)
    w = glide_w(w)
    p = (p & 0xffffff0000ffffff) | (glide_a((p >> 24) & 0xffff) << 24)
    glide_next()
  end
  sty(p >> 40, p & 0xffffff, (p >> 24) & 0xffff)
  flat(fb, x, y, w, h)
endfn

; the window is one sheet of frosted glass (shell/ui.p, draw_window): only a hairline parts the title from the content
fn appcard x:i64 y:i64 w:i64 h:i64
  rrect(x + 1, y + TITLEH, w - 2, 1, pk(0, th_line(), 256))
endfn

; the accent softened for focus edges, bars and switches: it marks a place without shouting (docs/DESIGN.md, section 6)
fn th_soft -> i64
  if ss_get(S_CONTRAST) != 0
    ret th_acc_text()
  end
  v = th_from(60)
  if st_dark() != 0
    if v >= 0
      ret th_from(160)
    end
    ret lc_tint(0xa39b96)
  end
  if v < 0
    v = lc_tint(0xc4b4ba)
  end
  ret mix(th_acc(), v, 150)
endfn
; the fill of a button or text field, and the thin edge around it
fn th_field -> i64
  v = lk(LK_CARD)
  if v >= 0
    if st_dark() != 0
      ret th_from(26)
    end
    ret mix(v, 0xffffff, 190)
  end
  if st_dark() != 0
    ret lc_tint(0x2f2c2a)
  end
  ret lc_tint(0xfefcfc)
endfn
fn th_edge -> i64
  if ss_get(S_CONTRAST) != 0
    ret th_outline()
  end
  v = th_from(54)
  if v >= 0
    ret v
  end
  if st_dark() != 0
    ret lc_tint(0x4d4844)
  end
  ret lc_tint(0xd6c9cc)
endfn

; a filled box with a thin edge; r = radius
fn edged x:i64 y:i64 w:i64 h:i64 r:i64
  r = th_r(r, h)
  rrect(x, y, w, h, pk(r, th_edge(), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(imax(r - 1, 0), th_field(), 256))
endfn

; the same with a soft edge of shadow under it, for something to press
fn lifted x:i64 y:i64 w:i64 h:i64 r:i64
  rrect(x, y + 1, w, h, pk(th_r(r, h), 0x30121a, 26))
  edged(x, y, w, h, r)
endfn

; one of several choices: a grey track with a raised pill behind the chosen one
fn track x:i64 y:i64 w:i64 h:i64 r:i64
  rrect(x, y, w, h, pk(th_r(r, h), th_ink(), 22))
endfn
fn pill x:i64 y:i64 w:i64 h:i64 r:i64
  r = th_r(r, h)
  rrect(x, y + 1, w, h, pk(r, 0x30121a, 26))
  c = lc_tint(0xfffdfd)
  if st_dark() != 0
    c = lc_tint(0x57514d)
    if lk(LK_CARD) >= 0
      c = th_from(64)
    end
  end
  rrect(x, y, w, h, pk(r, c, 256))
  if ss_get(S_CONTRAST) != 0
    rrect(x + 8, y + h - 3, w - 16, 2, pk(1, th_acc_text(), 256))
  end
endfn

fn btn_box x:i64 y:i64 w:i64 h:i64 hot:i64
  r = btn_r(0, h)
  if hot != 0
    rrect(x, y + 1, w, h, pk(r, 0x30121a, 40))
    rrect(x, y, w, h, pk(r, th_btn(), 256))
  else
    lifted(x, y, w, h, r)
  end
endfn

; one choice on a track that is already drawn: ks = string << 1 | chosen
; the raised pill of the chosen one is drawn before the first of them, so that it slides along under the words (seg_pill)
fn seg id:i64 x:i64 y:i64 w:i64 ks:i64
  f = F_BTN
  if ks >> 40 != 0
    ; one of them has no room in letters as large as a button's: all of them are smaller
    ks = ks & 0xffffffff
    f = F_TINY
  end
  if dkw(f, ks >> 1) > w - 4
    ; no room: as much of the word as there is, and all of it when it is pointed at
    b = static ATB
    n = atext(ks >> 1)
    s = slice b 0 n
    dtf(f, x + 2, y + 10, s, fit(imax(w - 4, 0), th_ink()))
    ux_hint(x, y, w, 36, 512 + (ks >> 1))
  else
    yy = y + 8
    if f == F_TINY
      yy = y + 11
    end
    dkc(f, x, w, yy, ks >> 1, th_ink())
  end
  hit(id, x, y, w, 36)
endfn
; the pill of the choice at x, w wide, on the track that begins at tx
fn seg_pill tx:i64 y:i64 x:i64 w:i64
  n = 2
  if ss_get(S_CONTRAST) != 0
    n = 3
  end
  glide(tx, y, x - tx, n)
  pill(x + 3, y + 3, w - 6, 30, 7)
endfn
; n choices side by side with ids and strings that follow each other: nw = n << 32 | width of one, kc = string << 8 | chosen
fn segs id:i64 x:i64 y:i64 nw:i64 kc:i64
  n = nw >> 32
  w = nw & 0xffffffff
  track(x, y, w * n, 36, 9)
  if kc & 255 < n
    seg_pill(x, y, x + (kc & 255) * w, w)
  end
  tight = 0
  for i 0 n
    if dkw(F_BTN, (kc >> 8) + i) > w - 8
      tight = 1 << 40
    end
  end
  for i 0 n
    on = 0
    if i == kc & 255
      on = 1
    end
    seg(id + i, x + i * w, y, w, ((kc >> 8) + i) << 1 | on | tight)
  end
endfn

; how a button looks when the person gave it a look of its own in Edit layout (bst_get: shell/style.p, prog/sdk.p): the kinds of change, LP_ there
const BS_FILL 7
const BS_FORM 8
const BS_DEEP 10
const BS_SIZE 11
const BS_SHOW 12
; the radius of a button h high, from what was chosen (pixels + 1, 256 a pill) or the look's corners
fn btn_r f:i64 h:i64 -> i64
  if f == 0
    ret imin(lk_or(LK_CORNER, 8), h / 2)
  end
  if f > 200
    ret h / 2
  end
  ret imin(f - 1, h / 2)
endfn
; white or nearly black, whichever reads on c
fn ink_on c:i64 -> i64
  if lk_contrast(0xffffff, c) >= 45
    ret 0xffffff
  end
  ret 0x120a0d
endfn
; the box of button id, 36 high where it ships, and the colour of what stands on it. both: it has a picture and a word
fn btn_base id:i64 x:i64 y:i64 w:i64 both:i64 -> i64
  hot = hot_take()
  bst_mark(id, x, y, w | both << 32)
  fill = bst_get(id, BS_FILL)
  form = bst_get(id, BS_FORM)
  deep = bst_get(id, BS_DEEP)
  z = bst_get(id, BS_SIZE)
  h = 36
  if z == 1
    x += 4
    y += 3
    w -= 8
    h = 30
  end
  if z == 3
    x -= 2
    y -= 2
    w += 4
    h = 40
  end
  col = th_ink()
  if hot != 0
    col = ink_on(th_btn())
  end
  r = btn_r(form, h)
  if fill + deep == 0
    if hot != 0
      rrect(x, y + 1, w, h, pk(r, 0x30121a, 40))
      rrect(x, y, w, h, pk(r, th_btn(), 256))
    else
      lifted(x, y, w, h, r)
    end
    ret col
  end
  if deep == 3
    rrect(x - 2, y + 2, w + 4, h + 3, pk(r + 2, 0x30121a, 22))
    rrect(x - 1, y + 2, w + 2, h + 1, pk(r + 1, 0x30121a, 34))
  end
  if deep != 1
    rrect(x, y + 1, w, h, pk(r, 0x30121a, 40))
  end
  if fill != 0
    rrect(x, y, w, h, pk(r, fill - 1, 256))
    ret ink_on(fill - 1)
  end
  if hot != 0
    rrect(x, y, w, h, pk(r, th_btn(), 256))
  else
    edged(x, y, w, h, r)
  end
  ret col
endfn
; the writing on button id: smaller on a small one
fn btn_f id:i64 -> i64
  if bst_get(id, BS_SIZE) == 1
    ret F_SMALL
  end
  ret F_BTN
endfn
; glass button with an app-string label (hot_set(1) first for the accent look)
fn btn id:i64 x:i64 y:i64 w:i64 k:i64
  col = btn_base(id, x, y, w, 0)
  dkc(btn_f(id), x, w, y + 8, k, col)
  hit(id, x, y, w, 36)
endfn

; button with an icon before its word: ki = icon << 16 | string
fn btni id:i64 x:i64 y:i64 w:i64 ki:i64
  col = btn_base(id, x, y, w, 1)
  show = bst_get(id, BS_SHOW)
  if show == 1
    ic(ki >> 16, x + (w - 18) / 2, y + 9, 18, col)
  end
  if show == 2
    dkc(btn_f(id), x, w, y + 8, ki & 65535, col)
  end
  if show & 1 == (show >> 1) & 1
    ; the picture and the word stand in the middle together, as a word alone does
    f = btn_f(id)
    tx = x + imax((w - 24 - dkw(f, ki & 65535)) / 2, 6)
    ic(ki >> 16, tx, y + 9, 18, col)
    dk(f, tx + 24, y + 8, ki & 65535, col)
  end
  hit(id, x, y, w, 36)
endfn

; a button that is a picture alone, as wide as it is asked to be
fn btnv id:i64 x:i64 y:i64 w:i64 g:i64
  col = btn_base(id, x, y, w, 0)
  ic(g, x + (w - 18) / 2, y + 9, 18, col)
  hit(id, x, y, w, 36)
endfn

; button with a dynamic label
fn btns id:i64 x:i64 y:i64 w:i64 s:buf
  col = btn_base(id, x, y, w, 0)
  dsc(btn_f(id), x, y + 8, s, fit(w, col))
  hit(id, x, y, w, 36)
endfn

; square key (calculator); kind_set(1) = function key, kind_set(2) = operator, kind_set(3) = the main key
fn key_btn id:i64 x:i64 y:i64 wh:i64 s:buf
  kind = kind_take()
  w = wh >> 16
  h = wh & 65535
  r = 8
  col = th_ink()
  if kind == 3
    rrect(x, y, w, h, pk(r, th_acc(), 256))
    col = 0xffffff
  end
  if kind == 2
    rrect(x, y, w, h, pk(r, th_acc(), 44))
    col = th_acc_text()
  end
  if kind == 1
    rrect(x, y, w, h, pk(r, th_ink(), 26))
  end
  if kind == 0
    lifted(x, y, w, h, r)
  end
  dsc(F_ROWT, x, y + (h - 26) / 2, s, fit(w, col))
  hit(id, x, y, w, h)
endfn

fn toggle id:i64 x:i64 y:i64 on:i64
  ; the knob slides across while the colour comes in under it
  v = 0
  if on != 0
    v = 256
  end
  glide(x + 1, y, 256 - v, 257)
  rrect(x, y, 46, 26, pk(13, th_muted(), 120))
  glide(x, y, v, 257)
  rrect(x, y, 46, 26, pk(13, th_acc(), 256))
  glide(x, y, v * 18 / 256, 1)
  rrect(x + 4 + v * 18 / 256, y + 3, 20, 20, pk(10, 0xffffff, 256))
  hit(id, x, y - 3, 46, 32)
endfn

; an area files can be picked up from (1) or let go over (2, a whole list 6), see shell/carry.p
fn carry_area id:i64 x:i64 y:i64 w:i64 h:i64 what:i64
  cy_area((cw() << 12) | id, x, y, w, h, what)
endfn

; slider 0..100: the whole track is one region; the click position sets the value
fn slider id:i64 x:i64 y:i64 w:i64 v:i64
  rrect(x, y + 9, w, 6, pk(3, th_muted(), 90))
  fw = w * v / 100
  rrect(x, y + 9, imax(fw, 6), 6, pk(3, th_far(), 256))
  rrect(x + fw - 9, y + 3, 18, 18, pk(9, th_far(), 256))
  rrect(x + fw - 7, y + 5, 14, 14, pk(7, 0xffffff, 256))
  hit(id, x - 6, y - 4, w + 12, 32)
  ux_slider((cw() << 12) | id, x - 6, y - 4, w + 12, 32)
endfn

; a place the held pointer is followed in, across and down (a canvas). The app's click handler is told id with the phase above it:
; hit & 4095 is id, hit >> 12 is 1 when the button went down, 2 for each move while it is held, 3 when it came up
fn drag_area id:i64 x:i64 y:i64 w:i64 h:i64
  hit(id, x, y, w, h)
  ux_drag_area((cw() << 12) | id, x, y, w, h)
endfn

; lines of text, n regions from id on (each has its hit): a press and the held pointer are told as for drag_area, with the line that was pressed
fn drag_rows id:i64 n:i64 x:i64 y:i64 w:i64 h:i64
  ux_drag_rows((cw() << 12) | id, n, x, y, w, h)
endfn

; memory for a large buffer that an app's program takes only when it needs it (`later` in app.txt, prog/later.p): 1 when s can be used.
; In the desktop it is always there
fn late_room s:buf -> i64
  ret 1
endfn

fn slider_val x0:i64 w:i64 x:i64 -> i64
  v = (x - x0) * 100 / w
  ret clamp(v, 0, 100)
endfn

; the clipboard every app shares. CLIP is what was copied as text, whatever it is, so every field can take it; CLIPR its second form, for
; who can do more with it: text with its looks (Rich Text), or the folder and the names of files, a line each (docs/APPS.md, "Copy and
; paste"). CLIPN: 0 the text's length, 1 what it is (0 text, 1 a picture, 2 files), 2 the second form's length, 3 how the text looks at its
; start (colour, 1 << 24 bold), 4 the picture's number (shell/clippic.p)
static CLIP 16384
static CLIPR 16384
static CLIPN 64
; how often something was copied: a program reads the clipboard again when it has moved (prog/sdk.p), and so does shell/clips.p
static UDCC 8

fn clip_len -> i64
  c = static CLIPN
  ret c.u64[0]
endfn
; what is on the clipboard, and how long its second form is
fn clip_kind -> i64
  c = static CLIPN
  ret c.u64[1]
endfn
fn clip_rlen -> i64
  c = static CLIPN
  ret c.u64[2]
endfn

fn clip_set s:buf
  d = static CLIP
  n = imin(len(s), 16384)
  for i 0 n
    d[i] = s[i]
  end
  c = static CLIPN
  c.u64[0] = n
  for i 1 5
    c.u64[i] = 0
  end
  cc = static UDCC
  cc.u64[0] = cc.u64[0] + 1
endfn
; what the app that copied said about its look: a colour in bits 0 to 23, that app's number + 1 from bit 24 on
fn clip_look -> i64
  c = static CLIPN
  ret c.u64[3]
endfn
; the second form is in CLIPR: its length. A program fetches it only now (prog/sdk.p)
fn clip_rich -> i64
  ret clip_rlen()
endfn
; after clip_set: the second form of the same thing. One that is too long is left out, and the text stands alone
fn clip_form kind:i64 s:buf look:i64
  c = static CLIPN
  n = len(s)
  if n > 16384
    ret
  end
  d = static CLIPR
  for i 0 n
    d[i] = s[i]
  end
  c.u64[1] = kind
  c.u64[2] = n
  c.u64[3] = look
endfn
fn clip_pic_no -> i64
  c = static CLIPN
  if c.u64[1] != 1
    ret 0
  end
  ret c.u64[4]
endfn
; the clipboard is the picture with this number
fn clip_pic no:i64
  c = static CLIPN
  c.u64[1] = 1
  c.u64[4] = no
endfn

; ---------------------------------------------------------------- the menu of the right button (shell/ctx.p shows it)
; An app is asked for one with <app>_right(win, hit): hit is the control under the pointer, -1 when the menu key was pressed. It chooses what
; is there, lists its entries and calls ctx_show(win). An empty list shows the window's own menu.
; The File, Edit and View menus of the top bar ask in the same way: hit is then -2, -3 or -4 (ctx_bar), and the shell adds what it has for every app.
; An entry: words (AT_CX_...), a line icon or 0, its deed, and 0 or the string (T_W_...) that says why it cannot be used now
const CTX_MAX 17
const CT_T 524288     ; with the words: they are the shell's (T_...)
const CT_KEY 1       ; the deeds an app may list: a key with its modifiers << 8, a control of its own, what was copied typed in
const CT_HIT 2
const CT_PASTE 3
static CTB 512       ; how many; for each: words | icon << 20 | a line before it << 40, kind << 32 | what, why not
fn ctx_new
  b = static CTB
  b.u64[0] = 0
  b.u64[63] = 0
endfn
fn ctx_put k:i64 g:i64 deed:i64 why:i64
  b = static CTB
  n = b.u64[0]
  if n >= CTX_MAX
    ret
  end
  b.u64[1 + n * 3] = k | g << 20 | b.u64[63] << 40
  b.u64[2 + n * 3] = deed
  b.u64[3 + n * 3] = why
  b.u64[0] = n + 1
  b.u64[63] = 0
endfn
; a thin line before the next entry
fn ctx_sep
  b = static CTB
  b.u64[63] = 1
endfn
; Ctrl and a letter of the app's own keys (4 is Ctrl)
fn ctx_ctrl k:i64 g:i64 c:i64 why:i64
  ctx_put(k, g, CT_KEY << 32 | 1024 | c, why)
endfn
fn ctx_hit k:i64 g:i64 h:i64 why:i64
  ctx_put(k, g, CT_HIT << 32 | h, why)
endfn
; why nothing can be pasted, or 0
fn ctx_noclip -> i64
  if clip_len() == 0
    ret T_W_NOCLIP
  end
  ret 0
endfn
; 0 when yes is not 0, else the reason
fn ctx_if yes:i64 why:i64 -> i64
  if yes != 0
    ret 0
  end
  ret why
endfn
; cut, copy, paste and select all, for the line or text that has the keys; no: why nothing can be copied though nothing is selected, or 0
fn ctx_edit no:i64
  cut = ctx_if(ln_sel(), T_W_NOSEL)
  if ln_sel() != 0
    no = 0
  end
  ctx_ctrl(AT_CX_CUT, 78, 120, cut)
  ctx_ctrl(AT_CX_COPY, 57, 99, no)
  ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  ctx_ctrl(AT_CX_ALL, 79, 97, 0)
endfn
; a line of text to type in, as in a search field
fn ctx_line win:i64
  ctx_new()
  ctx_edit(T_W_NOSEL)
  ctx_show(win)
endfn
; the same for an app whose only entry is Paste: on says whether a line takes the keys now. Otherwise the list is empty
fn ctx_field win:i64 hit:i64 on:i64
  m = ctx_bar(hit)
  if on != 0
    if m == 0
      ctx_line(win)
      ret
    end
    if m == 2
      ctx_line(win)
      ret
    end
  end
  ctx_new()
  ctx_show(win)
endfn
; which menu of the top bar is asked for: 1 File, 2 Edit, 3 View; 0 when it is the right button
fn ctx_bar hit:i64 -> i64
  if hit > 0 - 2
    ret 0
  end
  ret 0 - 1 - hit
endfn

; what is chosen in the dark: a lighter layer. The accent is kept for what is to be pressed and what is on (docs/DESIGN.md, section 0)
fn th_sel -> i64
  v = th_from(38)
  if v >= 0
    ret v
  end
  ret lc_tint(0x383431)
endfn
; how far along a slider or a drive is: the accent by day, pale in the dark
fn th_far -> i64
  if st_dark() != 0
    ret lc_tint(0xd9d2cd)
  end
  ret th_acc()
endfn
; the sheet under a picture or the Terminal's lines: dark by day and by night
fn th_deep -> i64
  if st_dark() != 0
    ret lc_tint(0x100f0e)
  end
  ret 0x1b1218
endfn
; a selected row: a quiet grey, dark enough to see without relying on colour
fn row_bg x:i64 y:i64 w:i64 h:i64 sel:i64
  if sel != 0
    if st_dark() != 0
      rrect(x, y, w, h, pk(th_r(8, h), th_sel(), 256))
    else
      rrect(x, y, w, h, pk(th_r(8, h), th_ink(), 30))
    end
    if ss_get(S_CONTRAST) != 0
      rrect(x, y + 6, 3, h - 12, pk(1, th_acc_text(), 256))
    end
  end
endfn

; a filled icon without a tile, in its own colours, for lists and titles; a line icon in the purpose colour if g has no filled form
fn icon g:i64 x:i64 y:i64 s:i64 p:i64
  if ss_get(S_REDUCE) == 0
    ov = tile_frame(g, 0, tile_hover(x, y, s), i3d_k(s))
    if ov != 0
      px = i3d_px(i3d_k(s))
      img(ov, x + (s - px) / 2, y + (s - px) / 2, px, px, 256)
      ret
    end
  end
  if icon3d(g, x, y, s) != 0
    ret
  end
  if icf(g, x, y, s, mix(th_card(), 0xffffff, 80)) == 0
    ic(g, x, y, s, pu_ink(p))
  end
endfn

; file / folder icon in a 24 px box
fn file_icon x:i64 y:i64 kind:i64
  if kind == IC_DIR
    icon(1, x, y, 24, PU_AMBER)
  else
    icon(71, x, y, 24, PU_SLATE)
  end
endfn

; the box of a text field; its edge turns to the soft accent while it takes the keys
fn field_box x:i64 y:i64 w:i64 focus:i64
  cur_area(x, y, w, 36, CU_TEXT)
  if focus != 0
    rrect(x, y, w, 36, pk(th_r(8, 36), th_soft(), 256))
    rrect(x + 2, y + 2, w - 4, 32, pk(th_r(6, 32), th_field(), 256))
  else
    edged(x, y, w, 36, 8)
  end
endfn
fn field_text x:i64 y:i64 w:i64 s:buf focus:i64
  if focus != 0
    ln_draw(F_BODY, x, y + 8, s, fit(w, th_ink()))   ; apps/line.p
  else
    dtf(F_BODY, x, y + 8, s, fit(w, th_ink()))
  end
endfn
; text field: s typed so far, a caret when focused
fn tfield x:i64 y:i64 w:i64 s:buf focus:i64
  field_box(x, y, w, focus)
  field_text(x + 12, y, w - 24, s, focus)
endfn
; a search field: a magnifier, then what is typed, or the word Search
fn sfield x:i64 y:i64 w:i64 s:buf focus:i64
  field_box(x, y, w, focus)
  ic(19, x + 10, y + 9, 18, th_muted())
  if len(s) == 0
    if focus == 0
      dk(F_SMALL, x + 36, y + 9, AT_FILES_SEARCH, th_muted())
    end
  end
  field_text(x + 36, y, w - 46, s, focus)
endfn

fn sep x:i64 y:i64 w:i64
  rrect(x, y, w, 1, pk(0, th_line(), 256))
endfn

; progress bar 0..100
fn bar x:i64 y:i64 w:i64 v:i64 col:i64
  rrect(x, y, w, 8, pk(4, th_muted(), 70))
  fw = w * v / 100
  if fw > 0
    rrect(x, y, imax(fw, 8), 8, pk(4, col, 256))
  end
endfn

; a number as text
static NB2 64
fn dnum f:i64 x:i64 y:i64 v:i64 col:i64 -> i64
  b = static NB2
  n = uw_itoa(b, 0, v)
  s = slice b 0 n
  ret dt(f, x, y, s, col)
endfn

fn imax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn

fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
