; 1 the slot of its picture, 2 the number of the last picture of the screen, 3 the state it last saw
static EYE_B 8192
fn eye_init win:i64
  as_set(win, 1, pix_new(win, 320, 180))
endfn
fn eye_draw win:i64 x:i64 y:i64 w:i64 h:i64
  dk(F_SMALL, x + 20, y + 60, AT_EYE_ASK, th_muted())
  dnum(F_SMALL, x + 20, y + 84, as_get(win, 3), th_ink())
  dnum(F_SMALL, x + 60, y + 84, as_get(win, 2), th_ink())
  if as_get(win, 2) != 0
    pix_draw(as_get(win, 1), x + 40, y + 110, (320 << 16) | 180, 0, 100)
  end
endfn
fn eye_click win:i64 hit:i64 x:i64 y:i64
endfn
fn eye_key win:i64 c:i64 mods:i64
  k = c | 32
  if k == 114
    r = see_ask(win, 1)
  end
  if k == 115
    r = see_ask(win, 0)
  end
  if k == 113
    see_stop()
  end
endfn
fn eye_tick win:i64
  s = see_state()
  st = s & 255
  if st != as_get(win, 3)
    as_set(win, 3, st)
  end
  if st != 2
    ret
  end
  n = s >> 40
  if n != as_get(win, 2)
    pw = (s >> 8) & 65535
    ph = (s >> 24) & 65535
    sl = as_get(win, 1)
    at = pix_at(sl)
    im = static VIMG
    b = static EYE_B
    rb = pw * 4
    row = slice b 0 rb
    ok = 1
    for y 0 180
      at2 = (y * ph / 180) * rb
      ok = ok * see_rows(row, at2)
      for x 0 320
        im.u32[at + y * PIX_W + x] = b.u32[x * pw / 320]
      end
    end
    if ok != 0
      as_set(win, 2, n)
      pix_touch(sl, 0, 180)
    end
  end
  see_next()
endfn
