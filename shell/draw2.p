; draw2.p: the drawing the Milestone 2 panels add to flat, disc, glass and text: a filled line chart, a halo and a two-colour
; fill. Each is one function that paints everything itself, so the graphics card hook is one test at its top.
; Compact P-Type (lowered by `p op`).

; a line through the values in v (0..mx) in the box, over a fill that fades to nothing at the bottom.
; whc = w << 40 | h << 24 | colour, nm = how many values << 40 | mx: P-Type calls take 6 argument slots
fn spark x:i64 y:i64 whc:i64 v:buf64 nm:i64
  w = whc >> 40
  h = (whc >> 24) & 65535
  col = whc & 0xffffff
  n = nm >> 40
  mx = imax(nm & 0xffffffffff, 1)
  if n < 2
    ret
  end
  if gq_on() != 0
    gq_spark(x, y, whc, v, nm)
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_SPARK, x, y, x + w, y + h)
    rp_arg(k, 0, x)
    rp_arg(k, 1, y)
    rp_arg(k, 2, whc)
    rp_arg(k, 3, nm)
    rp_values(k, 4, v, n)
    rp_seal(k, 5)
    ret
  end
  spark_cpu(x, y, whc, v, nm)
endfn
fn spark_cpu x:i64 y:i64 whc:i64 v:buf64 nm:i64
  fb = static FB
  W = gget(G_W)
  w = whc >> 40
  h = (whc >> 24) & 65535
  col = whc & 0xffffff
  n = nm >> 40
  mx = imax(nm & 0xffffffffff, 1)
  cx0 = clx(x)
  cx1 = clx(x + w)
  cy0 = cly(y)
  cy1 = cly(y + h)
  ; how fast the line falls or climbs here: a steep piece is measured across the line, or it would come apart into dots
  was = 0 - 1
  for px 0 w
    ; the column before the first one is only worked out: how steep the line is there depends on it
    if x + px + 1 >= cx0
      if x + px < cx1
        ph = h
        if x + px < cx0
          ph = 0
        end
        ; the value here, between its two neighbours, eased so the line has no corners; ty is its height in 1/16 px
        t = px * (n - 1) * 256 / imax(w - 1, 1)
        i = imin(t >> 8, n - 2)
        f = t - i * 256
        f = f * f / 256 * (768 - 2 * f) / 256
        a = imin(v.u64[i], mx)
        b = imin(v.u64[i + 1], mx)
        val = a * (256 - f) + b * f
        ty = (h - 2) * 16 - val * (h - 4) / mx / 16
        if was < 0
          was = ty
        end
        st = iabs(ty - was)
        st = imax(st, 16) + imin(st, 16) * 3 / 8 - 6 * imin(st, 1)
        was = ty
        for py 0 ph
          yy = y + py
          if yy >= cy0
            if yy < cy1
              d = py * 16 + 8 - ty
              al = 0
              if d > 0
                al = 90 * (h - py) / h
              end
              e = d
              if e < 0
                e = 0 - e
              end
              e = clamp((22 - e * 16 / st) * 16, 0, 256)
              al = imax(al, e)
              if al > 0
                o = yy * W + x + px
                fb.u32[o] = mix(fb.u32[o], col, al)
              end
            end
          end
        end
      end
    end
  end
endfn

; light round the outside of a rounded box. rs = radius << 16 | reach, ca = opacity << 24 | colour
fn halo x:i64 y:i64 w:i64 h:i64 rs:i64 ca:i64
  s = rs & 65535
  col = ca & 0xffffff
  a = ca >> 24
  fx_rect(x, y, w, h, rs >> 16)
  if gq_on() != 0
    gq_halo(s, col, a)
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_HALO, x - s, y - s, x + w + s, y + h + s)
    rp_box(k, 0)
    rp_arg(k, 5, s)
    rp_arg(k, 6, col)
    rp_arg(k, 7, a)
    rp_seal(k, 8)
    ret
  end
  halo_cpu(s, col, a)
endfn
fn halo_cpu s:i64 col:i64 a:i64
  fb = static FB
  W = gget(G_W)
  x = fxget(FX_RX)
  y = fxget(FX_RY)
  w = fxget(FX_RW)
  h = fxget(FX_RH)
  y0 = cly(y - s)
  y1 = cly(y + h + s)
  x0 = clx(x - s)
  x1 = clx(x + w + s)
  for py y0 y1
    px = x0
    while px < x1
      d = sdf(px, py)
      if d < 0 - 64
        ; well inside: jump to the far edge
        far = x + w - (px - x) - 1
        if far > px
          px = far
        end
      else
        if d > 0
          q = 256 - d / 16 * 256 / s
          if d < s * 16
            al = a * q / 256 * q / 256
            o = py * W + px
            fb.u32[o] = mix(fb.u32[o], col, clamp(al, 0, 256))
          end
        end
      end
      px += 1
    end
  end
