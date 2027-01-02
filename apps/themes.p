; themes.p: six main colours from which every other one is worked out, and a theme as a file (docs/LOOK.md, "Themes").
; Both end in the draft of apps/look.p and go its way: limits, a check that words can be read, 20 seconds on trial, then kept or gone.
; A theme file is plain text, and nothing in it is ever run:
;   NeOS theme 1
;   name = Meadow
;   accent = 0x245edb
; Tokens are those of apps/look.txt; one it does not name is as NeOS has it. An unknown one, or a value outside its limits, and the whole
; file is refused. Compact P-Type (lowered by `p op`).
const TM_MAIN 0        ; the six: the accent, filled buttons, the two bars, windows, words, what is behind everything
const TM_BTN 1
const TM_BARS 2
const TM_WIN 3
const TM_INK 4
const TM_BACK 5
const TM_MAX 4000      ; a theme file is at most this long
const TM_LINE 1000     ; what tm_open says: 0 it is on trial, 1 + the token that made words hard to read, TM_LINE + the line that is wrong
const TM_NOT 9000      ; and this when it is no theme file
static TMFT 4096

fn tm_draft k:i64 -> i64
  ret lkv(LKB_DRAFT, k)
endfn
fn tm_set k:i64 v:i64
  lkv_set(LKB_DRAFT, k, v)
endfn
; colour c moved by step until it reads on bg with want tenths
fn tm_read c:i64 bg:i64 want:i64 step:i64 -> i64
  gn_lch(c)
  l = gns(0)
  a = gns(1)
  h = gns(2)
  if lk_contrast(c, bg) >= want
    ret c
  end
  l = gn_read(l, a, h, bg, want, step)
  ret gn_fit(l, a, h)
endfn
; words, quiet words and lines for the draft's own window colour: ink is what is wished for
fn tm_words ink:i64
  card = tm_draft(LK_CARD)
  if card < 0
    card = th_card()
  end
  step = 0 - 8
  far = 0x000000
  if lk_contrast(0xffffff, card) > lk_contrast(0x000000, card)
    step = 8
    far = 0xffffff
  end
  ink = tm_read(ink, card, 47, step)
  if lk_contrast(ink, card) < 45
    ink = far
  end
  m = tm_read(mix(ink, card, 90), card, 47, step)
  if lk_contrast(m, card) < 45
    m = ink
  end
  tm_set(LK_INK, ink)
  tm_set(LK_MUTED, m)
  tm_set(LK_LINE, mix(card, ink, 40))
endfn
; main colour k becomes v, or what the theme has for -1. 0: it is on trial, else 1 + the token in the way
fn tm_main k:i64 v:i64 -> i64
  if v > 0xffffff
    ret 1
  end
  if v < 0
    v = 0 - 1
  end
  lk_begin()
  ; its colours are its own from now on, not grown from a few numbers
  tm_set(LK_HUE, 0 - 1)
  if k == TM_MAIN
    if v >= 0
      v = tm_read(v, 0xffffff, 46, 0 - 6)
    end
    tm_set(LK_ACCENT, v)
    tm_set(LK_ROOM, 0 - 1)
  end
  if k == TM_BTN
    if v >= 0
      v = tm_read(v, 0xffffff, 46, 0 - 6)
    end
    tm_set(LK_BUTTON, v)
  end
  if k == TM_BARS
    if v >= 0
      if lk_contrast(0xffffff, v) < 45
        ; dark writing then, which a middling colour is too dark for
        v = tm_read(v, 0x1c1216, 46, 6)
      end
    end
    tm_set(LK_BAR_TOP, v)
    tm_set(LK_BAR_DOCK, v)
  end
  if k == TM_WIN
    tm_set(LK_CARD, v)
    tm_set(LK_GLASS, 0 - 1)
    tm_set(LK_FIELD, 0 - 1)
    if v < 0
      for j LK_INK LK_CARD
        tm_set(j, 0 - 1)
      end
    else
      dark = 0
      if lk_contrast(0xffffff, v) > lk_contrast(0x000000, v)
        dark = 1
        ; marble has no night
        if tm_draft(LK_THEME) == 2
          tm_set(LK_THEME, 3)
        end
      end
      if dark != tm_draft(LK_DARK)
        tm_set(LK_DARK, dark)
        ; words made for the other light
        tm_set(LK_INK, 0 - 1)
      end
      ink = tm_draft(LK_INK)
      if ink < 0
        ink = 0x241418
        if dark != 0
          ink = 0xf5f1ee
        end
      end
      tm_words(ink)
    end
  end
  if k == TM_INK
    if v >= 0
      tm_words(v)
    else
      tm_set(LK_INK, 0 - 1)
      tm_set(LK_MUTED, 0 - 1)
      tm_set(LK_LINE, 0 - 1)
      if tm_draft(LK_CARD) >= 0
        v = 0x241418
        if tm_draft(LK_DARK) != 0
          v = 0xf5f1ee
        end
        tm_words(v)
      end
    end
  end
  if k == TM_BACK
    own = imax(tm_draft(LK_OWN), 0) & 2
    if v < 0
      for j LK_SCENE LK_GLASS
        tm_set(j, 0 - 1)
      end
      for j LK_SCENE_A LK_PULSE
        tm_set(j, 0 - 1)
      end
    else
      ; the picture of a grown look in shades of this one colour
      gn_lch(v)
      l = gns(0)
      a = gns(1)
      h = gns(2)
      d = 0 - 1
      if l < 420
        d = 1
      end
      tm_set(LK_SCENE, 1)
      tm_set(LK_SCENE_A, v)
      tm_set(LK_SCENE_B, gn_fit(l + d * 50, a * 5 / 4, h))
      tm_set(LK_SCENE_C, gn_fit(l + d * 110, a * 3 / 2, h))
      tm_set(LK_GLOW, gn_fit(l + 110, a, h))
      own = own | 1
    end
    tm_set(LK_OWN, own)
  end
  ret tm_go()
