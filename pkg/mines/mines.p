; pkg/mines: Minesweeper. A field of 9 x 9 with 10 mines, 16 x 16 with 40 or 30 x 16 with 99. The first field opened is never a
; mine, nor is anything that touches it: the mines are laid after that press.
; The field is in MSW_B, 512 bytes a window: the low four bits are how many mines touch it, 16 a mine, 32 open, 64 marked.
; A field of up to 96 squares is shown in cells 32 on as well, so that a test can read it.
const MSW_ST 0       ; 0 nothing opened yet, 1 playing, 2 won, 3 lost
const MSW_T0 1
const MSW_SECS 2
const MSW_W 3
const MSW_H 4
const MSW_M 5
const MSW_FLAGS 6    ; fields marked
const MSW_OPEN 7     ; fields opened
const MSW_MODE 8     ; 1: a press marks instead of opening
const MSW_CUR 9      ; where the keys are, + 1; 0 while only the mouse was used
const MSW_BX 10      ; the field's corner and the size of a square, as last drawn
const MSW_BY 11
const MSW_CS 12
const MSW_LEVEL 13
const MSW_BANG 14    ; the mine that was opened, + 1
const MSW_BEST 15    ; the best time on this size, 0 none
const MSW_MIR 32
static MSW_B 8192
static MSW_Q 2048

fn msw_b win:i64 i:i64 -> i64
  b = static MSW_B
  ret b[win * 512 + i]
endfn

fn msw_put win:i64 i:i64 v:i64
  b = static MSW_B
  b[win * 512 + i] = v
  if as_get(win, MSW_W) * as_get(win, MSW_H) <= 96
    as_set(win, MSW_MIR + i, v)
  end
endfn

; the k-th of the eight fields around i, or -1 where the field ends
fn msw_nb win:i64 i:i64 k:i64 -> i64
  w = as_get(win, MSW_W)
  h = as_get(win, MSW_H)
  if k >= 4
    k += 1
  end
  x = i % w + k % 3 - 1
  y = i / w + k / 3 - 1
  if x < 0
    ret 0 - 1
  end
  if y < 0
    ret 0 - 1
  end
  if x >= w
    ret 0 - 1
  end
  if y >= h
    ret 0 - 1
  end
  ret y * w + x
endfn

fn msw_game win:i64 -> i64
  lv = as_get(win, MSW_LEVEL)
  if lv == 1
    ret GM_MINES_M
  end
  if lv == 2
    ret GM_MINES_L
  end
  ret GM_MINES
endfn

fn msw_new win:i64 lv:i64
  for i 0 126
    as_set(win, i, 0)
  end
  w = 9
  h = 9
  m = 10
  if lv == 1
    w = 16
    h = 16
    m = 40
  end
  if lv == 2
    w = 30
    h = 16
    m = 99
  end
  as_set(win, MSW_LEVEL, lv)
  as_set(win, MSW_W, w)
  as_set(win, MSW_H, h)
  as_set(win, MSW_M, m)
  n = w * h
  for i 0 n
    msw_put(win, i, 0)
  end
  gm_st_load(msw_game(win))
  as_set(win, MSW_BEST, gm_st(GM_BEST))
endfn

fn msw_init win:i64
  msw_new(win, 0)
endfn

fn msw_secs win:i64 -> i64
  if as_get(win, MSW_ST) >= 2
    ret as_get(win, MSW_SECS)
  end
  t0 = as_get(win, MSW_T0)
  if t0 == 0
    ret 0
  end
  ret imin((gget(G_TICK) - t0) / 30, 5999)
endfn

