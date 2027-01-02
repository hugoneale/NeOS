; style.p: how a thing looks when somebody gave it a colour, a form, a shadow of its own in Edit layout. These are changes like any other
; (shell/latedit.p): LP_FILL to LP_SHOW under the thing itself, or under its kind (surface LS_KIND). Whoever draws a sheet says whose it is
; with sty_on before and sty_off after; between the two every colour the SDK hands out (th_ink, th_card, th_acc ...) belongs to that sheet,
; so what is drawn on it needs to know nothing of this. Writing stays readable by rule: the colours of a sheet are grown from the one that was
; chosen until ink reads on them, and glass lets through only as much as its writing allows (shell/ground.p).
; In high contrast none of it counts. Compact P-Type (lowered by `p op`). docs/LATTICE.md, "Colour, shape and shadow".
const LS_KIND 206        ; key: OF_
const LS_APPW 207        ; the windows of an app; key: the app
const LS_LOOK 208        ; only in the ring of undo
const LS_BTN 2000        ; + the app: its buttons; key: the number a button is pressed by
const OF_BARS 1
const OF_WIN 2
const OF_MENU 3
const OF_BTN 4
const KEY_ALL 0xfffffe   ; the key of a whole surface, where it has others for its parts
; cells: 0 a sheet is being drawn, 1 its radius, 2 how much shows through + 1, 3 its shadow, 4 to 6 whose it is, 7 to 9 whose the one around it is,
; 10 1 while colours are its own
static STY 128
; the colours grown from a chosen one: 8 places of 12 cells: 0 what for, 1 dark, 2 ink, 3 muted, 4 line, 5 card, 6 glass, 7 field, 8 accent
static STC 768
fn styc k:i64 -> i64
  s = static STY
  ret s.u64[k]
endfn
; how thing key of surface s looks: its own choice, else the one for its kind, else 0
fn sty_get s:i64 key:i64 kind:i64 what:i64 -> i64
  if le_looks() == 0
    ret 0
  end
  if what != LP_SIZE
    if ss_get(S_CONTRAST) != 0
      if what != LP_SHOW
        if what != LP_FORM
          ret 0
        end
      end
    end
  end
  v = le_get(s, key, what)
  if v == 0
    v = le_get(LS_KIND, kind, what)
  end
  ret v
endfn
; the radius of something h high: f is LP_FORM's, d the one it ships with. The look's corners count where nothing was chosen; they are said for a button,
; and a sheet is rounder by as much as it ships rounder
fn sty_r f:i64 h:i64 d:i64 -> i64
  if f == 0
    c = lk(LK_CORNER)
    if c < 0
      ret d
    end
    ret imin(imin(c * d / 8, 28), h / 2)
  end
  if f == LR_PILL + 1
    ret imin(h / 2, 30)
  end
  ret imin(imin(f - 1, 30), h / 2)
endfn
; the colours of a sheet grown from c, for a desktop that is light or dark: where in STC
fn sty_grow c:i64 dark:i64 -> i64
  t = static STC
  k = (c | dark << 24) + 1
  for j 0 8
    if t.u64[j * 12] == k
      ret j * 12
    end
  end
  n = t.u64[95]
  t.u64[95] = n + 1
  o = (n & 7) * 12
  gn_lch(c)
  L = gns(0)
  C = gns(1)
  H = gns(2)
  ; a very dark colour asks for a dark sheet and a very pale one for a light one, whatever the desktop is
  if L < 330
    dark = 1
  end
  if L > 880
    dark = 0
  end
  q = imin(C / 5, 30)
  cl = 0
  card = 0
  glass = 0
  field = 0
  line = 0
  il = 0
  ml = 0
  if dark != 0
    cl = clamp(L, 170, 235)
    card = gn_fit(cl, imin(C / 2, 60), H)
    glass = gn_fit(cl - 8, imin(C / 2, 60), H)
    field = gn_fit(cl + 75, q, H)
    line = gn_fit(cl + 130, q, H)
    il = gn_read(955, q / 3, H, field, 110, 6)
    ml = gn_read(760, q / 2, H, field, 48, 6)
  else
    cl = 968 - q / 2
    card = gn_fit(cl, q, H)
    glass = gn_fit(cl + 8, q, H)
    field = gn_fit(994, q / 8, H)
    line = gn_fit(cl - 90, q + 8, H)
    il = gn_read(240, q, H, card, 120, 0 - 6)
    ml = gn_read(480, q + 6, H, card, 52, 0 - 6)
  end
  acc = 0 - 1
  if C >= 25
    al = gn_read(clamp(L, 420 + dark * 130, 620), imax(C, 90), H, 0xffffff, 47, 0 - 6)
    acc = gn_fit(al, imax(C, 90), H)
  end
  t.u64[o] = k
  t.u64[o + 1] = dark
  t.u64[o + 2] = gn_fit(il, q / 3, H)
  t.u64[o + 3] = gn_fit(ml, q / 2 + 3, H)
  t.u64[o + 4] = line
  t.u64[o + 5] = card
  t.u64[o + 6] = glass
  t.u64[o + 7] = field
  t.u64[o + 8] = acc
  ret o
