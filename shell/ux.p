; ux.p: the rules every control follows, in one place.
;   * every control registers a hit region while it is drawn (window 0 is the shell);
;   * hovering lifts it, holding the button presses it in, and it acts on RELEASE, so sliding off cancels;
;   * Ctrl+Tab (plain Tab on setup, login and Start) moves a focus ring, with Shift backwards, Enter presses it and the
;     arrows move a focused slider;
;   * a control that cannot work yet is dimmed and says why when pointed at.
; Compact P-Type (lowered by `p op`). Uses uW's hit table, wm.p cells and the shapes in ui.p.
const G_PRESS 41
const G_BTN 42
const G_KF 43
const G_MENU 44
const G_PX 45
const G_PY 46
const G_CLICKT 47
const G_CLICKW 48
const G_POWER 49
; what the drive's own start-up check is to do after wrong passwords (wm.p wipe_set, boot/main.p nes_request)
const G_NESEC 52
; its answer to a new drive password: 1 done, 2 the current one is wrong, 3 the drive did not take it
const G_NESR 53
; ids of shell controls (window 0). Dimmed controls have id UX_OFF + the string that says why.
const UX_START 1
const UX_SEARCH 2
const UX_DOCK 100
const UX_AGENT 20
const UX_CLOCK 26
const UX_MENUT 30
; an app in the drawer: one for each number an app can have (APP_MAX), in the range above the dimmed controls
const UX_PIN 2048
const UX_OK 70
const UX_OPT 71
const UX_BLOCK 999
const UX_OFF 1024
const UX_WINBTN 3001

; ---------------------------------------------------------------- the table of controls on screen
const UX_MAX 511
static UXT 20480

fn ux_clear
  tip_clear()
  t = static UXT
  t.u64[0] = 0
  s = static UXS
  s.u64[0] = 0
  h = static UXH
  h.u64[0] = 0
  y = static WHYT
  y.u64[0] = 0
  cy_clear()
endfn

; what a button without a word is called, shown when it is pointed at: how many, then x y w h and the string (as for ux_off)
static UXH 1288
fn ux_hint x:i64 y:i64 w:i64 h:i64 why:i64
  t = static UXH
  n = t.u64[0]
  if n >= 32
    ret
  end
  o = n * 5 + 1
  t.u64[o] = x
  t.u64[o + 1] = y
  t.u64[o + 2] = w
  t.u64[o + 3] = h
  t.u64[o + 4] = why
  t.u64[0] = n + 1
endfn

; the string for a control at exactly this place, plus 1, or 0
fn ux_hinted x:i64 y:i64 w:i64 h:i64 -> i64
  t = static UXH
  n = t.u64[0]
  r = 0
  for i 0 n
    o = i * 5 + 1
    if t.u64[o] == x
      if t.u64[o + 1] == y
        if t.u64[o + 2] == w
          if t.u64[o + 3] == h
            r = t.u64[o + 4] + 1
          end
        end
      end
    end
  end
  ret r
endfn

; the sliders of this frame: how many, then key x y w h of each
; word 81: the drag area a held button has begun on (ux_drag_area)
static UXS 656
fn ux_slider k:i64 x:i64 y:i64 w:i64 h:i64
  s = static UXS
  n = s.u64[0]
  if n >= 16
    ret
  end
  o = n * 5 + 1
  s.u64[o] = k
  s.u64[o + 1] = x
  s.u64[o + 2] = y
  s.u64[o + 3] = w
  s.u64[o + 4] = h
  s.u64[0] = n + 1
endfn
; a place that follows the held pointer both ways (a canvas): the app gets clicks whose region number carries the phase in bits 12 and 13
fn ux_drag_area k:i64 x:i64 y:i64 w:i64 h:i64
  ux_slider(k, x, y, w, h | (1 << 32))
endfn
; the same for lines of text, n regions from k on, each told apart when it is pressed: the pointer is followed over all of them
fn ux_drag_rows k:i64 n:i64 x:i64 y:i64 w:i64 h:i64
  ux_slider(k, x, y, w, h | (1 << 32) | ((n & 0xfff) << 40))
endfn
; the drag that has begun goes on as something else (shell/carry.p): its area hears no more of it
fn ux_undrag
  s = static UXS
  s.u64[81] = 0