endfn

; a rounded box that runs from one colour at the left to another at the right. ra = radius << 16 | opacity 0..256,
; cc = right colour << 24 | left colour
fn grad x:i64 y:i64 w:i64 h:i64 ra:i64 cc:i64
  c1 = cc & 0xffffff
  c2 = cc >> 24
  a = ra & 65535
  fx_rect(x, y, w, h, ra >> 16)
  if gq_on() != 0
    gq_grad(c1, c2, a)
    ret
  end
  if rp_on() != 0
    k = rp_new(OP_GRAD, x, y, x + w, y + h)
    rp_box(k, 0)
    rp_arg(k, 5, c1)
    rp_arg(k, 6, c2)
    rp_arg(k, 7, a)
    rp_seal(k, 8)
    ret
  end
  grad_cpu(c1, c2, a)
endfn
fn grad_cpu c1:i64 c2:i64 a:i64
  fb = static FB
  W = gget(G_W)
  x = fxget(FX_RX)
  y = fxget(FX_RY)
  w = fxget(FX_RW)
  h = fxget(FX_RH)
  y0 = cly(y)
  y1 = cly(y + h)
  x0 = clx(x)
  x1 = clx(x + w)
  for py y0 y1
    for px x0 x1
      cv = clamp(8 - sdf(px, py), 0, 16) * a / 16
      if cv > 0
        o = py * W + px
        fb.u32[o] = mix(fb.u32[o], mix(c1, c2, (px - x) * 256 / imax(w, 1)), cv)
      end
    end
  end
endfn

; one colour over the whole clip; clip_to sets that from a box, inside the screen
fn tint_cpu fb:buf col:i64 a:i64
  W = gget(G_W)
  c = static CLP
  x0 = c.u64[0]
  n = c.u64[2] - x0
  y0 = c.u64[1]
  y1 = c.u64[3]
  for py y0 y1
    gl_tint(fb, py * W + x0, n, col, a)
  end
endfn
fn clip_to x0:i64 y0:i64 x1:i64 y1:i64
  x0 = clamp(x0, 0, gget(G_W))
  y0 = clamp(y0, 0, gget(G_H))
  clip(x0, y0, clamp(x1, x0, gget(G_W)), clamp(y1, y0, gget(G_H)))
endfn

; ---------------------------------------------------------------- depth (docs/DESIGN.md, section 9)
; a veil: one colour that grows stronger or weaker from the top to the bottom of a rounded box. ca = opacity at the top << 40 |
; opacity at the bottom << 24 | colour. Rows of the same strength go out as one strip, so the graphics card needs few of them
fn veil x:i64 y:i64 w:i64 h:i64 r:i64 ca:i64
  fb = static FB
  col = ca & 0xffffff
  a0 = ca >> 40
  a1 = (ca >> 24) & 0xffff
  gpu = gq_on()
  note = rp_on()
  i = 0
  while i < h
    al = a0 + (a1 - a0) * i / imax(h - 1, 1)
    e = imin(i, h - 1 - i)
    n = 1
    cut = 0
    if e < r
      ; the corner: this row starts where the curve is
      e = r - e
      cut = r - isqrt(r * r - e * e + e)
    else
      while i + n < h - r
        if a0 + (a1 - a0) * (i + n) / imax(h - 1, 1) != al
          break
        end
        n += 1
      end
    end
    if al > 0
      if gpu != 0
        fx_rect(x + cut, y + i, w - 2 * cut, n, 0)
        gq_fill(col, al)
      else
        if note != 0
          k = rp_new(OP_TINT, x + cut, y + i, x + w - cut, y + i + n)
          rp_arg(k, 0, col)
          rp_arg(k, 1, al)
          rp_seal(k, 2)
        else
          clip_to(x + cut, y + i, x + w - cut, y + i + n)
          tint_cpu(fb, col, al)
          clip(0, 0, 0, 0)
        end
      end
    end
    i += n
  end
endfn

; how high something floats: 1 a card on a sheet, 2 a window at rest, 3 the window in use or a panel, 4 a menu, the drawer or a dialogue,
; 5 a window in the hand.
fn raise x:i64 y:i64 w:i64 h:i64 r:i64 lv:i64
  raise_at(x, y, w, h, r, lv * 16)
endfn
static RZT 32
; between a at level n and b at level n + 1
fn rz_mix a:i64 b:i64 f:i64 -> i64
  ret a + (b - a) * f / 16
