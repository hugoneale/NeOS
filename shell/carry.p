; shell/carry.p (compact P-Type): carrying files with the mouse from one place to another, inside an app or between two.
; An app says in every picture which of its areas can be picked up from and which take files (carry_area). When the button goes down on the
; first kind and the pointer moves, the app is asked what is carried (apps_carry); it picks the files (fop_pick) and says so (carry_give).
; Where the button comes up, the app there hears which of its areas it was (apps_drop) and asks for the files (fop_picked), so
; an app learns of files only when the user let them go over it, and what it may do with them is what it may do with any file.
; Nothing is moved here. Escape lets go of them.
static CYT 6152         ; the areas of this picture: how many, then key x y w h what (1 picked up from, 2 takes files, 4 all of a list) each
static CY 128
const CY_MAX 128
; CY: 0 nothing, 1 the app was asked, 2 files are carried; 1 its window, 2 the file under the pointer, 3 how many, 4 the area below that
; takes them (its place in this table: 5 key 6 x 7 y 8 w 9 h 10 what), 0 for none
fn cy k:i64 -> i64
  c = static CY
  ret c.u64[k]
endfn
fn cy_set k:i64 v:i64
  c = static CY
  c.u64[k] = v
endfn

fn cy_clear
  t = static CYT
  t.u64[0] = 0
endfn

; k = window << 12 | id
fn cy_area k:i64 x:i64 y:i64 w:i64 h:i64 what:i64
  t = static CYT
  n = t.u64[0]
  if n >= CY_MAX
    ret
  end
  o = n * 6 + 1
  t.u64[o] = k
  t.u64[o + 1] = x
  t.u64[o + 2] = y
  t.u64[o + 3] = w
  t.u64[o + 4] = h
  t.u64[o + 5] = what
  t.u64[0] = n + 1
endfn

; the area of the window at the pointer that does this, the last one drawn: its place in CYT, or 0
fn cy_at x:i64 y:i64 what:i64 -> i64
  hit = wm_hit(x, y)
  if hit & 255 != H_BODY
    ret 0
  end
  win = hit >> 8
  t = static CYT
  n = t.u64[0]
  r = 0
  for i 0 n
    o = i * 6 + 1
    if t.u64[o] >> 12 == win
      if t.u64[o + 5] & what != 0
        if x - t.u64[o + 1] u< t.u64[o + 3]
          if y - t.u64[o + 2] u< t.u64[o + 4]
            r = o
          end
        end
      end
    end
  end
  ret r
endfn

fn cy_drop_all
  cy_set(0, 0)
  cy_set(4, 0)
endfn

; the button is down and the pointer moves: 1 when files are being carried
fn cy_move x:i64 y:i64 -> i64
  if cy(0) == 0
    if gget(G_DRAG) + gget(G_MENU) + gget(G_START) != 0
      ret 0
    end
    if gget(G_PRESS) == 0
      ret 0
    end
    dx = x - gget(G_PX)
    dy = y - gget(G_PY)
    if dx * dx + dy * dy < 50
      ret 0
    end
    o = cy_at(gget(G_PX), gget(G_PY), 1)
    if o == 0
      ret 0
    end
    t = static CYT
    k = t.u64[o]
    if k != gget(G_PRESS)
      ret 0
    end
    gset(G_PRESS, 0)
    cy_set(0, 1)
    cy_set(1, k >> 12)
    cy_set(4, 0)
    apps_carry(k >> 12, k & 4095)
  end
  o = cy_at(x, y, 2)
  cy_set(4, o)
  if o != 0
    t = static CYT
    for i 0 6
      cy_set(5 + i, t.u64[o + i])
    end
  end
  ret 1
endfn

; the app says what is carried: file ino and n - 1 more
fn carry_give win:i64 ino:i64 n:i64
  if cy(0) != 1
    ret
  end
  if cy(1) != win
    ret
  end
  if vget(ino, V_KIND) == 0
    ret
  end
  cy_set(2, ino)
  cy_set(3, clamp(n, 1, 8192))
  cy_set(0, 2)
endfn

; the button came up: 1 when that was the end of carrying
fn cy_up x:i64 y:i64 -> i64
  st = cy(0)
  if st == 0
    ret 0
  end
  r = cy_move(x, y)
  o = cy(4)
  k = cy(5)
  cy_drop_all()
  if st == 2
    if ts_files(x, y, cy(1), cy(3)) != 0
      ret 1
    end
    if o != 0
      fop_offer(cy(1), cy(3))
      apps_drop(k >> 12, k & 4095, gget(G_CMODS))
    end
  end
  ret 1
endfn

; a key: Escape lets go
fn cy_key c:i64 -> i64
  if cy(0) == 0
    ret 0
  end
  if c == 27
    cy_drop_all()
    ret 1
  end
  ret 0
endfn

; over everything but the pointer: what takes the files is lit, and what is carried hangs at the pointer
fn cy_draw
  if cy(0) != 2
    ret
  end
  ; the button came up where nobody told us
  if gget(G_BTN) == 0
    cy_drop_all()
    ret
  end
  if cy(4) != 0
    a = 70
    show = 1
    if cy(10) & 4 != 0
      ; a whole list is lit only when the files come from elsewhere
      a = 24
      if cy(5) >> 12 == cy(1)
        show = 0
      end
    end
    if show != 0
      rrect(cy(6), cy(7), cy(8), cy(9), pk(8, th_acc(), a))
    end
  end
  ino = cy(2)
  if vget(ino, V_KIND) == 0
    ret
  end
  b = static CYN
  n = vfs_name(ino, b)
  if cy(3) > 1
    b[n] = 32
    b[n + 1] = 43
    n = uw_utoa(b, n + 2, cy(3) - 1)
  end
  s = slice b 0 n
  w = imin(tbuf_w(F_SMALL, s), 220)
  x = imin(gget(G_MX) + 14, gget(G_W) - w - 58)
  y = imin(gget(G_MY) + 16, gget(G_H) - 44)
  edged(x, y, w + 52, 38, 10)
  files_pic(ino, x + 9, y + 8, 22)
  was = pm_cover(pm_kind(PK_FILE))
  dtf(F_SMALL, x + 39, y + 10, s, fit(w, th_ink()))
  was = pm_cover(was)
endfn
static CYN 96
