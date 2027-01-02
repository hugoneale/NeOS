; shell/snip.p: screenshots. Print Screen, or Super+Shift+S, stops the picture on the screen and lets a person take a window, an area,
; a shape drawn by hand or all of it. Compact P-Type (lowered by `p op`).
;
; What is taken goes to the Paste History and nowhere else (clip_pic_*, shell/clippic.p); the small card that comes afterwards
; (shell/snipcard.p) has a button that puts a copy in Pictures. Drawing on it is shell/snipmark.p.
;
; The memory is taken at the first use (shell/snipmem_*.p): four screens of 1920 x 1080 in SNA, in pixels 0xRRGGBB, each picture
; packed without gaps:
;   SCG_A  the screen as it was when the key was pressed      SCG_C  the picture that was taken
;   SCG_R  that picture with what was drawn on it             SCG_F  the pictures that are kept on top
;
; The screen is copied at the end of a normal frame, before the night light and without the pointer (scg_freeze in shell_tail). With a
; graphics card there is no frame in memory: the host reads the card's back first (boot/main.p, scg_grab). From then on every event
; comes here (scg_event) and the desktop is not drawn.
const SCG_PX 2073600
const SCG_A 0
const SCG_C 2073600
const SCG_R 4147200
const SCG_F 6220800
; the cells of SCGS
const SCG_MODE 0             ; 0 not in use, 1 choosing, 2 drawing on a picture (shell/snipmark.p)
const SCG_ASK 1              ; what the next frame is stopped for: SNK_
const SCG_TOOL 2             ; 0 a window or an area, 1 by hand, 2 a colour
const SCG_DELAY 3            ; seconds to wait after the choice: 0, 3, 5, 10
const SCG_WAIT 4             ; the tick at which the waiting is over
const SCG_PTR 5              ; 1 the pointer is in the picture
const SCG_HELD 6             ; 1 the button is down, 2 and an area or a shape is being drawn
const SCG_AX 7               ; where the area began, and where it goes to
const SCG_AY 8
const SCG_BX 9
const SCG_BY 10
const SCG_SPACE 11           ; 1 the area moves with the pointer
const SCG_KX 12              ; the area that was taken last: x y w h
const SCG_KY 13
const SCG_KW 14
const SCG_KH 15
const SCG_GRAB 16            ; 1 the host is to read the frame from the card
const SCG_UP 17              ; 1 the card has the stopped screen
const SCG_CW 18              ; the picture that was taken: how wide, how high
const SCG_CH 19
const SCG_NO 20              ; its number in the Paste History, 0 while it is on its way there
const SCG_JOB 21             ; 0 nothing to pack, 1 not begun, 2 under way
const SCG_JY 22              ; the next row
const SCG_TH 23              ; the small picture on the card: a slot of the sheet (apps/pic.p)
const SCG_CARD 24            ; when the card came (ms), 0 there is none
const SCG_TILL 25            ; the tick at which it goes
const SCG_SAID 26            ; what it says: 0 copied, 1 saved in Pictures, 2 could not be saved, 3 no room in the history, 4 no room on top
const SCG_PILL 27            ; the line at the top: 0 none, 1 a colour was copied, 2 no memory
const SCG_PTILL 28
const SCG_COL 29             ; the colour that was picked
const SCG_PN 30              ; points of the shape
const SCG_MX 31              ; where the pointer was when the screen was stopped, and which one it was
const SCG_MY 32
const SCG_MPIC 33
const SCG_MHOT 34
const SCG_BARW 35
const SCG_LIFT 36           ; the window that was lifted for a frame, and where it lay before
const SCG_LIFTZ 37
const SCG_AMARK 38          ; what privacy mode left to be seen when the screen was stopped (pm_mark), and the same for the picture that
const SCG_CMARK 39          ; was taken
static SCGS 1024
; the shape drawn by hand, x << 16 | y
const SCG_PMAX 8192
static SCGP 32768
; what is under the pointer's picture, 40 x 40
static SCGU 6400
static SCGB 256
; what a frame is stopped for
const SNK_CHOOSE 1
const SNK_ALL 2
const SNK_WIN 3
const SNK_MARK 4
const SNK_LATE 5
const SNK_LIFT 6            ; a window that was partly covered: it lies on top for this one frame
; controls: the bar
const UX_SNB 3600
fn scgs k:i64 -> i64
  s = static SCGS
  ret s.u64[k]
endfn
fn scgs_set k:i64 v:i64
  s = static SCGS
  s.u64[k] = v
endfn

; ---------------------------------------------------------------- asking for a frame
fn scg_ask k:i64
  if gget(G_STAGE) != ST_DESK
    ret
  end
  if sna_room() == 0
    scg_pill(2)
    ret
  end
  scg_flush()
  scd_close()
  scgs_set(SCG_ASK, k)
  tip_away()
endfn
fn scg_pill k:i64
  scgs_set(SCG_PILL, k)
  scgs_set(SCG_PTILL, gget(G_TICK) + 75)
endfn
; the end of a frame of the desktop: FB holds it, or the card does
fn scg_freeze
  if scgs(SCG_ASK) == 0
    ret
  end
  if gget(G_STAGE) != ST_DESK
    scgs_set(SCG_ASK, 0)
    ret
  end
  scgs_set(SCG_AMARK, pm_mark())
  if gq_on() != 0
    scgs_set(SCG_GRAB, 1)
    ret
  end
  scg_frozen()
endfn
; for the host: 1 when the frame that was just shown is to be read from the card into FB, and scg_frozen called then
fn scg_grab -> i64
  ret scgs(SCG_GRAB)
