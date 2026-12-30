; apps/picw.p: a whole picture as the bytes of a PNG file in memory, made with apps/pngz.p. Paint saves with it: the file is then put
; in place whole, so that a full drive keeps the painting that was there.
;   n = pnw_png(base, w, h)    the picture at pixel base of VIMG (rows of PIX_W, apps/pic.p) becomes n bytes of PNG in PNWO
; room for a picture of 640 x 480 whatever is in it; who writes larger ones gives it more (`room` in an app.txt)
static PNWO 2097152

; the picture of w x h at pixel base of VIMG as a PNG file in PNWO: its bytes, or 0 when it is too large for the room
fn pnw_png base:i64 w:i64 h:i64 -> i64
  if pnz_begin(w, h) == 0
    ret 0
  end
  im = static VIMG
  o = static PNWO
  z = static PNZO
  p = 0
  y = 0
  loop
    if y < h
      up = 0 - 1
      if y > 0
        up = base + (y - 1) * PIX_W
      end
      pnz_row(im, base + y * PIX_W, up)
    else
      pnz_end()
    end
    n = pnz_take()
    if n < 0
      ret 0
    end
    if p + n > len(o)
      ret 0
    end
    for i 0 n
      o[p + i] = z[i]
    end
    p += n
    if y >= h
      break
    end
    y += 1
  end
  ret p
endfn
