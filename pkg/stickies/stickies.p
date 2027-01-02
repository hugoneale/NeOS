; pkg/stickies: Sticky Notes. A board of small coloured notes. Click one and type; New note (Ctrl+N) starts one, the dots give it
; a colour, Delete takes it away and Ctrl+Z brings the last one back. Tab goes to the next note, Esc lets go of it.
; They are kept in Documents/Sticky notes.txt a moment after the last key: a line "== yellow" starts a note, the lines after it are
; its words, so the Editor can read and change them too.
const STK_SEL 0       ; the chosen note + 1, 0 none
const STK_CUR 1       ; the caret in it
const STK_TOP 2       ; the first row of notes that shows
const STK_MSG 3
const STK_MSGT 4
const STK_COLS 5      ; set by stk_draw: notes in a row, rows that show, the width of the words in a note
const STK_VIS 6
const STK_TW 7
const STK_LTOP 8      ; the first line of the chosen note that shows
const STK_MAX 24
const STK_CAP 600
const STK_SLOT 640
; STK_G: 0 how many notes, 1 read once, 2 the file as it was read, 3 ticks until it is kept (0 kept), 4 a deleted note waits in slot 24
static STK_G 64
static STK_T 16000     ; the words: 640 bytes a note, and one more for the note that was deleted last
static STK_M 400       ; for each: its length, its colour
static STK_B 16384     ; the file

fn stk_g k:i64 -> i64
  t = static STK_G
  ret t.u64[k]
endfn
fn stk_gset k:i64 v:i64
  t = static STK_G
  t.u64[k] = v
endfn
fn stk_len i:i64 -> i64
  t = static STK_M
  ret t.u64[i * 2]
endfn
fn stk_col i:i64 -> i64
  t = static STK_M
  ret t.u64[i * 2 + 1]
endfn
fn stk_set i:i64 n:i64 col:i64
  t = static STK_M
  t.u64[i * 2] = n
  t.u64[i * 2 + 1] = col
endfn

fn stk_say win:i64 k:i64
  as_set(win, STK_MSG, k)
  as_set(win, STK_MSGT, 100)
endfn

; ---------------------------------------------------------------- the file
; the colour a header line names: b[p..e) is what follows "== "
fn stk_colour b:buf p:i64 e:i64 -> i64
  a = static ATB
  m = e - p
  s = slice b p m
  for c 0 6
    n = atext(AT_STK_C0 + c)
    t = slice a 0 n
    if uw_eq(s, m, t, n) != 0
      ret c
    end
  end
  ret 0
endfn

fn stk_parse n:i64
  b = static STK_B
  t = static STK_T
  cnt = 0
  cur = 0 - 1
  p = 0
  while p < n
    e = evd_eol(b, n, p)
    head = 0
    if e - p >= 3
      if b[p] == 61
        if b[p + 1] == 61
          if b[p + 2] == 32
            head = 1
          end
        end
      end
    end
    if head != 0
      cur = 0 - 1
      if cnt < STK_MAX
        cur = cnt
        cnt += 1
        stk_set(cur, 0, stk_colour(b, p + 3, e))
      end
    else
      ; words before the first header are a note too
      if cur < 0
        if e > p
          if cnt < STK_MAX
            cur = cnt
            cnt += 1
            stk_set(cur, 0, 0)
          end
        end
      end
      if cur >= 0
        m = stk_len(cur)
        at = cur * STK_SLOT
        q = p
        ; a line of words that began with == was kept with a space before it
        if e - p >= 3
          if b[p] == 32
            if b[p + 1] == 61
              if b[p + 2] == 61
                q = p + 1
              end
            end
          end
        end
        if m > 0
          if m < STK_CAP
            t[at + m] = 10
            m += 1
          end
        end
        while q < e
          if m < STK_CAP
            t[at + m] = b[q]
            m += 1
          end
          q += 1
        end
        stk_set(cur, m, stk_col(cur))
      end
    end
    p = e + 1
  end
  ; the line breaks a note ends with are the file's, not the note's
  for i 0 cnt
    m = stk_len(i)
    while m > 0
      if t[i * STK_SLOT + m - 1] != 10
        break
      end
      m -= 1
    end
    stk_set(i, m, stk_col(i))
  end
  stk_gset(0, cnt)
endfn

fn stk_read
  ino = evd_path(AT_STK_PATH)
  b = static STK_B
  n = evd_load(ino, b, 16384)
  stk_parse(n)
  stk_gset(1, 1)
  stk_gset(2, evd_ver(ino))
  stk_gset(3, 0)