endfn
; one number of the wide shadow at height z (sixteenths of a level): k 0 how far down, 1 how wide, 2 how dark
fn rz_at k:i64 z:i64 -> i64
  t = static RZT
  if t.u64[0] == 0
    t.u64[0] = 6 | (20 << 16) | (66 << 32)
    t.u64[1] = 12 | (34 << 16) | (96 << 32)
    t.u64[2] = 18 | (48 << 16) | (120 << 32)
    t.u64[3] = 26 | (64 << 16) | (132 << 32)
  end
  z = clamp(z, 32, 80)
  n = (z - 32) / 16
  if n > 2
    n = 2
  end
  sh = k * 16
  ret rz_mix((t.u64[n] >> sh) & 0xffff, (t.u64[n + 1] >> sh) & 0xffff, z - 32 - n * 16)
endfn
; the same for any height in between, z in sixteenths of a level (shell/scene.p moves windows between levels on a spring).
; Two shadows: a wide soft one from the room, which falls further, spreads and darkens with the height, and a tight dark one where
; the edge meets what is under it, which fades as the thing leaves the ground
fn raise_at x:i64 y:i64 w:i64 h:i64 r:i64 z:i64
  fb = static FB
  fx_rect(x, y, w, h, r)
  if z < 32
    glass_shadow(fb, 2, 6, 34)
    ret
  end
  glass_shadow(fb, rz_at(0, z), rz_at(1, z), rz_at(2, z))
  near = 70
  if z > 64
    near = 70 - (z - 64) * 5 / 2
  end
  glass_shadow(fb, 2, 5, near)
endfn

; what turns a sheet of glass of opacity a (0..256) into something to read from: it lets the lava through at the top, where only the
; title is, and grows solid towards the content. In light mode it ends a little warmer than it starts, which gives white cards an edge
fn sheet_depth x:i64 y:i64 w:i64 h:i64 a:i64
  if ss_get(S_CONTRAST) != 0
    ret
  end
  c = ui_glass()
  q = clamp((256 - a) * 3 / 2, 0, 120)
  if q > 8
    veil(x, y, w, h, th_wr(), q / 3 << 40 | q << 24 | c)
  end
  if th_dark() != 0
    veil(x, y, w, h, th_wr(), 16 << 40 | 0xffffff)
  else
    veil(x, y, w, h, th_wr(), 14 << 24 | lc_tint(0xb0707c))
  end
endfn

; the same from left to right over a plain box: strong where words stand, nothing where the picture should be seen
fn veil_side x:i64 y:i64 w:i64 h:i64 ca:i64
  fb = static FB
  col = ca & 0xffffff
  a0 = ca >> 40
  a1 = (ca >> 24) & 0xffff
  gpu = gq_on()
  note = rp_on()
  i = 0
  while i < w
    al = a0 + (a1 - a0) * i / imax(w - 1, 1)
    n = 1
    while i + n < w
      if a0 + (a1 - a0) * (i + n) / imax(w - 1, 1) != al
        break
      end
      n += 1
    end
    if al > 0
      if gpu != 0
        fx_rect(x + i, y, n, h, 0)
        gq_fill(col, al)
      else
        if note != 0
          k = rp_new(OP_TINT, x + i, y, x + i + n, y + h)
          rp_arg(k, 0, col)
          rp_arg(k, 1, al)
          rp_seal(k, 2)
        else
          clip_to(x + i, y, x + i + n, y + h)
          tint_cpu(fb, col, al)
          clip(0, 0, 0, 0)
        end
      end
    end
    i += n
  end
endfn

; the NeOS mark, flat crimson on a pale tile, so it is the same red on every wallpaper. k: 0 for a bar (44 x 34), 1 beside a
; heading (54 x 42), 2 large (144 x 110). The mark itself is assets/src/neos-mark-flat.svg and is never recoloured
fn brand x:i64 y:i64 k:i64
  if k & 3 == 3
    look_pic(x, y, k >> 2)
    ret
  end
  o = I_MARK22
  w = I_MARK22_W
  h = I_MARK22_H
  px = 7
  py = 6
  r = 10
  if k == 1
    o = I_MARK30
    w = I_MARK30_W
    h = I_MARK30_H
    r = 12
  end
  if k == 2
    o = I_MARK86
    w = I_MARK86_W
    h = I_MARK86_H
    px = 14
    py = 12
    r = 24
  end
  tw = w + 2 * px
  th = h + 2 * py
  ; Soda Fluid shows the mark bare, with no tile behind it (docs/DESIGN.md, section 0)
  if th_soda() == 0
    raise(x, y, tw, th, r, 1)
    rrect(x, y, tw, th, pk(r, 0xfffafa, 256))
    veil(x, y, tw, th, r, 26 << 24 | 0xc98a96)
  end
  img(o, x + px, y + py, w, h, 256)
endfn

; the picture of a theme on the Look page of Settings: 0 Lava clean, 1 Marble gold, 2 Soda Fluid
fn look_pic x:i64 y:i64 i:i64
  p = I_LOOK0
  if i == 1
    p = I_LOOK1
  end
  if i >= 2
    p = I_LOOK2
  end
  img(p, x, y, I_LOOK0_W, I_LOOK0_H, 256)
endfn
