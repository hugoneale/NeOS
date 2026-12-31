; apps/webpics.p: the pictures of a page. The fifth part of the page engine (after webdraw). A picture is a row of WIM (apps/webdom.p): fetched
; for an <img> (kind 0) or for the background of a box (3), drawn from the page's own text for an <svg> (1), or worked out for a box with
; colours that run into each other (2). What is worked out is asked for by the painting itself, so only what comes into view costs anything:
; pw_piece and pw_back find a row or make one, pw_work makes the pixels between two paintings.
; The desktop holds the finished pixels in slots (docs/PROGRAMS.md, "Pictures"). Small pictures share slots of 512 x 256, one for what was
; fetched and one for what can be made again.
const PW_SLOTS 64
; the slots of this page; for both kinds of shared slot: which one, how far its shelf is filled, the shelf's top, its height
static PWS 512
static PWA 64
; 0 how many slots, 1 the slot, 2 3 the place in it that pw_place found, 4 zoom of the picture being made, 5 1 when the made ones were thrown away
static PWG 64
static PWR 4096
; the rows of a large picture on their way to the kernel, which takes them straight from here (system call 54, kernel/game.p)
static PWX 65536

fn pw k:i64 -> i64
  g = static PWG
  ret g.u64[k]
endfn

fn pws k:i64 v:i64
  g = static PWG
  g.u64[k] = v
endfn

fn pw_mix h:i64 v:i64 -> i64
  h = (h ^ v) * 0x100000001b3
  ret h ^ (h >> 29)
endfn

; everything back to the desktop, and no rows: another page, or another size of this one
fn pw_free
  s = static PWS
  n = pw(0)
  for i 0 n
    d_pix_free(s.u64[i])
  end
  a = static PWA
  for i 0 8
    a.u64[i] = 0
  end
  pws(0, 0)
  wg_set(G_IMN, 0)
endfn

; the pictures that can be made again go, for want of room. Not twice between two paintings
fn pw_flush -> i64
  if pw(5) != 0
    ret 0
  end
  pws(5, 1)
  s = static PWS
  k = wg(G_IMN)
  for r 0 k
    kind = wi_get(r, 8)
    if kind == 1
      wi_set(r, 9, 0)
      wi_set(r, 1, 3)
    end
    if kind == 2
      wi_set(r, 9, 0)
      wi_set(r, 1, 3)
    end
  end
  ; a slot goes when no row is left that needs it
  n = pw(0)
  m = 0
  for i 0 n
    sl = s.u64[i]
    need = 0
    for r 0 k
      if wi_get(r, 1) == 2
        if wi_get(r, 2) == sl
          need = 1
        end
      end
    end
    if need != 0
      s.u64[m] = sl
      m += 1
    else
      d_pix_free(sl)
    end
  end
  pws(0, m)
  a = static PWA
  a.u64[4] = 0
  ret 1
endfn

fn pw_slot w:i64 h:i64 -> i64
  n = pw(0)
  if n >= PW_SLOTS
    ret 0
  end
  sl = d_pix_new(w, h)
  if sl == 0
    ret 0
  end
  s = static PWS
  s.u64[n] = sl
  pws(0, n + 1)
  ret sl
endfn

; a place for w x h pixels: 1 when there is one (PWG 1 to 3). fam 0: fetched, 1: made
fn pw_place w:i64 h:i64 fam:i64 -> i64
  small = 0
  if w <= 200
    if h <= 128
      small = 1
    end
  end
  if small == 0
    sl = pw_slot(w, h)
    pws(1, sl)
    pws(2, 0)
    pws(3, 0)
    if sl == 0
      ret 0
    end
    ret 1
  end
  a = static PWA
  o = fam * 4
  if a.u64[o] != 0
    if a.u64[o + 1] + w > 512
      a.u64[o + 1] = 0
      a.u64[o + 2] = a.u64[o + 2] + a.u64[o + 3]
      a.u64[o + 3] = 0
    end
    if a.u64[o + 2] + h > 256
      a.u64[o] = 0
    end
  end
  if a.u64[o] == 0
    sl = pw_slot(512, 256)
    if sl == 0
      ret 0
    end
    a.u64[o] = sl
    a.u64[o + 1] = 0
    a.u64[o + 2] = 0
    a.u64[o + 3] = 0
  end
  pws(1, a.u64[o])
  pws(2, a.u64[o + 1])
  pws(3, a.u64[o + 2])
  a.u64[o + 1] = a.u64[o + 1] + w
  a.u64[o + 3] = wmax(a.u64[o + 3], h)
  ret 1
endfn

; the colour element n lies on: its own when own is 1, or that of the first box around it that has one
fn pw_behind n:i64 own:i64 -> i64
  if own == 0
    n = nd(n, N_PAR)
  end
  while n > 1
    if nd(n, N_KIND) == NK_EL
      b = st(n, S_BG)
      if b >= 0
        t = b >> 24
        if t < 128
          ret b & 0xffffff
        end
      end
    end
    n = nd(n, N_PAR)
  end
  ret wd_canvas()
endfn

; 1 when what lies behind element n is one colour: no picture and no run of colours before the first box that has one
fn pw_plain n:i64 -> i64
  while n > 1
    if nd(n, N_KIND) == NK_EL
      if st(n, S_BGI) != 0
        ret 0
      end
      b = st(n, S_BG)
      if b >= 0
        if b >> 24 < 128
          ret 1
        end
      end
    end
    n = nd(n, N_PAR)
  end
  ret 1
endfn

; how much of the pixel (x, y) of a box of w x h with round corners is inside, 0 to 255
fn pw_round x:i64 y:i64 w:i64 h:i64 rad:i64 -> i64
  dx = 0
  dy = 0
  if x < rad
    dx = rad * 2 - x * 2 - 1
  end
  if x >= w - rad
    dx = (x - w + rad) * 2 + 1
  end
  if y < rad
    dy = rad * 2 - y * 2 - 1
  end
  if y >= h - rad
    dy = (y - h + rad) * 2 + 1
  end
  if dx == 0
    ret 255
  end
  if dy == 0
    ret 255
  end
  d = sv_root((dx * dx + dy * dy) << 14)
  ret clamp(rad * 256 + 128 - d, 0, 256) * 255 / 256
