; lattice.p: Lattice lays out what NeOS draws. A screen says what it holds, a tree of elements, each with the least it can live with and what
; it likes; Lattice finds every place. Nobody writes down a break point or a distance in pixels: distances are steps of the spacing scale,
; and the form of a row (as meant, closer, short words, without what matters least, standing up) is the first that fits what is inside.
; Four walks over a flat list, no recursion, nothing allocated: widths up, widths down, heights up, heights down.
; docs/LATTICE.md explains it; tests/model/lattice.py is the same in Python and has to give the same numbers (tests/test_lattice.py).
; Knows nothing of the screen, so the kernel, the desktop and a program can all hold it. Compact P-Type (lowered by `p op`).
;
;   el_begin(density, hit)                 a new tree; density -1, 0, 1: closer, normal, wider; hit: the least side of what is pressed
;   i = el_open(kind, key)                 a container; its elements follow; el_close() ends it
;   i = el_box(key, least, likes, h)       something of its own size
;   i = el_text(key, width, line, least)   words: as tall as the lines they need (el_lines says how many)
;   el(i, EC_GAP, 2)                        anything else of an element
;   el_solve(x, y, w, h)                   then EC_X, EC_Y, EC_W, EC_H are its place, and EC_OFF is 1 when there is no room for it
const EL_N 500
const EL_C 40
static ELT 160000        ; EL_N elements of EL_C cells
static ELG 64            ; cells: 0 how many, 1 the open container + 1, 2 density, 3 hit
static ELS 12288         ; what a container's elements like, need at least, weigh, and may have at most; what they get: 256 cells each, and 256 spare
const EK_ROW 0
const EK_COL 1
const EK_GRID 2
const EK_BOX 3
const EK_TEXT 4
; what an element says of itself
const EC_KIND 0
const EC_KEY 1
const EC_UP 2             ; its container, -1 for the first
const EC_KID 3            ; the first of its elements, -1
const EC_NEXT 4           ; the next one in the same container, -1
const EC_PX 5             ; steps of the scale: room at the sides, above and below, between
const EC_PY 6
const EC_GAP 7
const EC_MW 8             ; least width, the width it likes, the width with short words (0: has none)
const EC_IW 9
const EC_SW 10
const EC_MH 11
const EC_IH 12
const EC_GROW 13          ; its share of the room left over, and downwards
const EC_GROWY 14
const EC_MAXW 15
const EC_RANK 16          ; 0 always there; 7 goes first when there is no room, 1 last
const EC_FLAGS 17
const EC_LINE 18          ; how tall a line of its words is
const EC_COLS 19          ; at most so many beside each other in a grid
const EC_LAST 20          ; its form the time before, so that it does not flicker
const EC_TAG 21           ; for who draws it
const EC_ROW 22           ; its row in shell/latmove.p
const EC_COL 23           ; the colour of its words
; what Lattice finds
const EC_X 24
const EC_Y 25
const EC_W 26
const EC_H 27
const EC_FORM 28          ; of a row: 0 as meant, 1 closer, 2 short words too, 3 to 9 without rank 7 to 1, 10 standing up. Of a grid: columns * 2 + closer
const EC_OFF 29
const EC_OVER 30          ; so much taller than its place: it scrolls
const EC_LW 31            ; likes, needs as meant, can live with
const EC_NW 32
const EC_SM 33
const EC_LH 34
const EC_NH 35
const EC_END 36           ; the last of its elements so far
const EC_A 37             ; from shell/latmove.p: how solid, and the size it is going to
const EC_TW 38
const EC_TH 39
; flags
const EF_EVEN 1          ; all equally wide
const EF_STACK 2         ; stands up when there is no room
const EF_HIT 4           ; is pressed: never smaller than a finger or a pointer needs
const EF_MID 8
const EF_SCROLL 16       ; may scroll
const EF_LOCK 32         ; cannot be edited (shell/latedit.p)
const EF_END 64          ; at the far side
const EF_BETWEEN 128     ; the room left over goes between
const EF_GONE 256        ; the user took it away (shell/latedit.p)
const EF_OWN 1024         ; a container in a row that is no taller than it needs: it stands in the middle like a picture or words do
const EF_UNIT 512        ; its elements belong together: taken hold of, it moves as one
const EL_BIG 1048576
const EL_SLACK 8         ; how much more than needed there has to be before a form comes back