endfn
; the draft's colours are ready: not to be grown again
fn tm_go -> i64
  gns_set(17, 1)
  r = lk_go()
  gns_set(17, 0)
  ret r
endfn

; what belongs to the person and not to a theme: how large the words are, and where the panels stand
fn tm_mine k:i64 -> i64
  if k == LK_TEXT_BIG
    ret 1
  end
  if k == LK_PANEL_WIDTH
    ret 1
  end
  if k == LK_PANEL_SIDE
    ret 1
  end
  ret 0
endfn

; the look in effect as a theme file called name, into o; returns its length, 0 when there is no room
fn tm_text name:buf o:buf -> i64
  lk_init()
  lkv_set(LKB_NOW, LK_DARK, imin(ss_get(S_DARK), 1))
  lkv_set(LKB_NOW, LK_THEME, ss_get(S_THEME))
  if len(name) > 40
    ret 0
  end
  t = static TMFT
  b = static ATB
  p = atext(AT_TMF_HEAD)
  for i 0 p
    t[i] = b[i]
  end
  t[p] = 10
  p += 1
  n = atext(AT_TMF_NAME)
  for i 0 n
    t[p + i] = b[i]
  end
  p += n
  t[p] = 32
  t[p + 1] = 61
  t[p + 2] = 32
  p += 3
  nl = len(name)
  for i 0 nl
    c = name[i]
    if c < 32
      c = 32
    end
    t[p + i] = c
  end
  p += nl
  t[p] = 10
  p += 1
  for k 0 LK_N
    v = lkv(LKB_NOW, k)
    if k == LK_ACCENT
      if v < 0
        ; one of the ten by number is a setting of this PC: the file has the colour itself
        lkv_set(LKB_NOW, k, th_acc0())
        p = lk_line(t, p, k)
        lkv_set(LKB_NOW, k, v)
      end
    end
    if v >= 0
      if tm_mine(k) == 0
        p = lk_line(t, p, k)
      end
    end
  end
  if p > len(o)
    ret 0
  end
  for i 0 p
    o[i] = t[i]
  end
  ret p
endfn

; does the line of t from a on, e its end, begin with app string k and then a blank or an equals sign?
fn tm_word t:buf a:i64 e:i64 k:i64 -> i64
  b = static ATB
  n = atext(k)
  if a + n >= e
    ret 0
  end
  for i 0 n
    if t[a + i] != b[i]
      ret 0
    end
  end
  c = t[a + n]
  if c == 32
    ret 1
  end
  if c == 61
    ret 1
  end
  ret 0
endfn
; the text of a theme file, tried. See TM_LINE for the answer
fn tm_open s:buf -> i64
  n = len(s)
  if n > TM_MAX
    ret TM_NOT
  end
  t = static TMFT
  b = static ATB
  for i 0 n
    t[i] = s[i]
  end
  m = atext(AT_TMF_HEAD)
  if n <= m
    ret TM_NOT
  end
  for i 0 m
    if t[i] != b[i]
      ret TM_NOT
    end
  end
  if t[m] != 10
    if t[m] != 13
      ret TM_NOT
    end
  end
  ; the first line and the ones that are about the file are no tokens: remarks, for lk_read
  t[0] = 35
  a = 0
  while a < n
    e = a
    while e < n
      if t[e] == 10
        break
      end
      e += 1
    end
    if tm_word(t, a, e, AT_TMF_NAME) | tm_word(t, a, e, AT_TMF_BY) != 0
      t[a] = 35
    end
    a = e + 1
  end
  lk_begin()
  for k 0 LK_N
    if tm_mine(k) == 0
      if k != LK_DARK
        if k != LK_THEME
          tm_set(k, 0 - 1)
        end
      end
    end
  end
  f = slice t 0 n
  r = lk_read(f)
  if r != 0
    ret TM_LINE + imin(r, 999)
  end
  for k 0 LK_N
    if tm_mine(k) != 0
      tm_set(k, lkv(LKB_NOW, k))
    end
  end
  ret tm_go()
endfn

; the look NeOS comes with, on trial
fn tm_normal -> i64
  lk_named(LK_LOOKS - 1)
  ret tm_go()
endfn

; 1 while the person is at the Theme Maker's window: it shows Keep and Undo itself
fn tm_at -> i64
  f = gget(G_FOCUS)
  if f == 0
    ret 0
  end
  if wget(f, W_APP) == A_THEMEMAKER
    ret 1
  end
  ret 0
endfn
; a trial lasts as long as they are there. Should the program stop, 20 seconds later the look from before is back
fn tm_hold
  if tm_at() != 0
    if lks(1) != 0
      lks_set(1, lk_now() + LK_TRIAL)
    end
  end
endfn
fn tm_keep -> i64
  if tm_at() == 0
    ret 0
  end
  ret lk_keep()
endfn