endfn

fn pw_mixc c:i64 d:i64 a:i64 -> i64
  if a >= 255
    ret c
  end
  if a <= 0
    ret d
  end
  n = 255 - a
  r = (((c >> 16) & 255) * a + ((d >> 16) & 255) * n + 127) / 255
  g = (((c >> 8) & 255) * a + ((d >> 8) & 255) * n + 127) / 255
  b = ((c & 255) * a + (d & 255) * n + 127) / 255
  ret (r << 16) | (g << 8) | b
endfn

; the pixel (x, y) of dw x dh made of the sw x sh pixels at the start of VIMG: the mean of those it covers
fn pw_mean x:i64 y:i64 sw:i64 sh:i64 dw:i64 dh:i64 -> i64
  im = static VIMG
  if sw == dw
    if sh == dh
      ret im.u32[y * PIX_W + x]
    end
  end
  x0 = x * sw / dw
  y0 = y * sh / dh
  x1 = wmax((x + 1) * sw / dw, x0 + 1)
  y1 = wmax((y + 1) * sh / dh, y0 + 1)
  if x1 - x0 == 1
    if y1 - y0 == 1
      ; larger than it is: between its pixels
      fx = clamp((x * 2 + 1) * sw * 128 / dw - 128, 0, (sw - 1) * 256)
      fy = clamp((y * 2 + 1) * sh * 128 / dh - 128, 0, (sh - 1) * 256)
      x0 = fx >> 8
      y0 = fy >> 8
      o = y0 * PIX_W + x0
      a = im.u32[o]
      b = a
      if x0 + 1 < sw
        b = im.u32[o + 1]
      end
      c = a
      d = b
      if y0 + 1 < sh
        c = im.u32[o + PIX_W]
        d = c
        if x0 + 1 < sw
          d = im.u32[o + PIX_W + 1]
        end
      end
      fx = fx & 255
      ret pw_mixc(pw_mixc(d, c, fx), pw_mixc(b, a, fx), fy & 255)
    end
  end
  cr = 0
  cg = 0
  cl = 0
  for yy y0 y1
    for xx x0 x1
      c = im.u32[yy * PIX_W + xx]
      cr += (c >> 16) & 255
      cg += (c >> 8) & 255
      cl += c & 255
    end
  end
  m = (x1 - x0) * (y1 - y0)
  ret ((cr / m) << 16) | ((cg / m) << 8) | (cl / m)
endfn

; row r gets its pixels: dw x dh on the page (rad: round corners, over the colour under), from sw x sh pixels at the start of VIMG.
; 1 when the desktop has them
fn pw_give r:i64 swh:i64 dw:i64 dh:i64 rad:i64 under:i64 -> i64
  sw = swh >> 32
  sh = swh & 0xffffffff
  z = 100
  if dw * dh > 600000
    z = 200
  end
  if dw > 2000
    z = 200
  end
  if dh > 1000
    z = 200
  end
  pwi = wmax(dw * 100 / z, 1)
  phe = wmax(dh * 100 / z, 1)
  if pwi > 2048
    ret 0
  end
  if phe > 1024
    ret 0
  end
  fam = 0
  if wi_get(r, 8) == 1
    fam = 1
  end
  if wi_get(r, 8) == 2
    fam = 1
  end
  if pw_place(pwi, phe, fam) == 0
    if pw_flush() == 0
      ret 0
    end
    if pw_place(pwi, phe, fam) == 0
      ret 0
    end
  end
  rad = rad * 100 / z
  rad = wmin(rad, wmin(pwi, phe) / 2)
  row = static PWR
  seen = 255 - st(wi_get(r, 0), S_CLEARLY) * 255 / 1000
  sl = pw(1)
  ax = pw(2)
  ay = pw(3)
  ; the picture may be larger than its box, or leave some of it free
  pp = pwi
  pq = phe
  if wi_get(r, 8) == 0
    pp = pw_fit(wi_get(r, 0), sw, sh, pwi, phe)
    pq = pp & 0xffffffff
    pp = pp >> 32
  end
  ox = (pp - pwi) / 2
  oy = (pq - phe) / 2
  ; a large one in requests of a thousand points would take hundreds of them, a few in each round of the desktop. A film has that way to itself
  fast = 0
  if pwi * phe > 6000
    if mm(MM_SLOT) == 0
      fast = d_pix_fast(sl)
    end
  end
  if fast > 0
    big = static PWX
    most = 16384 / pwi
    y = 0
    while y < phe
      rows = wmin(phe - y, most)
      for j 0 rows
        for i 0 pwi
          c = under
          if i + ox u< pp
            if y + j + oy u< pq
              c = pw_mean(i + ox, y + j + oy, sw, sh, pp, pq)
            end
          end
          if seen < 255
            c = pw_mixc(c, under, seen)
          end
          if rad > 0
            c = pw_mixc(c, under, pw_round(i, y + j, pwi, phe, rad))
          end
          big.u32[j * pwi + i] = c
        end
      end
      last = 0
      if y + rows == phe
        last = 1
      end
      stride = pwi * 4
      nb = rows * stride
      o = slice big 0 nb
      what = y | (rows << 16) | (last << 32)
      k = syscall 54 o what stride
      if k < 0
        fast = 0
        break
      end
      y += rows
    end
  end
  xs0 = 0
  if fast > 0
    xs0 = pwi
  end
  while xs0 < pwi
    cw = wmin(pwi - xs0, 1000)
    most = 1000 / cw
    y = 0
    while y < phe
      rows = wmin(phe - y, most)
      cnt = 0
      for j 0 rows
        for i 0 cw
          c = under
          if xs0 + i + ox u< pp
            if y + j + oy u< pq
              c = pw_mean(xs0 + i + ox, y + j + oy, sw, sh, pp, pq)
            end
          end
          if seen < 255
            c = pw_mixc(c, under, seen)
          end
          if rad > 0
            c = pw_mixc(c, under, pw_round(xs0 + i, y + j, pwi, phe, rad))
          end
          row.u32[cnt] = c
          cnt += 1
        end
      end
      nb = cnt * 4
      o = slice row 0 nb
      d_pix_box(sl, ((ax + xs0) << 16) | (ay + y), cw, o)
      y += rows
    end
    xs0 += cw
  end
  wi_set(r, 2, sl)
  wi_set(r, 7, (ax << 32) | ay)
  wi_set(r, 5, dw)
  wi_set(r, 6, dh)
  wi_set(r, 10, z)
  wi_set(r, 1, 2)
  ret 1
