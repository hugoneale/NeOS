; shell/carry.p (compact P-Type): carrying files with the mouse from one place to another, inside an app or between two.
; An app says in every picture which of its areas can be picked up from and which take files (carry_area). When the button goes down on the
; first kind and the pointer moves, the app is asked what is carried (apps_carry); it picks the files (fop_pick) and says so (carry_give).
; Where the button comes up, the app there hears which of its areas it was (apps_drop) and asks for the files (fop_picked), so
; an app learns of files only when the user let them go over it, and what it may do with them is what it may do with any file.
; Nothing is moved here. Escape lets go of them.
; Text and pictures are carried too. The app that has them puts them on the clipboard while the button is held and says so (carry_clip);
; where they are let go they are pasted: the shell presses there, so that the line of text has the caret where the pointer is, and sends
; Ctrl+V. Text can be let go over every line that takes text (its pointer is the text one, shell/cursor.p); pictures over what says that
; it takes them (8). One that says 16 takes all of it, and hears where it is on the way: its click with phase 4, and 5 when they have left.
static CYT 6152         ; the areas of this picture: how many, then key x y w h what (1 picked up from, 2 takes files, 4 all of a list, 8 a place for pictures, 16 hears of it) each
static CY 128
const CY_MAX 128
; CY: 0 nothing, 1 the app was asked, 2 files are carried, 3 what is on the clipboard; 11 1 over a place where it can be pasted, 12 the place that
; hears of it, 13 14 where it was told last; 1 its window, 2 the file under the pointer, 3 how many, 4 the area below that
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
  cy_set(11, 0)
  cy_tell(0, 0, 0)
  if ov(0) != OV_CLIPS
    cp_rest()
  end
endfn

; area k (window << 12 | id, or 0) has what is carried over it
fn cy_tell k:i64 x:i64 y:i64
  was = cy(12)
  cy_set(12, k)
  if was != k
    if was != 0
      if wget(was >> 12, W_USED) != 0
        apps_drag(was >> 12, 5 << 12 | (was & 4095), x, y)
      end
    end
    cy_set(13, 0 - 99)
  end
  if k == 0
    ret
  end
  dx = x - cy(13)
  dy = y - cy(14)
  if dx * dx + dy * dy < 9
    ret
  end
  cy_set(13, x)
  cy_set(14, y)
  apps_drag(k >> 12, 4 << 12 | (k & 4095), x, y)
endfn

; 1 when what is carried (files, or the clipboard) can be pasted at the pointer
fn cy_place x:i64 y:i64 -> i64
  told = 0
  hit = wm_hit(x, y)
  r = 0
  if hit & 255 == H_BODY
    if hit >> 8 != cy(1)
      pic = 0
      if cy(0) == 3
        if clip_kind() == 1
          pic = 1
        end
      end
      if cur_at(x, y) == CU_TEXT
        ; a line of text has no use for a picture
        r = 1 - pic
      end
      if pic != 0
        if cy_at(x, y, 8) != 0
          r = 1
        end
      end
      o = cy_at(x, y, 16)
      if o != 0
        r = 1
        t = static CYT
        told = t.u64[o]
      end
    end
  end
  cy_tell(told, x, y)
  ret r
endfn

; the app in window win has put on the clipboard what its user is dragging: it hangs at the pointer from now on
fn carry_clip win:i64
  if gget(G_BTN) == 0
    ret
  end
  k = gget(G_PRESS)
  if k != 0
    if k >> 12 != win
      ret
    end
  else
    if cy(1) != win
      ret
    end
  end
  if cy(0) > 1
    ret
  end
  gset(G_PRESS, 0)
  ux_undrag()
  cl_take()
  cy_set(0, 3)
  cy_set(1, win)
  cy_set(4, 0)
  cy_set(11, 0)
endfn

; ---------------------------------------------------------------- pasting at a place
; CYP: 0 nothing, 1 waits for what was chosen to be copied, 2 the place is to be pressed, 3 to be pasted; 1 2 where; 3 when that began;
; 4 the clipboard's count then; 5 1 when it is a line of text, which is pressed
static CYP 64
fn cy_paste st:i64 x:i64 y:i64 text:i64
  p = static CYP
  c = static UDCC
  p.u64[0] = st
  p.u64[1] = x
  p.u64[2] = y
  p.u64[3] = gget(G_TICK)
  p.u64[4] = c.u64[0]
  p.u64[5] = text