endfn
fn scg_frozen
  fb = static FB
  a = static SNA
  n = gget(G_W) * gget(G_H) / 2
  for i 0 n
    a.u64[i] = fb.u64[i]
  end
  k = scgs(SCG_ASK)
  scgs_set(SCG_ASK, 0)
  scgs_set(SCG_GRAB, 0)
  scgs_set(SCG_UP, 0)
  scgs_set(SCG_MX, gget(G_MX))
  scgs_set(SCG_MY, gget(G_MY))
  scgs_set(SCG_MPIC, cur_pic())
  scgs_set(SCG_MHOT, cur_hot())
  scg_under(0)
  if scgs(SCG_PTR) != 0
    scg_pointer()
  end
  if k == SNK_MARK
    mku_open()
    ret
  end
  if k == SNK_ALL
    scgs_set(SCG_PN, 0)
    scg_cut(0, 0, gget(G_W), gget(G_H))
    ret
  end
  if k == SNK_LATE
    scg_cut(scgs(SCG_KX), scgs(SCG_KY), scgs(SCG_KW), scgs(SCG_KH))
    ret
  end
  if k == SNK_LIFT
    id = scgs(SCG_LIFT)
    wset(id, W_Z, scgs(SCG_LIFTZ))
    scgs_set(SCG_LIFT, 0)
    scg_take(wget(id, W_X), wget(id, W_Y), wget(id, W_W), wget(id, W_H))
    ret
  end
  if k == SNK_WIN
    scg_cut_win(gget(G_FOCUS))
    ret
  end
  scgs_set(SCG_MODE, 1)
  scgs_set(SCG_TOOL, 0)
  scgs_set(SCG_HELD, 0)
  scgs_set(SCG_SPACE, 0)
  scgs_set(SCG_PN, 0)
  scg_hands_off()
endfn
; no button is held and nothing has the ring of the keyboard
fn scg_hands_off
  gset(G_PRESS, 0)
  gset(G_BTN, 0)
  gset(G_KF, 0)
endfn
; back to the desktop
fn scg_leave
  scgs_set(SCG_MODE, 0)
  scgs_set(SCG_HELD, 0)
  scg_hands_off()
  if gq_get(23) != 0
    ; the card's wallpaper held the stopped screen: the theme paints its own again
    t = static THS
    t.u64[0] = 0
  end
endfn

; ---------------------------------------------------------------- the pointer in the picture
; what lies under it: 0 kept, 1 put back
fn scg_under back:i64
  a = static SNA
  u = static SCGU
  W = gget(G_W)
  H = gget(G_H)
  hot = scgs(SCG_MHOT)
  x = scgs(SCG_MX) - (hot >> 16)
  y = scgs(SCG_MY) - (hot & 65535)
  for j 0 I_CUR_W
    for i 0 I_CUR_W
      if x + i u< W
        if y + j u< H
          p = (y + j) * W + x + i
          if back == 0
            u.u32[j * I_CUR_W + i] = a.u32[p]
          else
            a.u32[p] = u.u32[j * I_CUR_W + i]
          end
        end
      end
    end
  end
endfn
fn scg_pointer
  a = static SNA
  as = static ASSETS
  W = gget(G_W)
  H = gget(G_H)
  hot = scgs(SCG_MHOT)
  x = scgs(SCG_MX) - (hot >> 16)
  y = scgs(SCG_MY) - (hot & 65535)
  o = scgs(SCG_MPIC) / 4
  for j 0 I_CUR_W
    for i 0 I_CUR_W
      if x + i u< W
        if y + j u< H
          p = (y + j) * W + x + i
          v = as.u32[o + j * I_CUR_W + i]
          if v >> 24 != 0
            a.u32[p] = blend_pm(a.u32[p], v, 256)
          end
        end
      end
    end
  end
endfn
fn scg_pointer_flip
  on = 1 - scgs(SCG_PTR)
  scgs_set(SCG_PTR, on)
  scgs_set(SCG_UP, 0)
  if on != 0
    scg_pointer()
  else
    scg_under(1)
  end
endfn

; ---------------------------------------------------------------- taking a part of the stopped screen
; the area between two corners, whichever way it was drawn
fn scg_box k:i64 -> i64
  ax = scgs(SCG_AX)
  ay = scgs(SCG_AY)
  bx = scgs(SCG_BX)
  by = scgs(SCG_BY)
  if k == 0
    ret imin(ax, bx)
  end
  if k == 1
    ret imin(ay, by)
  end
  if k == 2
    ret imax(ax, bx) - imin(ax, bx) + 1
  end
  ret imax(ay, by) - imin(ay, by) + 1
endfn
; this area is the choice: taken now, or after the seconds that were asked for
fn scg_take x:i64 y:i64 w:i64 h:i64
  x1 = imin(x + w, gget(G_W))
  y1 = imin(y + h, gget(G_H))
  x = imax(x, 0)
  y = imax(y, 0)
  if x1 <= x
    ret
  end
  if y1 <= y
    ret
  end
  scgs_set(SCG_KX, x)
  scgs_set(SCG_KY, y)
  scgs_set(SCG_KW, x1 - x)
  scgs_set(SCG_KH, y1 - y)
  d = scgs(SCG_DELAY)
  if d == 0
    scg_cut(x, y, x1 - x, y1 - y)
  else
    scgs_set(SCG_WAIT, tick_real() + d * 30)
    scgs_set(SCG_DELAY, 0)
  end
  scg_leave()
endfn
fn scg_take_win id:i64
  if id == 0
    scg_take(0, 0, gget(G_W), gget(G_H))
    ret
  end
  if scgs(SCG_DELAY) == 0
    z = scg_cover(id)
    if z > 0
      ; something lies over it: it is drawn on top once, and taken from that frame
      scgs_set(SCG_LIFT, id)
      scgs_set(SCG_LIFTZ, wget(id, W_Z))
      wset(id, W_Z, z + 1)
      scg_leave()
      scg_ask(SNK_LIFT)
      ret
    end
  end
  scg_take(wget(id, W_X), wget(id, W_Y), wget(id, W_W), wget(id, W_H))