endfn
; from here on what is drawn stands on the sheet of thing key of surface s
fn sty_on s:i64 key:i64 kind:i64
  g = static STY
  if g.u64[0] != 0
    for k 4 7
      g.u64[k + 3] = g.u64[k]
    end
    g.u64[0] = 2
  else
    g.u64[0] = 1
  end
  sty_set(s, key, kind)
endfn
fn sty_set s:i64 key:i64 kind:i64
  g = static STY
  g.u64[4] = s
  g.u64[5] = key
  g.u64[6] = kind
  g.u64[1] = sty_get(s, key, kind, LP_FORM)
  g.u64[2] = sty_get(s, key, kind, LP_CLEAR)
  g.u64[3] = sty_get(s, key, kind, LP_DEEP)
  f = sty_get(s, key, kind, LP_FILL)
  lko_off()
  if f != 0
    c = static STC
    o = sty_grow(f - 1, ss_get(S_DARK))
    for k 0 8
      lko_set(k, c.u64[o + k + 1])
    end
  end
endfn
fn sty_off
  g = static STY
  if g.u64[0] == 2
    g.u64[0] = 1
    sty_set(g.u64[7], g.u64[8], g.u64[9])
    ret
  end
  g.u64[0] = 0
  g.u64[1] = 0
  g.u64[2] = 0
  g.u64[3] = 0
  lko_off()
endfn
; the sheet that is being drawn: its radius when it is h high, and its shadow when it ships with one of z (sixteenths of a level)
fn sheet_r h:i64 -> i64
  ret sty_r(styc(1), h, 14)
endfn
fn sheet_z z:i64 -> i64
  d = styc(3)
  if d == 1
    ret 0
  end
  if d == 3
    ret imin(z + 24, 80)
  end
  ret z
endfn
; how solid a sheet of tint has to be that ships a of 256: as clear as was asked, as far as ink still reads on it over what is there
fn sheet_a tint:i64 ink:i64 a:i64 xy:i64 wh:i64 -> i64
  ret sty_a(styc(2), tint << 32 | ink, a, xy, wh)
endfn
; c: LP_CLEAR's, ti: the tint << 32 | the ink, xy and wh the place side by side
fn sty_a c:i64 ti:i64 a:i64 xy:i64 wh:i64 -> i64
  if c == 0
    ret a
  end
  x = xy >> 32
  y = (xy << 32) >> 32
  x0 = clamp(x, 0, gget(G_W))
  y0 = clamp(y, 0, gget(G_H))
  w = clamp(x + (wh >> 32), 0, gget(G_W)) - x0
  h = clamp(y + (wh & 0xffffffff), 0, gget(G_H)) - y0
  ; the card draws the picture itself, and nobody reads it back: then it is taken to be anything
  gnd_set(0, 0xffffff)
  if gq_on() == 0
    fb = static FB
    gnd_under(fb, gget(G_W), x0, y0, imax(w, 0) << 32 | imax(h, 0))
  end
  need = imin(gnd_need(ti >> 32, ti & 0xffffff, 460), 256)
  ret imax((101 - c) * 256 / 100, need)
