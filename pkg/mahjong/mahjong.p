; pkg/mahjong: Mahjong solitaire. 144 tiles lie in a heap five layers high. A tile is free when nothing lies on it and
; nothing touches its left side or nothing touches its right side. Take two free tiles that are alike; the game is won when the
; heap is gone. Every deal can be solved: the tiles are laid in the order in which they could be taken away.
; Kinds: 0 to 8 rings 1 to 9, 9 to 17 sticks, 18 to 26 bars, 27 to 30 the winds E S W N, 31 to 33 three blocks (red, green,
; framed), 34 to 37 four flowers and 38 to 41 four seasons; any flower goes with any flower, any season with any season.
; The heap is in MJG_B, 256 bytes a window: for each of the 144 places the kind + 1 of the tile there, 0 when it is gone.
const MJG_ST 0       ; 1 playing, 2 won
const MJG_T0 1
const MJG_SECS 2
const MJG_LEFT 3     ; tiles on the table
const MJG_SEL 4      ; the tile picked, + 1
const MJG_HA 5       ; a suggested pair, + 1 each
const MJG_HB 6
const MJG_MSG 7      ; 1 stuck, 2 that tile is not free
const MJG_UN 10      ; pairs that can be put back
const MJG_MIXED 11   ; how often what was left was shuffled
const MJG_PAIRS 12   ; pairs that could be taken now
const MJG_CUR 13     ; the tile the keys are on, + 1
const MJG_HX 22      ; half a tile, in pixels
const MJG_HY 28
static MJG_B 4096
static MJG_S 640
static MJG_W 160
static MJG_K 160
static MJG_R 160
static MJG_F 160
static MJG_U 8192
static MJG_L 32

; ---------------------------------------------------------------- where the 144 places are
fn mjg_row n:i64 y:i64 x0:i64 cnt:i64 z:i64 -> i64
  s = static MJG_S
  for i 0 cnt
    s.u32[n + i] = (x0 + i * 2) | (y << 8) | (z << 16)
  end
  ret n + cnt
endfn

; the turtle: 87 tiles on the table, then 36, 16, 4 and 1; places are counted in half tiles, sorted by layer, row and column
fn mjg_places
  s = static MJG_S
  if s.u32[143] != 0
    ret
  end
  n = mjg_row(0, 0, 2, 12, 0)
  n = mjg_row(n, 2, 6, 8, 0)
  n = mjg_row(n, 4, 4, 10, 0)
  n = mjg_row(n, 6, 2, 12, 0)
  n = mjg_row(n, 7, 0, 1, 0)
  n = mjg_row(n, 7, 26, 2, 0)
  n = mjg_row(n, 8, 2, 12, 0)
  n = mjg_row(n, 10, 4, 10, 0)
  n = mjg_row(n, 12, 6, 8, 0)
  n = mjg_row(n, 14, 2, 12, 0)
  for r 0 6
    n = mjg_row(n, 2 + r * 2, 8, 6, 1)
  end
  for r 0 4
    n = mjg_row(n, 4 + r * 2, 10, 4, 2)
  end
  n = mjg_row(n, 6, 12, 2, 3)
  n = mjg_row(n, 8, 12, 2, 3)
  n = mjg_row(n, 7, 13, 1, 4)
endfn

fn mjg_px i:i64 -> i64
  s = static MJG_S
  ret s.u32[i] & 255
endfn
fn mjg_py i:i64 -> i64
  s = static MJG_S
  ret (s.u32[i] >> 8) & 255
endfn
fn mjg_pz i:i64 -> i64
  s = static MJG_S
  ret s.u32[i] >> 16
endfn

; is the tile at place i free, among the tiles b holds (a byte a place, 0 = none)
fn mjg_free b:buf i:i64 -> i64
  s = static MJG_S
  x = s.u32[i] & 255
  y = (s.u32[i] >> 8) & 255
  z = s.u32[i] >> 16
  lf = 0
  rt = 0
  for j 0 144
    if b[j] != 0
      v = s.u32[j]
      dy = ((v >> 8) & 255) - y
      if dy * dy < 4
        dx = (v & 255) - x
        dz = (v >> 16) - z
        if dz == 1
          if dx * dx < 4
            ret 0
          end
        end
        if dz == 0
          if dx == 2
            rt = 1
          end
          if dx == 0 - 2
            lf = 1
          end
        end
      end
    end
  end
  if lf + rt == 2
    ret 0
  end
  ret 1