; lay the mines, none on field at or around it, and count for every field how many touch it
fn msw_lay win:i64 at:i64
  w = as_get(win, MSW_W)
  n = w * as_get(win, MSW_H)
  m = as_get(win, MSW_M)
  gm_tseed()
  while m > 0
    i = gm_rand(n)
    ok = 1
    if msw_b(win, i) & 16 != 0
      ok = 0
    end
    dx = i % w - at % w
    dy = i / w - at / w
    if dx * dx <= 1
      if dy * dy <= 1
        ok = 0
      end
    end
    if ok != 0
      msw_put(win, i, 16)
      m -= 1
    end
  end
  for i 0 n
    c = 0
    for k 0 8
      j = msw_nb(win, i, k)
      if j >= 0
        if msw_b(win, j) & 16 != 0
          c += 1
        end
      end
    end
    msw_put(win, i, (msw_b(win, i) & 16) | c)
  end
  as_set(win, MSW_ST, 1)
  as_set(win, MSW_T0, gget(G_TICK) | 1)
  gm_begin(msw_game(win))
endfn

fn msw_end win:i64 st:i64
  as_set(win, MSW_SECS, msw_secs(win))
  as_set(win, MSW_ST, st)
  n = as_get(win, MSW_W) * as_get(win, MSW_H)
  if st == 2
    ; every mine gets its mark
    for i 0 n
      v = msw_b(win, i)
      if v & 16 != 0
        msw_put(win, i, v | 64)
      end
    end
    as_set(win, MSW_FLAGS, as_get(win, MSW_M))
    gm_win(msw_game(win), imax(as_get(win, MSW_SECS), 1), 0)
    as_set(win, MSW_BEST, gm_st(GM_BEST))
  else
    gm_lose(msw_game(win))
  end
endfn

; open field i, and from a field that touches no mine everything around it
fn msw_open win:i64 i:i64
  q = static MSW_Q
  v = msw_b(win, i)
  if v & 96 != 0
    ret
  end
  if v & 16 != 0
    msw_put(win, i, v | 32)
    as_set(win, MSW_BANG, i + 1)
    msw_end(win, 3)
    ret
  end
  n = 1
  q.u16[0] = i
  msw_put(win, i, v | 32)
  opened = 1
  while n > 0
    n -= 1
    c = q.u16[n]
    if msw_b(win, c) & 15 == 0
      for k 0 8
        j = msw_nb(win, c, k)
        if j >= 0
          u = msw_b(win, j)
          if u & 112 == 0
            msw_put(win, j, u | 32)
            opened += 1
            if n < 1000
              q.u16[n] = j
              n += 1
            end
          end
        end
      end
    end
  end
  as_set(win, MSW_OPEN, as_get(win, MSW_OPEN) + opened)
  if as_get(win, MSW_OPEN) == as_get(win, MSW_W) * as_get(win, MSW_H) - as_get(win, MSW_M)
    msw_end(win, 2)
  end
endfn

fn msw_mark win:i64 i:i64
  v = msw_b(win, i)
  if v & 32 != 0
    ret
  end
  if v & 64 != 0
    msw_put(win, i, v & 191)
    as_set(win, MSW_FLAGS, as_get(win, MSW_FLAGS) - 1)
  else
    msw_put(win, i, v | 64)
    as_set(win, MSW_FLAGS, as_get(win, MSW_FLAGS) + 1)
  end
endfn

; a press on field i; mark != 0 marks it
fn msw_press win:i64 i:i64 mark:i64
  st = as_get(win, MSW_ST)
  if st >= 2
    ret
  end
  v = msw_b(win, i)
  if mark != 0
    msw_mark(win, i)
    ret
  end
  if v & 64 != 0
    ret
  end
  if st == 0
    msw_lay(win, i)
  end
  if v & 32 == 0
    msw_open(win, i)
    ret
  end
  ; an open number with as many marks around it as it says: open the rest
  f = 0
  for k 0 8
    j = msw_nb(win, i, k)
    if j >= 0
      if msw_b(win, j) & 64 != 0
        f += 1
      end
    end
  end
  if f != v & 15
    ret
  end
  if f == 0
    ret
  end
  for k 0 8
    j = msw_nb(win, i, k)
    if j >= 0
      if as_get(win, MSW_ST) == 1
        msw_open(win, j)
      end
    end
  end
endfn

fn msw_numcol c:i64 -> i64
  if c == 1
    ret pu_ink(PU_BLUE)
  end
  if c == 2
    ret pu_ink(PU_GREEN)
  end
  if c == 3
    ret pu_ink(PU_ROSE)
  end
  if c == 4
    ret pu_ink(PU_VIOLET)
  end
  if c == 5
    ret pu_ink(PU_AMBER)
  end
  if c == 6
    ret pu_ink(PU_TEAL)
  end
  ret th_ink()