endfn

; ---------------------------------------------------------------- buttons
; what button id of the window being drawn has of its own (btn_base in apps/sdk.p). A program outside the kernel has this in its own copy
; (prog/sdk.p) and is sent the list by ud_bst (shell/deskcalls.p)
fn bst_get id:i64 what:i64 -> i64
  if le_looks() == 0
    ret 0
  end
  if cw() == 0
    ret 0
  end
  ret sty_get(LS_BTN + wget(cw(), W_APP), id, OF_BTN, what)
endfn
; Edit layout is told where the button is: wp the width, | 1 << 32 when it has a picture beside its word
fn bst_mark id:i64 x:i64 y:i64 wp:i64
  if lt_on() == 0
    ret
  end
  if cw() == 0
    ret
  end
  lt_thing(LS_BTN + wget(cw(), W_APP), id, x, y, (wp & 0xffffffff) << 32 | 36, cw() | wp >> 32 << 8)
endfn

; ---------------------------------------------------------------- a step that changed the whole look
; the numbers of the look as they were before a step, for going back to them: 8 of them, each with the number it was given
const SL_W 52
static STLK 3744          ; the ninth place is for changing two over
static STN 8
fn sl_read o:i64
  t = static STLK
  for k 0 LK_W
    t.u64[o + k] = lkv(LKB_NOW, k)
  end
  t.u64[o + 48] = ss_get(S_AUTO) | ss_get(S_DARK) << 8 | ss_get(S_BIGTEXT) << 16 | ss_get(S_THEME) << 24 | ss_get(S_ACC) << 32
endfn
; called before the look is changed by the editor: this is one step that can be taken back, or a part of the step that is held
fn le_look
  t = static STLK
  n = static STN
  ; held: what there was when the step began is there already
  for j 0 8
    if t.u64[j * SL_W + 49] == lec(5) + 1
      if le_held() != 0
        ret
      end
    end
  end
  k = n.u64[0]
  n.u64[0] = k + 1
  o = (k & 7) * SL_W
  lk_init()
  sl_read(o)
  t.u64[o + 50] = k
  le_note(LS_LOOK << 32, LP_LOOK, k)
  t.u64[o + 49] = lec(5) + 1
endfn
; nothing came of it
fn le_unlook
  u = static LEU
  o = ((lec(1) - 1) & (LU_N - 1)) * 4
  if lec(2) > 0
    if u.u64[o + 1] == LP_LOOK
      lec_set(1, lec(1) - 1)
      lec_set(2, lec(2) - 1)
    end
  end
  t = static STLK
  n = static STN
  t.u64[((n.u64[0] - 1) & 7) * SL_W + 49] = 0
endfn
; the look of step k and the one there is change places
fn le_other k:i64
  t = static STLK
  o = (k & 7) * SL_W
  if t.u64[o + 50] != k
    ; longer ago than is kept
    ret
  end
  p = 8 * SL_W
  sl_read(p)
  if lks(1) != 0
    ; a look on trial ends here
    lks_set(1, 0)
  end
  a = t.u64[o + 48]
  ss_put(S_THEME, (a >> 24) & 255)
  ss_put(S_ACC, (a >> 32) & 255)
  ss_put(S_DARK, (a >> 8) & 255)
  ss_put(S_BIGTEXT, (a >> 16) & 255)
  for m 0 LK_W
    lkv_set(LKB_NOW, m, t.u64[o + m])
  end
  lkv_set(LKB_NOW, LK_DARK, (a >> 8) & 255)
  lkv_set(LKB_NOW, LK_THEME, (a >> 24) & 255)
  lk_apply()
  ss_put(S_AUTO, a & 255)
  lk_save()
  for m 0 49
    t.u64[o + m] = t.u64[p + m]
  end
endfn