endfn

; does a tile lie exactly on place i
fn mjg_under b:buf i:i64 -> i64
  s = static MJG_S
  v = s.u32[i] + 65536
  for j 0 144
    if b[j] != 0
      if s.u32[j] == v
        ret 1
      end
    end
  end
  ret 0
endfn

fn mjg_alike a:i64 b:i64 -> i64
  if a == b
    ret 1
  end
  if a >= 34
    if b >= 34
      if (a - 34) / 4 == (b - 34) / 4
        ret 1
      end
    end
  end
  ret 0
endfn

; the board of a window
fn mjg_at win:i64 i:i64 -> i64
  b = static MJG_B
  ret b[win * 256 + i]
endfn

; ---------------------------------------------------------------- laying the tiles so that the heap can be cleared
; The tiles b holds are given new kinds: the kinds that are there, in pairs, laid in an order in which they can be taken.
; 1 when that worked; 0 when the last tiles blocked each other (try again)
fn mjg_lay b:buf -> i64
  w = static MJG_W
  k = static MJG_K
  r = static MJG_R
  f = static MJG_F
  ; the kinds that are there, sorted so that tiles that go together stand side by side
  n = 0
  for g 0 42
    for i 0 144
      if b[i] == g + 1
        k[n] = g
        n += 1
      end
    end
  end
  ; the pairs in a new order: swap whole pairs
  np = n / 2
  i = np - 1
  while i > 0
    j = gm_rand(i + 1)
    t = k[i * 2]
    k[i * 2] = k[j * 2]
    k[j * 2] = t
    t = k[i * 2 + 1]
    k[i * 2 + 1] = k[j * 2 + 1]
    k[j * 2 + 1] = t
    i -= 1
  end
  for i 0 144
    w[i] = b[i]
    r[i] = 0
  end
  for p 0 np
    nf = 0
    for i 0 144
      if w[i] != 0
        if mjg_free(w, i) != 0
          f[nf] = i
          nf += 1
        end
      end
    end
    if nf < 2
      ret 0
    end
    a = gm_rand(nf)
    c = gm_rand(nf - 1)
    if c >= a
      c += 1
    end
    r[f[a]] = k[p * 2] + 1
    r[f[c]] = k[p * 2 + 1] + 1
    w[f[a]] = 0
    w[f[c]] = 0
  end
  for i 0 144
    b[i] = r[i]
  end
  ret 1
endfn

; count the pairs that could be taken now; the first one found is remembered in MJG_L for the hint
fn mjg_scan win:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  f = static MJG_F
  l = static MJG_L
  nf = 0
  for i 0 144
    if b[i] != 0
      if mjg_free(b, i) != 0
        f[nf] = i
        nf += 1
      end
    end
  end
  np = 0
  l.u64[0] = 0
  l.u64[1] = 0
  for i 0 nf
    for j 0 i
      if mjg_alike(b[f[i]] - 1, b[f[j]] - 1) != 0
        if np == 0
          l.u64[0] = f[j] + 1
          l.u64[1] = f[i] + 1
        end
        np += 1
      end
    end
  end
  as_set(win, MJG_PAIRS, np)
  if np == 0
    if as_get(win, MJG_LEFT) > 0
      as_set(win, MJG_MSG, 1)
    end
  end
endfn

fn mjg_new win:i64
  mjg_places()
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  for i 0 126
    as_set(win, i, 0)
  end
  gm_tseed()
  tries = 0
  loop
    ; four of each of the 34 plain kinds, one of each flower and season
    for i 0 136
      b[i] = i / 4 + 1
    end
    for i 0 8
      b[136 + i] = 35 + i
    end
    if mjg_lay(b) != 0
      break
    end
    tries += 1
    if tries > 200
      break
    end
  end
  as_set(win, MJG_ST, 1)
  as_set(win, MJG_LEFT, 144)
  mjg_scan(win)
endfn

fn mjg_init win:i64
  mjg_new(win)
endfn

fn mjg_secs win:i64 -> i64
  if as_get(win, MJG_ST) == 2
    ret as_get(win, MJG_SECS)
  end
  t0 = as_get(win, MJG_T0)
  if t0 == 0
    ret 0
  end
  ret (gget(G_TICK) - t0) / 30
endfn