fn el_get i:i64 k:i64 -> i64
  t = static ELT
  ret t.u64[i * EL_C + k]
endfn
fn el i:i64 k:i64 v:i64
  t = static ELT
  t.u64[i * EL_C + k] = v
endfn
fn elg k:i64 -> i64
  g = static ELG
  ret g.u64[k]
endfn
fn el_count -> i64
  ret elg(0)
endfn
fn el_max a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn
fn el_min a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
; 1 when a is b or more
fn el_ge a:i64 b:i64 -> i64
  if a >= b
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- saying what there is
fn el_begin density:i64 hit:i64
  g = static ELG
  g.u64[0] = 0
  g.u64[1] = 0
  g.u64[2] = density
  g.u64[3] = hit
endfn
; when the list is full the last element is taken again: a screen with too much on it lacks something, and nothing else happens
fn el_new kind:i64 key:i64 -> i64
  g = static ELG
  i = el_min(g.u64[0], EL_N - 1)
  full = 0
  if g.u64[0] == EL_N
    full = 1
  end
  t = static ELT
  o = i * EL_C
  if full == 0
    for k 0 EL_C
      t.u64[o + k] = 0
    end
    up = g.u64[1] - 1
    t.u64[o + EC_UP] = up
    t.u64[o + EC_KID] = 0 - 1
    t.u64[o + EC_NEXT] = 0 - 1
    t.u64[o + EC_MAXW] = EL_BIG
    t.u64[o + EC_COLS] = 8
    if up >= 0
      if el_get(up, EC_KID) < 0
        el(up, EC_KID, i)
      else
        el(el_get(up, EC_END), EC_NEXT, i)
      end
      el(up, EC_END, i)
    end
    g.u64[0] = i + 1
  end
  t.u64[o + EC_KIND] = kind
  t.u64[o + EC_KEY] = key
  ret i
endfn
fn el_open kind:i64 key:i64 -> i64
  i = el_new(kind, key)
  g = static ELG
  if el_get(i, EC_UP) != i
    g.u64[1] = i + 1
  end
  ret i
endfn
fn el_close
  g = static ELG
  if g.u64[1] > 0
    g.u64[1] = el_get(g.u64[1] - 1, EC_UP) + 1
  end
endfn
fn el_box key:i64 least:i64 likes:i64 h:i64 -> i64
  i = el_new(EK_BOX, key)
  el(i, EC_MW, least)
  el(i, EC_IW, likes)
  el(i, EC_MH, h)
  el(i, EC_IH, h)
  ret i
endfn
fn el_text key:i64 wide:i64 line:i64 least:i64 -> i64
  i = el_new(EK_TEXT, key)
  el(i, EC_IW, wide)
  el(i, EC_LINE, line)
  el(i, EC_MW, least)
  ret i
endfn
; room at the sides, above and below, and between, in steps of the scale
fn el_pad i:i64 px:i64 py:i64 gap:i64
  el(i, EC_PX, px)
  el(i, EC_PY, py)
  el(i, EC_GAP, gap)
endfn
fn el_flag i:i64 f:i64
  el(i, EC_FLAGS, el_get(i, EC_FLAGS) | f)
endfn
fn el_has i:i64 f:i64 -> i64
  ret el_get(i, EC_FLAGS) & f
endfn

; a step of the scale in pixels: 4 8 12 16 20 24 32 48 (docs/DESIGN.md, section 4)
fn el_sp step:i64 tight:i64 -> i64
  if step == 0
    ret 0
  end
  s = el_max(1, el_min(8, step + elg(2) - tight))
  if s <= 6
    ret s * 4
  end
  if s == 7
    ret 32
  end
  ret 48
endfn
fn el_leaf i:i64 -> i64
  ret el_ge(el_get(i, EC_KIND), EK_BOX)
endfn

; ---------------------------------------------------------------- widths, from the smallest up
; how wide the elements of row i are together in form f
fn el_form_w i:i64 f:i64 -> i64
  tight = el_ge(f, 1)
  need = EC_NW
  if f >= 2
    need = EC_SM
  end
  go = 10 - el_min(f, 9)
  if f < 3
    go = 99
  end
  n = 0
  total = 0
  most = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_RANK) < go
      w = el_get(c, need)
      n += 1
      total += w
      most = el_max(most, w)
    end
    c = el_get(c, EC_NEXT)
  end
  if el_has(i, EF_EVEN) != 0
    total = most * n
  end
  ret total + el_max(0, n - 1) * el_sp(el_get(i, EC_GAP), tight) + 2 * el_sp(el_get(i, EC_PX), tight)
