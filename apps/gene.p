; apps/gene.p: a whole look grown from a few numbers, and the words to ask for one (docs/LOOK.md).
; The numbers are hue, vivid, harmony, tone, contrast, tint, energy and seed (apps/look.txt). From them gn_grow works out every colour
; of the interface in OKLCH, a colour space in which equal steps look equal: so a look keeps its lightness when its hue turns, and text
; is moved lighter or darker until it can be read on its card (4.5 to 1 at least). Nothing is taken from a list of ready colours.
; gn_say reads plain words ("make it calmer and blue", "a bit rounder", "like a forest at night") and moves the numbers; the words and
; what each does are in apps/lookwords.txt. The result goes the way of every change: checked, on trial, kept or taken back (apps/look.p).
; Whole numbers only. Lightness and chroma: 1000 is 1. In between: 65536 is 1.
static GNL 2048
; GNS cells: 0..2 lightness, chroma and hue of the colour gn_lch last read; 3..5 its L, a, b; 8 words of the last request that were understood
; 15 unused; 16 the part of the desktop the words named, + 1 (PT_, apps/bywords.p), 17 the draft's colours are ready, not to be grown
static GNS 256
; the numbers of the look being worked on
static GNG 384

fn gns k:i64 -> i64
  s = static GNS
  ret s.u64[k]
endfn

fn gns_set k:i64 v:i64
  s = static GNS
  s.u64[k] = v
endfn

fn gng k:i64 -> i64
  s = static GNG
  ret s.u64[k]
endfn

fn gng_set k:i64 v:i64
  s = static GNG
  s.u64[k] = v
endfn

; ---------------------------------------------------------------- colour
; linear light of an 8-bit step, 65535 is full
fn gn_lin c:i64 -> i64
  t = static GNL
  if t.u64[255] == 0
    gn_lin_fill(t)
  end
  ret t.u64[c]
endfn

; the 8-bit step nearest to linear light v
fn gn_enc v:i64 -> i64
  lo = 0
  hi = 255
  while lo < hi
    m = (lo + hi) / 2
    if gn_lin(m) < v
      lo = m + 1
    else
      hi = m
    end
  end
  if lo > 0
    if v - gn_lin(lo - 1) < gn_lin(lo) - v
      lo -= 1
    end
  end
  ret lo
endfn

; sine and cosine of an angle in degrees, 4096 is 1
fn gn_sin d:i64 -> i64
  d = d % 360
  if d < 0
    d += 360
  end
  a = d * 65536 / 360
  k = (a >> 6) & 1023
  f = a & 63
  ret (fx_sin(k) * (64 - f) + fx_sin(k + 1) * f) / 64
endfn

fn gn_cos d:i64 -> i64
  ret gn_sin(d + 90)
endfn

fn gn_cube x:i64 -> i64
  ret x * x / 65536 * x / 65536
endfn

; cube root of x / 65536, times 65536
fn gn_cbrt x:i64 -> i64
  if x <= 0
    ret 0
  end
  t = x << 32
  lo = 0
  hi = 65536
  while lo < hi
    m = (lo + hi + 1) / 2
    if m * m * m <= t
      lo = m
    else
      hi = m - 1
    end
  end
  ret lo
endfn

; OKLab (65536 is 1) to a colour; -1 when no screen can show it. With soft != 0 it is brought to the nearest the screen has
fn gn_lab L:i64 a:i64 b:i64 soft:i64 -> i64
  l = gn_cube(L + (396338 * a + 215804 * b) / 1000000)
  m = gn_cube(L - (105561 * a + 63854 * b) / 1000000)
  s = gn_cube(L - (89484 * a + 1291486 * b) / 1000000)
  r = (4076742 * l - 3307712 * m + 230970 * s) / 1000000
  g = (2609757 * m - 1268438 * l - 341319 * s) / 1000000
  u = (1707615 * s - 4196 * l - 703419 * m) / 1000000
  if soft == 0
    lo = imin(r, imin(g, u))
    hi = imax(r, imax(g, u))
    if lo < 0 - 48
      ret 0 - 1
    end
    if hi > 65583
      ret 0 - 1
    end
  end
  r = gn_enc(clamp(r, 0, 65535))
  g = gn_enc(clamp(g, 0, 65535))
  u = gn_enc(clamp(u, 0, 65535))
  ret (r << 16) | (g << 8) | u