endfn
; how high the highest window lies, when one lies over window id, or 0
fn scg_cover id:i64 -> i64
  z = wget(id, W_Z)
  x = wget(id, W_X)
  y = wget(id, W_Y)
  w = wget(id, W_W)
  h = wget(id, W_H)
  top = 0
  hit = 0
  for i 1 WMAXW
    if wget(i, W_USED) != 0
      if wget(i, W_MIN) == 0
        top = imax(top, wget(i, W_Z))
        if wget(i, W_Z) > z
          if wget(i, W_X) < x + w
            if x < wget(i, W_X) + wget(i, W_W)
              if wget(i, W_Y) < y + h
                if y < wget(i, W_Y) + wget(i, W_H)
                  hit = 1
                end
              end
            end
          end
        end
      end
    end
  end
  ret top * hit
endfn
; the window in front, at once; the whole screen when there is none
fn scg_cut_win id:i64
  if id != 0
    if wget(id, W_MIN) != 0
      id = 0
    end
  end
  if mds_cur() + gf_win() != 0
    id = 0
  end
  d = scgs(SCG_DELAY)
  scgs_set(SCG_DELAY, 0)
  scgs_set(SCG_PN, 0)
  scg_take_win(id)
  scgs_set(SCG_DELAY, d)
endfn
; SCG_A becomes SCG_C there, and the card comes
fn scg_cut x:i64 y:i64 w:i64 h:i64
  a = static SNA
  W = gget(G_W)
  for j 0 h
    s = (y + j) * W + x
    d = SCG_C + j * w
    for i 0 w
      a.u32[d + i] = a.u32[s + i]
    end
  end
  scgs_set(SCG_CW, w)
  scgs_set(SCG_CH, h)
  scgs_set(SCG_CMARK, scgs(SCG_AMARK))
  if scgs(SCG_PN) > 2
    scg_shape(x, y)
  end
  scgs_set(SCG_PN, 0)
  scg_kept()
endfn
; what lies outside the shape drawn by hand turns white. Row by row: where the line crosses it, inside and outside change
static SCGX 2048
fn scg_shape x0:i64 y0:i64
  a = static SNA
  p = static SCGP
  c = static SCGX
  n = scgs(SCG_PN)
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  for j 0 h
    y = y0 + j
    m = 0
    q = p.u32[n - 1]
    for i 0 n
      v = p.u32[i]
      qy = q & 65535
      vy = v & 65535
      up = 0
      if qy <= y
        up = 1
      end
      if vy <= y
        up = up ^ 1
      end
      if up != 0
        if m < 256
          qx = q >> 16
          x = qx + ((v >> 16) - qx) * (y - qy) / (vy - qy)
          k = m
          while k > 0
            if c.u64[k - 1] <= x
              break
            end
            c.u64[k] = c.u64[k - 1]
            k -= 1
          end
          c.u64[k] = x
          m += 1
        end
      end
      q = v
    end
    o = SCG_C + j * w
    i = 0
    k = 0
    while i < w
      to = w
      if k < m
        to = clamp(c.u64[k] - x0, i, w)
      end
      if k & 1 == 0
        while i < to
          a.u32[o + i] = 0xffffff
          i += 1
        end
      end
      i = to
      if k >= m
        i = w
      end
      k += 1
    end
  end
endfn
; SCG_C holds a new picture: it goes to the Paste History over the next ticks, and the card shows it now
fn scg_kept
  scgs_set(SCG_JOB, 1)
  scgs_set(SCG_JY, 0)
  scgs_set(SCG_NO, 0)
  scg_card()
endfn
; n more rows of it
fn scg_pack n:i64
  if scgs(SCG_JOB) == 0
    ret
  end
  w = scgs(SCG_CW)
  h = scgs(SCG_CH)
  if scgs(SCG_JOB) == 1
    if clip_pic_new(w, h, 0 - 1) == 0
      scgs_set(SCG_JOB, 0)
      scgs_set(SCG_SAID, 3)
      ret
    end
    scgs_set(SCG_JOB, 2)
  end
  a = static SNA
  y = scgs(SCG_JY)
  while n > 0
    if y >= h
      break
    end
    up = 0 - 1
    if y > 0
      up = SCG_C + (y - 1) * w
    end
    clip_pic_row(a, SCG_C + y * w, up)
    y += 1
    n -= 1
  end
  scgs_set(SCG_JY, y)
  if y >= h
    scgs_set(SCG_JOB, 0)
    k = clip_pic_end()
    scgs_set(SCG_NO, k)
    if k == 0
      scgs_set(SCG_SAID, 3)
    end
  end
endfn
; all that is left of it, now: it is pasted or saved, or another one comes
fn scg_flush
  scg_pack(4096)
endfn

; ---------------------------------------------------------------- pictures made smaller
; a w x h part of SNA that begins at sat becomes dw x dh at dst.u32[dat ..]; every pixel is the mean of those it stands for.
; rows are st pixels apart. ds = rows of dst apart << 32 | dw << 16 | dh, ss the same for src
fn scg_scale dst:buf dat:i64 ds:i64 sat:i64 ss:i64
  src = static SNA
  dt_ = ds >> 32
  dw = (ds >> 16) & 65535
  dh = ds & 65535
  st = ss >> 32
  sw = (ss >> 16) & 65535
  sh = ss & 65535
  for j 0 dh
    y0 = j * sh / dh
    y1 = imax((j + 1) * sh / dh, y0 + 1)
    o = dat + j * dt_
    for i 0 dw
      x0 = i * sw / dw
      x1 = imax((i + 1) * sw / dw, x0 + 1)
      s = 0
      g = 0
      y = y0
      while y < y1
        q = sat + y * st
        for x x0 x1
          v = src.u32[q + x]
          s += v & 0xff00ff
          g += (v >> 8) & 255
        end
        y += 1
      end
      n = (y1 - y0) * (x1 - x0)
      dst.u32[o + i] = ((s >> 16) / n << 16) | (g / n << 8) | ((s & 0xffff) / n)
    end
  end