; take the tiles at a and c away
fn mjg_take win:i64 a:i64 c:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  u = static MJG_U
  if as_get(win, MJG_T0) == 0
    as_set(win, MJG_T0, gget(G_TICK) | 1)
    gm_begin(GM_MAHJONG)
  end
  n = as_get(win, MJG_UN)
  o = win * 512 + n * 4
  u[o] = a
  u[o + 1] = c
  u[o + 2] = b[a]
  u[o + 3] = b[c]
  as_set(win, MJG_UN, n + 1)
  b[a] = 0
  b[c] = 0
  as_set(win, MJG_LEFT, as_get(win, MJG_LEFT) - 2)
  as_set(win, MJG_SEL, 0)
  as_set(win, MJG_HA, 0)
  as_set(win, MJG_HB, 0)
  as_set(win, MJG_MSG, 0)
  if as_get(win, MJG_LEFT) == 0
    as_set(win, MJG_SECS, mjg_secs(win))
    as_set(win, MJG_ST, 2)
    gm_win(GM_MAHJONG, imax(as_get(win, MJG_SECS), 1), 0)
  end
  mjg_scan(win)
endfn

fn mjg_undo win:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  u = static MJG_U
  n = as_get(win, MJG_UN)
  if n == 0
    ret
  end
  if as_get(win, MJG_ST) != 1
    ret
  end
  n -= 1
  o = win * 512 + n * 4
  b[u[o]] = u[o + 2]
  b[u[o + 1]] = u[o + 3]
  as_set(win, MJG_UN, n)
  as_set(win, MJG_LEFT, as_get(win, MJG_LEFT) + 2)
  as_set(win, MJG_SEL, 0)
  as_set(win, MJG_HA, 0)
  as_set(win, MJG_HB, 0)
  as_set(win, MJG_MSG, 0)
  mjg_scan(win)
endfn

; shuffle what is left, so that it can be cleared again; what was taken before stays taken
fn mjg_mix win:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  if as_get(win, MJG_ST) != 1
    ret
  end
  if as_get(win, MJG_LEFT) < 4
    ret
  end
  gm_tseed()
  tries = 0
  loop
    if mjg_lay(b) != 0
      break
    end
    tries += 1
    if tries > 200
      break
    end
  end
  as_set(win, MJG_MIXED, as_get(win, MJG_MIXED) + 1)
  as_set(win, MJG_UN, 0)
  as_set(win, MJG_SEL, 0)
  as_set(win, MJG_HA, 0)
  as_set(win, MJG_HB, 0)
  as_set(win, MJG_MSG, 0)
  mjg_scan(win)
endfn

; a press on the tile at place i
fn mjg_press win:i64 i:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  if as_get(win, MJG_ST) != 1
    ret
  end
  if b[i] == 0
    ret
  end
  as_set(win, MJG_HA, 0)
  as_set(win, MJG_HB, 0)
  if as_get(win, MJG_MSG) == 2
    as_set(win, MJG_MSG, 0)
  end
  if mjg_free(b, i) == 0
    as_set(win, MJG_MSG, 2)
    ret
  end
  sel = as_get(win, MJG_SEL) - 1
  if sel == i
    as_set(win, MJG_SEL, 0)
    ret
  end
  if sel >= 0
    if mjg_alike(b[sel] - 1, b[i] - 1) != 0
      mjg_take(win, sel, i)
      ret
    end
  end
  as_set(win, MJG_SEL, i + 1)
endfn

fn mjg_hint win:i64
  l = static MJG_L
  if as_get(win, MJG_ST) != 1
    ret
  end
  mjg_scan(win)
  as_set(win, MJG_SEL, 0)
  as_set(win, MJG_HA, l.u64[0])
  as_set(win, MJG_HB, l.u64[1])
endfn

; ---------------------------------------------------------------- the picture
fn mjg_ink k:i64 -> i64
  if k < 9
    ret 0x1d5c9e
  end
  if k < 18
    ret 0x1b6b47
  end
  if k < 27
    ret 0xa3283a
  end
  if k < 34
    ret 0x300f12
  end
  if k < 38
    ret 0x5b3fb0
  end
  ret 0x8a4b08
endfn