endfn

; lightness L, chroma C (1000 is 1) and hue h in degrees to a colour, or -1
fn gn_rgb L:i64 C:i64 h:i64 -> i64
  a = C * gn_cos(h) * 16 / 1000
  b = C * gn_sin(h) * 16 / 1000
  ret gn_lab(L * 65536 / 1000, a, b, 0)
endfn

; the same, with as much of the chroma as a screen can show at that lightness and hue
fn gn_fit L:i64 C:i64 h:i64 -> i64
  L = clamp(L, 0, 1000)
  c = gn_rgb(L, C, h)
  if c >= 0
    ret c
  end
  lo = 0
  hi = C
  while hi - lo > 1
    m = (lo + hi) / 2
    if gn_rgb(L, m, h) >= 0
      lo = m
    else
      hi = m
    end
  end
  c = gn_rgb(L, lo, h)
  if c < 0
    c = gn_lab(L * 65536 / 1000, 0, 0, 1)
  end
  ret c
endfn

; a colour to OKLab and OKLCH, left in GNS
fn gn_lch c:i64
  r = gn_lin((c >> 16) & 255)
  g = gn_lin((c >> 8) & 255)
  u = gn_lin(c & 255)
  l = gn_cbrt((412221 * r + 536333 * g + 51446 * u) / 1000000)
  m = gn_cbrt((211903 * r + 680700 * g + 107397 * u) / 1000000)
  s = gn_cbrt((88302 * r + 281719 * g + 629979 * u) / 1000000)
  L = (210454 * l + 793618 * m - 4072 * s) / 1000000
  a = (1977998 * l - 2428592 * m + 450594 * s) / 1000000
  b = (25904 * l + 782772 * m - 808676 * s) / 1000000
  gns_set(3, L)
  gns_set(4, a)
  gns_set(5, b)
  gns_set(0, L * 1000 / 65536)
  gns_set(1, isqrt(a * a + b * b) * 1000 / 65536)
  ; the hue is the direction a and b point in
  best = 0
  top = 0 - 100000000000
  for d 0 360
    v = a * gn_cos(d) + b * gn_sin(d)
    if v > top
      top = v
      best = d
    end
  end
  gns_set(2, best)
endfn

; between two colours, t of 256, through OKLab: no grey or muddy middle
fn gn_mix c1:i64 c2:i64 t:i64 -> i64
  gn_lch(c1)
  L = gns(3)
  a = gns(4)
  b = gns(5)
  gn_lch(c2)
  L += (gns(3) - L) * t / 256
  a += (gns(4) - a) * t / 256
  b += (gns(5) - b) * t / 256
  ret gn_lab(L, a, b, 1)
endfn

; lightness l moved by step (up or down) until the colour reads on bg with at least want (tenths), or lightness ends
fn gn_read l:i64 c:i64 h:i64 bg:i64 want:i64 step:i64 -> i64
  for i 0 140
    if lk_contrast(gn_fit(l, c, h), bg) >= want
      ret l
    end
    if l + step < 0
      ret 0
    end
    if l + step > 1000
      ret 1000
    end
    l += step
  end
  ret l
endfn

; ---------------------------------------------------------------- a look from its numbers
; one of the numbers in the draft, or what it is taken as when nothing has set it
fn gn_gene k:i64 -> i64
  v = lkv(LKB_DRAFT, k)
  if v >= 0
    ret v
  end
  if k == LK_VIVID
    ret 60
  end
  if k == LK_HARMONY
    ret 40
  end
  if k == LK_TONE
    ret 86 - ss_get(S_DARK) * 72
  end
  if k == LK_CONTRAST
    ret 50
  end
  if k == LK_TINT
    ret 40
  end
  if k == LK_ENERGY
    ret 50
  end
  ret 1
endfn

