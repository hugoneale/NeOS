; desk.p: the desktop's two bars. The panels they open are in apps/panels.p, the app drawer and the search in find.p.
; Two floating bars, as in the Milestone 2 pictures. Every control registers a hit region (ux.p) and does
; something real; what cannot work yet is dimmed and says why. Compact P-Type (lowered by `p op`).
const UX_HIVE 200
const UX_CTL 223
const UX_WCLOSE 250
const UX_TVB 253
const UX_WMAX 251
const UX_WMIN 252
const PINS 5
const UX_SCR 260
const UX_KEEP 270
const UX_PANELB 274
const UX_DTAB 280
; which group of apps All apps shows
const G_DTAB 50
; which page of All apps shows
const G_DPAGE 54
const BARX 19
const UX_BACK 271
; 0 the next button is filled with the accent, 1 2 the colours of the two bars as they were last drawn, 3 which bar is being drawn (PT_TOP, PT_DOCK),
; 4 to 7 the dock's place
static DKS 64
const UX_BELL 320
const UX_NET 321
const UX_BATT 322
const UX_ACCT 323
const UX_VOL 340
const UX_VSL 341
const UX_VMUTE 342
const UX_VMIX 343

fn desk_card x:i64 y:i64 w:i64 h:i64 r:i64
  fb = static FB
  sty(r, th_ink(), 18)
  flat(fb, x, y, w, h)
endfn
fn desk_box x:i64 y:i64 w:i64 h:i64 col:i64 r:i64
  fb = static FB
  sty(r, col, 256)
  flat(fb, x, y, w, h)
endfn
; a sheet of light frosted glass (dark in dark mode)
fn desk_panel x:i64 y:i64 w:i64 h:i64 a:i64
  fb = static FB
  r = sheet_r(h)
  raise_at(x, y, w, h, r, sheet_z(64))
  a = sheet_a(ui_glass(), th_muted(), a, x << 32 | y & 0xffffffff, w << 32 | h)
  fxset(FX_STR, 420)
  material(ui_glass(), a, 3, 2, r)
  fx_rect(x, y, w, h, r)
  glass(fb, x, y, w, h)
  sheet_depth(x, y, w, h, a)
endfn

; the bars: smoky glass that lets the lava through, with white writing on it. Marble keeps its stone and dark writing
; the bottom bar as it was last drawn, Start included, which is the same sheet grown tall: 0 x 1 y 2 w 3 h, 4 how wide it is while
; Start is closed, 5 1 while the bar is drawn on Start's light sheet, 6 1 while the apps beside the search line are covered by it
static DKBAR 64
fn dkg k:i64 -> i64
  g = static DKBAR
  ret g.u64[k]
endfn
fn dkg_set k:i64 v:i64
  g = static DKBAR
  g.u64[k] = v
endfn
; the colour bar p (PT_TOP, PT_DOCK) was given for itself, or -1 (apps/bywords.p)
fn bar_own p:i64 -> i64
  ; what was chosen for it in Edit layout, else what a look in words gave it
  v = bar_sty(p, LP_FILL)
  if v != 0
    ret v - 1
  end
  if p == PT_DOCK
    ret lk(LK_BAR_DOCK)
  end
  ret lk(LK_BAR_TOP)
endfn
fn bar_sty p:i64 what:i64 -> i64
  if p == PT_DOCK
    ret sty_get(LS_BARS, 2, OF_BARS, what)
  end
  ret sty_get(LS_BARS, 1, OF_BARS, what)
endfn
; the colour it was last drawn in
fn bar_tint p:i64 -> i64
  s = static DKS
  ret s.u64[p - 1]
endfn
fn bar_is p:i64
  s = static DKS
  s.u64[3] = p
endfn
; dark glass with pale writing: at night, or where its own colour is dark
fn bar_night -> i64
  s = static DKS
  c = bar_own(s.u64[3])
  if c >= 0
    if bar_ink() == 0xffffff
      ret 1
    end
    ret 0
  end
  ret st_dark()
endfn
; what pale writing on a bar is mixed towards
fn bar_paper -> i64
  s = static DKS
  c = bar_own(s.u64[3])
  if c >= 0
    ret c
  end
  ret th_card()
endfn
fn bar_ink -> i64
  if dkg(5) != 0
    ret th_ink()
  end
  s = static DKS
  c = bar_own(s.u64[3])
  if c >= 0
    if ss_get(S_CONTRAST) == 0
      if lk_contrast(0xffffff, c) >= 45
        ret 0xffffff
      end
      ret 0x1c1216
    end
  end
  if th_soda() != 0
    if lk(LK_BAR) < 0
      if ss_get(S_CONTRAST) == 0
        ret th_ink()
      end
    end
  end
  if ss_get(S_THEME) == TH_MARBLE
    if gget(G_STAGE) == ST_DESK
      ret th_ink()
    end
  end
  ret 0xffffff
endfn
fn desk_bar x:i64 y:i64 w:i64 h:i64
  fb = static FB
  gy = y
  gh = h
  s = static DKS
  p = s.u64[3]
  if p == PT_DOCK
    p = 2
  else
    p = 1
  end
  if brs(2 + p) != 0
    ; over a window: what is under it is not pressed through it
    ux_hit(UX_BLOCK, x, y, w, h)
  end
  if brs(p) != 0
    ; attached to the edge: as wide as the screen, its other rims outside
    x = 0 - 16
    w = gget(G_W) + 32
    h += 16
    if p == 1
      y -= 16
    end
  end
  lc_room(1)
  tint = lc_tint(0xa8868f)
  a = 150
  if ss_get(S_THEME) == TH_CLEAN
    tint = lc_tint(0x6a4a52)
  end
  ; Soda Fluid: pale frost, about two thirds solid, with dark writing
  if th_soda() != 0
    tint = lc_tint(0xfff6f5)
    a = 176
  end
  ; Soda Fluid at night: the bars are the same dark glass as the windows and menus, a little clearer so the soda glows through
  night = 0
  if st_dark() != 0
    if ss_get(S_THEME) == TH_SODA
      tint = ui_glass()
      if lk(LK_ROOM) >= 0
        tint = lc_tint(0x1d0c15)
      end
      a = 222
      night = 1
    end
  end
  ; a grown look tints the bars with its own hue, dark enough for their white writing on any background
  if lk(LK_BAR) >= 0
    tint = lk(LK_BAR)
    a = 215
  end
  s = static DKS
  which = s.u64[3]
  own = bar_own(which)
  if own >= 0
    tint = own
    a = 225
  end
  if which != 0
    s.u64[which - 1] = tint
    k = 1
    if which == PT_DOCK
      k = 2
    end
    lt_thing(LS_BARS, k, x, y, w << 32 | h, 0)
    ey_saw(which, tint, bar_ink())
  end
  if ss_get(S_CONTRAST) != 0
    tint = lc_tint(0x3a1a24)
    if night != 0
      tint = th_card()
    end
  end
  shade = lc_tint(0x2a0c16)
  lc_room(0)
  ; what lies under the bar is looked at first, so that the writing on it can be promised (shell/ground.p). A card draws without this
  see = 0
  rad = sty_r(bar_sty(which, LP_FORM), gh, 14)
  clear = bar_sty(which, LP_CLEAR)
  if clear != 0
    a = (101 - clear) * 256 / 100
    if own >= 0
      a = sty_a(clear, tint << 32 | bar_ink(), 0, x << 32 | y & 0xffffffff, w << 32 | h)
    end
  end
  if gq_on() == 0
    if own < 0
      see = 1
      gx = imax(x, 0)
      gy = imax(gy, 0)
      gh = imin(gh, gget(G_H) - gy)
      gnd_under(fb, gget(G_W), gx, gy, imin(w, gget(G_W) - gx) << 32 | imax(gh, 0))
      gnd_layer(tint, a)
    end
  end
  deep = bar_sty(which, LP_DEEP)
  if deep != 1
    raise(x, y, w, h, rad, 3 + deep / 3 * 2)
  end
  material(tint, a, 3, 2, rad)
  fx_rect(x, y, w, h, rad)
  glass(fb, x, y, w, h)
  ; darker towards the bottom, so the white writing keeps its contrast when bright lava drifts behind it
  if own >= 0
    ret
  end
  if night != 0
    if lk(LK_BAR) < 0
      veil(x, y, w, h, rad, 20 << 40 | 0xffffff)
      ret
    end
  end
  ; the veil is as strong as the writing needs here and no stronger
  need = 0
  if bar_ink() == 0xffffff
    if see != 0
      need = imin(gnd_need(shade, 0xffffff, 450), 220)
    end
    veil(x, y, w, h, rad, imax(24, need) << 40 | imax(84, need) << 24 | shade)
  else
    if see != 0
      need = imin(gnd_need(0xffffff, bar_ink(), 450), 220)
    end
    veil(x, y, w, h, rad, imax(60, need) << 40 | need << 24 | 0xffffff)
  end
