; shell/emoji.p: the emoji keyboard, on Super and full stop. Compact P-Type (lowered by `p op`).
;
; Its keys are numbers from 0 to KEY_N - 1: the emoji in the order of Unicode's own list, then the letters and signs that most keyboards
; lack (the pound, the euro, letters with marks). Names, groups and pictures are in the asset pack (tools/mkassets.py, tools/mkemoji.py).
; What is chosen goes to whatever has the keys as one letter (LN_CHAR, apps/line.p), and the keyboard stays open for the next one.
const OV_EMOJI 12
const EM_COLS 9
const EM_ROWS 6
const EM_CELL 44
const EM_RECENT 36
const EM_H 412
const UX_EM 3300            ; + place in the grid
const UX_EMG 3400           ; + group: 0 the ones used lately, 1 to KEY_GROUPS
const UX_EMQ 3412           ; what is searched for
const UX_EMC 3413           ; over to the clipboard history, and UX_CLE there over to this
; the keys that are shown, and the ones used lately, the newest first
static EMK 8192
static EMU 288
static EMQ 64
; the caret of the search while an app has the line, and the other way round
static EML 128
; 0 how many are shown, 1 the one chosen, 2 the first row, 3 the group, 4 length of what is searched for, 5 how many used lately,
; 6 those are to be written again
static EMS 64
fn ems k:i64 -> i64
  s = static EMS
  ret s.u64[k]
endfn
fn ems_set k:i64 v:i64
  s = static EMS
  s.u64[k] = v
endfn
fn em_pack at:i64 i:i64 -> i64
  a = static ASSETS
  ret a.u32[at / 4 + i]
endfn
; the letter of key k
fn em_letter k:i64 -> i64
  ret em_pack(A_EMOW, k * 2 + 1)
endfn
fn em_swap
  l = static LN
  e = static EML
  for i 0 16
    v = l.u64[i]
    l.u64[i] = e.u64[i]
    e.u64[i] = v
  end
endfn

; how well key k fits the word q[a..n): 3 its name begins with it, 2 a word of its name does, 1 another word does, 0 none
fn em_word k:i64 q:buf a:i64 n:i64 -> i64
  t = static ASSETS
  p = em_pack(A_EMOW, k * 2)
  was = 32
  best = 3
  loop
    c = t[p]
    if c == 10
      ret 0
    end
    if either(was, 32, 124) != 0
      i = 0
      while a + i < n
        if t[p + i] != q[a + i]
          break
        end
        i += 1
      end
      if a + i == n
        ret best
      end
      best = imin(best, 2)
    end
    if c == 124
      best = 1
    end
    was = c
    p += 1
  end
  ret 0
endfn
; the keys for what is searched for, or those of the group
fn em_list
  l = static EMK
  q = static EMQ
  n = 0
  ems_set(1, 0)
  ems_set(2, 0)
  m = ems(4)
  w = static CLPB
  for i 0 m
    c = q[i]
    if c - 65 u< 26
      c += 32
    end
    w[i] = c
  end
  while m > 0
    if w[m - 1] != 32
      break
    end
    m -= 1
  end
  if m > 0
    ; every word has to fit; the best come first
    for best 1 4
      for i 0 KEY_N
        k = i
        if best == 1
          ; the letters and signs before the emoji: a pound is the sign first, then the banknote
          k = (i + EMO_N) % KEY_N
        end
        r = 3
        a = 0
        while a < m
          e = a
          while e < m
            if w[e] == 32
              break
            end
            e += 1
          end
          if e > a
            r = imin(r, em_word(k, w, a, e))
            if r == 0
              break
            end
          end
          a = e + 1
        end
        if r == 4 - best
          l.u32[n] = k
          n += 1
        end
      end
    end
    ems_set(0, n)
    ret
  end
  g = ems(3)
  if g == 0
    u = static EMU
    n = ems(5)
    for i 0 n
      l.u32[i] = u.u64[i]
    end
    ems_set(0, n)
    ret
  end
  k = 0
  for i 1 g
    k += em_pack(A_EMOG, i - 1)
  end
  n = em_pack(A_EMOG, g - 1)
  for i 0 n
    l.u32[i] = k + i
  end
  ems_set(0, n)