endfn

; the notes as the file holds them, into STK_B; returns the length
fn stk_pack -> i64
  b = static STK_B
  t = static STK_T
  a = static ATB
  n = 0
  cnt = stk_g(0)
  for i 0 cnt
    b[n] = 61
    b[n + 1] = 61
    b[n + 2] = 32
    n += 3
    m = atext(AT_STK_C0 + stk_col(i))
    for k 0 m
      b[n + k] = a[k]
    end
    n += m
    b[n] = 10
    n += 1
    m = stk_len(i)
    at = i * STK_SLOT
    for k 0 m
      c = t[at + k]
      start = 0
      if k == 0
        start = 1
      else
        if t[at + k - 1] == 10
          start = 1
        end
      end
      if start != 0
        if c == 61
          if k + 1 < m
            if t[at + k + 1] == 61
              b[n] = 32
              n += 1
            end
          end
        end
      end
      b[n] = c
      n += 1
    end
    b[n] = 10
    n += 1
  end
  ret n
endfn

fn stk_write win:i64
  stk_gset(3, 0)
  ino = evd_make(AT_STK_PATH, AT_STK_DIR, AT_STK_FILE, VKIND_FILE)
  n = stk_pack()
  b = static STK_B
  if evd_save(ino, b, n) == 0
    stk_say(win, AT_STK_NOROOM)
    ret
  end
  stk_gset(2, evd_ver(ino))
endfn

fn stk_touch
  stk_gset(3, 20)
endfn

; ---------------------------------------------------------------- the notes
fn stk_new win:i64
  cnt = stk_g(0)
  if cnt >= STK_MAX
    stk_say(win, AT_STK_MANY)
    ret
  end
  col = 0
  if cnt > 0
    col = (stk_col(cnt - 1) + 1) % 6
  end
  stk_set(cnt, 0, col)
  stk_gset(0, cnt + 1)
  as_set(win, STK_SEL, cnt + 1)
  as_set(win, STK_CUR, 0)
  as_set(win, STK_LTOP, 0)
  stk_touch()
endfn

; copy note `from` to note `to`: its words, length and colour
fn stk_move from:i64 to:i64
  t = static STK_T
  m = stk_len(from)
  for k 0 m
    t[to * STK_SLOT + k] = t[from * STK_SLOT + k]
  end
  stk_set(to, m, stk_col(from))
endfn

fn stk_delete win:i64
  i = as_get(win, STK_SEL) - 1
  if i < 0
    stk_say(win, AT_STK_PICK)
    ret
  end
  cnt = stk_g(0)
  stk_move(i, STK_MAX)
  stk_gset(4, 1)
  last = cnt - 1
  for k i last
    stk_move(k + 1, k)
  end
  stk_gset(0, cnt - 1)
  as_set(win, STK_SEL, 0)
  stk_touch()
  stk_say(win, AT_STK_GONE)
endfn

fn stk_undo win:i64
  if stk_g(4) == 0
    ret
  end
  cnt = stk_g(0)
  if cnt >= STK_MAX
    stk_say(win, AT_STK_MANY)
    ret
  end
  stk_move(STK_MAX, cnt)
  stk_gset(0, cnt + 1)
  stk_gset(4, 0)
  as_set(win, STK_SEL, cnt + 1)
  as_set(win, STK_CUR, stk_len(cnt))
  stk_touch()
  stk_say(win, AT_STK_BACK)
endfn

; the words and the caret of the chosen note as apps/line.p wants them: before a key, and after the caret was moved here
fn stk_join win:i64
  i = as_get(win, STK_SEL) - 1
  if i < 0
    ret
  end
  t = static STK_T
  at = i * STK_SLOT
  s = slice t at STK_SLOT
  ln_join(s, stk_len(i), imin(as_get(win, STK_CUR), stk_len(i)))
endfn
fn stk_went win:i64
  i = as_get(win, STK_SEL) - 1
  if i < 0
    ret
  end
  t = static STK_T
  at = i * STK_SLOT
  s = slice t at STK_SLOT
  ln_go(s, stk_len(i), as_get(win, STK_CUR))