endfn

fn el_up_w i:i64
  k = el_get(i, EC_KIND)
  if k >= EK_BOX
    m = el_get(i, EC_MW)
    likes = el_max(m, el_get(i, EC_IW))
    s = el_get(i, EC_SW)
    if s == 0
      s = m
    end
    s = el_min(m, s)
    if el_has(i, EF_HIT) != 0
      hit = elg(3)
      m = el_max(m, hit)
      likes = el_max(likes, hit)
      s = el_max(s, hit)
    end
    el(i, EC_LW, likes)
    el(i, EC_NW, m)
    el(i, EC_SM, s)
    ret
  end
  pad = 2 * el_sp(el_get(i, EC_PX), 0)
  tp = 2 * el_sp(el_get(i, EC_PX), 1)
  ; its elements: how many, all they like, the most any likes, needs, can live with
  n = 0
  sum = 0
  ml = 0
  mn = 0
  ms = 0
  c = el_get(i, EC_KID)
  while c >= 0
    n += 1
    sum += el_get(c, EC_LW)
    ml = el_max(ml, el_get(c, EC_LW))
    mn = el_max(mn, el_get(c, EC_NW))
    ms = el_max(ms, el_get(c, EC_SM))
    c = el_get(c, EC_NEXT)
  end
  likes = ml + pad
  m = mn + pad
  s = ms + tp
  gap = el_sp(el_get(i, EC_GAP), 0)
  if k == EK_GRID
    q = el_min(n, el_get(i, EC_COLS))
    likes = ml * q + el_max(0, q - 1) * gap + pad
  end
  if k == EK_ROW
    if el_has(i, EF_EVEN) != 0
      sum = ml * n
    end
    likes = sum + el_max(0, n - 1) * gap + pad
    m = el_form_w(i, 0)
    s2 = el_form_w(i, 9)
    if el_has(i, EF_STACK) == 0
      s = s2
    end
    s = el_min(s, s2)
  end
  m = el_max(m, el_get(i, EC_MW))
  likes = el_max(likes, el_max(el_get(i, EC_IW), m))
  el(i, EC_LW, likes)
  el(i, EC_NW, m)
  el(i, EC_SM, el_min(s, m))
endfn

; the first form that fits row i into w
fn el_pick i:i64 w:i64 -> i64
  last = el_get(i, EC_LAST)
  have = 0                 ; which ranks there are
  c = el_get(i, EC_KID)
  while c >= 0
    have |= 1 << el_get(c, EC_RANK)
    c = el_get(c, EC_NEXT)
  end
  for f 0 10
    ok = 1
    if f >= 3
      ok = (have >> (10 - f)) & 1
    end
    if ok != 0
      need = el_form_w(i, f)
      if f < last
        need += EL_SLACK
      end
      if need <= w
        ret f
      end
    end
  end
  if el_has(i, EF_STACK) != 0
    ret 10
  end
  ret 9
endfn

; what the n elements in ELS get of room: what they like and the rest by weight, or all give way in proportion to what they can spare.
; Each edge is rounded, not each width, so that nothing is lost and nothing drifts
fn el_share n:i64 room:i64 even:i64
  q = static ELS
  if even != 0
    for j 0 n
      q.u64[1024 + j] = room * (j + 1) / n - room * j / n
    end
    ret
  end
  need = 0
  spare = 0
  for j 0 n
    need += q.u64[j]
    spare += q.u64[j] - q.u64[256 + j]
    q.u64[1024 + j] = q.u64[j]
  end
  if need > room
    if spare > 0
      lack = el_min(need - room, spare)
      acc = 0
      for j 0 n
        was = acc * lack / spare
        acc += q.u64[j] - q.u64[256 + j]
        q.u64[1024 + j] = q.u64[j] - (acc * lack / spare - was)
      end
    end
    ret
  end
  left = room - need
  for round 0 4
    total = 0
    for j 0 n
      total += q.u64[512 + j]
    end
    if el_min(left, total) <= 0
      ret
    end
    acc = 0
    give = left
    for j 0 n
      a = q.u64[512 + j]
      if a != 0
        was = acc * give / total
        acc += a
        g = acc * give / total - was
        top = el_max(q.u64[768 + j], q.u64[j])
        if q.u64[1024 + j] + g >= top
          g = top - q.u64[1024 + j]
          q.u64[512 + j] = 0
        end
        q.u64[1024 + j] += g
        left -= g
      end
    end
  end