endfn
; the button is down: when it went down on a slider, set that to where the pointer is and say 1
fn ux_slide px:i64 -> i64
  k = gget(G_PRESS)
  if ux_live(k) == 0
    ret 0
  end
  win = k >> 12
  if win != 0
    ; an open menu or drawer takes the press
    if gget(G_MENU) + gget(G_START) != 0
      ret 0
    end
  end
  s = static UXS
  for i 0 s.u64[0]
    o = i * 5 + 1
    if k - s.u64[o] u< imax((s.u64[o + 4] >> 40) & 0xfff, 1)
      x = clamp(px, s.u64[o + 1], s.u64[o + 1] + s.u64[o + 3] - 1)
      if win == 0
        ret vol_click(k & 4095, x)
      end
      hh = s.u64[o + 4]
      if hh >> 32 != 0
        ; a drag area: the app hears where the pointer is, across and down, and whether this is the begin (1), a move (2) or the end (3)
        y = clamp(gget(G_MY), s.u64[o + 2], s.u64[o + 2] + (hh & 0xffffffff) - 1)
        if s.u64[81] != k
          s.u64[81] = k
          ; it begins where the button went down, not where the pointer has got to since
          bx = clamp(gget(G_PX), s.u64[o + 1], s.u64[o + 1] + s.u64[o + 3] - 1)
          by = clamp(gget(G_PY), s.u64[o + 2], s.u64[o + 2] + (hh & 0xffffffff) - 1)
          apps_drag(win, (1 << 12) | (k & 4095), bx, by)
          if gget(G_BTN) != 0
            ret 1
          end
        end
        if gget(G_BTN) != 0
          apps_drag(win, (2 << 12) | (k & 4095), x, y)
        else
          s.u64[81] = 0
          apps_drag(win, (3 << 12) | (k & 4095), x, y)
        end
        ret 1
      end
      apps_click(win, x, s.u64[o + 2] + hh / 2)
      ret 1
    end
  end
  ret 0
endfn

; register a control; k = (window << 12) | id
fn ux_hit k:i64 x:i64 y:i64 w:i64 h:i64
  t = static UXT
  n = t.u64[0]
  if n >= UX_MAX
    ret
  end
  o = n * 5 + 1
  t.u64[o] = k
  t.u64[o + 1] = x
  t.u64[o + 2] = y
  t.u64[o + 3] = w
  t.u64[o + 4] = h
  t.u64[0] = n + 1
endfn

; the key registered last (drawn on top) under a point, or 0
fn ux_at x:i64 y:i64 -> i64
  t = static UXT
  n = t.u64[0]
  r = 0
  for i 0 n
    o = i * 5 + 1
    dx = x - t.u64[o + 1]
    dy = y - t.u64[o + 2]
    if dx >= 0
      if dy >= 0
        if dx < t.u64[o + 3]
          if dy < t.u64[o + 4]
            r = t.u64[o]
          end
        end
      end
    end
  end
  ret r
endfn

; the topmost control under a point: (window << 12) | id, or 0
fn ux_key x:i64 y:i64 -> i64
  k = ux_at(x, y)
  id = k & 4095
  if id == 0
    ret 0
  end
  if id == UX_BLOCK
    ret 0
  end
  ret k
endfn

; 1 for a control that can be pressed (not a blocker, not dimmed)
fn ux_live k:i64 -> i64
  id = k & 4095
  if id == 0
    ret 0
  end
  if id == UX_BLOCK
    ret 0
  end
  if id >= UX_OFF
    if id < 2048
      ret 0
    end
  end
  ret 1
endfn

; table row of the last region registered with key k (0 = none; rows count from 1)
fn ux_row k:i64 -> i64
  t = static UXT
  n = t.u64[0]
  r = 0
  for i 0 n
    if t.u64[i * 5 + 1] == k
      r = i + 1
    end
  end
  ret r
endfn

; field 1..4 (x y w h) of table row r
fn ux_field r:i64 f:i64 -> i64
  t = static UXT
  ret t.u64[(r - 1) * 5 + 1 + f]
endfn