endfn

; the picture of row r with its corner at (x, y), as far as it falls into the box bx by bw bh (all on the screen) and the page's window
fn pw_show r:i64 x:i64 y:i64 w:i64 h:i64
  if w < 1
    ret
  end
  if h < 1
    ret
  end
  mw = wi_get(r, 5)
  mh = wi_get(r, 6)
  z = wi_get(r, 10)
  if w != mw
    ; the page changed its size since: near enough
    z = clamp(z * w / wmax(mw, 1), 1, 800)
  else
    w = wmin(w, mw)
  end
  x0 = wmax(x, lb(L_PX0))
  y0 = wmax(y, lb(L_PY0))
  x1 = wmin(x + w, lb(L_PX1))
  y1 = wmin(y + h, lb(L_PY1))
  y0 = wmax(y0, wg(G_CLIP0))
  y1 = wmin(y1, wg(G_CLIP1))
  if lb(L_CUT) != 0
    x0 = wmax(x0, lb(L_CX0))
    y0 = wmax(y0, lb(L_CY0))
    x1 = wmin(x1, lb(L_CX1))
    y1 = wmin(y1, lb(L_CY1))
  end
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  ; a shared slot goes on after the picture's last pixel
  x1 = wmin(x1, x + wmax(mw * 100 / wi_get(r, 10), 1) * z / 100)
  y1 = wmin(y1, y + wmax(mh * 100 / wi_get(r, 10), 1) * z / 100)
  if x1 <= x0
    ret
  end
  if y1 <= y0
    ret
  end
  a = wi_get(r, 7)
  sx = (a >> 32) + (x0 - x) * 100 / z
  sy = (a & 0xffffffff) + (y0 - y) * 100 / z
  pic_show(wi_get(r, 2) | (z << 8), (x0 << 32) | y0, ((x1 - x0) << 16) | (y1 - y0), (sx << 32) | sy)
endfn

; what pw_show may paint on: 26 to 30 are the cut of the element (apps/webdraw.p)
const L_PX0 32
const L_PY0 33
const L_PX1 34
const L_PY1 35
fn pw_all
  lb_set(L_PX0, -100000)
  lb_set(L_PY0, -100000)
  lb_set(L_PX1, 100000)
  lb_set(L_PY1, 100000)
endfn

; the row with this key, -1 when there is none. It has been seen now
fn pw_find key:i64 -> i64
  t = static WIM
  k = wg(G_IMN)
  for i 0 k
    if t.u64[i * 16 + 9] == key
      ret i
    end
  end
  ret -1
endfn

; a row for a picture of kind k that is to be made: the first one free, -1 when there is none
fn pw_ask kind:i64 key:i64 n:i64 w:i64 h:i64 -> i64
  k = wg(G_IMN)
  r = -1
  for i 0 k
    if r < 0
      if wi_get(i, 8) != 0
        if wi_get(i, 9) == 0
          if wi_get(i, 1) == 3
            r = i
          end
        end
      end
    end
  end
  if r < 0
    r = wi_new(n)
  end
  if r < 0
    pw_flush()
    ret -1
  end
  for i 0 16
    wi_set(r, i, 0)
  end
  wi_set(r, 0, n)
  wi_set(r, 5, w)
  wi_set(r, 6, h)
  wi_set(r, 8, kind)
  wi_set(r, 9, key)
  ret r
endfn

; ---------------------------------------------------------------- <svg> in the page
; how an <svg> is to be drawn, from the page's style: colour, fill, stroke and its width in SVG
fn pw_svgkey n:i64 w:i64 h:i64 under:i64 -> i64
  k = sw_row(n)
  if k < 0
    ret 0
  end
  t = static WSV
  h0 = pw_mix(t.u64[k * 4 + 3], (w << 32) | h)
  h0 = pw_mix(h0, (st(n, S_COLOR) << 24) | under)
  h0 = pw_mix(h0, st(n, S_FILL))
  h0 = pw_mix(h0, st(n, S_STROKE))
  h0 = pw_mix(h0, st(n, S_STROKEW))
  h0 = pw_mix(h0, st(n, S_CLEARLY))
  ret h0 | 1
endfn

fn pw_svgink v:i64 -> i64
  k = v >> 32
  if k == 0
    ret -3
  end
  if k == 2
    ret -1
  end
  if k == 3
    ret -2
  end
  ret 0xff000000 | (v & 0xffffff)
endfn

