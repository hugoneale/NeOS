; winbtn.p: the title bar's colour in the window that is in use, and the looks of Minimise, Maximise and Close (docs/LOOK.md, "Windows").
; Both are numbers of the look (apps/look.txt): `front` says how much of the accent the title bar takes, `winbtn` which of the eleven looks
; the buttons have. The buttons are drawn with the SDK's own boxes, so that the Theme Maker (pkg/thememaker) can show them too.
; Compact P-Type (lowered by `p op`).
const WB_NEOS 0
const WB_THIN 1
const WB_ROUNDS 2
const WB_DOTS 3
const WB_BEADS 4
const WB_GLOSS 5
const WB_GLASS 6
const WB_FLAT 7
const WB_BEVEL 8
const WB_WORDS 9
const WB_ARROWS 10
const WB_N 11
const WB_CLOSE 0     ; which button
const WB_MAX 1
const WB_MIN 2
; 0: the colour of the title bar that is being drawn, + 1, or 0 when it has none of its own; 1: 1 while the window in use is drawn; 2: 1
; on the Tablet, where Maximise gives half of the screen away
static WLK 24

fn wl k:i64 -> i64
  s = static WLK
  ret s.u64[k]
endfn
fn wl_set k:i64 v:i64
  s = static WLK
  s.u64[k] = v
endfn

; ---------------------------------------------------------------- colours
; writing that can be read on bg: c where it can, else the look's ink, white or nearly black
fn wl_read c:i64 bg:i64 -> i64
  if lk_contrast(c, bg) >= 45
    ret c
  end
  if lk_contrast(th_ink(), bg) >= 45
    ret th_ink()
  end
  if lk_contrast(0xffffff, bg) >= 45
    ret 0xffffff
  end
  ret 0x10080a
endfn
fn wl_grey c:i64 -> i64
  g = (((c >> 16) & 255) * 54 + ((c >> 8) & 255) * 183 + (c & 255) * 19) >> 8
  ret g << 16 | g << 8 | g
endfn
; a title bar of colour c in the window in use (on) and in one behind it: the same colour with less in it. f = 0 to 100
fn wl_mix c:i64 on:i64 f:i64 -> i64
  a = f * f * 256 / 10000
  if ss_get(S_DARK) != 0
    ; on a dark window the same share shows half as much
    a = imin(a * 2, 256)
  end
  if on != 0
    ret mix(c, th_acc0(), a)
  end
  c = mix(c, th_acc0(), a / 3)
  ret mix(c, wl_grey(c), imin(f * 4, 150))
endfn
fn wl_front -> i64
  if ss_get(S_CONTRAST) != 0
    ret 0
  end
  ret lk_or(LK_FRONT, 35)
endfn
fn wl_row c:i64 -> i64
  f = wl_front()
  if f == 0
    ret c
  end
  ret wl_mix(c, wl(1), f)
endfn
; the title bar of a window without tabs: the colour it is painted in, or -1 when it stays the window's own glass
fn wl_bar -> i64
  f = wl_front()
  if f == 0
    ret 0 - 1
  end
  if wl(1) == 0
    if f < 60
      ret 0 - 1
    end
  end
  ret wl_row(th_card())
endfn
; what the buttons stand on
fn wl_ground -> i64
  if wl(0) != 0
    ret wl(0) - 1
  end
  ret th_card()
endfn

; ---------------------------------------------------------------- the three signs: r = half their size, t = how thick
; 2 r wide and high, even as the discs and boxes it stands in are: an odd one is half a point beside the middle
fn wb_x cx:i64 cy:i64 r:i64 t:i64 c:i64
  if t == 1
    ; a fine line, with half of the colour on both sides of it
    n = 2 * r
    for i 0 n
      d = i - r
      rrect(cx + d - 1, cy + d, 3, 1, pk(0, c, 110))
      rrect(cx - d - 2, cy + d, 3, 1, pk(0, c, 110))
    end
    for i 0 n
      d = i - r
      rrect(cx + d, cy + d, 1, 1, pk(0, c, 256))
      rrect(cx - d - 1, cy + d, 1, 1, pk(0, c, 256))
    end
    ret
  end
  n = 2 * r - 1
  for i 0 n
    d = i - r
    rrect(cx + d, cy + d, 2, t, pk(0, c, 256))
    rrect(cx + d, cy - d - 2, 2, t, pk(0, c, 256))
  end
endfn
fn wb_box cx:i64 cy:i64 r:i64 t:i64 c:i64
  rrect(cx - r, cy - r, 2 * r, t, pk(0, c, 256))
  rrect(cx - r, cy + r - t, 2 * r, t, pk(0, c, 256))
  rrect(cx - r, cy - r + t, t, 2 * r - 2 * t, pk(0, c, 256))
  rrect(cx + r - t, cy - r + t, t, 2 * r - 2 * t, pk(0, c, 256))
  if wl(2) != 0
    ; on the Tablet it gives half of the screen away: a line down the square
    rrect(cx - t / 2, cy - r, t, 2 * r, pk(0, c, 256))
  end