endfn
fn em_group g:i64
  ems_set(3, g)
  ems_set(4, 0)
  em_list()
endfn
fn em_toggle
  if ov(0) == OV_EMOJI
    ov_close()
    ret
  end
  if ov(0) != OV_CLIPS
    cl_here()
  end
  gset(G_MENU, 0)
  ov_close()
  ov_set(0, OV_EMOJI)
  ; the ones used lately first, once there are some
  em_group(1 - imin(ems(5), 1))
endfn
; key k was used: it is the newest of those used lately
fn em_used k:i64
  u = static EMU
  n = ems(5)
  i = 0
  while i < n
    if u.u64[i] == k
      break
    end
    i += 1
  end
  if i == n
    if n < EM_RECENT
      ems_set(5, n + 1)
    else
      i = n - 1
    end
  end
  while i > 0
    u.u64[i] = u.u64[i - 1]
    i -= 1
  end
  u.u64[0] = k
  ems_set(6, 1)
endfn
; place i goes to whatever has the keys
fn em_pick i:i64
  if i >= ems(0)
    ret
  end
  l = static EMK
  k = l.u32[i]
  ems_set(1, i)
  c = em_letter(k)
  if c >= 128
    c = c | LN_CHAR
  end
  ov_set(0, OV_NONE)
  shell_key(c, 0)
  ov_set(0, OV_EMOJI)
  em_used(k)
endfn

; ---------------------------------------------------------------- the panel: as wide as the Paste History and in the same place, next to the pointer
; key k in the middle of a cell
fn em_draw_key k:i64 x:i64 y:i64 s:i64
  if k < EMO_N
    z = 20
    if s >= 36
      z = 28
    end
    img(emo_pic(k, z), x + (s - z) / 2, y + (s - z) / 2, z, z, 256)
    ret
  end
  b = static CLPB
  n = u8_put(b, em_letter(k))
  t = slice b 0 n
  dsc(F_ROWT, x, y + (s - 28) / 2, t, fit(s, th_ink()))
endfn
; the picture of group g
fn em_face g:i64 -> i64
  k = 0
  for i 1 g
    k += em_pack(A_EMOG, i - 1)
  end
  ret k
endfn
fn em_see
  r = ems(1) / EM_COLS
  f = clamp(ems(2), imax(r - EM_ROWS + 1, 0), r)
  ems_set(2, f)