endfn
; a key that is the text's, or a new line (10); a letter starts a note when none is chosen
fn stk_type win:i64 c:i64
  if as_get(win, STK_SEL) == 0
    if c < 200
      if c != 8
        stk_new(win)
      end
    end
    if as_get(win, STK_SEL) == 0
      ret
    end
  end
  i = as_get(win, STK_SEL) - 1
  t = static STK_T
  at = i * STK_SLOT
  s = slice t at STK_SLOT
  m = stk_len(i)
  stk_join(win)
  was = ln(4)
  k = ln_area(s, m, STK_CAP, c)
  as_set(win, STK_CUR, ln(1))
  if ln(4) != was
    stk_set(i, k, stk_col(i))
    stk_touch()
  else
    if m >= STK_CAP
      if c < 127
        stk_say(win, AT_STK_FULL)
      end
    end
  end
endfn

; the caret a line up (d -1) or down (1)
fn stk_vert win:i64 d:i64
  i = as_get(win, STK_SEL) - 1
  if i < 0
    ret
  end
  t = static STK_T
  at = i * STK_SLOT
  m = stk_len(i)
  s = slice t at m
  lines = evd_wrap(s, m, F_SMALL, as_get(win, STK_TW))
  cur = as_get(win, STK_CUR)
  l = evd_line(cur, lines)
  j = l + d
  if j < 0
    as_set(win, STK_CUR, 0)
    ret
  end
  if j >= lines
    as_set(win, STK_CUR, m)
    ret
  end
  p = evd_ls(l)
  k = cur - p
  u = slice s p k
  px = dtw(F_SMALL, u)
  as_set(win, STK_CUR, evd_near(s, m, j, F_SMALL, px))
endfn

fn stk_copy win:i64
  i = as_get(win, STK_SEL) - 1
  if i < 0
    stk_say(win, AT_STK_PICK)
    ret
  end
  m = stk_len(i)
  if m > 0
    t = static STK_T
    at = i * STK_SLOT
    s = slice t at m
    clip_set(s)
    stk_say(win, AT_STK_COPIED)
  end
endfn

fn stk_init win:i64
  for k 0 12
    as_set(win, k, 0)
  end
  stk_read()
endfn

fn stk_leave win:i64
  if stk_g(3) != 0
    stk_write(win)
  end
endfn

fn stk_unsaved win:i64 -> i64
  if stk_g(3) != 0
    ret 1
  end
  ret 0
endfn

fn stk_tick win:i64
  t = as_get(win, STK_MSGT)
  if t > 0
    as_set(win, STK_MSGT, t - 1)
  end
  d = stk_g(3)
  if d == 1
    stk_write(win)
  end
  if d > 1
    stk_gset(3, d - 1)
  end
  ; changed from somewhere else (the Editor) while nothing here waits to be kept
  if d == 0
    if evd_ver(evd_path(AT_STK_PATH)) != stk_g(2)
      stk_read()
      if as_get(win, STK_SEL) > stk_g(0)
        as_set(win, STK_SEL, 0)
      end
    end
  end
endfn

fn stk_key win:i64 c:i64 mods:i64
  i = as_get(win, STK_SEL) - 1
  cur = as_get(win, STK_CUR)
  if mods & 4 != 0
    if c == 110
      stk_new(win)
    end
    if c == 122
      stk_undo(win)
    end
    if c == 99
      ; what is selected, else the whole note
      stk_join(win)
      if ln_sel() == 0
        stk_copy(win)
        ret
      end
    end
  end
  if c == 27
    as_set(win, STK_SEL, 0)
    ret
  end
  if c == 9
    cnt = stk_g(0)
    if cnt > 0
      nx = (i + 1) % cnt
      as_set(win, STK_SEL, nx + 1)
      as_set(win, STK_CUR, stk_len(nx))
      as_set(win, STK_LTOP, 0)
    end
    ret
  end
  if c == 13
    stk_type(win, 10)
  end
  if ln_takes(c) != 0
    stk_type(win, c)
    ret
  end
  if i < 0
    ret
  end
  if c == 202
    stk_join(win)
    stk_vert(win, 0 - 1)
    stk_went(win)
  end
  if c == 203
    stk_join(win)
    stk_vert(win, 1)
    stk_went(win)
  end
endfn

; a click on the words of note i at (x, y); nx ny is where its words start on the screen
fn stk_place win:i64 i:i64 xy:i64 nxy:i64
  t = static STK_T
  at = i * STK_SLOT
  m = stk_len(i)
  s = slice t at m
  lines = evd_wrap(s, m, F_SMALL, as_get(win, STK_TW))
  top = 0
  if as_get(win, STK_SEL) == i + 1
    top = as_get(win, STK_LTOP)
  end
  l = top + ((xy & 65535) - (nxy & 65535)) / 20
  as_set(win, STK_SEL, i + 1)
  if l < 0
    l = 0
  end
  if l >= lines
    as_set(win, STK_CUR, m)
  else
    as_set(win, STK_CUR, evd_near(s, m, l, F_SMALL, (xy >> 16) - (nxy >> 16)))
  end
  stk_went(win)