; do the numbers in the draft differ from those in effect?
fn gn_changed -> i64
  if lkv(LKB_DRAFT, LK_HUE) < 0
    ret 0
  end
  for k LK_HUE LK_SCENE
    if lkv(LKB_DRAFT, k) != lkv(LKB_NOW, k)
      ret 1
    end
  end
  ret 0
endfn

; every colour of the draft from its numbers
fn gn_grow
  H = lkv(LKB_DRAFT, LK_HUE)
  if H < 0
    ret
  end
  V = gn_gene(LK_VIVID)
  A = gn_gene(LK_HARMONY)
  T = gn_gene(LK_TONE)
  K = gn_gene(LK_CONTRAST)
  N = gn_gene(LK_TINT)
  H2 = (H + A) % 360
  dark = 0
  if T < 50
    dark = 1
  end
  ; the card: nearly black to a dark grey, or a pale grey to nearly white, with a little of the hue in it
  cl = 880 + (T - 50) * 2
  cc = N * 22 / 100
  step = 0 - 8
  il = 240
  if dark != 0
    cl = 110 + T * 4
    cc = N * 45 / 100
    step = 8
    il = 950
  end
  card = gn_fit(cl, cc, H)
  ; text: as far from the card as the contrast asks, 4.5 to 1 at the least and 13.5 to 1 at the most
  want = 45 + K * 90 / 100
  ic = N * 30 / 100
  il = gn_read(il, ic, H, card, want, step)
  ink = gn_fit(il, ic, H)
  ; quiet words stand in fields too, and on a dark card those are the lighter of the two
  under = card
  if step > 0
    under = gn_fit(cl + 90, cc + 10, H)
  end
  ml = gn_read((il * 55 + cl * 45) / 100, ic + 8, H, under, 46 + K * 30 / 100, step)
  lkv_set(LKB_DRAFT, LK_CARD, card)
  lkv_set(LKB_DRAFT, LK_INK, ink)
  lkv_set(LKB_DRAFT, LK_MUTED, gn_fit(ml, ic + 8, H))
  lkv_set(LKB_DRAFT, LK_LINE, gn_fit(cl + step * 14, cc + 10, H))
  ; the accent carries white writing, so it is as light as that allows and as strong as the screen shows
  ac = 40 + V * 22 / 10
  al = gn_read(620, ac, H, 0xffffff, 46, 0 - 6)
  lkv_set(LKB_DRAFT, LK_ACCENT, gn_fit(al, ac, H))
  bl = gn_read(430, 25 + N * 40 / 100, H, 0xffffff, 60, 0 - 6)
  lkv_set(LKB_DRAFT, LK_BAR, gn_fit(bl, 25 + N * 40 / 100, H))
  if dark != 0
    lkv_set(LKB_DRAFT, LK_GLASS, gn_fit(cl - 10, cc + 15, H))
    lkv_set(LKB_DRAFT, LK_FIELD, gn_fit(cl + 90, cc + 10, H))
    lkv_set(LKB_DRAFT, LK_SCENE_A, gn_fit(90 + T * 2, 30 + V * 50 / 100, H))
    lkv_set(LKB_DRAFT, LK_SCENE_B, gn_fit(400, 50 + V * 150 / 100, H))
    lkv_set(LKB_DRAFT, LK_SCENE_C, gn_fit(640, 60 + V * 180 / 100, H2))
    lkv_set(LKB_DRAFT, LK_GLOW, gn_fit(860, 40 + V * 90 / 100, H2))
  else
    lkv_set(LKB_DRAFT, LK_GLASS, gn_fit(985, N * 12 / 100, H))
    lkv_set(LKB_DRAFT, LK_FIELD, gn_fit(996, 3, H))
    lkv_set(LKB_DRAFT, LK_SCENE_A, gn_fit(900 + T / 2, 12 + V * 25 / 100, H))
    lkv_set(LKB_DRAFT, LK_SCENE_B, gn_fit(820, 30 + V * 90 / 100, H))
    lkv_set(LKB_DRAFT, LK_SCENE_C, gn_fit(740, 40 + V * 120 / 100, H2))
    lkv_set(LKB_DRAFT, LK_GLOW, gn_fit(990, 8, H2))
  end
  lkv_set(LKB_DRAFT, LK_DARK, dark)
  ; a whole look takes the place of what single parts had of their own
  lkv_set(LKB_DRAFT, LK_BAR_TOP, 0 - 1)
  lkv_set(LKB_DRAFT, LK_BAR_DOCK, 0 - 1)
  lkv_set(LKB_DRAFT, LK_OWN, 0 - 1)
  lkv_set(LKB_DRAFT, LK_ROOM, 0 - 1)