endfn
; an arrow down (up = 0) or up
fn wb_vee cx:i64 cy:i64 up:i64 c:i64
  for i 0 5
    y = cy - 3 + i
    if up != 0
      y = cy + 1 - i
    end
    rrect(cx - 5 + i, y, 2, 2, pk(0, c, 256))
    rrect(cx + 3 - i, y, 2, 2, pk(0, c, 256))
  end
endfn
fn wb_sign k:i64 cx:i64 cy:i64 r:i64 tc:i64
  t = tc >> 24
  c = tc & 0xffffff
  if k == WB_CLOSE
    wb_x(cx, cy, r, t, c)
  end
  if k == WB_MAX
    wb_box(cx, cy, r, t, c)
  end
  if k == WB_MIN
    rrect(cx - r, cy - t / 2, 2 * r, t, pk(0, c, 256))
  end
endfn

; ---------------------------------------------------------------- a button: sk = look << 8 | which << 1 | the window is in use. bg: what it stands on
fn wb_draw sk:i64 cx:i64 cy:i64 bg:i64
  st = sk >> 8
  k = (sk >> 1) & 3
  on = sk & 1
  ink = wl_read(th_ink(), bg)
  two = 2 << 24
  if st == WB_THIN
    wb_sign(k, cx, cy, 5, 1 << 24 | ink)
    ret
  end
  if st == WB_ROUNDS
    c = wb_soft(ink, bg)
    rrect(cx - 13, cy - 13, 26, 26, pk(13, c, 256))
    wb_sign(k, cx, cy, 4, two | wl_read(ink, c))
    ret
  end
  if st == WB_DOTS
    wb_dot(k, cx, cy, wb_light(k, on, bg), 0)
    ret
  end
  if st == WB_BEADS
    wb_dot(k, cx, cy, wb_light(k, on, bg), 1)
    ret
  end
  if st == WB_GLOSS
    wb_gloss(k, cx, cy, on, bg)
    ret
  end
  if st == WB_GLASS
    wb_glass(k, cx, cy, on, bg)
    ret
  end
  if st == WB_FLAT
    if k == WB_CLOSE
      c = 0xc4453f
      if on == 0
        c = mix(bg, ink, 50)
      end
      rrect(cx - 20, cy - 15, 40, 30, pk(2, c, 256))
      ink = wl_read(0xffffff, c)
    end
    wb_sign(k, cx, cy, 5, 1 << 24 | ink)
    ret
  end
  if st == WB_BEVEL
    wb_bevel(k, cx, cy, on)
    ret
  end
  if st == WB_WORDS
    wb_word(k, cx, cy, on, bg)
    ret
  end
  if st == WB_ARROWS
    rrect(cx - 13, cy - 13, 26, 26, pk(7, ink, 200))
    rrect(cx - 12, cy - 12, 24, 24, pk(6, bg, 256))
    if k == WB_CLOSE
      wb_x(cx, cy, 4, 2, ink)
    else
      wb_vee(cx, cy, k & 1, ink)
    end
    ret
  end
  ; NeOS's own: plain signs, and a disc under the cross, red in the window in use and grey behind it
  if k != WB_CLOSE
    wb_sign(k, cx, cy, 6, two | ink)
    ret
  end
  c = 0xb0596a
  if ss_get(S_DARK) != 0
    c = lc_tint(0x5a534f)
  end
  if on == 0
    c = mix(ink, bg, 110 + imin(ss_get(S_DARK), 1) * 75)
  else
    if lk_contrast(c, bg) < 14
      ; a title bar of nearly the disc's own colour
      c = mix(c, 0x000000, 90)
    end
  end
  rrect(cx - 12, cy - 12, 24, 24, pk(12, c, 256))
  wb_x(cx, cy, 5, 2, 0xffffff)
endfn
; red, amber and green; all three the same grey behind
fn wb_light k:i64 on:i64 bg:i64 -> i64
  if on == 0
    ret mix(bg, wl_read(th_ink(), bg), 62)
  end
  if k == WB_CLOSE
    ret 0xe8604f
  end
  if k == WB_MIN
    ret 0xe2a636
  end
  ret 0x4bab50
endfn
fn wb_dot k:i64 cx:i64 cy:i64 c:i64 round:i64
  rrect(cx - 9, cy - 9, 18, 18, pk(9, mix(c, 0x000000, 70), 256))
  rrect(cx - 8, cy - 8, 16, 16, pk(8, c, 256))
  if round != 0
    rrect(cx - 7, cy + 1, 14, 6, pk(3, 0xffffff, 60))
    rrect(cx - 5, cy - 7, 10, 6, pk(3, 0xffffff, 170))
    ret
  end
  wb_sign(k, cx, cy, 3, 2 << 24 | wl_read(mix(c, 0x000000, 200), c))
endfn
; a raised box of one colour, lighter in its upper half
fn wb_gloss k:i64 cx:i64 cy:i64 on:i64 bg:i64
  c = th_acc0()
  if k == WB_CLOSE
    c = 0xcf4522
  end
  if on == 0
    c = mix(c, bg, 120)
  end
  rrect(cx - 13, cy - 13, 26, 26, pk(5, mix(c, 0xffffff, 190), 256))
  rrect(cx - 12, cy - 12, 24, 24, pk(4, c, 256))
  rrect(cx - 11, cy - 11, 22, 9, pk(3, 0xffffff, 46))
  rrect(cx - 11, cy + 7, 22, 4, pk(2, 0x000000, 24))
  wb_sign(k, cx, cy, 5, 2 << 24 | wl_read(0xffffff, c))