endfn
; a text button; hot = filled with the accent
fn desk_btn id:i64 x:i64 y:i64 w:i64 k:i64
  s = static DKS
  hot = s.u64[0]
  s.u64[0] = 0
  if hot == 1
    desk_box(x, y, w, 30, th_acc(), 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, 0xffffff)
  else
    desk_card(x, y, w, 30, 8)
    utc(F_SMALL, F_SMALL_ASC, x + w / 2, y + 7, k, th_ink())
  end
  ; the pressable area is 32 px even where the button is drawn a little smaller
  ux_hit(id, x, y - 1, w, 32)
endfn
fn desk_hot v:i64
  s = static DKS
  s.u64[0] = v
endfn

; by the clock: light by day, dark by night
fn desk_tick
  if gget(G_TICK) % 6 == 0
    mode_follow()
  end
  notes_tick()
endfn

; ---------------------------------------------------------------- the top bar: the app and its menus; the Hive and the system's state
const BARY0 10
const BARH 48
; How each bar stands and when it shows, chosen in Edit layout and kept with its changes (surface LS_BARS, key 1 the top bar, 2 the dock:
; LP_PLACE 1 attached to the edge, LP_HIDE 1 hides by itself, 2 hidden). Cells: 0 le_ver they were read at, + 1; 1 2 attached; 3 4 how
; it shows; 5 6 whether it is to be seen; 7 8 how far it has gone; 9 10 since when the pointer has pressed against its edge; 11 Super+B; 12 the room
; they kept when the windows were last fitted
const LS_BARS 204
static BRS 128
fn brs k:i64 -> i64
  s = static BRS
  ret s.u64[k]
endfn
fn bars_read
  s = static BRS
  if tab_on() != 0
    ; the Tablet's bars float and stay
    s.u64[0] = 0
    for b 1 9
      s.u64[b] = 0
    end
    s.u64[5] = 1
    s.u64[6] = 1
    ret
  end
  if s.u64[0] != le_ver() + 1
    s.u64[0] = le_ver() + 1
    for b 0 2
      s.u64[1 + b] = imin(le_get(LS_BARS, b + 1, LP_PLACE), 1)
      s.u64[3 + b] = clamp(le_get(LS_BARS, b + 1, LP_HIDE), 0, 2)
    end
  end
endfn
; the dock with what stands around it
fn dock_full -> i64
  if tab_on() != 0
    ; the Tablet has a dock of its own, and the keyboard on the screen in its place (shell/tablet.p)
    ret tab_band()
  end
  ret lk_or(LK_DOCK_SIZE, 42) + 30 - 12 * brs(2)
endfn
fn toph -> i64
  bars_read()
  if brs(3) != 0
    ret 0
  end
  ret 66 - 18 * brs(1)
endfn
; what the dock keeps free at the foot of the screen: its icons and what stands around them
fn taskband -> i64
  bars_read()
  if brs(4) != 0
    ret 0
  end
  ret dock_full()
endfn
; where the bars end as they are drawn now: a press beyond is not for a window
fn bar_foot -> i64
  ret imax(toph(), brs(5) * (66 - 18 * brs(1)))
endfn
fn dock_head -> i64
  ret gget(G_H) - imax(taskband(), brs(6) * dock_full())
endfn
fn bar_gone b:i64 -> i64
  s = static BRS
  m = 74
  if b != 0
    m = dock_full() + 14
  end
  if s.u64[7 + b] >= m
    ret 1
  end
  ret 0
endfn
; Super+B
fn bars_peek
  s = static BRS
  s.u64[11] = 1 - s.u64[11]
endfn
; 1 when bar b is to be seen now. One that hides comes when the pointer rests against its edge and stays while it is on it or something
; it has opened is open. One that is hidden comes with Super+B. Both are there while the layout is edited
fn bar_want b:i64 -> i64
  s = static BRS
  how = s.u64[3 + b]
  if how == 0
    ret 1
  end
  if lt_on() + s.u64[11] != 0
    ret 1
  end
  if b == 1
    if gget(G_START) + mo_px(mo.st_g) != 0
      ret 1
    end
  end
  if s.u64[5 + b] != 0
    if gget(G_MENU) + ov(25) != 0
      ret 1
    end
    if ov(0) == OV_MENU
      ret 1
    end
    if ov(0) == OV_PEEK
      ret 1
    end
  end
  if how == 2
    ret 0
  end
  y = gget(G_MY)
  if b == 1
    y = gget(G_H) - 1 - y
  end
  if s.u64[5 + b] != 0
    if y < 74
      ret 1
    end
    ret 0
  end
  if y > 1
    s.u64[9 + b] = 0
    ret 0
  end
  if gget(G_DRAG) != 0
    ret 0
  end
  if s.u64[9 + b] == 0
    s.u64[9 + b] = mo_clock() + 1
  end
  if mo_clock() - s.u64[9 + b] >= 120
    ret 1
  end
  ret 0