fn pw_svg r:i64
  n = wi_get(r, 0)
  w = wi_get(r, 5)
  h = wi_get(r, 6)
  k = sw_row(n)
  if k < 0
    ret
  end
  t = static WSV
  s = static WSRC
  d = static VD
  a = t.u64[k * 4 + 1]
  z = t.u64[k * 4 + 2]
  if z - a > len(d) - 8
    ret
  end
  at = 0
  uses = 0
  for i a z
    c = s[i]
    d[at] = c
    at += 1
    if c == 60
      if s[i + 1] == 117
        if s[i + 2] == 115
          uses = 1
        end
      end
    end
  end
  if uses != 0
    ; what it uses may stand in another drawing of the page
    m = wg(G_SVN)
    for j 0 m
      if j != k
        a = t.u64[j * 4 + 1]
        z = t.u64[j * 4 + 2]
        if at + z - a < len(d) - 8
          for i a z
            d[at] = s[i]
            at += 1
          end
        end
      end
    end
  end
  if svg_size(0, at) != 0
    ret
  end
  under = pw_behind(n, 1)
  ss(SG_C0, 0xff000000 | st(n, S_COLOR))
  ss(SG_F0, pw_svgink(st(n, S_FILL)))
  ss(SG_K0, pw_svgink(st(n, S_STROKE)))
  if st(n, S_STROKEW) > 0
    ss(SG_KW0, (st(n, S_STROKEW) << 16) / 1000)
  end
  dw = w
  dh = h
  while dh > 480
    dh = dh / 2
    dw = dw / 2
  end
  if svg_draw(wmax(dw, 1), wmax(dh, 1), under) != 0
    ret
  end
  pw_give(r, (wmax(dw, 1) << 32) | wmax(dh, 1), w, h, 0, under)
endfn

; an <svg>, w x h, at (x, y) on the screen: painted, or asked for
fn pw_drawing n:i64 x:i64 y:i64 w:i64 h:i64
  key = pw_svgkey(n, w, h, pw_behind(n, 1))
  if key == 0
    ret
  end
  r = pw_find(key)
  if r < 0
    r = pw_ask(1, key, n, w, h)
    ret
  end
  if wi_get(r, 1) == 2
    pw_all()
    pw_show(r, x, y, w, h)
  end
endfn

; ---------------------------------------------------------------- behind a box
; the text rows of the style sheets (WBX, apps/webcss.p) are read with the sheet's own functions
fn pw_text row:i64 -> i64
  t = static WBX
  o = (row - 1) * 4
  wg_set(G_CSRC, 5)
  wg_set(G_CEND, t.u64[o + 1] + t.u64[o + 2])
  ret t.u64[o + 1]
endfn

fn pw_textend row:i64 -> i64
  t = static WBX
  o = (row - 1) * 4
  ret t.u64[o + 1] + t.u64[o + 2]
endfn

; from i to the comma that ends this layer, or z
fn pw_layer i:i64 z:i64 -> i64
  d = 0
  while i < z
    c = cb(i)
    if c == 34
      i = cs_quote(i, z)
      cont
    end
    if c == 39
      i = cs_quote(i, z)
      cont
    end
    if c == 40
      d += 1
    end
    if c == 41
      d -= 1
    end
    if c == 44
      if d <= 0
        ret i
      end
    end
    i += 1
  end
  ret z
endfn

; what kind of picture the layer [a, z) names: 1 url, 2 straight, 3 round, 4 turning; its brackets begin at PWG 6. 16 more when it repeats
fn pw_kind a:i64 z:i64 -> i64
  i = a
  while i < z
    i = cv_sep(i, z)
    e = cs_ident(i, z)
    if e > i
      if cb(e) == 40
        h = wh_css(i, e - i, 1)
        k = 0
        if h == KW_URL
          k = 1
        end
        if h == KW_LINEAR_GRADIENT
          k = 2
        end
        if h == KW__WEBKIT_LINEAR_GRADIENT
          k = 2
        end
        if h == KW_RADIAL_GRADIENT
          k = 3
        end
        if h == KW_CONIC_GRADIENT
          k = 4
        end
        if h == KW_REPEATING_LINEAR_GRADIENT
          k = 18
        end
        if h == KW_REPEATING_RADIAL_GRADIENT
          k = 19
        end
        if k != 0
          pws(6, e)
          ret k
        end
      end
    end
    e = cv_tok(i, z)
    if e <= i
      e = i + 1
    end
    i = e
  end
  ret 0
endfn

; a length of a gradient in thousandths of ref, W_NONE when [a, z) is none
fn pw_share a:i64 z:i64 ref:i64 -> i64
  v = cv_len(a, z)
  if v == W_NONE
    ret v
  end
  u = v & 15
  if u == LU_CALC
    ret W_NONE
  end
  x = sar(v - u, 4)
  if u == LU_PCT
    ret x / 100
  end
  if u == LU_NUM
    if x == 0
      ret 0
    end
    ret W_NONE
  end
  if u == LU_EM
    x = x * 16
  end
  if u == LU_REM
    x = x * 16
  end
  ret ws_zoom(x) / wmax(ref, 1)
endfn

; an angle in degrees, 16.16; W_NONE for another thing
fn pw_angle a:i64 z:i64 -> i64
  m = cv_num(a, z)
  e = cv_numend()
  if e == a
    ret W_NONE
  end
  h = wh_css(e, z - e, 1)
  v = (m << 16) / 1000
  if h == KW_DEG
    ret v
  end
  if h == KW_TURN
    ret v * 360
  end
  if h == KW_GRAD
    ret v * 9 / 10
  end
  if h == KW_RAD
    ret v * 57296 / 1000
  end
  ret W_NONE
endfn