; what stands on a tile of kind k whose face has its corner at x y
fn mjg_face k:i64 x:i64 y:i64
  t = static GM_T
  col = mjg_ink(k)
  p0 = pk(0, col, 256)
  if k >= 31
    if k < 34
      ; the three blocks: red, green, and a frame
      if k == 31
        rrect(x + gm_z(11), y + gm_z(14), gm_z(22), gm_z(28), pk(gm_z(4), 0xc0182c, 256))
      end
      if k == 32
        rrect(x + gm_z(11), y + gm_z(14), gm_z(22), gm_z(28), pk(gm_z(4), 0x1f7a40, 256))
      end
      if k == 33
        rrect(x + gm_z(11), y + gm_z(14), gm_z(22), gm_z(28), pk(gm_z(4), 0x1d5c9e, 256))
        rrect(x + gm_z(14), y + gm_z(17), gm_z(16), gm_z(22), pk(gm_z(2), 0xfffaf0, 256))
      end
      ret
    end
  end
  c = 49 + k % 9
  if k >= 27
    c = 69
    if k == 28
      c = 83
    end
    if k == 29
      c = 87
    end
    if k == 30
      c = 78
    end
  end
  if k >= 34
    c = 49 + (k - 34) % 4
  end
  t[0] = c
  s = slice t 0 1
  dsc(gm_font(F_ROWT, F_H2, F_H1), x, y + gm_z(20), s, fit(gm_z(44), col))
  ; the sign of the family in the corner: a ring, a stick, a bar, a cross for flowers, a square for seasons
  if k < 9
    rrect(x + gm_z(5), y + gm_z(5), gm_z(10), gm_z(10), pk(gm_z(5), col, 256))
    rrect(x + gm_z(8), y + gm_z(8), gm_z(4), gm_z(4), pk(gm_z(2), 0xfffaf0, 256))
    ret
  end
  if k < 18
    rrect(x + gm_z(7), y + gm_z(4), gm_z(4), gm_z(13), pk(gm_z(2), col, 256))
    ret
  end
  if k < 27
    rrect(x + gm_z(5), y + gm_z(7), gm_z(13), gm_z(4), pk(gm_z(2), col, 256))
    ret
  end
  if k < 34
    ret
  end
  if k < 38
    rrect(x + gm_z(9), y + gm_z(4), gm_z(3), gm_z(11), p0)
    rrect(x + gm_z(5), y + gm_z(8), gm_z(11), gm_z(3), p0)
    ret
  end
  rrect(x + gm_z(5), y + gm_z(5), gm_z(10), gm_z(10), pk(gm_z(2), col, 256))
endfn

fn mjg_tile win:i64 i:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  l = static MJG_L
  v = b[i]
  if v == 0
    ret
  end
  z = mjg_pz(i)
  x = l.u64[2] + mjg_px(i) * gm_z(MJG_HX) - z * gm_z(4)
  y = l.u64[3] + mjg_py(i) * gm_z(MJG_HY) - z * gm_z(5)
  w = gm_z(MJG_HX) * 2
  h = gm_z(MJG_HY) * 2
  ; a tile that lies on others throws a shadow; its thickness shows at the right and below
  if z > 0
    rrect(x + 2, y + gm_z(4), w + gm_z(4) + 4, h + gm_z(5) + 4, pk(gm_z(8), 0x000000, 46))
  end
  rrect(x + gm_z(4), y + gm_z(5), w, h, pk(gm_z(5), 0x8c7a5e, 256))
  edge = 0xb9a888
  face = 0xfffaf0
  if th_dark() != 0
    face = 0xf1e9dc
  end
  mark = 0
  if as_get(win, MJG_SEL) == i + 1
    mark = 1
  end
  if as_get(win, MJG_HA) == i + 1
    mark = 2
  end
  if as_get(win, MJG_HB) == i + 1
    mark = 2
  end
  if mark == 1
    edge = th_acc()
    face = mix(face, th_acc(), 40)
  end
  if mark == 2
    edge = pu_bar(PU_AMBER)
    face = mix(face, pu_bar(PU_AMBER), 70)
  end
  rrect(x, y, w, h, pk(gm_z(5), edge, 256))
  if mark != 0
    rrect(x + 3, y + 3, w - 6, h - 6, pk(3, face, 256))
  else
    rrect(x + 1, y + 1, w - 2, h - 2, pk(gm_z(5) - 1, face, 256))
  end
  if as_get(win, MJG_CUR) == i + 1
    rrect(x + 4, y + h - 8, w - 8, 3, pk(1, th_ink(), 256))
  end
  hit(30 + i, x, y, w, h)
  if mjg_under(b, i) == 0
    mjg_face(v - 1, x, y)
  end
endfn

fn mjg_status win:i64 rx:i64 y:i64
  b = static GM_T
  n = gm_app(b, 0, AT_MJG_LEFT)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, MJG_LEFT))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_app(b, n + 3, AT_MJG_PAIRS)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, MJG_PAIRS))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_clock(b, n + 3, mjg_secs(win))
  gm_say_r(F_SMALL, rx, y, n, th_muted())