endfn

; ---------------------------------------------------------------- drawing
; what it is mixed with, half and half, to step back
fn scg_tint -> i64
  if th_dark() != 0
    ret 0x0c0808
  end
  ret 0x260810
endfn
; the stopped screen, darker everywhere but in x y w h; r: the corners of that are round
fn scg_back x:i64 y:i64 w:i64 h:i64 r:i64
  fb = static FB
  a = static SNA
  W = gget(G_W)
  H = gget(G_H)
  x1 = clamp(x + w, 0, W)
  y1 = clamp(y + h, 0, H)
  x = clamp(x, 0, W)
  y = clamp(y, 0, H)
  if w * h == 0
    x1 = x
    y1 = y
  end
  if gq_on() != 0
    scg_back_up(a)
    gq_paint(0, H, 0, 0)
    k = pk(0, scg_tint(), 128)
    scg_fill(0, 0, W, y, k)
    scg_fill(0, y1, W, H - y1, k)
    scg_fill(0, y, x, y1 - y, k)
    scg_fill(x1, y, W - x1, y1 - y, k)
    ret
  end
  n = W * H / 2
  tint = scg_tint() >> 1
  tint = tint | (tint << 32)
  for i 0 n
    fb.u64[i] = ((a.u64[i] >> 1) & 0x007f7f7f007f7f7f) + tint
  end
  j = y
  while j < y1
    e = imin(j - y, y1 - 1 - j)
    in = 0
    if e < r
      e = r - e
      in = r - isqrt(r * r - e * e + e)
    end
    o = j * W
    i = x + in
    while i < x1 - in
      fb.u32[o + i] = a.u32[o + i]
      i += 1
    end
    j += 1
  end
endfn
; a plain box, also of no size
fn scg_fill x:i64 y:i64 w:i64 h:i64 p:i64
  if w > 0
    if h > 0
      rrect(x, y, w, h, p)
    end
  end
endfn
; the stopped screen on its way to the card, in the place of the wallpaper, once
fn scg_back_up a:buf
  if scgs(SCG_UP) != 0
    ret
  end
  scgs_set(SCG_UP, 1)
  t = static THW
  W = gget(G_W)
  H = gget(G_H)
  for j 0 H
    for i 0 W
      t.u32[j * 1920 + i] = a.u32[j * W + i]
    end
  end
  gq_up(GT_PAINT, 0, 0, (W << 16) | H, 7680)
endfn
; a line of col round x y w h, n pixels wide, its inner edge o pixels away from the box
fn scg_line x:i64 y:i64 w:i64 h:i64 no:i64 col:i64
  n = no >> 8
  o = no & 255
  p = pk(0, col, 256)
  x -= o + n
  y -= o + n
  w += (o + n) * 2
  h += (o + n) * 2
  scg_fill(x, y, w, n, p)
  scg_fill(x, y + h - n, w, n, p)
  scg_fill(x, y + n, n, h - 2 * n, p)
  scg_fill(x + w - n, y + n, n, h - 2 * n, p)
endfn
fn scg_lines x:i64 y:i64 w:i64 h:i64
  scg_line(x, y, w, h, 2 << 8, 0xffffff)
  scg_line(x, y, w, h, 3 << 8 | 2, th_acc())
endfn
; a panel that floats over the stopped screen
fn scg_panel x:i64 y:i64 w:i64 h:i64
  raise(x, y, w, h, 16, 4)
  rrect(x, y, w, h, pk(16, mix(th_edge(), th_card(), 128), 256))
  rrect(x + 1, y + 1, w - 2, h - 2, pk(15, th_card(), 256))
  ux_hit(UX_BLOCK, x, y, w, h)
  cur_area(x, y, w, h, CU_ARROW)
endfn
; "866 x 439" into b from n on; how far it goes
fn scg_size b:buf n:i64 w:i64 h:i64 -> i64
  n = uw_utoa(b, n, w)
  b[n] = 32
  b[n + 1] = 140          ; the sign for times (apps/gentexts.py)
  b[n + 2] = 32
  ret uw_utoa(b, n + 3, h)
endfn
; a line of words in a pill, its middle at x and its top at y. [..] is a key
fn scg_hint x:i64 y:i64 k:i64
  b = static SCGB
  a = static ATB
  n = atext(k)
  for i 0 n
    b[i] = a[i]
  end
  w = scg_words(b, n, 0 - 1, 0) + 36
  x -= w / 2
  raise(x, y, w, 38, 19, 3)
  rrect(x, y, w, 38, pk(19, th_card(), 256))
  ux_hit(UX_BLOCK, x, y, w, 38)
  w = scg_words(b, n, x + 18, y + 9)
endfn
; the words of b[0..n) from x y on, x below 0 to measure them; how wide they are
fn scg_words b:buf n:i64 x:i64 y:i64 -> i64
  at = 0
  w = 0
  while at < n
    key = 0
    if b[at] == '['
      key = 1
      at += 1
    end
    e = at
    while e < n
      if either(b[e], '[', ']') != 0
        break
      end
      e += 1
    end
    m = e - at
    s = slice b at m
    if key != 0
      t = dtw(F_TINY, s) + 14
      if x >= 0
        rrect(x + w + 2, y - 2, t, 24, pk(7, mix(th_card(), th_ink(), 26), 256))
        r = dt(F_TINY, x + w + 9, y + 1, s, th_ink())
      end
      w += t + 4
      e += 1
    else
      if x >= 0
        r = dt(F_SMALL, x + w, y, s, th_ink())
      end
      w += dtw(F_SMALL, s)
    end
    at = e
  end
  ret w
