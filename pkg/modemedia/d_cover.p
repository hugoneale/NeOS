; pkg/modemedia, d_cover.p: the pictures: what lies in or beside a file, made to the size it is shown at and kept as long as it is on the
; screen; and for what has none, a drawing made from its name, the same every time.
; MDM_CO: for each of 40 pictures the file it is of + 1, its size (w << 16 | h), its slot, and the drawing it was last used in. 0: free.
; A slot of 0: it waits for its turn. MDM_NOPIC: this file has no picture that can be shown.
const MDM_CN 40
const MDM_NOPIC 1048576
const MDM_HALF 2097152  ; beside the slot: it holds the picture at half the size
static MDM_CO 1280
static MDM_CT 8

fn mdm_c i:i64 f:i64 -> i64
  s = static MDM_CO
  ret s.u64[i * 4 + f]
endfn
fn mdm_cput i:i64 f:i64 v:i64
  s = static MDM_CO
  s.u64[i * 4 + f] = v
endfn

; a new drawing begins
fn mdm_cover_turn -> i64
  t = static MDM_CT
  t.u64[0] = t.u64[0] + 1
  ret t.u64[0]
endfn
fn mdm_cover_now -> i64
  t = static MDM_CT
  ret t.u64[0]
endfn

fn mdm_covers_gone
  for i 0 MDM_CN
    mdm_cover_drop(i)
  end
endfn

; does thing k have a picture at all
fn mdm_has k:i64 -> i64
  if ml_picture(k) != 0
    ret 1
  end
  if ml_i(k, MI_ARTN) > 0
    ret 1
  end
  ret 0
endfn

; the slot with the picture of thing k at this size, 0 when there is none, -1 when there is none yet: then mdm_cover_work makes it
fn mdm_cover win:i64 k:i64 wh:i64 -> i64
  ino = ml_i(k, MI_INO) + 1
  free = 0 - 1
  old = 0 - 1
  for i 0 MDM_CN
    if mdm_c(i, 0) == ino
      if mdm_c(i, 1) == wh
        mdm_cput(i, 3, mdm_cover_now())
        v = mdm_c(i, 2)
        if v == MDM_NOPIC
          ret 0
        end
        if v == 0
          ret 0 - 1
        end
        ret v
      end
    end
    if mdm_c(i, 0) == 0
      if free < 0
        free = i
      end
    else
      if old < 0
        old = i
      end
      if mdm_c(i, 3) < mdm_c(old, 3)
        old = i
      end
    end
  end
  if mdm_has(k) == 0
    ret 0
  end
  if as_get(win, MDM_WANT) != 0
    ret 0 - 1
  end
  if free < 0
    if mdm_c(old, 3) + 2 > mdm_cover_now()
      ret 0 - 1
    end
    mdm_cover_drop(old)
    free = old
  end
  mdm_cput(free, 0, ino)
  mdm_cput(free, 1, wh)
  mdm_cput(free, 2, 0)
  mdm_cput(free, 3, mdm_cover_now())
  as_set(win, MDM_WANT, free + 1)
  ret 0 - 1
endfn

; another page: what had no picture, or no room for one, is asked again
fn mdm_covers_again
  for i 0 MDM_CN
    if mdm_c(i, 2) == MDM_NOPIC
      mdm_cover_drop(i)
    end
  end
endfn

fn mdm_cover_drop i:i64
  v = mdm_c(i, 2)
  if v != 0
    if v != MDM_NOPIC
      pix_free(v & 1048575)
    end
  end
  for f 0 4
    mdm_cput(i, f, 0)
  end
endfn

; one picture a turn is worked out
fn mdm_cover_work win:i64
  i = as_get(win, MDM_WANT) - 1
  if i < 0
    ret
  end
  as_set(win, MDM_WANT, 0)
  k = mdm_k(mdm_c(i, 0) - 1)
  if k < 0
    mdm_cover_drop(i)
    ret
  end
  wh = mdm_c(i, 1)
  w = wh >> 16
  h = wh & 65535
  scr = cov_scr(win, as_get(win, MDM_SHOT))
  if scr < 0
    mdm_cput(i, 2, MDM_NOPIC)
    ret
  end
  as_set(win, MDM_SHOT, scr)
  sl = mdm_cover_room(win, w, h)
  half = 0
  if sl == 0
    ; no room for it: at half the size, and drawn larger. All windows share one sheet of pictures
    w = (w + 1) / 2
    h = (h + 1) / 2
    half = MDM_HALF
    sl = mdm_cover_room(win, w, h)
  end
  if sl == 0
    mdm_cput(i, 2, MDM_NOPIC)
    mdm_beat(win)
    ret
  end
  p = ml_picture(k)
  bad = 1
  if p != 0
    bad = cov_open(p, 0, afs_size(p))
  end
  if bad != 0
    if ml_i(k, MI_ARTN) > 0
      bad = cov_open(ml_i(k, MI_INO), ml_i(k, MI_ART), ml_i(k, MI_ARTN))
    end
  end
  if bad == 0
    if cov_fill(scr, sl, w, h) != 0
      mdm_cput(i, 2, sl | half)
      mdm_beat(win)
      ret
    end
  end
  pix_free(sl)
  mdm_cput(i, 2, MDM_NOPIC)
  mdm_beat(win)