endfn
; before the bars are drawn: who is there, and how far on the way
fn bars_now
  s = static BRS
  lt_kept()
  bars_read()
  txt_big(ss_get(S_BIGTEXT) & 1)
  ; going to the Tablet and back ends the editing: what it has hold of is not there any more
  if s.u64[13] != tab_on()
    s.u64[13] = tab_on()
    if lt_on() != 0
      lt_edit(0)
    end
  end
  if tab_on() != 0
    ret
  end
  for b 0 2
    on = bar_want(b)
    s.u64[5 + b] = on
    m = 74
    if b != 0
      m = dock_full() + 14
    end
    s.u64[7 + b] = ani(AK_ONE | (28 + b), (1 - on) * m, 220)
  end
  if s.u64[3] + s.u64[4] == 0
    s.u64[11] = 0
  end
  ; the windows take the room a bar gives up, and give it back
  room = (toph() << 16) | taskband()
  if s.u64[12] != room
    was = s.u64[12]
    s.u64[12] = room
    if was + s.u64[1] + s.u64[2] + s.u64[3] + s.u64[4] != 0
      wm_fit()
    end
  end
endfn
; the top bar's place: a film may hold it a little above (shell/flow.p)
fn bary -> i64
  ret BARY0 * (1 - brs(1)) - fl_bar_dy() - brs(7)
endfn
fn dock_y -> i64
  if tab_on() == 0
    ret gget(G_H) - dock_full() + 2 - 2 * brs(2) + brs(8)
  end
  ; on the Tablet this bar shows only while Start is open, over the keyboard when that is up
  y = gget(G_H) - 10 - dock_h()
  if tb(7) != 0
    y -= tab_kbh() + 10
  end
  ret y
endfn
; the left side of the top bar on Lattice: the app's name (locked: the way into the system menu), its five menus, the virtual screens and
; the buttons of a window that fills the screen. Helps goes first where it is narrow
const LTON_W 34         ; the room of the button for Edit layout, between the mark in the corner and the one for privacy mode (apps/priv.p)
const TBL_SCR 20
const TBL_WIN 21
fn bar_left k:i64 many:i64 full:i64
  el_begin(0, 32)
  r = el_open(EK_ROW, 50)
  el_pad(r, 0, 0, 0)
  w = utw(F_BTN, k) + 19
  i = el_box(1, w, w, 40)
  el_flag(i, EF_LOCK)
  for m 1 6
    w = utw(F_BODY, menu_name(m)) + 24
    i = el_box(m + 1, w, w, 40)
    el(i, EC_RANK, 6 - m)
  end
  if many != 0
    w = scr_count() * 34 + 14
    i = el_box(TBL_SCR, w, w, 40)
  end
  if full != 0
    i = el_box(TBL_WIN, 150, 150, 40)
    el_flag(i, EF_LOCK)
  end
  el_close()
  lt_quick()
  x = BARX + 76 + LTON_W + pm_btnw()
  lt_solve(LS_LEFT, x, bary() + 4, gget(G_W) / 2 - x, 40)
endfn
; the element with key k of what was solved last, -1 when it is not to be seen
fn lt_key_at k:i64 -> i64
  n = el_count()
  for i 0 n
    if el_get(i, EC_KEY) == k
      if el_get(i, EC_OFF) == 0
        if (el_get(i, EC_FLAGS) & EF_GONE) == 0
          if lt_a(i) >= 128
            ret i
          end
        end
      end
    end
  end
  ret 0 - 1
endfn
fn desk_topleft
  fb = static FB
  bar_is(PT_TOP)
  ink = bar_ink()
  f = gget(G_FOCUS)
  k = T_NEOS
  full = wm_barwin()
  if f != 0
    k = app_tk(wget(f, W_APP))
  end
  W = gget(G_W)
  desk_bar(BARX, bary(), W - 2 * BARX, BARH)
  bar_light(0, BARX, bary(), W - 2 * BARX, BARH)
  mx = static MX
  ; the mark in the corner is the switcher between the modes (shell/mode.p draws it and takes its press first). The name beside
  ; it opens the system menu, and so does the right button on either
  now = wm_screen_now()
  many = now
  count = scr_count()
  for n 1 count
    many += wm_screen_used(n)
  end
  bar_left(k, many, full)
  ux_hit(UX_MENUT, BARX, bary(), utw(F_BTN, k) + 95 + LTON_W + pm_btnw(), BARH)
  mx.u64[0] = BARX
  bar_edit(BARX + 77, ink)
  pm_btn(BARX + 97, ink)
  i = lt_key_at(1)
  if i >= 0
    r = t_btn(el_get(i, EC_X) + 8, bary() + 12, k, ink)
  end
  open = ov(25)
  for m 1 6
    i = lt_key_at(m + 1)
    if i < 0
      mx.u64[m] = BARX
    else
      x = el_get(i, EC_X)
      mw = el_get(i, EC_W)
      mx.u64[m] = x
      if open == m + 1
        rrect(x, bary() + 7, mw, 34, pk(8, ink, 50))
      end
      r = t_body(x + 12, bary() + 12, menu_name(m), ink)
      ux_hit(UX_MENUT + m, x, bary() + 4, mw, 40)
    end
  end
  ; the virtual screens show once a second one is in use: Window > Next screen, or Super+Ctrl with an arrow
  i = lt_key_at(TBL_SCR)
  if i >= 0
    x = el_get(i, EC_X) + 10
    for n 0 count
      bx = x + n * 34
      if n == now
        rrect(bx + 3, bary() + 10, 26, 28, pk(8, ink, 235))
        v = dnum(F_SMALL, bx + 12, bary() + 15, n + 1, 0x4a2a34)
      else
        rrect(bx + 3, bary() + 10, 26, 28, pk(8, ink, 40))
        v = dnum(F_SMALL, bx + 12, bary() + 15, n + 1, ink)
        if wm_screen_used(n) != 0
          rrect(bx + 12, bary() + 41, 8, 3, pk(1, ink, 235))
        end
        ux_hit(UX_SCR + n, bx, bary() + 8, 32, 34)
      end
    end
  end
  ; a full-screen window has no title bar of its own: its buttons are here
  i = lt_key_at(TBL_WIN)
  if i >= 0
    x = el_get(i, EC_X)
    rrect(x, bary() + 6, 150, 36, pk(10, th_card(), 200))
    draw_winbtns(fb, x, bary() + 5, 140, 1)
    ux_hit(UX_WMIN, x + 10, bary() + 7, 42, 34)
    ux_hit(UX_WMAX, x + 56, bary() + 7, 42, 34)
    ux_hit(UX_WCLOSE, x + 100, bary() + 7, 40, 34)
  end
  lt_over(LS_LEFT, 0)
endfn

; the button for Edit layout: a pencil, on the accent while the layout is edited. The Tablet has none, its bars stay as they are
fn bar_edit cx:i64 ink:i64
  on = lt_on()
  a = ani(AK_ONE | (4096 + UX_LTON), on * 256, 160)
  if a != 0
    rrect(cx - 18, bary() + 6, 36, 36, pk(10, th_acc(), a))
  end
  if on != 0
    ink = 0xffffff
  end
  ic(28, cx - 10, bary() + 14, 20, ink)
  ux_hit(UX_LTON, cx - 20, bary() + 4, 40, 40)