endfn

fn el_down_row i:i64 f:i64
  q = static ELS
  tight = el_ge(f, 1)
  g = el_sp(el_get(i, EC_GAP), tight)
  p = el_sp(el_get(i, EC_PX), tight)
  need = EC_NW
  if f >= 2
    need = EC_SM
  end
  n = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      q.u64[n] = el_get(c, EC_LW)
      q.u64[256 + n] = el_get(c, need)
      q.u64[512 + n] = el_get(c, EC_GROW)
      q.u64[768 + n] = el_get(c, EC_MAXW)
      n += 1
    end
    c = el_get(c, EC_NEXT)
  end
  if n == 0
    ret
  end
  room = el_max(0, el_get(i, EC_W) - 2 * p - (n - 1) * g)
  el_share(n, room, el_has(i, EF_EVEN))
  left = room
  for j 0 n
    left -= q.u64[1024 + j]
  end
  left = el_max(0, left)
  x = el_get(i, EC_X) + p
  if el_has(i, EF_END) != 0
    x += left
  end
  between = 0
  if el_has(i, EF_BETWEEN) != 0
    between = left
  end
  j = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      w = q.u64[1024 + j]
      el(c, EC_X, x + between * j / el_max(1, n - 1))
      el(c, EC_W, w)
      x += w + g
      j += 1
    end
    c = el_get(c, EC_NEXT)
  end
endfn

fn el_down_grid i:i64
  n = 0
  mn = 0
  ms = 0
  c = el_get(i, EC_KID)
  while c >= 0
    n += 1
    mn = el_max(mn, el_get(c, EC_NW))
    ms = el_max(ms, el_get(c, EC_SM))
    c = el_get(c, EC_NEXT)
  end
  last = el_get(i, EC_LAST)
  old = last >> 1
  w = el_get(i, EC_W)
  tight = 0
  if mn + 2 * el_sp(el_get(i, EC_PX), 0) + EL_SLACK * (last & 1) > w
    tight = 1
    mn = ms
  end
  if n == 0
    mn = 1
  end
  g = el_sp(el_get(i, EC_GAP), tight)
  p = el_sp(el_get(i, EC_PX), tight)
  in = w - 2 * p + g
  each = el_max(1, mn + g)
  q = el_max(1, el_min(el_min(n, el_get(i, EC_COLS)), el_max(1, el_max(0, in) / each)))
  if old != 0
    if q > el_max(old, el_max(0, in - EL_SLACK) / each)
      q = old
    end
  end
  el(i, EC_FORM, q * 2 + tight)
  room = el_max(0, w - 2 * p - (q - 1) * g)
  x = el_get(i, EC_X) + p
  j = 0
  c = el_get(i, EC_KID)
  while c >= 0
    a = room * j / q
    el(c, EC_X, x + a + j * g)
    el(c, EC_W, room * (j + 1) / q - a)
    j += 1
    if j == q
      j = 0
    end
    c = el_get(c, EC_NEXT)
  end
endfn

; a column, or a row that stands up
fn el_down_col i:i64
  row = el_ge(EK_ROW, el_get(i, EC_KIND))
  tight = 1
  if row == 0
    tight = 0
    if el_get(i, EC_NW) + EL_SLACK * el_get(i, EC_LAST) > el_get(i, EC_W)
      tight = 1
    end
    el(i, EC_FORM, tight)
  end
  p = el_sp(el_get(i, EC_PX), tight)
  room = el_max(0, el_get(i, EC_W) - 2 * p)
  fl = el_get(i, EC_FLAGS)
  c = el_get(i, EC_KID)
  while c >= 0
    w = el_get(c, EC_LW)
    if (row | el_get(c, EC_GROW) | (el_get(c, EC_KIND) ^ EK_BOX)) != 0
      w = el_max(w, el_get(c, EC_MAXW))
    end
    w = el_min(room, w)
    x = el_get(i, EC_X) + p
    if (fl & EF_END) != 0
      x += room - w
    else
      if (fl & EF_MID) * (1 - row) != 0
        x += (room - w) / 2
      end
    end
    el(c, EC_X, x)
    el(c, EC_W, w)
    c = el_get(c, EC_NEXT)
  end