endfn

fn stk_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    stk_new(win)
  end
  if hit == 2
    stk_delete(win)
  end
  if hit == 3
    stk_copy(win)
  end
  if hit == 4
    as_set(win, STK_TOP, imax(as_get(win, STK_TOP) - 1, 0))
    as_set(win, STK_SEL, 0)
  end
  if hit == 5
    as_set(win, STK_TOP, as_get(win, STK_TOP) + 1)
    as_set(win, STK_SEL, 0)
  end
  if hit >= 10
    if hit < 16
      i = as_get(win, STK_SEL) - 1
      if i >= 0
        stk_set(i, stk_len(i), hit - 10)
        stk_touch()
      else
        stk_say(win, AT_STK_PICK)
      end
    end
  end
  if hit >= 100
    if hit < 100 + STK_MAX
      i = hit - 100
      if i < stk_g(0)
        cols = imax(as_get(win, STK_COLS), 1)
        r = i / cols - as_get(win, STK_TOP)
        ; where the words of that note start: as stk_draw places them
        nx = as_get(win, 10) + i % cols * 260 + 14
        ny = as_get(win, 11) + r * 232 + 30
        if as_get(win, STK_SEL) != i + 1
          as_set(win, STK_LTOP, 0)
        end
        stk_place(win, i, x << 16 | y, nx << 16 | ny)
      end
    end
  end
  if hit == 0
    as_set(win, STK_SEL, 0)
  end
endfn

; the paper of colour c: k 0 the sheet, 1 its top edge, 2 a dot to choose it by
fn stk_paper c:i64 k:i64 -> i64
  v = 0xfff2a8
  d = 0xf3de7a
  if c == 1
    v = 0xffd3de
    d = 0xf2a9bd
  end
  if c == 2
    v = 0xcfe5ff
    d = 0x9cc6f2
  end
  if c == 3
    v = 0xd3f1c6
    d = 0xa3d990
  end
  if c == 4
    v = 0xe5d8ff
    d = 0xc2a8f0
  end
  if c == 5
    v = 0xe9e6e2
    d = 0xc9c3bc
  end
  if k == 0
    ret v
  end
  ret d
endfn

; note i at (x, y), 244 by 216
fn stk_note win:i64 i:i64 x:i64 y:i64
  t = static STK_T
  sel = 0
  if as_get(win, STK_SEL) == i + 1
    sel = 1
  end
  c = stk_col(i)
  ink = 0x2b2420
  rrect(x + 2, y + 4, 244, 216, pk(6, 0x30121a, 30))
  if sel != 0
    rrect(x - 3, y - 3, 250, 222, pk(8, th_acc(), 256))
  end
  rrect(x, y, 244, 216, pk(5, stk_paper(c, 0), 256))
  rrect(x, y, 244, 18, pk(5, stk_paper(c, 1), 256))
  rrect(x, y + 10, 244, 8, pk(0, stk_paper(c, 1), 256))
  m = stk_len(i)
  at = i * STK_SLOT
  s = slice t at m
  tw = 216
  as_set(win, STK_TW, tw)
  lines = evd_wrap(s, m, F_SMALL, tw)
  vis = 9
  top = 0
  cl = 0
  cur = imin(as_get(win, STK_CUR), m)
  if sel != 0
    cl = evd_line(cur, lines)
    top = uw_scroll_to(as_get(win, STK_LTOP), cl, vis, lines)
    as_set(win, STK_LTOP, top)
  end
  has = 0
  if sel != 0
    has = ln_has(s, m, cur)
  end
  for r 0 vis
    l = top + r
    if l < lines
      p = evd_ls(l)
      k = evd_le(s, m, l) - p
      a = at + p
      u = slice t a k
      ly = y + 30 + r * 20
      if has != 0
        ln_mark(F_SMALL, (x + 14) << 16 | (ly - 1), 20, u, p)
      end
      wd = dt(F_SMALL, x + 14, ly, u, ink)
      if sel != 0
        if l == cl
          if (gget(G_TICK) / 18) % 2 == 0
            k = cur - p
            u = slice t a k
            rrect(x + 14 + dtw(F_SMALL, u), ly, 2, 18, pk(1, ink, 256))
          end
        end
      end
    end
  end
  if m == 0
    if sel == 0
      dk(F_SMALL, x + 14, y + 30, AT_STK_HINT, 0x8a7f74)
    end
  end
  hit(100 + i, x, y, 244, 216)
  cur_area(x, y + 18, 244, 198, CU_TEXT)