endfn

; the words of a button and its picture: icon << 16 | string, or 0 for the line between two groups
fn scg_entry i:i64 -> i64
  if i == 0
    ret 170 << 16 | AT_SN_AREA
  end
  if i == 1
    ret 171 << 16 | AT_SN_HAND
  end
  if i == 2
    ret 27 << 16 | AT_SN_ALL
  end
  if i == 3
    ret 172 << 16 | AT_SN_AGAIN
  end
  if i == 4
    d = scgs(SCG_DELAY)
    k = AT_SN_NOW
    if d == 3
      k = AT_SN_D3
    end
    if d == 5
      k = AT_SN_D5
    end
    if d == 10
      k = AT_SN_D10
    end
    ret 24 << 16 | k
  end
  if i == 5
    ret 173 << 16 | (AT_SN_PTR0 + scgs(SCG_PTR))
  end
  ret 174 << 16 | AT_SN_PICK
endfn
; how wide a button is: a picture and a word, or the picture alone where the screen is small
fn scg_wide ki:i64 small:i64 -> i64
  if small != 0
    ret 44
  end
  ret 10 + 18 + 8 + dkw(F_BTN, ki & 65535) + 12
endfn
; a button of the bar. on: 1 it is the one in use, 2 it cannot be used now
fn scg_button id:i64 x:i64 y:i64 w:i64 ki:i64 on:i64
  col = th_ink()
  if on == 1
    rrect(x, y, w, 36, pk(10, mix(th_card(), th_acc(), 40), 256))
    col = th_acc_text()
  end
  if on == 2
    col = mix(th_card(), th_ink(), 90)
  end
  if w == 44
    ic(ki >> 16, x + 13, y + 9, 18, col)
  else
    ic(ki >> 16, x + 10, y + 9, 18, col)
    r = dk(F_BTN, x + 36, y + 7, ki & 65535, col)
  end
  if on != 2
    ux_hit(id, x, y, w, 36)
  end
endfn
fn scg_part x:i64 y:i64
  rrect(x + 8, y + 7, 1, 22, pk(0, th_edge(), 256))
endfn
fn scg_gap i:i64 -> i64
  ; a line stands behind the 2nd, the 4th and the 7th button
  if (1 << i) & 0x4a != 0
    ret 17
  end
  ret 4
endfn
fn scg_total small:i64 -> i64
  w = 20 + 36
  for i 0 7
    w += scg_wide(scg_entry(i), small) + scg_gap(i)
  end
  ret w
endfn
fn scg_bar
  W = gget(G_W)
  small = 0
  w = scg_total(0)
  if w > W - 40
    small = 1
    w = scg_total(1)
  end
  scgs_set(SCG_BARW, w)
  x = (W - w) / 2
  y = gget(G_H) - 78
  scg_panel(x, y, w, 62)
  x += 10
  y += 13
  for i 0 7
    k = scg_entry(i)
    bw = scg_wide(k, small)
    on = 0
    if i == scgs(SCG_TOOL)
      if i < 2
        on = 1
      end
    end
    if i == 6
      if scgs(SCG_TOOL) == 2
        on = 1
      end
    end
    if i == 3
      if scgs(SCG_KW) == 0
        on = 2
      end
    end
    if i == 4
      if scgs(SCG_DELAY) != 0
        on = 1
      end
    end
    if i == 5
      on = scgs(SCG_PTR)
    end
    scg_button(UX_SNB + i, x, y, bw, k, on)
    x += bw
    if scg_gap(i) == 17
      scg_part(x, y)
    end
    x += scg_gap(i)
  end
  ic(54, x + 9, y + 9, 18, th_ink())
  ux_hit(UX_SNB + 7, x, y, 36, 36)
endfn

; the card beside the pointer: what is right under it, a pixel a square; how large the area is; the colour
const SCG_MGX 21
const SCG_MGY 15
fn scg_glass
  a = static SNA
  b = static SCGB
  W = gget(G_W)
  H = gget(G_H)
  mx = gget(G_MX)
  my = gget(G_MY)
  cw_ = SCG_MGX * 8
  x = mx + 24
  y = my + 24
  if x + cw_ + 24 > W
    x = mx - 24 - cw_ - 24
  end
  if y + 200 > H
    y = my - 24 - 190
  end
  raise(x, y, cw_ + 24, 190, 14, 4)
  rrect(x, y, cw_ + 24, 190, pk(14, th_card(), 256))
  x += 12
  y += 12
  for j 0 SCG_MGY
    for i 0 SCG_MGX
      px = mx + i - SCG_MGX / 2
      py = my + j - SCG_MGY / 2
      c = 0x260810
      if px u< W
        if py u< H
          c = a.u32[py * W + px] & 0xffffff
        end
      end
      rrect(x + i * 8, y + j * 8, 8, 8, pk(0, c, 256))
    end
  end
  c = a.u32[imin(my, H - 1) * W + imin(mx, W - 1)] & 0xffffff
  scg_line(x + SCG_MGX / 2 * 8, y + SCG_MGY / 2 * 8, 8, 8, 1 << 8, 0xffffff)
  scg_line(x + SCG_MGX / 2 * 8, y + SCG_MGY / 2 * 8, 8, 8, 1 << 8 | 1, 0x300f12)
  y += SCG_MGY * 8 + 6
  n = 0
  if scgs(SCG_HELD) == 2
    if scgs(SCG_TOOL) == 0
      n = scg_size(b, 0, scg_box(2), scg_box(3))
      s = slice b 0 n
      r = dt(F_BTN, x, y - 2, s, th_ink())
    end
  end
  if n == 0
    r = dk(F_BTN, x, y - 2, AT_SN_PRESS, th_ink())
  end
  rrect(x, y + 24, 16, 16, pk(5, th_edge(), 256))
  rrect(x + 1, y + 25, 14, 14, pk(4, c, 256))
  scg_hex(b, c)
  s = slice b 0 7
  r = dt(F_SMALL, x + 24, y + 22, s, th_muted())