endfn

; a slot; pictures that are not on the screen now make room for it
fn mdm_cover_room win:i64 w:i64 h:i64 -> i64
  for turn 0 MDM_CN
    sl = pix_new(win, w, h)
    if sl != 0
      ret sl
    end
    old = 0 - 1
    for i 0 MDM_CN
      if mdm_c(i, 0) != 0
        if mdm_c(i, 3) + 2 <= mdm_cover_now()
          if old < 0
            old = i
          end
          if mdm_c(i, 3) < mdm_c(old, 3)
            old = i
          end
        end
      end
    end
    if old < 0
      ret 0
    end
    mdm_cover_drop(old)
  end
  ret 0
endfn

; ---------------------------------------------------------------- drawings for what has no picture
; eight pairs of colours, left and right, and a light one for the shapes
table MDM_CA 0x14335f 0x5b1f4d 0x0f4a45 0x6a2a1c 0x3a2470 0x123f63 0x6b1630 0x2b4a1d
table MDM_CB 0x2f6fb5 0xc0467f 0x2aa08f 0xe0743a 0x7b5bd6 0x38a3c9 0xd8475c 0x7fae3c
table MDM_CC 0xbfe0ff 0xffd0e4 0xc6fff2 0xffe2b8 0xddd0ff 0xd0f4ff 0xffc9cf 0xeaffc2
; wh = w << 16 | h, seed from the name, r the corners
fn mdm_art seed:i64 x:i64 y:i64 wh:i64 r:i64
  w = wh >> 16
  h = wh & 65535
  c = seed & 7
  ca = MDM_CA(c)
  cb = MDM_CB(c)
  cc = MDM_CC(c)
  grad(x, y, w, h, (r << 16) | 256, (cb << 24) | ca)
  m = imin(w, h)
  how = (seed >> 3) % 5
  cx = x + w / 2
  cy = y + h * 42 / 100
  if how == 0
    ; a sun with rings
    for i 0 4
      q = m * (78 - i * 17) / 100
      rrect(cx - q / 2, cy - q / 2, q, q, pk(q / 2, cc, 46 + i * 44))
    end
  end
  if how == 1
    ; bars, as sound is drawn
    n = 11
    bw = imax(m * 4 / 100, 2)
    for i 0 n
      v = (seed >> (i * 3 + 6)) & 7
      q = m * (16 + v * 8) / 100
      rrect(cx + (i - n / 2) * bw * 2 - bw / 2, cy - q / 2, bw, q, pk(bw / 2, mix(cb, cc, 90 + i * 14), 256))
    end
  end
  if how == 2
    ; tiles
    q = m * 22 / 100
    for i 0 9
      v = (seed >> (i * 2 + 7)) & 3
      a = cx - q * 3 / 2 + (i % 3) * q
      b = cy - q * 3 / 2 + (i / 3) * q
      rr = 0
      if v & 1 == 1
        rr = q / 2
      end
      rrect(a, b, q, q, pk(rr, mix(ca, cc, 50 + v * 62), 256))
    end
  end
  if how == 3
    ; the moon over three long hills
    q = m * 34 / 100
    rrect(cx + m * 8 / 100, cy - m * 32 / 100, q, q, pk(q / 2, cc, 236))
    for i 0 3
      b = m * 11 / 100
      a = w * (8 + i * 9) / 100
      rrect(x + a, cy + b * i + m * 9 / 100, w - a * 2, b * 3 / 4, pk(b * 3 / 8, mix(cb, cc, 40 + i * 50), 220))
    end
  end
  if how == 4
    ; circles that touch
    q = m * 40 / 100
    rrect(cx - q, cy - q / 2, q, q, pk(q / 2, cc, 170))
    rrect(cx, cy - q / 2, q, q, pk(q / 2, cb, 256))
    rrect(cx - q / 2, cy - q, q, q, pk(q / 2, mix(cb, cc, 128), 150))
  end
endfn
; a number from what thing k is called: of a show's or an album's name when it belongs to one
fn mdm_seed k:i64 -> i64
  t = ml_i(k, MI_TITLE)
  if ml_i(k, MI_GROUP) != 0
    t = ml_i(k, MI_GROUP)
  end
  b = static MLT
  h = ml_key(b, t, ml_len(t))
  ret ((h * 2654435761) >> 7) & 0xffffffffff
endfn

; the picture of thing k in a box with round corners: its own, or a drawing
fn mdm_pic win:i64 k:i64 x:i64 y:i64 wh:i64 r:i64
  sl = mdm_cover(win, k, wh)
  if sl > 0
    z = 100
    if sl & MDM_HALF != 0
      z = 200
    end
    pix_draw(sl & 1048575, x, y, wh, 0, z | (r << 10) | 131072)
  end
  if sl == 0
    mdm_art(mdm_seed(k), x, y, wh, r)
  end
  if sl < 0
    ; it comes in a moment: an empty place, so that no other picture flashes by
    rrect(x, y, wh >> 16, wh & 65535, pk(r, mdm_plate(win), 256))
  end
endfn