; the colours of the gradient from i to z (its closing bracket), along a way of ref pixels, into the 256 of SVL. The first and the last
; place are PWR 0 and 1 (thousandths). How many colours
fn pw_stops i:i64 z:i64 ref:i64 again:i64 -> i64
  t = static SVT
  n = 0
  while i < z
    e = pw_layer(i, z)
    j = cv_sep(i, z)
    f = cv_tok(j, z)
    c = cv_color(j, f)
    if wh_css(j, f - j, 1) == KW_CURRENTCOLOR
      c = 0
    end
    if c != -2
      p = cv_sep(f, e)
      two = 0
      loop
        v = W_NONE
        q = p
        if p < e
          q = cv_tok(p, e)
          v = pw_share(p, q, ref)
        end
        if n < 30
          if c < 0
            t.u64[n * 2 + 1] = 0x1000000000
          else
            t.u64[n * 2 + 1] = ((255 - (c >> 24)) << 24) | (c & 0xffffff)
          end
          t.u64[n * 2] = v
          n += 1
        end
        p = cv_sep(q, e)
        two += 1
        if p >= e
          break
        end
        if two == 2
          break
        end
      end
    end
    i = e + 1
  end
  if n == 0
    ret 0
  end
  ; a colour that cannot be seen is its neighbour's, seen through
  for k 0 n
    if t.u64[k * 2 + 1] == 0x1000000000
      j = k + 1
      if k > 0
        j = k - 1
      end
      c = 0
      if j < n
        c = t.u64[j * 2 + 1] & 0xffffff
      end
      t.u64[k * 2 + 1] = c
    end
  end
  if t.u64[0] == W_NONE
    t.u64[0] = 0
  end
  if t.u64[n * 2 - 2] == W_NONE
    t.u64[n * 2 - 2] = 1000
  end
  last = t.u64[0]
  k = 1
  while k < n
    if t.u64[k * 2] == W_NONE
      m = k
      while t.u64[m * 2] == W_NONE
        m += 1
      end
      b = wmax(t.u64[m * 2], last)
      cnt = m - k + 1
      for j k m
        t.u64[j * 2] = last + (b - last) * (j - k + 1) / cnt
      end
      k = m
    end
    last = wmax(t.u64[k * 2], last)
    t.u64[k * 2] = last
    k += 1
  end
  lo = t.u64[0]
  hi = t.u64[n * 2 - 2]
  if again == 0
    lo = wmin(lo, 0)
    hi = wmax(hi, 1000)
  end
  hi = wmax(hi, lo + 1)
  g = static PWR
  g.u64[0] = lo
  g.u64[1] = hi
  for j 0 n
    t.u64[j * 2] = (t.u64[j * 2] - lo) * 65536 / (hi - lo)
  end
  sv_lut(n)
  ret n
endfn

; a word for a side in [a, e): bits 1 left, 2 right, 4 top, 8 bottom, 16 center
fn pw_side a:i64 e:i64 -> i64
  h = wh_css(a, e - a, 1)
  if h == KW_LEFT
    ret 1
  end
  if h == KW_RIGHT
    ret 2
  end
  if h == KW_TOP
    ret 4
  end
  if h == KW_BOTTOM
    ret 8
  end
  if h == KW_CENTER
    ret 16
  end
  ret 0
endfn

; a place given in words or lengths in [a, z), for something of iw x ih in w x h: into PWR 2 and 3 (pixels). A share is one of what is left
fn pw_spot a:i64 z:i64 lx:i64 ly:i64
  g = static PWR
  g.u64[2] = lx / 2
  g.u64[3] = ly / 2
  i = cv_sep(a, z)
  k = 0
  side = 0
  while i < z
    e = cv_tok(i, z)
    if e <= i
      break
    end
    s = pw_side(i, e)
    if s != 0
      if s == 1
        g.u64[2] = 0
      end
      if s == 2
        g.u64[2] = lx
      end
      if s == 4
        g.u64[3] = 0
      end
      if s == 8
        g.u64[3] = ly
      end
      side = s
    else
      v = cv_len(i, e)
      if v != W_NONE
        u = v & 15
        x = sar(v - u, 4)
        down = k
        if side & 12 != 0
          down = 1
        end
        ref = lx
        if down != 0
          ref = ly
        end
        px = 0
        if u == LU_PCT
          px = ref * x / 100000
        else
          if u == LU_EM
            x = x * 16
          end
          if u == LU_REM
            x = x * 16
          end
          px = ws_zoom(x / 1000)
        end
        if side == 2
          px = ref - px
        end
        if side == 8
          px = ref - px
        end
        g.u64[2 + down] = px
        if k == 0
          if side == 0
            g.u64[3] = ly / 2
          end
        end
      end
    end
    k = 1
    i = cv_sep(e, z)
  end
endfn