endfn
; "#C43D4E"
fn scg_hex b:buf c:i64
  b[0] = '#'
  for i 0 6
    d = (c >> (20 - i * 4)) & 15
    if d > 9
      d += 7
    end
    b[i + 1] = 48 + d
  end
endfn
fn scg_cross
  x = gget(G_MX)
  y = gget(G_MY)
  d = pk(0, 0x300f12, 256)
  rrect(x - 17, y - 1, 35, 3, d)
  rrect(x - 1, y - 17, 3, 35, d)
  w = pk(0, 0xffffff, 256)
  rrect(x - 16, y, 33, 1, w)
  rrect(x, y - 16, 1, 33, w)
endfn
; the window the pointer is on, 0 on the desktop
fn scg_over_win -> i64
  if mds_cur() + gf_win() != 0
    ret 0
  end
  ret wm_hit(gget(G_MX), gget(G_MY)) >> 8
endfn

; a frame while the screen stands still: 1, or 0 when the desktop is to be drawn
fn scg_draw -> i64
  m = scgs(SCG_MODE)
  if m == 0
    ret 0
  end
  if gget(G_STAGE) != ST_DESK
    scg_leave()
    ret 0
  end
  was = cw()
  cw_set(0)
  ux_clear()
  cur_clear()
  if m == 2
    mku_draw()
  else
    scg_choose()
  end
  cw_set(was)
  ret 1
endfn
fn scg_choose
  W = gget(G_W)
  H = gget(G_H)
  held = scgs(SCG_HELD)
  tool = scgs(SCG_TOOL)
  cur_area(0, 0, W, H, CU_NONE)
  if held == 2
    if tool == 0
      x = scg_box(0)
      y = scg_box(1)
      w = scg_box(2)
      h = scg_box(3)
      scg_back(x, y, w, h, 0)
      scg_lines(x, y, w, h)
    else
      scg_back(0, 0, 0, 0, 0)
      scg_trace()
    end
    k = AT_SN_H_DRAG + tool
    if scgs(SCG_SPACE) != 0
      k = AT_SN_H_MOVE
    end
    scg_hint(W / 2, H - 60, k)
    scg_cross()
    if tool == 0
      scg_glass()
    end
    ret
  end
  if tool == 2
    ; the colours are to be seen as they are
    scg_back(0, 0, W, H, 0)
    scg_bar()
    scg_hint(W / 2, H - 128, AT_SN_H_PICK)
    scg_tools()
    ret
  end
  id = 0
  if tool == 0
    if scg_on_bar() == 0
      id = scg_over_win()
    end
  end
  if id != 0
    x = wget(id, W_X)
    y = wget(id, W_Y)
    w = wget(id, W_W)
    h = wget(id, W_H)
    x1 = imin(x + w, W)
    y1 = imin(y + h, H)
    x = imax(x, 0)
    y = imax(y, 0)
    w = x1 - x
    h = y1 - y
    scg_back(x, y, w, h, 14)
    scg_ring(x, y, w, h)
    ; what it is and how large
    b = static SCGB
    n = app_name(wget(id, W_APP), b)
    s = slice b 0 n
    nw = dtw(F_SMALL, s)
    z = slice b 64 64
    m = scg_size(z, 0, w, h)
    t = slice z 0 m
    zw = dtw(F_SMALL, t)
    cx = x + 16
    cy = imin(y + h - 46, H - 176)
    rrect(cx, cy, nw + zw + 62, 32, pk(10, 0x300f12, 256))
    app_tile(wget(id, W_APP), cx + 8, cy + 6, 20)
    r = dt(F_SMALL, cx + 36, cy + 6, s, 0xffffff)
    r = dt(F_SMALL, cx + 46 + nw, cy + 6, t, 0xe3cdd2)
  else
    scg_back(0, 0, 0, 0, 0)
  end
  scg_bar()
  scg_hint(W / 2, H - 128, AT_SN_H_AREA + tool)
  scg_tools()
endfn
; the lines round a window, with its round corners
fn scg_ring x:i64 y:i64 w:i64 h:i64
  for k 0 2
    c = 0xffffff
    o = 16
    t = 32
    if k == 1
      c = th_acc()
      o = 56
      t = 48
    end
    ; the middle of the line is o sixteenths outside, t wide, its corners of 14 pixels and that
    r = 14 * 16 + o
    wc = (t << 32) | c
    x0 = x * 16 - o
    y0 = y * 16 - o
    x1 = (x + w) * 16 + o
    y1 = (y + h) * 16 + o
    n = t / 16
    d = o / 16 + n / 2
    p = pk(0, c, 256)
    scg_fill(x + 14, y - d, w - 28, n, p)
    scg_fill(x + 14, y + h + d - n, w - 28, n, p)
    scg_fill(x - d, y + 14, n, h - 28, p)
    scg_fill(x + w + d - n, y + 14, n, h - 28, p)
    for q 0 4
      cx = x0 + r
      if q & 1 != 0
        cx = x1 - r
      end
      cy = y0 + r
      if q & 2 != 0
        cy = y1 - r
      end
      scg_arc(cx, cy, r, q, wc)
    end
  end