endfn

fn el_down_w i:i64
  k = el_get(i, EC_KIND)
  c = el_get(i, EC_KID)
  if el_get(i, EC_OFF) != 0
    while c >= 0
      el(c, EC_OFF, 1)
      c = el_get(c, EC_NEXT)
    end
    ret
  end
  if k >= EK_BOX
    ret
  end
  if k == EK_GRID
    el_down_grid(i)
    ret
  end
  if k == EK_ROW
    f = el_pick(i, el_get(i, EC_W))
    el(i, EC_FORM, f)
    if f < 10
      if f >= 3
        while c >= 0
          if el_get(c, EC_RANK) >= 10 - f
            el(c, EC_OFF, 1)
          end
          c = el_get(c, EC_NEXT)
        end
      end
      el_down_row(i, f)
      ret
    end
  end
  el_down_col(i)
endfn

; ---------------------------------------------------------------- heights, when the widths are known
fn el_tall i:i64 -> i64
  k = el_get(i, EC_KIND)
  if k == EK_COL
    ret 1
  end
  if k != EK_ROW
    ret 0
  end
  ret el_ge(el_get(i, EC_FORM), 10)
endfn

fn el_up_h i:i64
  k = el_get(i, EC_KIND)
  if el_get(i, EC_OFF) != 0
    el(i, EC_LH, 0)
    el(i, EC_NH, 0)
    ret
  end
  if k >= EK_BOX
    m = el_get(i, EC_MH)
    if k == EK_TEXT
      m = el_lines(i, el_get(i, EC_W)) * el_get(i, EC_LINE)
    end
    likes = el_max(m, el_get(i, EC_IH))
    if el_has(i, EF_HIT) != 0
      m = el_max(m, elg(3))
      likes = el_max(likes, elg(3))
    end
    el(i, EC_LH, likes)
    el(i, EC_NH, m)
    ret
  end
  g = el_sp(el_get(i, EC_GAP), 0)
  gt = el_sp(el_get(i, EC_GAP), 1)
  tall = el_tall(i)
  ; a row is one line of elements, a grid several, a column one element a line
  per = EL_BIG
  if k == EK_GRID
    per = el_get(i, EC_FORM) >> 1
  end
  may = 0
  if tall != 0
    per = 1
    may = el_ge(k, EK_COL)
  end
  likes = 2 * el_sp(el_get(i, EC_PY), 0)
  m = 2 * el_sp(el_get(i, EC_PY), 1)
  j = 0
  a = 0
  b = 0
  nl = 0
  nm = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      if j == per
        likes += a + g
        if b >= 0
          m += b + gt
        end
        j = 0
        a = 0
        b = 0
      end
      a = el_max(a, el_get(c, EC_LH))
      ; what may go in a column needs no height
      if may * el_get(c, EC_RANK) != 0
        b = 0 - 1
      else
        b = el_max(b, el_get(c, EC_NH))
        nm += 1
      end
      j += 1
      nl += 1
    end
    c = el_get(c, EC_NEXT)
  end
  likes += a
  if nl > 0
    if b >= 0
      m += b
    else
      if nm > 0
        m -= gt
      end
    end
  end
  if el_has(i, EF_SCROLL) != 0
    m = el_min(m, el_max(el_get(i, EC_MH), 2 * elg(3)))
  end
  m = el_max(m, el_get(i, EC_MH))
  el(i, EC_NH, m)
  el(i, EC_LH, el_max(el_max(likes, el_get(i, EC_IH)), m))
endfn

; the least height of the elements of i that are there, with gap g and room p
fn el_least i:i64 g:i64 p:i64 -> i64
  sum = 2 * p - g
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      sum += el_get(c, EC_NH) + g
    end
    c = el_get(c, EC_NEXT)
  end
  ret sum
endfn