endfn

; what is a matter of size and place, not of colour: a look by name leaves it alone
fn gn_shape k:i64 -> i64
  if k >= LK_DOCK_SIZE
    if k <= LK_TEXT_BIG
      ret 1
    end
  end
  ret 0
endfn

; the numbers of the look in effect into GNG. A look that was not grown is read back from its colours, so "calmer" has somewhere to start
fn gn_load
  for k 0 LK_N
    gng_set(k, lkv(LKB_DRAFT, k))
  end
  gng_set(LK_CORNER, lk_or(LK_CORNER, 8))
  gng_set(LK_CARD_OPACITY, th_card_a())
  gng_set(LK_DOCK_SIZE, lk_or(LK_DOCK_SIZE, 42))
  gng_set(LK_DOCK_SEARCH, lk_or(LK_DOCK_SEARCH, 1))
  gng_set(LK_TEXT_BIG, imin(ss_get(S_BIGTEXT), 1))
  if gng(LK_HUE) >= 0
    for k LK_VIVID LK_SCENE
      gng_set(k, gn_gene(k))
    end
    ret
  end
  gn_load_seen()
endfn

; the numbers read back from the colours on the screen
fn gn_load_seen
  gng_set(LK_CORNER, lk_or(LK_CORNER, 8))
  gng_set(LK_CARD_OPACITY, th_card_a())
  gng_set(LK_DOCK_SIZE, lk_or(LK_DOCK_SIZE, 42))
  gng_set(LK_DOCK_SEARCH, lk_or(LK_DOCK_SEARCH, 1))
  gng_set(LK_TEXT_BIG, imin(ss_get(S_BIGTEXT), 1))
  gn_lch(th_card())
  gng_set(LK_TINT, clamp(gns(1) * 100 / 30, 0, 100))
  t = 50 + (gns(0) - 880) / 2
  if ss_get(S_DARK) != 0
    t = (gns(0) - 110) / 4
  end
  gng_set(LK_TONE, clamp(t, 0, 100))
  if ss_get(S_DARK) != 0
    gng_set(LK_TONE, clamp(t, 0, 49))
  else
    gng_set(LK_TONE, clamp(t, 50, 100))
  end
  gn_lch(th_acc())
  gng_set(LK_HUE, gns(2))
  gng_set(LK_VIVID, clamp((gns(1) - 40) * 10 / 22, 0, 100))
  gng_set(LK_HARMONY, 40)
  gng_set(LK_CONTRAST, 50)
  gng_set(LK_ENERGY, 50)
  gng_set(LK_SEED, 1)
endfn

; ---------------------------------------------------------------- words
; the number a word is known by (tools/genlook.py works out the same): n letters at a, then the letter x if it is not 0
fn gn_hash s:buf a:i64 n:i64 x:i64 -> i64
  h = 7
  for i 0 n
    h = (h * 131 + s[a + i]) & 0xffffffff
  end
  if x != 0
    h = (h * 131 + x) & 0xffffffff
  end
  ret h
endfn