; the gradient of kind k whose brackets begin at p is laid over the w x h pixels at the start of VIMG, which stand for bw x bh on the page
fn pw_gradient k:i64 p:i64 w:i64 h:i64 bw:i64 bh:i64
  again = k >> 4
  k = k & 15
  z = pw_close(p)
  i = cv_sep(p + 1, z)
  e = pw_layer(i, z)
  im = static VIMG
  l = static SVL
  g = static PWR
  ang = 11796480
  first = cv_tok(i, z)
  head = 0
  shape = 0
  size = 0
  px = bw / 2
  py = bh / 2
  rx = 0
  ry = 0
  ; what stands before the first colour
  if cv_color(i, first) == -2
    if wh_css(i, first - i, 1) != KW_CURRENTCOLOR
      head = 1
    end
  end
  if head != 0
    j = i
    while j < e
      f = cv_tok(j, e)
      if f <= j
        break
      end
      hh = wh_css(j, f - j, 1)
      if k == 2
        v = pw_angle(j, f)
        if v != W_NONE
          ang = v
        end
        if hh == KW_TO
          s = 0
          j = cv_sep(f, e)
          while j < e
            f = cv_tok(j, e)
            if f <= j
              break
            end
            s = s | pw_side(j, f)
            j = cv_sep(f, e)
          end
          dx = 0
          dy = 0
          if s & 1 != 0
            dx = -1
          end
          if s & 2 != 0
            dx = 1
          end
          if s & 4 != 0
            dy = -1
          end
          if s & 8 != 0
            dy = 1
          end
          ang = 11796480
          if dy < 0
            ang = 0
          end
          if dx != 0
            if dy == 0
              ang = 5898240 * (2 - dx)
            else
              ; towards a corner: the line through the middle and the two others is half way
              ang = 0 - 1000
              g.u64[4] = dx * bh
              g.u64[5] = dy * bw
            end
          end
          break
        end
      else
        if hh == KW_CIRCLE
          shape = 1
        end
        if hh == KW_CLOSEST_SIDE
          size = 1
        end
        if hh == KW_FARTHEST_SIDE
          size = 2
        end
        if hh == KW_CLOSEST_CORNER
          size = 3
        end
        if hh == KW_AT
          pw_spot(f, e, bw, bh)
          px = g.u64[2]
          py = g.u64[3]
          break
        end
        if size == 0
          v = pw_share(j, f, 1)
          if v != W_NONE
            if cb(f - 1) == 37
              v = v * bw / 100
            end
            v = v / 1000
            if cb(f - 1) == 37
              v = pw_share(j, f, 1) * bw / 1000
            end
            if rx == 0
              rx = wmax(v, 1)
              ry = rx
            else
              ry = wmax(v, 1)
            end
          end
        end
      end
      j = cv_sep(f, e)
    end
    i = e + 1
  end
  ; the way: (dx, dy) per pixel, 16.16
  if k == 2
    dx = 0
    dy = 0
    if ang == 0 - 1000
      dx = g.u64[4]
      dy = g.u64[5]
      m = wmax(sv_root(dx * dx + dy * dy), 1)
      dx = (dx << 16) / m
      dy = (dy << 16) / m
    else
      dx = sv_sin(ang)
      dy = 0 - sv_sin(ang + 5898240)
    end
    ref = wmax((bw * pic_abs(dx) + bh * pic_abs(dy)) >> 16, 1)
    if pw_stops(i, z, ref, again) == 0
      ret
    end
    lo = g.u64[0]
    span = g.u64[1] - lo
    for y 0 h
      for x 0 w
        a = ((x * 2 + 1) * bw / w - bw) * dx + ((y * 2 + 1) * bh / h - bh) * dy
        ; from -ref to ref, 16.16
        t = (a / ref + 65536) / 2
        t = (t - lo * 65536 / 1000) * 1000 / span
        if again != 0
          t = t & 65535
        end
        c = l.u32[clamp(sar(t * 255 + 32768, 16), 0, 255)]
        o = y * PIX_W + x
        im.u32[o] = pw_mixc(c & 0xffffff, im.u32[o], c >> 24)
      end
    end
    ret
  end
  if rx == 0
    fx = wmax(px, bw - px)
    fy = wmax(py, bh - py)
    nx = wmin(px, bw - px)
    ny = wmin(py, bh - py)
    if size == 1
      rx = nx
      ry = ny
      if shape == 1
        rx = wmin(nx, ny)
        ry = rx
      end
    end
    if size == 2
      rx = fx
      ry = fy
      if shape == 1
        rx = wmax(fx, fy)
        ry = rx
      end
    end
    if size == 3
      fx = nx
      fy = ny
    end
    if rx == 0
      if shape == 1
        rx = sv_root(fx * fx + fy * fy)
        ry = rx
      else
        rx = fx * 1414 / 1000
        ry = fy * 1414 / 1000
      end
    end
  end
  rx = wmax(rx, 1)
  ry = wmax(ry, 1)
  if pw_stops(i, z, rx, again) == 0
    ret
  end
  lo = g.u64[0]
  span = g.u64[1] - lo
  for y 0 h
    for x 0 w
      t = 0
      if k == 4
        ; turning ones are shown as their first colour's neighbour half way round
        t = 32768
      else
        a = (((x * 2 + 1) * bw / w - px * 2) << 15) / rx
        b = (((y * 2 + 1) * bh / h - py * 2) << 15) / ry
        t = sv_root(a * a + b * b)
        t = (t - lo * 65536 / 1000) * 1000 / span
      end
      if again != 0
        t = t & 65535
      end
      c = l.u32[clamp(sar(t * 255 + 32768, 16), 0, 255)]
      o = y * PIX_W + x
      im.u32[o] = pw_mixc(c & 0xffffff, im.u32[o], c >> 24)
    end
  end
endfn

; the bracket that closes the one at p
fn pw_close p:i64 -> i64
  d = 0
  z = wg(G_CEND)
  while p < z
    c = cb(p)
    if c == 40
      d += 1
    end
    if c == 41
      d -= 1
      if d == 0
        ret p
      end
    end
    p += 1
  end
  ret z
endfn

; the layers of text row `row` with gradients that lie over layer `under` (-1: over nothing, all of them), the lowest first
fn pw_grads row:i64 under:i64 w:i64 h:i64 bw:i64 bh:i64
  a = pw_text(row)
  z = pw_textend(row)
  ; where the layers begin, 8 at most
  g = static PWR
  n = 0
  i = a
  while i < z
    if n < 8
      g.u64[16 + n] = i
      n += 1
    end
    i = pw_layer(i, z) + 1
  end
  if under >= 0
    n = wmin(n, under)
  end
  while n > 0
    n -= 1
    i = g.u64[16 + n]
    k = pw_kind(i, pw_layer(i, z))
    if k > 1
      pw_gradient(k, pw(6), w, h, bw, bh)
    end
  end
endfn

; the first layer of a row that is a file: its number, -1 without one; its address begins at PWG 6
fn pw_urlat row:i64 -> i64
  i = pw_text(row)
  z = pw_textend(row)
  n = 0
  while i < z
    e = pw_layer(i, z)
    if pw_kind(i, e) == 1
      pws(7, i)
      ret n
    end
    n += 1
    i = e + 1
  end
  ret -1
endfn

fn pw_boxkey n:i64 kind:i64 w:i64 h:i64 -> i64
  ; the text itself, not its row: a page with scripts is read again and again, and its rows get other numbers
  row = st(n, S_BGI)
  k = kind
  if row > 0
    src = wg(G_CSRC)
    end_ = wg(G_CEND)
    a = pw_text(row)
    z = pw_textend(row)
    for i a z
      k = (k ^ cb(i)) * 0x100000001b3
    end
    wg_set(G_CSRC, src)
    wg_set(G_CEND, end_)
  end
  k = pw_mix(k, st(n, S_BGS))
  k = pw_mix(k, (w << 32) | h)
  k = pw_mix(k, (wd_rad(n, w, h) << 32) | (st(n, S_BG) & 0xffffffff))
  k = pw_mix(k, pw_behind(n, 0))
  k = pw_mix(k, st(n, S_CLEARLY))
  ret k | 1