fn el_down_tall i:i64
  q = static ELS
  h = el_get(i, EC_H)
  g = el_sp(el_get(i, EC_GAP), 0)
  p = el_sp(el_get(i, EC_PY), 0)
  if el_least(i, g, p) > h
    g = el_sp(el_get(i, EC_GAP), 1)
    p = el_sp(el_get(i, EC_PY), 1)
    if el_get(i, EC_KIND) == EK_COL
      r = 7
      while r > 0
        if el_least(i, g, p) <= h
          break
        end
        c = el_get(i, EC_KID)
        while c >= 0
          if el_get(c, EC_RANK) == r
            el(c, EC_OFF, 1)
          end
          c = el_get(c, EC_NEXT)
        end
        r -= 1
      end
    end
  end
  n = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      q.u64[n] = el_get(c, EC_LH)
      q.u64[256 + n] = el_get(c, EC_NH)
      q.u64[512 + n] = el_get(c, EC_GROWY)
      q.u64[768 + n] = EL_BIG
      n += 1
    end
    c = el_get(c, EC_NEXT)
  end
  if n == 0
    ret
  end
  need = el_least(i, g, p)
  el(i, EC_OVER, el_max(0, need - h))
  el_share(n, el_max(h, need) - 2 * p - (n - 1) * g, 0)
  y = el_get(i, EC_Y) + p
  j = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      el(c, EC_Y, y)
      el(c, EC_H, q.u64[1024 + j])
      y += q.u64[1024 + j] + g
      j += 1
    end
    c = el_get(c, EC_NEXT)
  end
endfn

; a row or a grid: lines of elements
fn el_down_lines i:i64
  q = static ELS
  k = el_get(i, EC_KIND)
  per = EL_BIG
  if k == EK_GRID
    per = el_get(i, EC_FORM) >> 1
  end
  n = 0
  j = 0
  big = 0
  small = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      if j == per
        j = 0
      end
      if j == 0
        q.u64[n] = 0
        q.u64[256 + n] = 0
        q.u64[512 + n] = 1
        q.u64[768 + n] = EL_BIG
        n += 1
      end
      q.u64[n - 1] = el_max(q.u64[n - 1], el_get(c, EC_LH))
      q.u64[255 + n] = el_max(q.u64[255 + n], el_get(c, EC_NH))
      j += 1
    end
    c = el_get(c, EC_NEXT)
  end
  if n == 0
    ret
  end
  for r 0 n
    big += q.u64[r]
    small += q.u64[256 + r]
  end
  h = el_get(i, EC_H)
  tight = 0
  if big + (n - 1) * el_sp(el_get(i, EC_GAP), 0) + 2 * el_sp(el_get(i, EC_PY), 0) > h
    tight = 1
  end
  g = el_sp(el_get(i, EC_GAP), tight)
  p = el_sp(el_get(i, EC_PY), tight)
  need = small + (n - 1) * g + 2 * p
  el(i, EC_OVER, el_max(0, need - h))
  el_share(n, el_max(h, need) - 2 * p - (n - 1) * g, 0)
  y = el_get(i, EC_Y) + p
  j = 0
  r = 0
  c = el_get(i, EC_KID)
  while c >= 0
    if el_get(c, EC_OFF) == 0
      if j == per
        y += q.u64[1024 + r] + g
        r += 1
        j = 0
      end
      a = q.u64[1024 + r]
      ch = a
      if k == EK_ROW
        if el_leaf(c) | el_has(c, EF_OWN) > el_get(c, EC_GROWY)
          ch = el_min(a, el_get(c, EC_LH))
        end
      end
      el(c, EC_H, ch)
      el(c, EC_Y, y + (a - ch) / 2)
      j += 1
    end
    c = el_get(c, EC_NEXT)
  end
endfn

fn el_solve x:i64 y:i64 w:i64 h:i64
  n = el_count()
  if n == 0
    ret
  end
  i = n
  while i > 0
    i -= 1
    el(i, EC_OFF, el_has(i, EF_GONE) >> 8)
    el(i, EC_OVER, 0)
    el_up_w(i)
  end
  el(0, EC_X, x)
  el(0, EC_Y, y)
  el(0, EC_W, w)
  el(0, EC_H, h)
  i = 0
  while i < n
    el_down_w(i)
    i += 1
  end
  i = n
  while i > 0
    i -= 1
    el_up_h(i)
  end
  i = 0
  while i < n
    up = el_get(i, EC_UP)
    if up >= 0
      if el_get(up, EC_OFF) != 0
        el(i, EC_OFF, 1)
      end
    end
    if (el_get(i, EC_OFF) | el_leaf(i)) == 0
      if el_tall(i) != 0
        el_down_tall(i)
      else
        el_down_lines(i)
      end
    end
    el(i, EC_LAST, el_get(i, EC_FORM))
    i += 1
  end