; the word of n letters at a: its number in apps/lookwords.txt, or 0. GNS 9 says how it was meant: 0 as written, 1 "bluer", 2 "bluish"
fn gn_find s:buf a:i64 n:i64 -> i64
  gns_set(9, 0)
  w = gn_word(gn_hash(s, a, n, 0))
  if w != 0
    ret w
  end
  for how 1 3
    cut = 2
    if how == 2
      cut = 3
    end
    if n > cut + 1
      ok = 0
      if how == 1
        if s[a + n - 2] == 101
          if s[a + n - 1] == 114
            ok = 1
          end
        end
      else
        if s[a + n - 3] == 105
          if s[a + n - 2] == 115
            if s[a + n - 1] == 104
              ok = 1
            end
          end
        end
      end
      if ok != 0
        gns_set(9, how)
        m = n - cut
        ; calmer calm, bluish blu+e, bluer blue, redder red, glassier glass+y
        w = gn_word(gn_hash(s, a, m, 0))
        if w == 0
          w = gn_word(gn_hash(s, a, m, 101))
        end
        if w == 0
          if m > 2
            if s[a + m - 1] == s[a + m - 2]
              w = gn_word(gn_hash(s, a, m - 1, 0))
            end
          end
        end
        if w == 0
          if m > 1
            if s[a + m - 1] == 105
              w = gn_word(gn_hash(s, a, m - 1, 121))
            end
          end
        end
        if w != 0
          if gn_cls(w) == 0
            ret w
          end
        end
        gns_set(9, 0)
      end
    end
  end
  ret 0
endfn

; is c a letter or a digit?
fn gn_letter c:i64 -> i64
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  ret 0
endfn

; "go back", "change it back", "revert", "as it was": the same as undo
fn gn_back s:buf n:i64 -> i64
  hit = 0
  a = 0
  while a < n
    while a < n
      if gn_letter(s[a]) != 0
        break
      end
      a += 1
    end
    e = a
    while e < n
      if gn_letter(s[e]) == 0
        break
      end
      e += 1
    end
    if e > a
      h = gn_hash(s, a, e - a, 0)
      ; back, revert
      if h == GN_H_BACK
        hit = 1
      end
      if h == GN_H_REVERT
        hit = 1
      end
    end
    a = e
  end
  if n > 24
    ret 0
  end
  ret hit
endfn

; move one number: how 1 sets it to v, 2 adds v. part is how much of that, in percent; under 100 or over, a set only goes part of the way
fn gn_move k:i64 how:i64 v:i64 part:i64 rel:i64
  g = gng(k)
  if k == LK_HUE
    ; hardly any colour yet: "bluer" is blue
    if g < 0
      g = v
    end
  end
  if how == 2
    g += v * part / 100
  else
    if part < 0
      ret
    end
    if rel == 0
      g = v
    else
      d = v - g
      if k == LK_HUE
        ; the short way round the circle
        if d > 180
          d -= 360
        end
        if d < 0 - 180
          d += 360
        end
      end
      g += d * imin(part, 250) * 40 / 10000
    end
  end
  if k == LK_HUE
    g = g % 360
    if g < 0
      g += 360
    end
  end
  if k == LK_HARMONY
    g = g % 360
    if g < 0
      g += 360
    end
  end
  if k == LK_SEED
    g = g % 10000
  end
  gng_set(k, clamp(g, lk_min(k), lk_max(k)))
  gns_set(10, gns(10) | (1 << k))
endfn

