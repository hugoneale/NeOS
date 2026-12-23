; draw2.p: the drawing the Milestone 2 panels add to flat, disc, glass and text: a filled line chart, a halo and a two-colour
; fill. Each is one function that paints everything itself, so the graphics card hook is one test at its top.
; Compact P-Type (lowered by `p op`).

; a line through the values in v (0..mx) in the box, over a fill that fades to nothing at the bottom.
; whc = w << 40 | h << 24 | colour, nm = how many values << 40 | mx: P-Type calls take 6 argument slots
fn spark x:i64 y:i64 whc:i64 v:buf64 nm:i64
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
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
  for px 0 w
    if x + px >= 0
      if x + px < W
        ; the value here, between its two neighbours, eased so the line has no corners; ty is its height in 1/16 px
        t = px * (n - 1) * 256 / imax(w - 1, 1)
        i = imin(t >> 8, n - 2)
        f = t - i * 256
        f = f * f / 256 * (768 - 2 * f) / 256
        a = imin(v.u64[i], mx)
        b = imin(v.u64[i + 1], mx)
        val = a * (256 - f) + b * f
        ty = (h - 2) * 16 - val * (h - 4) / mx / 16
        for py 0 h
          yy = y + py
          if yy >= 0
            if yy < H
              d = py * 16 + 8 - ty
              al = 0
              if d > 0
                al = 90 * (h - py) / h
              end
              e = d
              if e < 0
                e = 0 - e
              end
              e = clamp((22 - e) * 16, 0, 256)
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
  fb = static FB
  W = gget(G_W)
  H = gget(G_H)
  s = rs & 65535
  col = ca & 0xffffff
  a = ca >> 24
  fx_rect(x, y, w, h, rs >> 16)
  if gq_on() != 0
    gq_halo(s, col, a)
    ret
  end
  y0 = clamp(y - s, 0, H)
  y1 = clamp(y + h + s, 0, H)
  x0 = clamp(x - s, 0, W)
  x1 = clamp(x + w + s, 0, W)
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
  fb = static FB
  c1 = cc & 0xffffff
  c2 = cc >> 24
  a = ra & 65535
  W = gget(G_W)
  H = gget(G_H)
  fx_rect(x, y, w, h, ra >> 16)
  if gq_on() != 0
    gq_grad(c1, c2, a)
    ret
  end
  y0 = clamp(y, 0, H)
  y1 = clamp(y + h, 0, H)
  x0 = clamp(x, 0, W)
  x1 = clamp(x + w, 0, W)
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