endfn
; a quarter of a circle: q & 1 to the right, q & 2 down
fn scg_arc cx:i64 cy:i64 r:i64 q:i64 wc:i64
  sx = 2 * (q & 1) - 1
  sy = (q & 2) - 1
  last = 0
  for i 0 7
    an = i * 256 / 6
    px = cx + sx * (r * fx_sin(an + 256) / 4096)
    py = cy + sy * (r * fx_sin(an) / 4096)
    v = (imax(px, 0) << 16) | imax(py, 0)
    if i > 0
      ic_seg(last, v, wc)
    end
    last = v
  end
endfn
; the line drawn by hand
fn scg_trace
  p = static SCGP
  n = scgs(SCG_PN)
  for k 0 2
    wc = (88 << 32) | 0xffffff
    if k == 1
      wc = (48 << 32) | th_acc()
    end
    i = 1
    while i < n
      a = p.u32[i - 1]
      b = p.u32[i]
      ic_seg((a & 0xffff0000) << 4 | (a & 65535) << 4 | 524296, (b & 0xffff0000) << 4 | (b & 65535) << 4 | 524296, wc)
      i += 1
    end
  end
endfn
; 1 while the pointer is where the bar stands
fn scg_on_bar -> i64
  if gget(G_H) - gget(G_MY) > 78
    ret 0
  end
  d = gget(G_MX) * 2 - gget(G_W)
  if imax(d, 0 - d) > scgs(SCG_BARW)
    ret 0
  end
  ret 1
endfn
; the cross, and the magnifier when a colour is picked: not over the bar, where the arrow is
fn scg_tools
  k = ux_at(gget(G_MX), gget(G_MY))
  if k != 0
    cur_area(0, 0, gget(G_W), gget(G_H), CU_ARROW)
    ret
  end
  scg_cross()
  if scgs(SCG_TOOL) == 2
    scg_glass()
  end
endfn

; ---------------------------------------------------------------- what a person does
fn scg_press_bar i:i64
  W = gget(G_W)
  H = gget(G_H)
  if i < 2
    scgs_set(SCG_TOOL, i)
  end
  if i == 2
    scg_take(0, 0, W, H)
  end
  if i == 3
    if scgs(SCG_KW) != 0
      scg_take(scgs(SCG_KX), scgs(SCG_KY), scgs(SCG_KW), scgs(SCG_KH))
    end
  end
  if i == 4
    d = scgs(SCG_DELAY)
    n = 3
    if d == 3
      n = 5
    end
    if d == 5
      n = 10
    end
    if d == 10
      n = 0
    end
    scgs_set(SCG_DELAY, n)
  end
  if i == 5
    scg_pointer_flip()
  end
  if i == 6
    scgs_set(SCG_TOOL, 2)
  end
  if i == 7
    scg_leave()
  end
endfn
fn scg_pick
  a = static SNA
  b = static SCGB
  W = gget(G_W)
  c = a.u32[gget(G_MY) * W + gget(G_MX)] & 0xffffff
  scg_hex(b, c)
  s = slice b 0 7
  clip_set(s)
  scgs_set(SCG_COL, c)
  scg_pill(1)
  scg_leave()
endfn
fn scg_point x:i64 y:i64
  p = static SCGP
  n = scgs(SCG_PN)
  v = (x << 16) | y
  if n > 0
    q = p.u32[n - 1]
    if scg_far(q, v) < 3
      ret
    end
  end
  if n < SCG_PMAX
    p.u32[n] = v
    scgs_set(SCG_PN, n + 1)
  end
endfn
; how far apart two points are, along the longer way
fn scg_far p:i64 q:i64 -> i64
  dx = (p >> 16) - (q >> 16)
  dy = (p & 65535) - (q & 65535)
  ret imax(imax(dx, 0 - dx), imax(dy, 0 - dy))
endfn
fn scg_down x:i64 y:i64
  gset(G_BTN, 1)
  gset(G_PX, x)
  gset(G_PY, y)
  gset(G_KF, 0)
  k = ux_at(x, y)
  gset(G_PRESS, k)
  if k != 0
    ret
  end
  if scgs(SCG_TOOL) == 2
    scg_pick()
    ret
  end
  scgs_set(SCG_HELD, 1)
  scgs_set(SCG_SPACE, 0)
  scgs_set(SCG_AX, x)
  scgs_set(SCG_AY, y)
  scgs_set(SCG_BX, x)
  scgs_set(SCG_BY, y)
  scgs_set(SCG_PN, 0)
  scg_point(x, y)
endfn
fn scg_moved x:i64 y:i64
  held = scgs(SCG_HELD)
  if held == 0
    ret
  end
  if scgs(SCG_TOOL) == 1
    scg_point(x, y)
  end
  if scgs(SCG_SPACE) != 0
    ; the whole of it goes along, as far as the screen does
    dx = clamp(x - scgs(SCG_BX), 0 - scg_box(0), gget(G_W) - scg_box(0) - scg_box(2))
    dy = clamp(y - scgs(SCG_BY), 0 - scg_box(1), gget(G_H) - scg_box(1) - scg_box(3))
    scgs_set(SCG_AX, scgs(SCG_AX) + dx)
    scgs_set(SCG_AY, scgs(SCG_AY) + dy)
    scgs_set(SCG_BX, scgs(SCG_BX) + dx)
    scgs_set(SCG_BY, scgs(SCG_BY) + dy)
    ret
  end
  scgs_set(SCG_BX, x)
  scgs_set(SCG_BY, y)
  if held == 1
    if imax(scg_box(2), scg_box(3)) > 5
      scgs_set(SCG_HELD, 2)
    end
  end