; one pass over the words of s. With act == 0 they are only counted (GNS 11 triggers, 12 words that change the look, 13 words not known);
; with act != 0 they move the numbers in GNG
fn gn_pass s:buf n:i64 act:i64
  gns_set(11, 0)
  gns_set(12, 0)
  gns_set(13, 0)
  gns_set(16, 0)
  part = 100
  rel = 0
  a = 0
  while a < n
    while a < n
      if gn_letter(s[a]) != 0
        break
      end
      a += 1
    end
    e = a
    while e < n
      if gn_letter(s[e]) == 0
        break
      end
      e += 1
    end
    if e > a
      ; two words that mean one thing first: "high contrast"
      w = 0
      e2 = e
      if e < n
        if s[e] == 32
          e2 = e + 1
          while e2 < n
            if gn_letter(s[e2]) == 0
              break
            end
            e2 += 1
          end
          if e2 > e + 1
            w = gn_word(gn_hash(s, a, e2 - a, 0))
            gns_set(9, 0)
          end
        end
      end
      if w != 0
        e = e2
      else
        w = gn_find(s, a, e - a)
      end
      cls = 4
      if w == 0
        gns_set(13, gns(13) + 1)
      else
        cls = gn_cls(w)
      end
      if w != 0
        if cls == 1
          gns_set(11, gns(11) + 1)
        end
        if cls == 2
          part = part * gn_op(w, 0) / 100
          rel = 1
        end
        if cls == 3
          part = 0 - part
          rel = 1
        end
        if cls == 6
          gns_set(16, gn_op(w, 0))
        end
        if cls == 5
          gns_set(12, gns(12) + 1)
          if act != 0
            ; anything: every number from the clock
            r = hash(lk_now() + lks(3) * 977, gns(14) + 31)
            gns_set(14, gns(14) + 1)
            gng_set(LK_HUE, r % 360)
            gng_set(LK_VIVID, 35 + (r >> 9) % 60)
            gng_set(LK_HARMONY, ((r >> 15) % 7) * 30 + 30)
            gng_set(LK_TONE, ((r >> 18) & 1) * 76 + (r >> 19) % 14 + 4)
            gng_set(LK_TINT, 20 + (r >> 23) % 60)
            gng_set(LK_ENERGY, 20 + (r >> 5) % 70)
            gng_set(LK_SEED, (r >> 3) % 10000)
            gng_set(LK_CORNER, (r >> 11) % 21 + 2)
            for j LK_HUE LK_SCENE
              gns_set(10, gns(10) | (1 << j))
            end
          end
        end
        if cls == 0
          gns_set(12, gns(12) + 1)
          if act != 0
            how = gns(9)
            if how != 0
              rel = 1
            end
            if how == 2
              part = part / 2
            end
            for j 0 12
              op = gn_op(w, j)
              if op == 0
                break
              end
              gn_move(op >> 20, (op >> 16) & 15, (op & 65535) - 32768, part, rel)
            end
          end
          part = 100
          rel = 0
        end
      end
    end
    a = e
  end
endfn

; s, in small letters, as a wish for a look. 0 when it is none, else 1: the look is on trial
fn gn_say s:buf n:i64 -> i64
  gn_pass(s, n, 0)
  if gns(12) == 0
    ret 0
  end
  ; a question is not a wish: "is the sky blue?"
  if gns(11) == 0
    for i 0 n
      if s[i] == 63
        ret 0
      end
    end
  end
  ; a word such as "make" or "theme" says it is about the look; without one, every word has to be one that is known ("darker please")
  if gns(11) == 0
    if gns(13) != 0
      ret 0
    end
  end
  ; a part named in the words changes alone (apps/bywords.p)
  if gns(16) > 1
    if bw_go(s, n, PT_ALL) == BW_ON
      ret 1
    end
    ret 0
  end
  ret gn_do(s, n)
endfn

; the words are a wish for the whole look: 1 it is on trial, 0 it could not be
fn gn_do s:buf n:i64 -> i64
  lk_begin()
  gn_load()
  gns_set(10, 0)
  gn_pass(s, n, 1)
  for k LK_HUE LK_SCENE
    lkv_set(LKB_DRAFT, k, gng(k))
  end
  ; its own background, unless a word chose one ("lava", "marble")
  did = gns(10)
  if (did >> LK_SCENE) & 1 == 0
    lkv_set(LKB_DRAFT, LK_SCENE, 1)
    lkv_set(LKB_DRAFT, LK_THEME, 0)
  else
    lkv_set(LKB_DRAFT, LK_SCENE, gng(LK_SCENE))
    lkv_set(LKB_DRAFT, LK_THEME, gng(LK_THEME))
  end
  if (did >> LK_CORNER) & 1 != 0
    lkv_set(LKB_DRAFT, LK_CORNER, gng(LK_CORNER))
  end
  if (did >> LK_CARD_OPACITY) & 1 != 0
    lkv_set(LKB_DRAFT, LK_CARD_OPACITY, gng(LK_CARD_OPACITY))
  end
  for k LK_DOCK_SIZE LK_OWN
    if (did >> k) & 1 != 0
      lkv_set(LKB_DRAFT, k, gng(k))
    end
  end
  ; marble is pale stone, and so is the soda room
  if lkv(LKB_DRAFT, LK_THEME) >= 2
    if lkv(LKB_DRAFT, LK_TONE) < 50
      lkv_set(LKB_DRAFT, LK_TONE, 100 - lkv(LKB_DRAFT, LK_TONE))
    end
  end
  if lk_go() != 0
    ret 0
  end
  ret 1
endfn