endfn

; one round place of the right-hand row, 40 px wide, lit while what it opens is open
fn bar_spot id:i64 cx:i64 on:i64
  a = 0
  if on != 0
    a = 56
  end
  a = ani(AK_ONE | (4096 + id), a, 160)
  if a != 0
    rrect(cx - 18, bary() + 6, 36, 36, pk(10, bar_ink(), a))
  end
  ux_hit(id, cx - 20, bary() + 4, 40, 40)
endfn

; the speaker: no arcs when silent, a cross beside it when muted
fn bar_speaker -> i64
  if ss_get(S_MUTE) != 0
    ret 36
  end
  v = ss_get(S_VOL)
  if v == 0
    ret 37
  end
  if v <= 50
    ret 38
  end
  ret 11
endfn

; what the speaker opens: the volume, silence, and the way to the Audio Mixer
; under the speaker, wherever that stands
fn vol_x -> i64
  m = static TBM
  W = gget(G_W)
  el_bounds(BARX, 0, W - 2 * BARX, gget(G_H))
  el_anchor(m.u64[15] - 20, bary() + 4, 40, 40)
  el_float(300, 206, 0, 1, 0)
  ret el_at(0)
endfn
fn desk_vol
  x = vol_x()
  y = bar_foot() + 6
  desk_panel(x, y, 300, 206, 240)
  ux_hit(UX_BLOCK, x, y, 300, 206)
  was = cw()
  cw_set(0)
  ink = th_ink()
  v = ss_get(S_VOL)
  dk(F_BTN, x + 18, y + 16, AT_MX_MAIN, ink)
  s = static DRN
  n = put_pct(s, v)
  sl = slice s 0 n
  dt(F_BTN, x + 282 - dtw(F_BTN, sl), y + 16, sl, ink)
  slider(UX_VSL, x + 24, y + 48, 252, v)
  sep(x + 18, y + 90, 264)
  dk(F_BODY, x + 18, y + 106, AT_MX_MUTE, ink)
  toggle(UX_VMUTE, x + 236, y + 104, ss_get(S_MUTE))
  if sys_get(SYS_SND) == 0
    ux_off(x + 14, y + 42, 272, 34, T_W_AUDIO)
    ux_off(x + 230, y + 98, 58, 38, T_W_AUDIO)
  end
  btni(UX_VMIX, x + 18, y + 152, 264, 11 << 16 | AT_VOL_MIX)
  cw_set(was)
endfn
fn put_pct s:buf v:i64 -> i64
  n = 0
  if v > 99
    s[n] = 49
    n += 1
    v -= 100
    s[n] = 48
    n += 1
  else
    if v > 9
      s[n] = 48 + v / 10
      n += 1
    end
  end
  s[n] = 48 + v % 10
  s[n + 1] = 37
  ret n + 2
endfn
; 1 when the press was on the volume panel and it stays open
fn vol_click id:i64 x:i64 -> i64
  if id == UX_VSL
    ss_put(S_VOL, slider_val(vol_x() + 24, 252, x))
    ret 1
  end
  if id == UX_VMUTE
    set_flip(S_MUTE)
    ret 1
  end
  if id == UX_VMIX
    gset(G_MENU, 0)
    launch(A_MIX)
    ret 1
  end
  ret 0
endfn

; "Wed 30 Dec" in CLD; how long it is
fn bar_day -> i64
  day = gget(G_DAY) - 1
  v = cal_to_ymd(day)
  b = static CLD
  t = static ATB
  n = atext(AT_DY0 + cal_weekday(day))
  for i 0 n
    b[i] = t[i]
  end
  b[n] = 32
  n += 1
  d = v % 100
  if d >= 10
    b[n] = 48 + d / 10
    n += 1
  end
  b[n] = 48 + d % 10
  b[n + 1] = 32
  n += 2
  m = atext(AT_MON1 + v / 100 % 100 - 1)
  for i 0 3
    b[n + i] = t[i]
  end
  n += 3
  ret n
endfn
; the clock at the right end: the day and the time. Its room stays the same, so that the icons beside it stand still
fn bar_clkw -> i64
  if bar_dated() != 0
    ; as wide as this day is written: what stands beside it moves once a day, never with the minutes
    b = static CLD
    n = bar_day()
    s = slice b 0 n
    ret 105 + dtw(F_BODY, s)
  end
  ret 90
endfn
; 1 when the day is known and there is room for it
fn bar_dated -> i64
  if gget(G_DAY) == 0
    ret 0
  end
  if gget(G_W) < 1500
    ret 0
  end
  ret 1
endfn
static CLD 32
fn desk_clock right:i64
  ink = bar_ink()
  y = bary() + 12
  rx = right - 18
  n = clock_str()
  t = static TBC
  s = slice t 0 n
  x = rx - dtw(F_BTN, s)
  clock_roll(rx, y, s, ink)
  if bar_dated() != 0
    b = static CLD
    n = bar_day()
    s = slice b 0 n
    x = x - 9 - dtw(F_BODY, s)
    dt(F_BODY, x, y, s, mix(ink, bar_paper(), 40))
  end
  x0 = rx + 18 - bar_clkw()
  ux_hit(UX_CLOCK, x0, bary() + 4, bar_clkw() - 6, 40)
endfn

; the right half: the Hive, the account, VEGA, power supply, network, volume, messages, power
; what stands at the right of the top bar, and its place among the elements Lattice lays out
const TB_HIVE 10
const TB_BATT 11
const TB_CTL 12
const TB_NET 13
const TB_VOL 14
const TB_BELL 15
const TB_RULE 16
const TB_ACCT 17
const TB_POWER 18
const TB_CLOCK 19
static TBM 128           ; the element of each, + 1
fn bar_el k:i64 -> i64
  m = static TBM
  ret m.u64[k - TB_HIVE] - 1
endfn
; the middle of it, or -1 when it is not there
fn bar_mid k:i64 -> i64
  i = bar_el(k)
  if i < 0
    ret 0 - 1
  end
  if el_get(i, EC_OFF) != 0
    ret 0 - 1
  end
  if lt_a(i) < 128
    ret 0 - 1
  end
  ret el_get(i, EC_X) + el_get(i, EC_W) / 2
endfn
; the word beside the Hive's name, 0 for none
fn bar_hive -> i64
  hw = hive_word()
  if hw == 1
    ret T_HIVE_ON
  end
  if hw == 2
    ret T_HIVE_ASK1
  end
  if hw == 3
    ret T_HIVE_OFF
  end
  ret 0