endfn

fn msw_mine x:i64 y:i64 cs:i64
  d = cs / 2
  o = (cs - d) / 2
  col = th_ink()
  rrect(x + o, y + o, d, d, pk(d / 2, col, 256))
  rrect(x + cs / 2 - 1, y + o - 3, 2, d + 6, pk(0, col, 256))
  rrect(x + o - 3, y + cs / 2 - 1, d + 6, 2, pk(0, col, 256))
  rrect(x + o + d / 4, y + o + d / 4, imax(d / 5, 2), imax(d / 5, 2), pk(1, 0xffffff, 200))
endfn

fn msw_flag x:i64 y:i64 cs:i64
  u = cs / 6
  rrect(x + cs / 2 - 1, y + u, 2, cs - 2 * u, pk(0, th_ink(), 256))
  rrect(x + cs / 2 + 1, y + u, cs / 3, cs / 4, pk(1, pu_bar(PU_ROSE), 256))
  rrect(x + cs / 2 - u, y + cs - u - 2, 2 * u, 2, pk(0, th_ink(), 256))
endfn

fn msw_cell win:i64 i:i64 x:i64 y:i64
  b = static GM_T
  cs = as_get(win, MSW_CS)
  v = msw_b(win, i)
  st = as_get(win, MSW_ST)
  if v & 32 == 0
    rrect(x + 1, y + 1, cs - 2, cs - 2, pk(4, th_field(), 256))
    rrect(x + 1, y + cs - 3, cs - 2, 2, pk(1, th_ink(), 40))
    if v & 64 != 0
      msw_flag(x, y, cs)
      ; a mark that was wrong shows once the game is lost
      if st == 3
        if v & 16 == 0
          rrect(x + 4, y + cs / 2 - 1, cs - 8, 2, pk(0, pu_ink(PU_ROSE), 256))
        end
      end
    else
      if st == 3
        if v & 16 != 0
          msw_mine(x, y, cs)
        end
      end
    end
  else
    if v & 16 != 0
      rrect(x + 1, y + 1, cs - 2, cs - 2, pk(4, pu_bar(PU_ROSE), 256))
      msw_mine(x, y, cs)
    else
      c = v & 15
      if c != 0
        b[0] = 48 + c
        s = slice b 0 1
        f = F_BTN
        if cs >= 32
          f = F_ROWT
        end
        if cs >= 48
          dsc(F_H2, x, y + (cs - F_H2_LH) / 2, s, fit(cs, msw_numcol(c)))
        else
          dsc(f, x, y + (cs - 20) / 2 - 1, s, fit(cs, msw_numcol(c)))
        end
      end
    end
  end
  if as_get(win, MSW_CUR) == i + 1
    rrect(x, y, cs, 2, pk(0, th_ink(), 256))
    rrect(x, y + cs - 2, cs, 2, pk(0, th_ink(), 256))
    rrect(x, y, 2, cs, pk(0, th_ink(), 256))
    rrect(x + cs - 2, y, 2, cs, pk(0, th_ink(), 256))
  end
endfn

fn msw_bar win:i64 x:i64 y:i64 w:i64
  b = static GM_T
  btn(1, x + 16, y, 110, AT_MSW_NEW)
  segs(2, x + 138, y, (3 << 32) | 84, (AT_MSW_L0 << 8) | as_get(win, MSW_LEVEL))
  if as_get(win, MSW_MODE) != 0
    hot_set(1)
  end
  btn(5, x + 402, y, 76, AT_MSW_FLAG)
  n = gm_app(b, 0, AT_MSW_MINES)
  b[n] = 32
  n = uw_itoa(b, n + 1, as_get(win, MSW_M) - as_get(win, MSW_FLAGS))
  b[n] = 32
  b[n + 1] = 32
  b[n + 2] = 32
  n = gm_clock(b, n + 3, msw_secs(win))
  gm_say_r(F_SMALL, x + w - 20, y + 9, n, th_muted())