endfn

; an arrow up or down in an 18 pixel box
fn stk_arrow x:i64 y:i64 down:i64 col:i64
  ic_at(x, y, 18, col)
  if down != 0
    ic_l(5, 9, 12, 16)
    ic_l(12, 16, 19, 9)
  else
    ic_l(5, 15, 12, 8)
    ic_l(12, 8, 19, 15)
  end
endfn

; where everything is (apps/frame.p): the tools with 3 the colours and 4 what it has to say, and 1 the board
fn stk_tree win:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 0)
  i = fm_tools()
  el_pad(i, 4, 3, 2)
  i = fm_tool(1, 132, 28 << 16 | AT_STK_NEW)
  i = fm_part(3, 206, 206, 36)
  i = fm_tool(3, 90, 29 << 16 | AT_STK_COPY)
  el(i, EC_RANK, 4)
  i = fm_tool(2, 102, 31 << 16 | AT_STK_DEL)
  i = fm_part(4, 84, 120, 36)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 5)
  el_close()
  i = fm_part(1, 200, 600, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
endfn
fn stk_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  cnt = stk_g(0)
  sel = as_get(win, STK_SEL) - 1
  stk_tree(win)
  fm_solve(A_STICKIES, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_STICKIES, win)
  if sel < 0
    fm_off(3, T_W_NONOTE)
    fm_off(2, T_W_NONOTE)
  end
  ; the colours
  i = fm_at(3)
  if fm_w(i) != 0
    top = fm_y(i)
    for c 0 6
      cx = fm_x(i) + 3 + c * 34
      if sel >= 0
        if stk_col(sel) == c
          rrect(cx - 3, top + 3, 30, 30, pk(15, ink, 256))
          rrect(cx - 1, top + 5, 26, 26, pk(13, th_card(), 256))
        end
      end
      rrect(cx + 1, top + 7, 22, 22, pk(11, stk_paper(c, 1), 256))
      rrect(cx + 3, top + 9, 18, 18, pk(9, stk_paper(c, 0), 256))
      hit(10 + c, cx - 3, top + 3, 30, 30)
    end
    if sel < 0
      ux_off(fm_x(i), top, fm_w(i), 36, T_W_NONOTE)
    end
  end
  i = fm_at(4)
  mx = fm_x(i) + fm_w(i)
  mw = fm_w(i)
  my = fm_y(i)
  if as_get(win, STK_MSGT) > 0
    if mw != 0
      dkr(F_SMALL, mx, my + 9, as_get(win, STK_MSG), mut)
    end
  end
  i = fm_at(1)
  top = fm_y(i) - 48
  sep(x + 1, top + 47, w - 2)
  ; the board
  bx = fm_x(i) + 22
  by = top + 64
  cols = imax((fm_w(i) - 44 + 16) / 260, 1)
  vis = imax((fm_y(i) + fm_h(i) - 8 - by) / 232, 1)
  rows = (cnt + cols - 1) / cols
  as_set(win, STK_COLS, cols)
  as_set(win, STK_VIS, vis)
  rt = as_get(win, STK_TOP)
  if sel >= 0
    rt = uw_scroll_to(rt, sel / cols, vis, rows)
  end
  rt = clamp(rt, 0, imax(rows - vis, 0))
  as_set(win, STK_TOP, rt)
  as_set(win, 10, bx)
  as_set(win, 11, by)
  for i 0 cnt
    r = i / cols - rt
    if r >= 0
      if r < vis
        stk_note(win, i, bx + i % cols * 260, by + r * 232)
      end
    end
  end
  if cnt == 0
    fm_word(F_BODY, bx, by + 8, AT_STK_NONE, fit(w - 44, mut))
  end
  ; more rows than fit: arrows at the right of the bar, when no message stands there
  if rows > vis
    if mw >= 84
      ax = mx - 82
      top = my
      btn_box(ax, top, 38, 36, 0)
      stk_arrow(ax + 10, top + 9, 0, ink)
      hit(4, ax, top, 38, 36)
      btn_box(ax + 44, top, 38, 36, 0)
      stk_arrow(ax + 54, top + 9, 1, ink)
      hit(5, ax + 44, top, 38, 36)
    end
  end
endfn