endfn
; what matters least goes first on a narrow screen: the account, then the network, then the sound
fn bar_lay W:i64
  m = static TBM
  for k 0 16
    m.u64[k] = 0
  end
  el_begin(0, 32)
  r = el_open(EK_ROW, 1)
  el_flag(r, EF_END)
  el_pad(r, 0, 0, 0)
  pw = utw(F_BODY, T_HIVE) + 50
  st = bar_hive()
  if st != 0
    pw += utw(F_BODY, st) + 8
  end
  pw = ani(AK_ONE | 17, pw, 260)
  for k TB_HIVE 20
    w = 40
    rank = 0
    if k == TB_HIVE
      w = pw
    end
    if k == TB_RULE
      w = 12
      rank = 7
    end
    if k == TB_CLOCK
      w = bar_clkw()
    end
    if k == TB_ACCT
      rank = 6
    end
    if k == TB_NET
      rank = 5
    end
    if k == TB_VOL
      rank = 4
    end
    use_ = 1
    if k == TB_BATT
      use_ = (sys_get(SYS_BATST) >> 4) & 1
    end
    if use_ != 0
      i = el_box(k, w, w, 40)
      el(i, EC_RANK, rank)
      m.u64[k - TB_HIVE] = i + 1
    end
  end
  el_close()
  ; from the end of the menus to the end of the bar
  x = W / 2
  lt_solve(LS_BAR, x, bary() + 4, W - BARX - x, 40)
  i = bar_mid(TB_VOL)
  if i < 0
    i = W - BARX - 300
  end
  m.u64[15] = i
endfn
fn desk_topright
  bar_is(PT_TOP)
  ink = bar_ink()
  fb = static FB
  W = gget(G_W)
  cy = bary() + BARH / 2
  om = gget(G_MENU)
  bar_lay(W)
  clk = bar_mid(TB_CLOCK)
  if clk >= 0
    desk_clock(el_get(bar_el(TB_CLOCK), EC_X) + el_get(bar_el(TB_CLOCK), EC_W))
  end
  mx = static MX
  mx.u64[6] = bar_mid(TB_POWER) - 228
  ; One row of line icons in the bar's ink, all 20 px, the size at which their strokes fill whole pixels.
  ; The Hive's pill stands at the left end, where it can grow. Lattice places all of it (bar_lay), and a place
  ; below 0 means that the user hid it or that there is no room.
  ; A battery stands left of the quick settings only where one is read (docs/DESIGN.md: numbers are measured or not shown)
  dim = mix(ink, bar_paper(), 130)
  cx = bar_mid(TB_POWER)
  if cx >= 0
    on = 0
    if ov(25) == 7
      on = 1
    end
    bar_spot(UX_MENUT + 6, cx, on)
    ic(18, cx - 10, cy - 10, 20, ink)
  end
  ; the account: its first letter on a violet disc
  cx = bar_mid(TB_ACCT)
  if cx >= 0
    bar_spot(UX_ACCT, cx, 0)
    rrect(cx - 14, cy - 14, 28, 28, pk(14, pu_tint(PU_VIOLET), 256))
    un = static NB
    if gget(G_NAMELEN) == 0
      ; nobody gave a name: N, as on the sign-in screen
      un[0] = 78
    end
    if un[0] != 0
      un = static DRN
      nm = static NB
      un[0] = nm[0]
      if un[0] >= 97
        if un[0] <= 122
          un[0] = un[0] - 32
        end
      end
      s = slice un 0 1
      lw = dtw(F_SMALL, s)
      dt(F_SMALL, cx - lw / 2, cy - 10, s, pu_ink(PU_VIOLET))
    end
  end
  cx = bar_mid(TB_RULE)
  if cx >= 0
    rrect(cx, cy - 11, 1, 22, pk(0, ink, 50))
  end
  ; messages
  cx = bar_mid(TB_BELL)
  if cx >= 0
    on = 0
    if om == 9
      on = 1
    end
    bar_spot(UX_BELL, cx, on)
    nn = note_count()
    if bell_swing(cx - 10, cy - 10, nn + msg_new(), ink) == 0
      ic(15, cx - 10, cy - 10, 20, ink)
    end
    ; the count grows for a moment when it changes
    up = ani_arc(ani_since(AK_ONE | 16, nn * 100 + msg_new()), 320) * 3 / 256
    ; how many things need an answer, in the accent; a dot in the bar's own ink for what has come since the list was last seen
    if nn != 0
      rrect(cx + 1 - up, cy - 15 - up, 17 + 2 * up, 17 + 2 * up, pk(8 + up, th_acc(), 256))
      dn = static DRN
      dn[0] = 48 + imin(nn, 9)
      s = slice dn 0 1
      dt(F_TINY, cx + 10 - dtw(F_TINY, s) / 2, cy - 15, s, 0xffffff)
    else
      if msg_new() != 0
        rrect(cx + 4 - up, cy - 12 - up, 8 + 2 * up, 8 + 2 * up, pk(4 + up, ink, 256))
      end
    end
  end
  ; the volume
  cx = bar_mid(TB_VOL)
  if cx >= 0
    on = 0
    if om == 10
      on = 1
    end
    bar_spot(UX_VOL, cx, on)
    col = ink
    if sys_get(SYS_SND) == 0
      col = dim
    end
    ic(bar_speaker(), cx - 10, cy - 10, 20, col)
  end
  ; the network: paler while nothing is connected
  cx = bar_mid(TB_NET)
  if cx >= 0
    bar_spot(UX_NET, cx, 0)
    col = ink
    if clamp(gget(G_NET), 0, 3) == 0
      col = dim
    end
    ic(10, cx - 10, cy - 10, 20, col)
  end
  ; quick settings: two sliders. It stood in the taskbar as four signal bars
  cx = bar_mid(TB_CTL)
  if cx >= 0
    bar_spot(UX_CTL, cx, pn_shown(A_CTL))
    ic(48, cx - 10, cy - 10, 20, ink)
  end
  ; the battery, only where one is read: filled as far as it is charged, red when nearly empty, a bolt before it while on mains
  bst = sys_get(SYS_BATST)
  cx = bar_mid(TB_BATT)
  if cx >= 0
    bar_spot(UX_BATT, cx, 0)
    if bst & 10 != 0
      ; on mains: the bolt before the battery, so that the charge can still be read
      ic(39, cx - 19, cy - 8, 16, ink)
      cx += 4
    end
    ic(77, cx - 10, cy - 10, 20, ink)
    bp = clamp(sys_get(SYS_BATT), 0, 100)
    bw = (bp * 11 + 50) / 100
    col = ink
    if bp <= 15
      if bst & 10 == 0
        col = 0xe0566a
      end
    end
    if bw > 0
      rrect(cx - 7, cy - 3, bw, 6, pk(1, col, 256))
    end
  end
  ; the Hive: one button for the agents and VEGA. Beside its name a word only when there is something to say,
  ; and filled with the accent only when an agent waits for an answer
  hw = hive_word()
  st = bar_hive()
  ; it widens for the word and then the word comes in
  e = bar_el(TB_HIVE)
  pw = el_get(e, EC_W)
  wa = clamp((ani_since(AK_ONE | 18, st) - 110) * 256 / 170, 0, 256)
  px = el_get(e, EC_X)
  if bar_mid(TB_HIVE) < 0
    lt_over(LS_BAR, 0)
    ret
  end
  al = 128
  if pn_shown(A_HIVE) != 0
    al = 220
  end
  hk = 0x2a1016
  hc = 0x7b5bd6
  if hw == 2
    rrect(px, cy - 15, pw, 30, pk(15, th_acc(), 256))
    hk = 0xffffff
    hc = 0xffffff
  else
    if bar_night() != 0
      ; on dark glass the pill is a lighter pane of the same glass, with pale writing
      al = al / 5
      hk = th_ink()
      hc = th_muted()
      if bar_own(PT_TOP) >= 0
        hk = 0xffffff
        hc = 0xffffff
      end
    end
    rrect(px, cy - 15, pw, 30, pk(15, 0xffffff, al))
    rrect(px, cy - 15, pw, 30, pk(15, 0xffffff, 20))
    if hw == 3
      if bar_night() == 0
        hc = 0x8a5a66
      end
    end
    if hw == 1
      ; while an agent works the pill breathes, once in three seconds
      if ss_get(S_REDUCE) == 0
        rrect(px, cy - 15, pw, 30, pk(15, 0x7b5bd6, 22 + 20 * fx_sin(mo_clock() % 3000 * 1024 / 3000) / 4096))
      end
    end
  end
  ; a hexagon, one cell of the hive, in place of the robot
  ic(35, px + 9, cy - 10, 20, hc)
  r = t_body(px + 34, cy - 12, T_HIVE, hk)
  if st != 0
    sk = hk
    if hw != 2
      if bar_night() == 0
        sk = 0x664850
      end
    end
    ani_fade(px, cy - 15, pw, 30, wa)
    r = t_body(px + 42 + utw(F_BODY, T_HIVE), cy - 12, st, sk)
    ani_fade_end()
  end
  ux_hit(UX_HIVE, px, cy - 18, pw, 36)
  lt_over(LS_BAR, 0)