endfn

fn msw_draw win:i64 x:i64 y:i64 w:i64 h:i64
  b = static GM_T
  if as_get(win, MSW_W) == 0
    msw_new(win, 0)
  end
  ty = y + TITLEH + 12
  msw_bar(win, x, ty, w)
  cols = as_get(win, MSW_W)
  rows = as_get(win, MSW_H)
  top = ty + 48
  room = y + h - 44 - top
  cs = clamp(imin((w - 32) / cols, room / rows), 16, imax(40, room / 14))
  bx = x + (w - cs * cols) / 2
  by = top + (room - cs * rows) / 2
  as_set(win, MSW_BX, bx)
  as_set(win, MSW_BY, by)
  as_set(win, MSW_CS, cs)
  rrect(bx - 6, by - 6, cs * cols + 12, cs * rows + 12, pk(8, th_ink(), 34))
  for r 0 rows
    for c 0 cols
      msw_cell(win, r * cols + c, bx + c * cs, by + r * cs)
    end
  end
  hit(10, bx, by, cs * cols, cs * rows)
  st = as_get(win, MSW_ST)
  ly = y + h - 32
  if st == 2
    n = gm_app(b, 0, AT_MSW_WON)
    b[n] = 32
    b[n + 1] = 32
    b[n + 2] = 32
    n = gm_app(b, n + 3, AT_MSW_BEST)
    b[n] = 32
    n = gm_clock(b, n + 1, as_get(win, MSW_BEST))
    gm_say_c(F_BODY, x, ly, n, fit(w, th_ink()))
  end
  if st == 3
    dkc(F_BODY, x, w, ly, AT_MSW_LOST, th_ink())
  end
  if st < 2
    dkc(F_SMALL, x, w, ly, AT_MSW_KEYS, th_muted())
  end
endfn

fn msw_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    msw_new(win, as_get(win, MSW_LEVEL))
  end
  if hit >= 2
    if hit <= 4
      msw_new(win, hit - 2)
    end
  end
  if hit == 5
    as_set(win, MSW_MODE, 1 - as_get(win, MSW_MODE))
  end
  if hit == 10
    cs = as_get(win, MSW_CS)
    cx = (x - as_get(win, MSW_BX)) / cs
    cy = (y - as_get(win, MSW_BY)) / cs
    if cx >= 0
      if cy >= 0
        if cx < as_get(win, MSW_W)
          if cy < as_get(win, MSW_H)
            as_set(win, MSW_CUR, 0)
            msw_press(win, cy * as_get(win, MSW_W) + cx, as_get(win, MSW_MODE))
          end
        end
      end
    end
  end
endfn

fn msw_key win:i64 c:i64 mods:i64
  w = as_get(win, MSW_W)
  h = as_get(win, MSW_H)
  cur = as_get(win, MSW_CUR) - 1
  if c >= 200
    if c <= 203
      if cur < 0
        cur = (h / 2) * w + w / 2
        c = 0
      end
      if c == 202
        if cur >= w
          cur -= w
        end
      end
      if c == 203
        if cur + w < w * h
          cur += w
        end
      end
      if c == 200
        if cur % w > 0
          cur -= 1
        end
      end
      if c == 201
        if cur % w < w - 1
          cur += 1
        end
      end
      as_set(win, MSW_CUR, cur + 1)
      ret
    end
  end
  if c >= 65
    if c <= 90
      c += 32
    end
  end
  if c == 13
    c = 32
  end
  if c == 32
    if cur >= 0
      msw_press(win, cur, 0)
    end
  end
  if c == 102
    if cur >= 0
      msw_press(win, cur, 1)
    else
      as_set(win, MSW_MODE, 1 - as_get(win, MSW_MODE))
    end
  end
  if c == 110
    msw_new(win, as_get(win, MSW_LEVEL))
  end
  if c >= 49
    if c <= 51
      msw_new(win, c - 49)
    end
  end
endfn

fn msw_tick win:i64
  gm_beat(win, MSW_T0)
endfn