endfn
fn cy_tick
  p = static CYP
  st = p.u64[0]
  if st == 0
    ret
  end
  c = static UDCC
  n = gget(G_TICK) - p.u64[3]
  x = p.u64[1]
  y = p.u64[2]
  if gget(G_BTN) != 0
    ; the user is pressing something meanwhile
    p.u64[0] = 0
    ret
  end
  if st == 1
    if c.u64[0] == p.u64[4]
      if n < 10
        ret
      end
    end
    cl_take()
    st = 2
  end
  if st == 2
    hit = wm_hit(x, y)
    p.u64[0] = 0
    if hit & 255 != H_BODY
      ret
    end
    if p.u64[5] != 0
      mx = gget(G_MX)
      my = gget(G_MY)
      shell_down(x, y)
      shell_up(x, y)
      gset(G_MX, mx)
      gset(G_MY, my)
    else
      wm_raise(hit >> 8)
    end
    p.u64[0] = 3
    p.u64[3] = gget(G_TICK)
    ret
  end
  if n > 0
    p.u64[0] = 0
    shell_key(118, 4)
  end
endfn
; the middle button over a line of text: what is chosen in the window in front is pasted there, as on Linux. 1 when it was one
fn cy_middle x:i64 y:i64 -> i64
  hit = wm_hit(x, y)
  if hit & 255 != H_BODY
    ret 0
  end
  if cur_at(x, y) != CU_TEXT
    ret 0
  end
  f = gget(G_FOCUS)
  st = 2
  m = 4
  if f != 0
    ; Ctrl+C stops what runs in the Terminal, so there it is its own key for copying
    if wget(f, W_APP) == A_TERM
      m = 12
    end
    st = 1
  end
  cy_paste(st, x, y, 1)
  if st == 1
    ; 32: only what is chosen, for an app that would else copy more
    shell_key(99, m | 32)
  end
  ret 1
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
  if cy(0) == 1
    ret 1
  end
  cy_set(4, 0)
  cy_set(11, cy_place(x, y))
  if cy(0) == 3
    ret 1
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
  put = cy(11)
  from = cy(1)
  many = cy(3)
  cy_drop_all()
  if o != 0
    put = 0
  end
  if put != 0
    if st == 2
      if files_clip(from, many) == 0
        ret 1
      end
    end
    text = 0
    if cur_at(x, y) == CU_TEXT
      text = 1
    end
    cy_paste(2, x, y, text)
    ret 1
  end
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
  if cy(0) < 2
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
  if cy(0) == 3
    was = pm_cover(pm_kind(PK_COPY))
    cy_ghost()
    was = pm_cover(was)
    ret
  end
  ino = cy(2)
  if vget(ino, V_KIND) == 0
    ret
  end
  if cy(11) > cy(4)
    cy_label(imin(gget(G_MX) + 14, gget(G_W) - 240), imin(gget(G_MY) + 60, gget(G_H) - 44))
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
  if pm_kind(PK_FILE) != 0
    w = 150
  end
  x = imin(gget(G_MX) + 14, gget(G_W) - w - 58)
  y = imin(gget(G_MY) + 16, gget(G_H) - 44)
  edged(x, y, w + 52, 38, 10)
  files_pic(ino, x + 9, y + 8, 22)
  was = pm_cover(pm_kind(PK_FILE))
  dtf(F_SMALL, x + 39, y + 10, s, fit(w, th_ink()))
  was = pm_cover(was)
endfn
static CYN 96
; the words under what is carried where it can be let go
fn cy_label x:i64 y:i64
  w = dkw(F_SMALL, AT_CL_PUT) + 42
  rrect(x, y, w, 30, pk(8, th_acc(), 256))
  ic(83, x + 9, y + 7, 16, 0xffffff)
  dk(F_SMALL, x + 31, y + 6, AT_CL_PUT, 0xffffff)
endfn
; what is on the clipboard, at the pointer: the picture small, or the first words
fn cy_ghost
  x = gget(G_MX) + 14
  y = gget(G_MY) + 16
  h = 38
  n = clip_pic_no()
  if n != 0
    x = imin(x, gget(G_W) - 146)
    y = imin(y, gget(G_H) - 130)
    h = 88
    rrect(x + 1, y + 4, 136, 88, pk(12, 0x30121a, 60))
    rrect(x, y, 136, 88, pk(12, 0xffffff, 256))
    i = cp_find(n)
    if i >= 0
      cp_draw(cl_at(i), 0, x + 4, y + 4)
    end
  else
    t = static CLIP
    b = static CYN
    m = imin(clip_len(), 60)
    m = u8_fit(t, m, 60)
    for i 0 m
      c = t[i]
      if c < 32
        c = 32
      end
      b[i] = c
    end
    s = slice b 0 m
    w = imin(tbuf_w(F_SMALL, s), 260)
    if pm_kind(PK_COPY) != 0
      w = 150
    end
    x = imin(x, gget(G_W) - w - 40)
    y = imin(y, gget(G_H) - 88)
    edged(x, y, w + 24, 38, 10)
    dtf(F_SMALL, x + 12, y + 10, s, fit(w, th_ink()))
  end
  if cy(11) != 0
    cy_label(x, y + h + 8)
  end
endfn