endfn

; the pixels of a box with gradients
fn pw_box r:i64
  n = wi_get(r, 0)
  w = wi_get(r, 5)
  h = wi_get(r, 6)
  under = pw_behind(n, 0)
  c = under
  bg = st(n, S_BG)
  if bg >= 0
    c = pw_mixc(bg & 0xffffff, under, 255 - (bg >> 24))
  end
  pwi = w
  phe = h
  while pwi > 1024
    pwi = pwi / 2
    phe = phe / 2
  end
  while phe > 480
    pwi = pwi / 2
    phe = phe / 2
  end
  pwi = wmax(pwi, 1)
  phe = wmax(phe, 1)
  im = static VIMG
  for y 0 phe
    for x 0 pwi
      im.u32[y * PIX_W + x] = c
    end
  end
  pw_grads(st(n, S_BGI), -1, pwi, phe, w, h)
  pw_give(r, (pwi << 32) | phe, w, h, wd_rad(n, w, h), under)
endfn

; how large the picture behind box n is: iw x ih its own size, in PWR 6 and 7
fn pw_size n:i64 iw:i64 ih:i64 w:i64 h:i64
  g = static PWR
  g.u64[6] = ws_zoom(iw)
  g.u64[7] = ws_zoom(ih)
  row = st(n, S_BGS)
  a = 0
  z = 0
  if row != 0
    a = pw_text(row)
    z = pw_layer(a, pw_textend(row))
  else
    ; in the short form it stands behind a slash
    k = pw_urlat(st(n, S_BGI))
    a = pw(7)
    z = pw_layer(a, pw_textend(st(n, S_BGI)))
    a = pw_slash(a, z)
    if a >= z
      ret
    end
  end
  i = cv_sep(a, z)
  e = cv_tok(i, z)
  hh = wh_css(i, e - i, 1)
  fit = 0
  if hh == KW_COVER
    fit = 1
  end
  if hh == KW_CONTAIN
    fit = 2
  end
  iw = wmax(iw, 1)
  ih = wmax(ih, 1)
  if fit != 0
    wide = 0
    if w * ih > h * iw
      wide = 1
    end
    if fit == 2
      wide = 1 - wide
    end
    if wide != 0
      g.u64[6] = w
      g.u64[7] = wmax((w * ih + iw / 2) / iw, 1)
    else
      g.u64[7] = h
      g.u64[6] = wmax((h * iw + ih / 2) / ih, 1)
    end
    ret
  end
  tw = pw_side_len(i, e, w)
  i = cv_sep(e, z)
  e = cv_tok(i, z)
  th = -1
  if e > i
    th = pw_side_len(i, e, h)
  end
  if tw >= 0
    g.u64[6] = wmax(tw, 1)
    if th < 0
      g.u64[7] = wmax(tw * ih / iw, 1)
    end
  end
  if th >= 0
    g.u64[7] = wmax(th, 1)
    if tw < 0
      g.u64[6] = wmax(th * iw / ih, 1)
    end
  end
endfn

fn pw_side_len a:i64 e:i64 ref:i64 -> i64
  v = pw_share(a, e, 1)
  if v == W_NONE
    ret -1
  end
  if cb(e - 1) == 37
    ret v * ref / 1000
  end
  ret v
endfn

; after the slash of a short form, z without one
fn pw_slash a:i64 z:i64 -> i64
  d = 0
  while a < z
    c = cb(a)
    if c == 40
      d += 1
    end
    if c == 41
      d -= 1
    end
    if c == 47
      if d <= 0
        ret a + 1
      end
    end
    a += 1
  end
  ret z
endfn

; bits 1 and 2: the picture behind box n is repeated across, down
fn pw_repeat n:i64 -> i64
  row = st(n, S_BGR)
  a = 0
  z = 0
  if row != 0
    a = pw_text(row)
    z = pw_layer(a, pw_textend(row))
  else
    k = pw_urlat(st(n, S_BGI))
    a = pw(7)
    z = pw_layer(a, pw_textend(st(n, S_BGI)))
  end
  i = cv_sep(a, z)
  while i < z
    e = cv_tok(i, z)
    if e <= i
      break
    end
    hh = wh_css(i, e - i, 1)
    if hh == KW_NO_REPEAT
      ret 0
    end
    if hh == KW_REPEAT_X
      ret 1
    end
    if hh == KW_REPEAT_Y
      ret 2
    end
    i = cv_sep(e, z)
  end
  ret 3
endfn

; where it lies in the box, with lx and ly left over: PWR 2 and 3
fn pw_where n:i64 lx:i64 ly:i64
  g = static PWR
  row = st(n, S_BGP)
  if row != 0
    a = pw_text(row)
    pw_spot(a, pw_layer(a, pw_textend(row)), lx, ly)
    ret
  end
  k = pw_urlat(st(n, S_BGI))
  a = pw(7)
  z = pw_layer(a, pw_textend(st(n, S_BGI)))
  z = wmin(z, pw_slash(a, z))
  ; only the words that say where
  any = 0
  i = cv_sep(a, z)
  while i < z
    e = cv_tok(i, z)
    if e <= i
      break
    end
    s = pw_side(i, e)
    if s == 0
      if pw_share(i, e, 1) != W_NONE
        s = 1
      end
    end
    if s != 0
      any = 1
      break
    end
    i = cv_sep(e, z)
  end
  if any == 0
    g.u64[2] = 0
    g.u64[3] = 0
    ret
  end
  e = i
  while e < z
    f = cv_tok(e, z)
    if f <= e
      break
    end
    s = pw_side(e, f)
    if s == 0
      if pw_share(e, f, 1) == W_NONE
        break
      end
    end
    e = cv_sep(f, z)
  end
  pw_spot(i, e, lx, ly)
endfn