; a rounded ring of width 2 around a rectangle
fn ux_ring x:i64 y:i64 w:i64 h:i64 col:i64
  r = h / 2
  if r > 14
    r = 14
  end
  fx_rect(x, y, w, h, r)
  if gq_on() != 0
    gq_ring(col)
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_RING, x - 1, y - 1, x + w + 1, y + h + 1)
    rp_box(k, 0)
    rp_arg(k, 5, col)
    rp_seal(k, 6)
    ret
  end
  ring_cpu(col)
endfn
fn ring_cpu col:i64
  fb = static FB
  x = fxget(FX_RX)
  y = fxget(FX_RY)
  w = fxget(FX_RW)
  h = fxget(FX_RH)
  W = gget(G_W)
  H = gget(G_H)
  x0 = clx(x - 1)
  x1 = clx(x + w + 1)
  y0 = cly(y - 1)
  y1 = cly(y + h + 1)
  for py y0 y1
    for px x0 x1
      d = sdf(px, py)
      if d < 16
        if d > 0 - 40
          p = py * W + px
          fb.u32[p] = mix(fb.u32[p], col, 220)
        end
      end
    end
  end
endfn

; a soft light over a control and a shade while it is held: vp = light << 16 | shade, each 0 to 256 (shell/live.p)
fn ux_wash x:i64 y:i64 w:i64 h:i64 vp:i64
  fb = static FB
  r = h / 2
  if r > 14
    r = 14
  end
  d = th_dark()
  down = vp & 0xffff
  if down != 0
    sty(r, 0x000000, 62 * down / 256)
    flat(fb, x, y, w, h)
  end
  v = (vp >> 16) * (256 - down) / 256
  if v == 0
    ret
  end
  if d != 0
    sty(r, 0xffffff, 30 * v / 256)
  else
    sty(r, 0x300f12, 18 * v / 256)
  end
  flat(fb, x, y, w, h)
  ; the light falls from above and is gone at the lower edge
  veil(x, y, w, h, r, (16 * v / 256) << 40 | 0xffffff)
endfn

; a small dark label centred on cx, its bottom at by
fn ux_tip fb:buf cx:i64 by:i64 s:buf
  W = gget(G_W)
  tw = tbuf_w(F_SMALL, s)
  lw = tw + 24
  lx = clamp(cx - lw / 2, 4, W - lw - 4)
  y = by - 30
  if y < 4
    y = by + 44
  end
  ; it comes in; going on to the next control it is simply there
  a = ani_from(AK_ONE | 3, 0, 256, 140)
  ani_fade(lx - 2, y - 2, lw + 4, 38, a)
  y += (256 - a) * 5 / 256
  sty(12, lc_tint(0x12060c), 242)
  flat(fb, lx, y, lw, 28)
  sty(12, 0xffffff, 26)
  flat(fb, lx, y, lw, 1)
  w = tbuf(F_SMALL, lx + 12, y + 5 + F_SMALL_ASC, s, 0xffffff)
  ani_fade_end()
endfn

; why a dimmed control is dimmed: ids below 512 are shell strings, the rest app strings
fn ux_reason fb:buf cx:i64 by:i64 k:i64
  k = ux_why(k)
  if k < 512
    b = static TXT
    n = text(k)
    s = slice b 0 n
    ux_tip(fb, cx, by, s)
  else
    a = static ATB
    m = atext(k - 512)
    t = slice a 0 m
    ux_tip(fb, cx, by, t)
  end
endfn

; hover, press and focus, painted over the finished frame
fn ux_draw fb:buf
  mx = gget(G_MX)
  my = gget(G_MY)
  k = ux_key(mx, my)
  drag = gget(G_DRAG)
  if drag != 0
    k = 0
  end
  if mds_away() != 0
    ; the pointer is put away
    k = 0
  end
  rs_over(k)
  down = 0
  if gget(G_BTN) != 0
    if gget(G_PRESS) == k
      down = 1
    end
  end
  lit = 0
  if ux_live(k) != 0
    lit = k
  end
  ; the tabs of a window light up by themselves (shell/tabrow.p)
  if k - UX_TAB u< 100
    lit = 0
  end
  wash_draw(lit, down)
  if k != 0
    r = ux_row(k)
    if r != 0
      x = ux_field(r, 1)
      y = ux_field(r, 2)
      w = ux_field(r, 3)
      h = ux_field(r, 4)
      id = k & 4095
      if ux_live(k) == 0
        if tip_on() == 0
          ux_reason(fb, x + w / 2, y, id - UX_OFF)
        end
      else
        ; its name at once, what it does after a while (tip.p)
        nm = ux_hinted(x, y, w, h)
        if nm != 0
          if tip_on() == 0
            ux_reason(fb, x + w / 2, y, nm - 1)
          end
        end
      end
    end
  end
  f = gget(G_KF)
  if f != 0
    r = ux_row(f)
    if r != 0
      x = ux_field(r, 1)
      y = ux_field(r, 2)
      w = ux_field(r, 3)
      h = ux_field(r, 4)
      ; the ring glides from control to control
      x = ani(AK_ONE | 4, x, 150)
      y = ani(AK_ONE | 5, y, 150)
      w = ani(AK_ONE | 6, w, 150)
      h = ani(AK_ONE | 7, h, 150)
      ux_ring(x, y, w, h, th_acc())
    end
  end
  tip_draw()