endfn
fn scg_up x:i64 y:i64
  held = scgs(SCG_HELD)
  gset(G_BTN, 0)
  if held == 0
    k = gget(G_PRESS)
    gset(G_PRESS, 0)
    if k == ux_at(x, y)
      if k - UX_SNB u< 8
        scg_press_bar(k - UX_SNB)
      end
    end
    ret
  end
  scgs_set(SCG_HELD, 0)
  if held == 1
    scgs_set(SCG_PN, 0)
    if scgs(SCG_TOOL) == 0
      scg_take_win(scg_over_win())
    end
    ret
  end
  if scgs(SCG_TOOL) == 1
    scg_take_shape()
    ret
  end
  scgs_set(SCG_PN, 0)
  scg_take(scg_box(0), scg_box(1), scg_box(2), scg_box(3))
endfn
fn scg_take_shape
  p = static SCGP
  n = scgs(SCG_PN)
  x0 = 65535
  y0 = 65535
  x1 = 0
  y1 = 0
  for i 0 n
    v = p.u32[i]
    x0 = imin(x0, v >> 16)
    x1 = imax(x1, v >> 16)
    y0 = imin(y0, v & 65535)
    y1 = imax(y1, v & 65535)
  end
  if n < 3
    scgs_set(SCG_PN, 0)
    ret
  end
  scg_take(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
endfn
fn scg_key c:i64 mods:i64
  held = scgs(SCG_HELD)
  if c == 27
    if held != 0
      scgs_set(SCG_HELD, 0)
      scgs_set(SCG_PN, 0)
      ret
    end
    if scgs(SCG_TOOL) == 2
      scgs_set(SCG_TOOL, 0)
      ret
    end
    scg_leave()
    ret
  end
  if held != 0
    if c == 32
      if scgs(SCG_TOOL) == 0
        scgs_set(SCG_SPACE, 1 - scgs(SCG_SPACE))
      end
    end
    if c - 200 u< 4
      ; to the pixel
      x = gget(G_MX)
      y = gget(G_MY)
      if c < 202
        x = clamp(x + (c - 200) * 2 - 1, 0, gget(G_W) - 1)
      else
        y = clamp(y + (c - 202) * 2 - 1, 0, gget(G_H) - 1)
      end
      gset(G_MX, x)
      gset(G_MY, y)
      scg_moved(x, y)
    end
    ret
  end
  if either(c, 9, 217) != 0
    if mods & 8 != 0
      ux_prev()
    else
      ux_next()
    end
    ret
  end
  if either(c, 10, 13) != 0
    k = gget(G_KF)
    if k - UX_SNB u< 8
      scg_press_bar(k - UX_SNB)
      ret
    end
    scgs_set(SCG_PN, 0)
    scg_take(0, 0, gget(G_W), gget(G_H))
    ret
  end
  if c == 209
    scgs_set(SCG_PN, 0)
    scg_take(0, 0, gget(G_W), gget(G_H))
    ret
  end
  if c == 32
    k = gget(G_KF)
    if k - UX_SNB u< 8
      scg_press_bar(k - UX_SNB)
    end
  end
endfn
; every event of the desktop comes by here first: 1 when it was for the screenshot
fn scg_event kind:i64 a:i64 b:i64 -> i64
  m = scgs(SCG_MODE)
  if kind == 4
    if m == 0
      if gget(G_STAGE) != ST_DESK
        ret 0
      end
      k = 0
      if c_is_shot(a, b) != 0
        k = SNK_CHOOSE
        if a == 209
          if b & 8 != 0
            k = SNK_ALL
          end
          if b & 2 != 0
            k = SNK_WIN
          end
        end
        scg_ask(k)
        ret 1
      end
      if a == 27
        if scgs(SCG_WAIT) != 0
          scgs_set(SCG_WAIT, 0)
          ret 1
        end
      end
      if b & 5 != 0
        if a | 32 == 'v'
          ; what is pasted now must be there now
          scg_flush()
        end
      end
      ret 0
    end
    tip_keyed()
    if b & 9 == 9
      if a | 32 == 'p'
        ; privacy mode: the stopped screen was not covered, so it goes, and the key is for the desktop
        if m == 1
          scg_leave()
        else
          mku_close()
        end
        ret 0
      end
    end
    if m == 1
      scg_key(a, b)
    else
      mku_key(a, b)
    end
    ret 1
  end
  if m == 0
    ret scd_event(kind, a, b)
  end
  if kind == 7
    ret 1
  end
  a = clamp(a, 0, gget(G_W) - 1)
  b = clamp(b, 0, gget(G_H) - 1)
  gset(G_MX, a)
  gset(G_MY, b)
  if kind == 1
    tip_moved(a, b)
  else
    tip_away()
  end
  if m == 2
    mku_event(kind, a, b)
    ret 1
  end
  if kind == 1
    scg_moved(a, b)
  end
  if kind == 2
    scg_down(a, b)
  end
  if kind == 3
    scg_up(a, b)
  end
  if kind == 5
    ; the right button goes a step back, as Esc does
    scg_key(27, 0)
  end
  ret 1
endfn
; Print Screen with or without others, or Super+Shift+S
fn c_is_shot c:i64 mods:i64 -> i64
  if c == 209
    ret 1
  end
  if mods == 9
    ret either(c, 's', 'S')
  end
  ret 0
endfn
fn scg_tick
  scg_pack(64)
  ; a desktop that nobody touches rests (shell/scene.p): these want their picture all the same
  if scgs(SCG_ASK) + scgs(SCG_WAIT) != 0
    rs_news()
  end
  if scgs(SCG_CARD) != 0
    if mo_real() - scgs(SCG_CARD) < 400
      rs_news()
    end
  end
  t = scgs(SCG_WAIT)
  if t != 0
    if tick_real() >= t
      scgs_set(SCG_WAIT, 0)
      scg_ask(SNK_LATE)
    end
  end
  if scgs(SCG_PILL) != 0
    if gget(G_TICK) > scgs(SCG_PTILL)
      scgs_set(SCG_PILL, 0)
      rs_news()
    end
  end
  scd_tick()
endfn