; what lies behind box n, w x h at (x, y) on the screen, besides its colour. 1 when nothing of the colour is left to see
fn pw_back n:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  row = st(n, S_BGI)
  if row == 0
    ret 0
  end
  if w > 4000
    ret 0
  end
  if h > 2000
    ret 0
  end
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  r = pw_back1(n, x, y, w, h)
  wg_set(G_CSRC, src)
  wg_set(G_CEND, end_)
  ret r
endfn

fn pw_back1 n:i64 x:i64 y:i64 w:i64 h:i64 -> i64
  row = st(n, S_BGI)
  url = pw_urlat(row)
  if url < 0
    a = pw_text(row)
    if pw_kind(a, pw_textend(row)) == 0
      ret 0
    end
    key = pw_boxkey(n, 2, w, h)
    r = pw_find(key)
    if r < 0
      r = pw_ask(2, key, n, w, h)
      ret 0
    end
    if wi_get(r, 1) != 2
      ret 0
    end
    pw_all()
    pw_show(r, x, y, w, h)
    ret 1
  end
  key = pw_boxkey(n, 3, w, h)
  r = pw_find(key)
  if r < 0
    r = pw_ask(3, key, n, w, h)
    ret 0
  end
  if wi_get(r, 1) != 2
    ret 0
  end
  tw = wi_get(r, 5)
  th = wi_get(r, 6)
  pw_where(n, w - tw, h - th)
  g = static PWR
  px = g.u64[2]
  py = g.u64[3]
  rep = pw_repeat(n)
  lb_set(L_PX0, x)
  lb_set(L_PY0, y)
  lb_set(L_PX1, x + w)
  lb_set(L_PY1, y + h)
  if rep & 1 != 0
    while px > 0
      px -= tw
    end
  end
  if rep & 2 != 0
    while py > 0
      py -= th
    end
  end
  cnt = 0
  yy = py
  loop
    xx = px
    loop
      if y + yy < wg(G_CLIP1)
        if y + yy + th > wg(G_CLIP0)
          pw_show(r, x + xx, y + yy, tw, th)
          cnt += 1
        end
      end
      xx += tw
      if rep & 1 == 0
        break
      end
      if xx >= w
        break
      end
      if cnt > 150
        break
      end
    end
    yy += th
    if rep & 2 == 0
      break
    end
    if yy >= h
      break
    end
    if cnt > 150
      break
    end
  end
  ret 0
endfn

; the file for the background of row r has come and lies in VIMG, sw x sh of the iw x ih it has by itself
fn pw_backdone r:i64 swh:i64 iw:i64 ih:i64
  n = wi_get(r, 0)
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  w = wi_get(r, 5)
  h = wi_get(r, 6)
  pw_size(n, iw, ih, w, h)
  g = static PWR
  tw = g.u64[6]
  th = g.u64[7]
  sw = swh >> 32
  sh = swh & 0xffffffff
  under = pw_behind(n, 1)
  rad = 0
  if tw >= w
    if th >= h
      url = pw_urlat(st(n, S_BGI))
      if url > 0
        ; colours laid over a photograph
        pw_grads(st(n, S_BGI), url, sw, sh, tw, th)
      end
      if tw - w < 3
        if th - h < 3
          rad = wd_rad(n, w, h)
          under = pw_behind(n, 0)
        end
      end
    end
  end
  wg_set(G_CSRC, src)
  wg_set(G_CEND, end_)
  wi_set(r, 1, 3)
  pw_give(r, swh, tw, th, rad, under)
endfn

; the address of the style sheet that names the file behind row r, written behind it in WXS (br_sheet_done): into BRB. Its length, 0 when
; the page itself names it
fn pw_base r:i64 -> i64
  row = st(wi_get(r, 0), S_BGI)
  if row == 0
    ret 0
  end
  t = static WBX
  from = t.u64[(row - 1) * 4 + 3]
  if from < 0
    ret 0
  end
  x = static WXR
  k = wg(G_XSN)
  e = 0
  for i 0 k
    if x.u64[i * 2] == from
      e = x.u64[i * 2 + 1]
    end
  end
  s = static WXS
  if e < 8
    ret 0
  end
  if s[e - 1] != 47
    ret 0
  end
  a = e - 2
  while a > from + 1
    if s[a - 1] == 42
      if s[a - 2] == 47
        break
      end
    end
    a -= 1
    if e - a > 1000
      ret 0
    end
  end
  b = static BRB
  n = 0
  for i a e
    if i < e - 2
      b[n] = s[i]
      n += 1
    end
  end
  ret n
endfn

; the address of the file behind row r, m bytes into buffer o (m its room at most)
fn pw_url r:i64 o:buf -> i64
  src = wg(G_CSRC)
  end_ = wg(G_CEND)
  n = wi_get(r, 0)
  m = 0
  if pw_urlat(st(n, S_BGI)) >= 0
    a = pw(6) + 1
    z = pw_close(pw(6))
    a = cs_ws(a, z)
    while z > a
      if w_space(cb(z - 1)) == 0
        break
      end
      z -= 1
    end
    q = cb(a)
    if q == 34
      a += 1
      z -= 1
    end
    if q == 39
      a += 1
      z -= 1
    end
    while a < z
      if m < len(o)
        c = cb(a)
        if c != 92
          o[m] = c
          m += 1
        end
      end
      a += 1
    end
  end
  wg_set(G_CSRC, src)
  wg_set(G_CEND, end_)
  ret m
endfn

; up to `most` of the pictures that can be made here are made. How many were
fn pw_work most:i64 -> i64
  pws(5, 0)
  done = 0
  k = wg(G_IMN)
  r = 0
  while r < k
    if done >= most
      break
    end
    if wi_get(r, 1) == 0
      kind = wi_get(r, 8)
      if kind == 1
        wi_set(r, 1, 3)
        pw_svg(r)
        done += 1
      end
      if kind == 2
        wi_set(r, 1, 3)
        src = wg(G_CSRC)
        end_ = wg(G_CEND)
        pw_box(r)
        wg_set(G_CSRC, src)
        wg_set(G_CEND, end_)
        done += 1
      end
    end
    r += 1
  end
  ret done
endfn