endfn

; move the focus ring to the next control on screen
fn ux_next
  t = static UXT
  n = t.u64[0]
  if n == 0
    ret
  end
  f = gget(G_KF)
  from = 0
  if f != 0
    from = ux_row(f)
  end
  for i 0 n
    j = (from + i) % n
    k = t.u64[j * 5 + 1]
    ; a control drawn twice (an app on a card and in the grid of All apps) is one stop, where the ring is drawn: its last place
    if ux_live(k) != 0
      if ux_row(k) == j + 1
        gset(G_KF, k)
        ret
      end
    end
  end
endfn

; press the focused control, as a click in its middle
fn ux_prev
  t = static UXT
  n = t.u64[0]
  if n == 0
    ret
  end
  f = gget(G_KF)
  from = 1
  if f != 0
    from = ux_row(f)
  end
  for i 0 n
    j = (from + n - 2 - i + n) % n
    k = t.u64[j * 5 + 1]
    if ux_live(k) != 0
      if ux_row(k) == j + 1
        gset(G_KF, k)
        ret
      end
    end
  end
endfn

; controls registered so far, and dropping the ones registered since
fn ux_mark -> i64
  t = static UXT
  ret t.u64[0]
endfn

fn ux_forget n:i64
  t = static UXT
  t.u64[0] = n
endfn

fn ux_enter -> i64
  f = gget(G_KF)
  if f == 0
    ret 0
  end
  r = ux_row(f)
  if r == 0
    ret 0
  end
  x = ux_field(r, 1) + ux_field(r, 3) / 2
  y = ux_field(r, 2) + ux_field(r, 4) / 2
  gset(G_MX, x)
  gset(G_MY, y)
  ; a tab of the row on the title bar (shell/tabrow.p); below it the numbers are the app's
  w = f >> 12
  if w != 0
    bar = 0
    if y - wget(w, W_Y) u< TITLEH
      bar = 1
    end
    if x - wget(w, W_X) u< ts_side(w)
      bar = 1
    end
    if bar != 0
      if ts_pressed(w, f & 4095) != 0
        ret 1
      end
    end
  end
  shell_click(x, y, f)
  ret 1
endfn

; dim the control just drawn at (x y w h) and register why it cannot be used; why = shell string, or 512 + app string
; a string too far down the list for the numbers of dimmed controls is kept beside them, for 16 of these in a picture: WHYT 0 how many
const WHY_FAR 1008
static WHYT 136
fn ux_why d:i64 -> i64
  if d < WHY_FAR
    ret d
  end
  s = static WHYT
  ret s.u64[1 + (d & 15)]
endfn
fn ux_off x:i64 y:i64 w:i64 h:i64 why:i64
  if why >= WHY_FAR
    s = static WHYT
    n = s.u64[0] & 15
    s.u64[1 + n] = why
    s.u64[0] = n + 1
    why = WHY_FAR + n
  end
  d = th_dark()
  if d != 0
    sty(8, th_card(), 140)
  else
    ; the colour of what lies under it: a panel is a shade darker than a window
    c = th_card()
    if pn_is(wget(gget(G_SEL), W_APP)) != 0
      c = lc_tint(0xd9d1d4)
    end
    sty(8, c, 90)
  end
  fb = static FB
  flat(fb, x, y, w, h)
  ux_hit((cw() << 12) | (UX_OFF + why), x, y, w, h)
endfn