endfn

fn mjg_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if as_get(win, MJG_ST) == 0
    mjg_new(win)
  end
  mjg_places()
  ty = y + TITLEH + 12
  btn(1, x + 16, ty, 110, AT_MJG_NEW)
  btn(2, x + 134, ty, 76, AT_MJG_UNDO)
  btn(3, x + 218, ty, 76, AT_MJG_HINT)
  btn(4, x + 302, ty, 90, AT_MJG_MIX)
  mjg_status(win, x + w - 20, ty + 9)
  fx = x + 12
  fy = ty + 48
  fw = w - 24
  fh = y + h - 12 - fy
  gm_felt(fx, fy, fw, fh)
  l = static MJG_L
  gm_fit(fw, fh, 700, 510)
  l.u64[2] = fx + (fw - 30 * gm_z(MJG_HX)) / 2 + 8
  l.u64[3] = fy + (fh - 16 * gm_z(MJG_HY) - gm_z(24)) / 2 + gm_z(10)
  for i 0 144
    mjg_tile(win, i)
  end
  msg = as_get(win, MJG_MSG)
  my = fy + fh - 28
  ink = pu_ink(PU_GREEN)
  if msg == 0
    dkc(F_SMALL, fx, fw, my, AT_MJG_HOW, ink)
  end
  if msg == 1
    dkc(F_SMALL, fx, fw, my, AT_MJG_STUCK, ink)
  end
  if msg == 2
    dkc(F_SMALL, fx, fw, my, AT_MJG_BLOCKED, ink)
  end
  if as_get(win, MJG_ST) == 2
    gm_sheet(fx + fw / 2, fy + fh / 2, AT_MJG_WON, AT_MJG_WON2)
    hot_set(1)
    btn(1, fx + fw / 2 - 70, fy + fh / 2 + 24, 140, AT_MJG_AGAIN)
  end
endfn

fn mjg_click win:i64 hit:i64 x:i64 y:i64
  as_set(win, MJG_CUR, 0)
  if hit == 1
    mjg_new(win)
  end
  if hit == 2
    mjg_undo(win)
  end
  if hit == 3
    mjg_hint(win)
  end
  if hit == 4
    mjg_mix(win)
  end
  if hit >= 30
    if hit < 174
      mjg_press(win, hit - 30)
    end
  end
  if hit == 0
    as_set(win, MJG_SEL, 0)
  end
endfn

; the keys go from one free tile to the next
fn mjg_step win:i64 d:i64
  bb = static MJG_B
  bo = win * 256
  b = slice bb bo 256
  i = as_get(win, MJG_CUR) - 1
  if i < 0
    i = 0
    if d < 0
      i = 143
    end
    d = 0 - d
    i = i + d
    d = 0 - d
  end
  for n 0 144
    i = (i + d + 144) % 144
    if b[i] != 0
      if mjg_free(b, i) != 0
        as_set(win, MJG_CUR, i + 1)
        ret
      end
    end
  end
endfn

fn mjg_key win:i64 c:i64 mods:i64
  if c == 201
    mjg_step(win, 1)
    ret
  end
  if c == 203
    mjg_step(win, 1)
    ret
  end
  if c == 200
    mjg_step(win, 0 - 1)
    ret
  end
  if c == 202
    mjg_step(win, 0 - 1)
    ret
  end
  if c == 13
    c = 32
  end
  if c == 32
    if as_get(win, MJG_ST) == 2
      mjg_new(win)
      ret
    end
    ha = as_get(win, MJG_HA)
    if ha != 0
      mjg_take(win, ha - 1, as_get(win, MJG_HB) - 1)
      ret
    end
    cur = as_get(win, MJG_CUR)
    if cur != 0
      mjg_press(win, cur - 1)
    end
    ret
  end
  if c == 27
    as_set(win, MJG_SEL, 0)
    as_set(win, MJG_HA, 0)
    as_set(win, MJG_HB, 0)
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 110
    mjg_new(win)
  end
  if c == 117
    mjg_undo(win)
  end
  if c == 122
    mjg_undo(win)
  end
  if c == 104
    mjg_hint(win)
  end
  if c == 115
    mjg_mix(win)
  end
endfn

fn mjg_tick win:i64
  gm_beat(win, MJG_T0)
endfn