endfn
fn em_draw
  x = cl_x()
  h = EM_H
  y = cl_y(h)
  desk_panel(x, y, CL_W, h, 245)
  ux_hit(UX_BLOCK, x, y, CL_W, h)
  was = cw()
  cw_set(0)
  ink = th_ink()
  q = static EMQ
  m = ems(4)
  s = slice q 0 m
  em_swap()
  sfield(x + 12, y + 12, CL_W - 24 - 44, s, 1)
  em_swap()
  if m == 0
    dk(F_SMALL, x + 54, y + 21, AT_EM_FIND, th_muted())
  end
  ux_hit(UX_EMQ, x + 12, y + 12, CL_W - 24 - 44, 36)
  ic(75, x + CL_W - 40, y + 21, 18, ink)
  ux_hit(UX_EMC, x + CL_W - 48, y + 13, 36, 34)
  ; the groups
  n = KEY_GROUPS + 1
  for g 0 n
    gx = x + 10 + g * 40
    if m == 0
      if g == ems(3)
        rrect(gx + 2, y + 54, 36, 34, pk(10, ink, 30))
      end
    end
    if g == 0
      ic(24, gx + 11, y + 62, 18, ink)
    else
      em_draw_key(em_face(g), gx + 5, y + 56, 30)
    end
    ux_hit(UX_EMG + g, gx + 2, y + 54, 36, 34)
  end
  l = static EMK
  n = ems(0)
  f = ems(2) * EM_COLS
  m = EM_COLS * EM_ROWS
  gx = x + (CL_W - EM_COLS * EM_CELL) / 2
  gy = y + 96
  for i 0 m
    j = f + i
    if j < n
      cx = gx + i % EM_COLS * EM_CELL
      cy = gy + i / EM_COLS * EM_CELL
      if j == ems(1)
        rrect(cx + 1, cy + 1, EM_CELL - 2, EM_CELL - 2, pk(10, ink, 36))
      end
      em_draw_key(l.u32[j], cx, cy, EM_CELL)
      ux_hit(UX_EM + i, cx, cy, EM_CELL, EM_CELL)
    end
  end
  rows = (n + EM_COLS - 1) / EM_COLS
  if rows > EM_ROWS
    len = EM_ROWS * EM_CELL
    b = imax(len * EM_ROWS / rows, 24)
    rrect(x + CL_W - 7, gy + (len - b) * ems(2) / (rows - EM_ROWS), 3, b, pk(1, ink, 90))
  end
  ; the name of the one the pointer or the keys are on
  if n == 0
    k = AT_EM_NONE
    if ems(4) == 0
      k = AT_EM_FRESH
    end
    dkc(F_BODY, x, CL_W, gy + 110, k, th_muted())
  else
    j = ems(1)
    dx = gget(G_MX) - gx
    dy = gget(G_MY) - gy
    if dx u< EM_COLS * EM_CELL
      if dy u< EM_ROWS * EM_CELL
        i = f + dy / EM_CELL * EM_COLS + dx / EM_CELL
        if i < n
          j = i
        end
      end
    end
    t = static ASSETS
    p = em_pack(A_EMOW, l.u32[j] * 2)
    e = 0
    while t[p + e] != 124
      e += 1
    end
    s = slice t p e
    dtf(F_SMALL, x + 20, y + h - 36, s, fit(CL_W - 40, th_muted()))
  end
  cw_set(was)
endfn
fn em_click id:i64 -> i64
  if either(id, UX_BLOCK, UX_EMQ) != 0
    ret 1
  end
  if id == UX_EMC
    cl_toggle()
    ret 1
  end
  a = id - UX_EM
  if a u< EM_COLS * EM_ROWS
    em_pick(ems(2) * EM_COLS + a)
    ret 1
  end
  a = id - UX_EMG
  if a u<= KEY_GROUPS
    em_group(a)
    ret 1
  end
  ov_close()
  ret 1
endfn
fn em_move by:i64
  to = ems(1) + by
  if to u< ems(0)
    ems_set(1, to)
  end
  em_see()
endfn
fn em_wheel by:i64
  rows = (ems(0) + EM_COLS - 1) / EM_COLS
  f = clamp(ems(2) - by, 0, imax(rows - EM_ROWS, 0))
  ems_set(2, f)
  ems_set(1, clamp(ems(1), f * EM_COLS, imin((f + EM_ROWS) * EM_COLS, ems(0)) - 1))
endfn
fn em_key c:i64 mods:i64 -> i64
  if c == 10
    ; the other code of Enter
    c = 13
  end
  if c == 27
    ov_close()
    ret 1
  end
  if c == 13
    em_pick(ems(1))
    ret 1
  end
  if c == 9
    ; the next group, or with Shift the one before
    g = ems(3) + 1
    if mods & 8 != 0
      g = ems(3) + KEY_GROUPS
    end
    em_group(g % (KEY_GROUPS + 1))
    ret 1
  end
  if mods & 12 == 0
    if c == 200
      em_move(0 - 1)
      ret 1
    end
    if c == 201
      em_move(1)
      ret 1
    end
    if c == 202
      em_move(0 - EM_COLS)
      ret 1
    end
    if c == 203
      em_move(EM_COLS)
      ret 1
    end
  end
  q = static EMQ
  n = ems(4)
  em_swap()
  ln_mods(mods)
  was = ln_sum(q, n)
  m = ln_edit(q, n, 30, c)
  new = ln_sum(q, m)
  em_swap()
  ems_set(4, m)
  if (was ^ new) | (m ^ n) != 0
    em_list()
  end
  ret 1
endfn