endfn

; ---------------------------------------------------------------- the dock: every app, search, the pinned apps, the running ones
; pinned: Files, Browser, Terminal, Editor, VEGA. Settings is in the NeOS menu, the drawer and Quick settings
fn dock_pin i:i64 -> i64
  if i < 3
    ret i + 1
  end
  ret i + 2
endfn
; the running apps that are not pinned, in the order in which they were opened: how many, then their numbers
const DRUN_MAX 16
static DRUN 144
; the tiles as they were last drawn: how many, then the app of each << 32 | where it begins
static DCKX 200
const UX_DRUN 800
; a tile of the dock, the room one takes and the dock's height: 42, 54 and 60 unless the look says otherwise
fn dock_tile -> i64
  ret lk_or(LK_DOCK_SIZE, 42)
endfn
fn dock_pitch -> i64
  ret dock_tile() + 12
endfn
fn dock_h -> i64
  ret dock_tile() + 18
endfn
; 1 when the dock shows app a because it is open: a panel at a side of the screen does not count
fn dock_runs a:i64 -> i64
  for i 0 PINS
    if dock_pin(i) == a
      ; taken off the dock by hand (Edit layout), it shows while it runs, like any other
      if le_get(LS_DOCK, DK_PIN + a, LP_HIDE) == 0
        ret 0
      end
    end
  end
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if wget(i, W_APP) == a
        if wm_docked(i) + mds_of(a) == 0
          ret 1
        end
      end
    end
  end
  ret 0
endfn
; those that were closed leave the list, new ones come at its end; how many fit is most
fn dock_sync most:i64 -> i64
  d = static DRUN
  n = 0
  m = d.u64[0]
  for i 0 m
    a = d.u64[1 + i]
    if dock_runs(a) != 0
      d.u64[1 + n] = a
      n += 1
    end
  end
  for a 1 NAPPS
    if dock_runs(a) != 0
      have = 0
      for i 0 n
        if d.u64[1 + i] == a
          have = 1
        end
      end
      if have == 0
        if n < DRUN_MAX
          d.u64[1 + n] = a
          n += 1
        end
      end
    end
  end
  d.u64[0] = n
  ret imin(n, most)
endfn
; where the tile of app a begins
fn dock_tx a:i64 -> i64
  t = static DCKX
  for i 0 t.u64[0]
    if t.u64[1 + i] >> 32 == a
      ret t.u64[1 + i] & 0xffffffff
    end
  end
  ret 0
endfn
; the app whose tile control k is, or 0
fn dock_of k:i64 -> i64
  a = k - UX_DOCK
  if a > 0
    if a < 30
      ret a
    end
  end
  a = k - UX_DRUN
  if a >= 0
    if a < DRUN_MAX
      d = static DRUN
      if a < d.u64[0]
        ret d.u64[1 + a]
      end
    end
  end
  ret 0
endfn
fn dock_rule x:i64 y:i64
  rrect(x, y + 13, 1, dock_h() - 26, pk(0, bar_ink(), 56))
endfn
; the tile of app a at x, control k, with the mark under it while it is open
fn dock_app a:i64 k:i64 x:i64 y:i64
  t = static DCKX
  t.u64[1 + t.u64[0]] = (a << 32) | x
  t.u64[0] = t.u64[0] + 1
  if dkg(6) != 0
    ret
  end
  ink = bar_ink()
  d = dock_tile()
  id = wm_find(a)
  front = 0
  if id != 0
    if id == gget(G_FOCUS)
      front = 1
    end
  end
  al = front * 26
  if ux_over(x - 6, y + 3, d + 12, d + 12) != 0
    al = imax(al, 16)
  end
  al = ani(AK_DOCKF | a, al, 200)
  if al != 0
    rrect(x - 4, y + 3, d + 8, d + 4, pk(11, ink, al))
  end
  lf = static TLIFT
  hop = dock_hop(a, imin(id, 1))
  if k < UX_DRUN
    lf.u64[1] = hop
  end
  lf.u64[0] = dock_wave(t.u64[0] - 1)
  app_tile(a, x, y + 5, d)
  ; the mark grows out of the dot when the app comes to the front. The one in front: long and in the accent
  mw = 0
  if id != 0
    mw = 8 + front * 14
  end
  mw = ani(AK_DOCKM | a, mw, 220) / 2 * 2
  if mw != 0
    if front != 0
      rrect(x + d / 2 - mw / 2, y + d + 9, mw, 4, pk(2, dock_mark(), 256))
    else
      rrect(x + d / 2 - mw / 2, y + d + 9, mw, 4, pk(2, ink, 180))
    end
  end
  ux_hit(k, x - 6, y + 3, d + 12, d + 12)
  mx = gget(G_MX)
  if gget(G_MY) < y
    ret
  end
  if mx < x - 6
    ret
  end
  if mx >= x + 6 + d
    ret
  end
  if ov(0) != OV_PEEK
    if ov(0) != OV_MENU
      if tip_on() == 0
        dock_tip(x + d / 2, y, app_tk(a))
      end
    end
  end
endfn
; the accent, or the bar's own ink where the bar is dark
fn dock_mark -> i64
  if bar_ink() == 0xffffff
    ret 0xffffff
  end
  if st_dark() != 0
    ret bar_ink()
  end
  ret th_acc()