endfn
; panes that hang from the top of the window, Close the widest
fn wb_glass k:i64 cx:i64 cy:i64 on:i64 bg:i64
  w = 34
  c = mix(bg, 0xffffff, 120)
  if k == WB_CLOSE
    w = 42
    if on != 0
      c = 0xb23527
    end
  end
  x = cx - w / 2
  y = cy - 17
  e = mix(c, 0x000000, 80)
  rrect(x, y, w, 24, pk(5, e, 256))
  rrect(x, y, w, 8, pk(0, e, 256))
  rrect(x + 1, y, w - 2, 23, pk(4, c, 256))
  rrect(x + 1, y, w - 2, 8, pk(0, c, 256))
  rrect(x + 1, y, w - 2, 10, pk(0, 0xffffff, 54))
  wb_sign(k, cx, cy - 5, 5, 2 << 24 | wl_read(0xffffff, c))
endfn
fn wb_bevel k:i64 cx:i64 cy:i64 on:i64
  x = cx - 13
  y = cy - 12
  rrect(x, y, 26, 24, pk(0, 0x3a3834, 256))
  rrect(x, y, 25, 23, pk(0, 0xffffff, 256))
  rrect(x + 1, y + 1, 24, 22, pk(0, 0x86837b, 256))
  rrect(x + 1, y + 1, 23, 21, pk(0, 0xd4d0c8, 256))
  c = 0x101010
  if on == 0
    c = 0x5c5952
  end
  if k == WB_MIN
    rrect(cx - 6, cy + 4, 8, 2, pk(0, c, 256))
    ret
  end
  wb_sign(k, cx, cy, 5, 2 << 24 | c)
endfn
fn wb_word k:i64 cx:i64 cy:i64 on:i64 bg:i64
  s = AT_WB_CLOSE + k
  w = dkw(F_TINY, s) + 12
  c = wb_soft(wl_read(th_ink(), bg), bg)
  if k == WB_CLOSE
    if on != 0
      c = th_btn()
      if lk_contrast(c, bg) < 14
        c = mix(c, 0x000000, 90)
      end
    end
  end
  rrect(cx - w / 2, cy - 12, w, 24, pk(6, c, 256))
  dkc(F_TINY, cx - w / 2, w, cy - 8, s, wl_read(th_ink(), c))
endfn
; a quiet patch on bg that the sign can still be read on
fn wb_soft ink:i64 bg:i64 -> i64
  c = mix(bg, ink, 34)
  if lk_contrast(ink, c) < 45
    c = mix(bg, 0x000000, 54)
    if lk_lum(ink) < lk_lum(bg)
      c = mix(bg, 0xffffff, 54)
    end
  end
  ret c
endfn
; how wide the place of a button is in the title bar: the small ones stand closer together
fn wb_room -> i64
  st = wb_look()
  if st == WB_DOTS
    ret 30
  end
  if st == WB_BEADS
    ret 30
  end
  if st == WB_GLOSS
    ret 34
  end
  if st == WB_BEVEL
    ret 30
  end
  if st == WB_ROUNDS
    ret 36
  end
  if st == WB_WORDS
    ret 52
  end
  if st == WB_ARROWS
    ret 36
  end
  ret 46
endfn
fn wb_look -> i64
  if ss_get(S_CONTRAST) != 0
    ret WB_NEOS
  end
  ret clamp(lk_or(LK_WINBTN, 0), 0, WB_N - 1)
endfn

fn wb_half
  v = 0
  if tab_on() != 0
    if tb(1) == 0
      v = 1
    end
  end
  wl_set(2, v)
endfn

; ---------------------------------------------------------------- what the desktop calls: cx, cy the middle of the button
fn draw_winbtns fb:buf x:i64 y:i64 w:i64 on:i64
  cx = x + w - 23
  draw_close(cx, y + 22, on)
  wb_half()
  wb_draw(wb_look() << 8 | WB_MAX << 1 | on, cx - 46, y + 22, wl_ground())
  if tab_on() == 0
    wb_draw(wb_look() << 8 | WB_MIN << 1 | on, cx - 92, y + 22, wl_ground())
  end
endfn
fn draw_close cx:i64 cy:i64 on:i64
  wb_draw(wb_look() << 8 | WB_CLOSE << 1 | on, cx, cy, wl_ground())
endfn
fn draw_max cx:i64 cy:i64
  wb_half()
  wb_draw(wb_look() << 8 | WB_MAX << 1 | wl(1), cx, cy, wl_ground())
endfn
; on the Tablet there is no button to put a window away
fn draw_min cx:i64 cy:i64
  if tab_on() == 0
    wb_draw(wb_look() << 8 | WB_MIN << 1 | wl(1), cx, cy, wl_ground())
  end
endfn