endfn
; ---------------------------------------------------------------- what hangs on something else: a menu, a tip, a flyout
; It stands beside its anchor, on the side it likes; where that has no room on the opposite side, then on the others, and on the side with
; the most room when none has enough. Along that side it is moved as far as it must to stay inside, and it stays on the side it was on.
static ELA 128           ; 0 to 3 the anchor x y w h, 4 to 7 inside what it has to stay, 8 the gap in pixels; 9 to 12 its place, 13 the side: 0 below, 1 above, 2 right, 3 left
fn el_anchor x:i64 y:i64 w:i64 h:i64
  a = static ELA
  a.u64[0] = x
  a.u64[1] = y
  a.u64[2] = w
  a.u64[3] = h
  a.u64[8] = 8
endfn
fn el_bounds x:i64 y:i64 w:i64 h:i64
  a = static ELA
  a.u64[4] = x
  a.u64[5] = y
  a.u64[6] = w
  a.u64[7] = h
endfn
; cell k of what el_float found: 0 x, 1 y, 2 w, 3 h, 4 the side
fn el_at k:i64 -> i64
  a = static ELA
  ret a.u64[9 + k]
endfn
; the room at a side of the anchor
fn el_room side:i64 -> i64
  a = static ELA
  if side == 0
    ret a.u64[5] + a.u64[7] - a.u64[1] - a.u64[3] - a.u64[8]
  end
  if side == 1
    ret a.u64[1] - a.u64[5] - a.u64[8]
  end
  if side == 2
    ret a.u64[4] + a.u64[6] - a.u64[0] - a.u64[2] - a.u64[8]
  end
  ret a.u64[0] - a.u64[4] - a.u64[8]
endfn
; something w wide and h tall that likes side; now: the side it is on already + 1, or 0. along: 0 its middle on the anchor's, 1 the same left
; (or upper) edge, 2 the same right (or lower) edge
fn el_float w:i64 h:i64 side:i64 now:i64 along:i64
  a = static ELA
  w = el_min(w, a.u64[6])
  h = el_min(h, a.u64[7])
  found = 0 - 1
  best = 0 - 0x7fffffff
  for k 0 5
    ; first where it is, then the side it likes, the opposite one, the two others
    s = side ^ (k - 1)
    ok = 1
    if k == 0
      s = now - 1
      ok = el_ge(s, 0)
    end
    if ok * (1 - el_ge(found, 0)) != 0
      need = h
      if s >= 2
        need = w
      end
      if el_room(s) >= need
        found = s
      end
    end
  end
  if found < 0
    for k 0 4
      s = side ^ k
      need = h
      if s >= 2
        need = w
      end
      if el_room(s) - need > best
        best = el_room(s) - need
        found = s
      end
    end
  end
  c = el_ge(found, 2)           ; the direction it is moved along: 0 sideways, 1 down
  size = w
  deep = h
  if c == 1
    size = h
    deep = w
  end
  p = a.u64[c]
  if along == 0
    p += (a.u64[2 + c] - size) / 2
  end
  if along == 2
    p += a.u64[2 + c] - size
  end
  p = el_max(a.u64[4 + c], el_min(p, a.u64[4 + c] + a.u64[6 + c] - size))
  o = 1 - c
  q = a.u64[o] - a.u64[8] - deep
  if found & 1 == 0
    q = a.u64[o] + a.u64[2 + o] + a.u64[8]
  end
  q = el_max(a.u64[4 + o], el_min(q, a.u64[4 + o] + a.u64[6 + o] - deep))
  a.u64[9 + c] = p
  a.u64[9 + o] = q
  a.u64[11] = w
  a.u64[12] = h
  a.u64[13] = found
endfn

; only the widths each element likes and needs: how wide to make a panel
fn el_up_all
  i = el_count()
  while i > 0
    i -= 1
    el_up_w(i)
  end
endfn
; the height the tree likes, and the least it can live with, at the width it was last solved for
fn el_likes_h -> i64
  ret el_get(0, EC_LH)
endfn