endfn
; the dock on Lattice: Start, the search line, the pinned apps, the apps that run (one unit, which animates by itself) and Task View. bw: how
; wide the search line is, below 0 when there is none; run: the room of the running apps
const DK_START 1
const DK_FIND 2
const DK_RULE 3
const DK_RUN 4
const DK_TASK 5
const DK_PIN 100
fn dock_wide -> i64
  s = static DKE
  ret s.u64[1]
endfn
fn dock_lay x:i64 y:i64 bw:i64 run:i64
  dh = dock_h()
  el_begin(0, 32)
  r = el_open(EK_ROW, 51)
  el_pad(r, 0, 0, 0)
  i = el_box(DK_START, 50, 50, dh)
  el_flag(i, EF_LOCK)
  lack = imin(bw, 0)
  if bw > 0
    i = el_box(DK_FIND, 120, bw, dh)
  end
  i = el_box(DK_RULE, 23 + lack, 23 + lack, dh)
  for k 0 PINS
    i = el_box(DK_PIN + dock_pin(k), dock_pitch(), dock_pitch(), dh)
  end
  if run > 0
    i = el_box(DK_RUN, run, run, dh)
  end
  i = el_box(DK_TASK, 56, 56, dh)
  el_close()
  all = 129 + bw + PINS * dock_pitch() + run
  lt_solve(LS_DOCK, x + 10, y, dock_wide() - 21, dh)
  ; what was made wider or taken away by hand makes the whole dock wider or narrower, from the next picture on
  n = el_count()
  sum = 0
  for i 1 n
    if (el_get(i, EC_FLAGS) & EF_GONE) == 0
      sum += el_get(i, EC_IW)
    end
  end
  s = static DKE
  s.u64[0] = sum - all
endfn
static DKE 16            ; how much wider the dock is by what was changed by hand; its width now
fn desk_bottom
  bar_is(PT_DOCK)
  ink = bar_ink()
  dp = dock_pitch()
  dh = dock_h()
  W = gget(G_W)
  y = dock_y() + fl_bar_dy()
  bw = clamp(W - 1030, 200, 250)
  ; without the search line only its margins go too
  if lk_or(LK_DOCK_SEARCH, 1) == 0
    bw = 0 - 10
  end
  ; all that is always there, then the running apps with a line before them
  s = static DKE
  wid = bw + 162 + PINS * dp - 12 + ani(AK_ONE | 27, s.u64[0], 260)
  n = dock_sync((W - 2 * BARX - wid - 16) / dp)
  ; the dock makes room for an app that opens and closes up behind one that has gone
  run = 0
  if n != 0
    run = 16 + n * dp
  end
  run = ani(AK_ONE | 19, run, 260)
  wid += run
  ; the apps that are open when the dock first shows are simply there
  first = 0
  if ani_since(AK_ONE | 20, 1) == ANI_LONG
    first = 256
  end
  dkg_set(4, wid)
  ; Start is this bar grown tall (find.p): both sides move out, the search line takes the room, and the sheet rises from here
  g = mo_px(mo.st_g)
  x = (W - wid) / 2
  if g > 0
    w = wid + (imax(st_wide(), wid) - wid) * g / 256
    bw += w - wid
    wid = w
    x = (W - wid) / 2
    if brs(2) != 0
      ; attached to the edge the bar stays what it is, and the sheet rises out of it
      desk_bar(x, y, wid, dh)
    end
    dkg_set(5, 1)
    ; Start's sheet is light or dark as the look is, whatever the background behind the bar is
    ink = bar_ink()
    st_sheet(x, y + dh, wid, g)
  else
    dkg_set(0, x)
    dkg_set(1, y)
    dkg_set(2, wid)
    dkg_set(3, dh)
    desk_bar(x, y, wid, dh)
    bar_light(1, x, y, wid, dh)
  end
  ; while something is typed the search line reaches over the apps beside it
  f = mo_px(mo.st_f)
  s.u64[1] = wid
  dock_lay(x, y, bw, run)
  e = lt_key_at(DK_FIND)
  sx = x + 60
  sw = bw
  if e >= 0
    sx = el_get(e, EC_X)
    sw = el_get(e, EC_W)
  else
    bw = 0 - 10
  end
  ; Start is beside it only while nobody has put it elsewhere
  e = lt_key_at(DK_START)
  stx = el_get(e, EC_X) - 10
  sl = x + 60
  if stx != x
    sl = x + 14
  end
  sw += (x + wid - 14 - sl - sw) * f / 256
  sx += (sl - sx) * f / 256
  if f > 240
    dkg_set(6, 1)
  end
  nh = 0 - 1
  if gget(G_START) * gget(G_QLEN) != 0
    nh = 0
  end
  q = static DKS
  q.u64[4] = x
  q.u64[5] = y
  q.u64[6] = wid
  q.u64[7] = dh
  ; the middle of what has a size of its own
  m = y + dh / 2 - 30
  t = static DCKX
  t.u64[0] = 0
  ; every app: nine squares
  if gget(G_START) != 0
    rrect(stx + 10, m + 8, 44, 44, pk(11, ink, 40))
  end
  ; they spread a little under the pointer
  sp = 0
  if ux_over(stx + 10, m + 9, 44, 42) != 0
    sp = 2
  end
  sp = ani(AK_ONE | 21, sp * 16, 200) / 16
  for i 0 9
    rrect(stx + 29 + (i % 3 - 1) * (9 + sp), m + 27 + (i / 3 - 1) * (9 + sp), 6, 6, pk(3, ink, 250))
  end
  ux_hit(UX_START, stx + 10, m + 9, 44, 42)
  if f == 0
    if bw > 0
      dock_search(sx, m + 9, sw)
    end
  end
  ; nothing that is covered, or about to be, takes a press
  if nh == 0
    nh = ux_mark()
  end
  e = lt_key_at(DK_RULE)
  if e >= 0
    dock_rule(el_get(e, EC_X) + 14 + imin(bw, 0), y)
  end
  for i 0 PINS
    e = lt_key_at(DK_PIN + dock_pin(i))
    if e >= 0
      dock_app(dock_pin(i), UX_DOCK + dock_pin(i), el_get(e, EC_X) + 6, y)
    end
  end
  e = lt_key_at(DK_RUN)
  if e * n > 0
    x = el_get(e, EC_X) + 6
    dock_rule(x + 1, y)
    d = static DRUN
    for i 0 n
      a = d.u64[1 + i]
      ; its place among the others, and how far it has come up if it is new
      tx = x + 16 + ani(AK_DOCKX | a, i * dp, 260)
      v = ani_from(AK_DOCKN | a, first, 256, 300)
      lf = static TLIFT
      lf.u64[1] = 0 - (256 - v) * 14 / 256
      ani_fade(tx - 6, y + 1, dp, dh - 2, v)
      dock_app(a, UX_DRUN + i, tx, y)
      ani_fade_end()
    end
  end
  ; Task View: two sheets, one behind the other
  e = lt_key_at(DK_TASK)
  if (e + 1) * (1 - dkg(6)) > 0
    x = el_get(e, EC_X) + 7
    dock_rule(x, y)
    x += 9
    if ov(0) == OV_TASK
      rrect(x, m + 10, 40, 40, pk(10, ink, 56))
    end
    ic(95, x + 10, m + 20, 20, ink)
    ux_hit(UX_TVB, x, m + 9, 40, 42)
  end
  lt_over(LS_DOCK, 0)
  if nh >= 0
    ux_forget(nh)
  end
  if f != 0
    dock_search(sx, m + 9, sw)
  end
  dkg_set(5, 0)
  dkg_set(6, 0)
endfn

; the one search line there is. Closed it opens Start; open it holds what is typed. The key that does the same, or that closes it,
; stands at its end
fn dock_search x:i64 y:i64 w:i64
  open = gget(G_START)
  if open != 0
    c = th_acc()
    if st_dark() != 0
      c = th_soft()
    end
    rrect(x - 1, y - 1, w + 2, 44, pk(22, c, 256))
    rrect(x + 1, y + 1, w - 2, 40, pk(20, th_card(), 256))
  else
    rrect(x, y, w, 42, pk(21, mix(th_card(), th_ink(), 40), 256))
    rrect(x + 1, y + 1, w - 2, 40, pk(20, th_card(), 256))
  end
  ic(19, x + 15, y + 11, 20, th_muted())
  kw = utw(F_TINY, T_SUPER) + 16
  if open != 0
    kw = dkw(F_TINY, AT_DS_KESC) + 16
  end
  rrect(x + w - kw - 12, y + 11, kw, 20, pk(6, th_ink(), 24))
  if open != 0
    dk(F_TINY, x + w - kw - 4, y + 13, AT_DS_KESC, th_ink())
  else
    r = utx(F_TINY, F_TINY_ASC, x + w - kw - 4, y + 13, T_SUPER, th_ink())
  end
  ql = gget(G_QLEN)
  if open * ql != 0
    q = static QB
    s = slice q 0 ql
    ln_draw(F_BODY, x + 47, y + 9, s, fit(w - kw - 80, th_ink()))   ; apps/line.p
  else
    k = AT_DS_HINT
    if open != 0
      if tl_edit() != 0
        k = AT_TL_FIND
      end
      ; the caret, at rest for whoever wants less motion
      if ss_get(S_REDUCE) != 0
        rrect(x + 45, y + 10, 2, 22, pk(0, th_acc(), 256))
      else
        if tick_real() / 15 % 2 == 0
          rrect(x + 45, y + 10, 2, 22, pk(0, th_acc(), 256))
        end
      end
    end
    dk(F_BODY, x + 50 - 3 * (1 - open), y + 11, k, th_muted())
  end
  if open != 0
    cur_area(x, y, w, 42, CU_TEXT)
  end
  ux_hit(UX_SEARCH, x, y, w, 42)
endfn

; the name of a pinned app, above it
fn dock_tip cx:i64 y:i64 k:i64
  tw = utw(F_SMALL, k)
  a = ani_from(AK_ONE | 22, 0, 256, 150)
  ; from tile to tile it glides
  lw = imax(ani(AK_ONE | 23, tw + 24, 170), tw + 10)
  cx = ani(AK_ONE | 24, cx, 170)
  lx = imax(cx - lw / 2, 4)
  ani_fade(lx - 2, y - 38, lw + 4, 38, a)
  y += (256 - a) * 6 / 256
  c = 0x240a10
  if st_dark() != 0
    c = th_field()
  end
  rrect(lx, y - 36, lw, 28, pk(8, c, 235))
  utc(F_SMALL, F_SMALL_ASC, lx + lw / 2, y - 30, k, 0xffffff)
  ani_fade_end()
endfn

; a look on trial: keep it, or it goes back by itself (apps/look.p)
fn desk_trial
  left = lk_trial()
  if left == 0
    ret
  end
  ; so does the Theme Maker, in its own window
  if tm_at() != 0
    ret
  end
  x = (gget(G_W) - 520) / 2
  y = bar_foot() + 12
  desk_panel(x, y, 520, 56, 240)
  ux_hit(UX_BLOCK, x, y, 520, 56)
  a = dk(F_SMALL, x + 20, y + 19, AT_PN_TRIAL, th_ink())
  b = dnum(F_SMALL, x + 20 + a, y + 19, left, th_ink())
  dk(F_SMALL, x + 20 + a + b, y + 19, AT_PN_TSEC, th_ink())
  desk_hot(1)
  desk_btn(UX_KEEP, x + 316, y + 13, 90, T_KEEP)
  desk_btn(UX_BACK, x + 414, y + 13, 90, T_UNDO)
endfn

; ---------------------------------------------------------------- what the controls do
; a click on a shell control; 1 if it was one of ours. Called before anything else on the desktop.
fn desk_click id:i64 x:i64 y:i64 -> i64
  if lt_click(id, x) != 0
    ret 1
  end
  if pm_click(id) != 0
    ret 1
  end
  if id == UX_KEEP
    r = lk_keep()
    ret 1
  end
  if id == UX_BACK
    r = lk_undo()
    ret 1
  end
  if id == UX_HIVE
    pn_toggle(A_HIVE)
    ret 1
  end
  a = id - UX_AGENT
  if a >= 0
    if a < 5
      pn_toggle(A_HIVE)
      ret 1
    end
  end
  if id == UX_CTL
    pn_toggle(A_CTL)
    ret 1
  end
  if id == UX_BELL
    gset(G_START, 0)
    ; the list already stands under Quick settings: then the bell leaves the list alone and puts the switches away
    if notes_below() != 0
      pn_toggle(A_CTL)
    end
    nl_page(0, 0)
    gset(G_MENU, 9)
    ret 1
  end
  if notes_click(id) != 0
    ret 1
  end
  if id == UX_VOL
    gset(G_START, 0)
    gset(G_MENU, 10)
    ret 1
  end
  if id == UX_NET
    settings_open(SC_NETWORK)
    ret 1
  end
  if id == UX_BATT
    settings_open(SP_POWER)
    ret 1
  end
  if id == UX_ACCT
    settings_open(SC_ACCOUNTS)
    ret 1
  end
  a = id - UX_SCR
  if a >= 0
    if a < scr_count()
      wm_screen(a)
      ret 1
    end
  end
  a = id - UX_PANELB
  if a >= 0
    if a < 4
      if a == 0
        pn_toggle(A_VEGA)
      else
        pn_toggle(A_JEPA + a - 1)
      end
      ret 1
    end
  end
  if gget(G_START) != 0
    if dr_click(id) != 0
      ret 1
    end
  end
  if id == UX_TVB
    tv_toggle()
    ret 1
  end
  f = gget(G_FOCUS)
  if id == UX_WCLOSE
    wm_close(f)
    ret 1
  end
  if id == UX_WMAX
    wm_toggle_max(f)
    ret 1
  end
  if id == UX_WMIN
    wm_minimise(f)
    ret 1
  end
  ret 0
endfn

; the two ways out in Quick settings: 0 locks, 1 opens the power menu, where the user still chooses (prog/desk.txt)
fn leave_ask k:i64
  if k == 0
    gset(G_MENU, 0)
    power_do(0)
    ret
  end
  bar_open(6)
endfn
