; apps/notes.p: Notes. The notes are text files in Documents/Notes, named "Note 1", "Note 2" ...; the first line of a note is its
; title in the list at the left, newest first. Typing writes into the open note, or starts one; it is kept a moment after the last
; key and whenever the note is left. Ctrl+N starts a note, Ctrl+C copies the whole note, Ctrl+V pastes at the caret.
; Delete moves a note to the Recycle bin. An empty note is thrown away when it is left.
const N_INO 0
const N_LEN 1
const N_CUR 2
const N_TOP 3
const N_DIRTY 4     ; ticks until the note is kept, 0 = kept
const N_LTOP 5
const N_MSG 6
const N_MSGT 7
const N_W 8         ; width of a line, set by nt_draw
const N_VIS 9
const N_TX 10       ; left edge of the words on the screen
const NT_CAP 4000
static NTB 65536    ; 4096 bytes a window
static NTL 2048     ; where each line starts, filled by nt_wrap
static NTS 1280
static NTH 128

fn nt_init win:i64
  n = nt_list()
  if n > 0
    nt_load(win, nt_at(0))
  end
endfn

; the notes, newest first: how many; nt_at gives one
fn nt_list -> i64
  dir = files_path(AT_P_NOTES)
  if dir == 0
    ret 0
  end
  l = static NTS
  s = slice l 0 1280
  n = vfs_list(dir, s)
  ; the numbers in the names grow, so the highest number is the newest
  for i 1 n
    ino = l.u64[i]
    v = nt_number(ino)
    j = i
    while j > 0
      if nt_number(l.u64[j - 1]) >= v
        break
      end
      l.u64[j] = l.u64[j - 1]
      j -= 1
    end
    l.u64[j] = ino
  end
  ret n
endfn
fn nt_at i:i64 -> i64
  l = static NTS
  ret l.u64[i]
endfn
fn nt_number ino:i64 -> i64
  b = static NTH
  n = vfs_name(ino, b)
  v = 0
  for i 0 n
    if b[i] >= 48
      if b[i] <= 57
        v = v * 10 + b[i] - 48
      end
    end
  end
  ret v
endfn

fn nt_say win:i64 k:i64
  as_set(win, N_MSG, k)
  as_set(win, N_MSGT, 90)
endfn

fn nt_load win:i64 ino:i64
  b = static NTB
  at = win * 4096
  n = imin(afs_size(ino), NT_CAP)
  s = slice b at n
  if n > 0
    n = afs_read(ino, 0, s, n)
  end
  as_set(win, N_INO, ino)
  as_set(win, N_LEN, n)
  as_set(win, N_CUR, n)
  as_set(win, N_TOP, 0)
  as_set(win, N_DIRTY, 0)
endfn

fn nt_save win:i64
  if as_get(win, N_DIRTY) == 0
    ret
  end
  as_set(win, N_DIRTY, 0)
  ino = as_get(win, N_INO)
  if ino == 0
    ret
  end
  if vfs_kind(ino) != VKIND_FILE
    ret
  end
  b = static NTB
  at = win * 4096
  n = as_get(win, N_LEN)
  s = slice b at n
  afs_put(ino, s, n)
endfn

; keep the note, or throw it away when nothing was written in it
fn nt_leave win:i64
  nt_save(win)
  ino = as_get(win, N_INO)
  if ino != 0
    if as_get(win, N_LEN) == 0
      if vfs_kind(ino) == VKIND_FILE
        vfs_remove(ino)
      end
      as_set(win, N_INO, 0)
    end
  end
endfn

fn nt_new win:i64
  nt_leave(win)
  dir = files_path(AT_P_NOTES)
  t = static ATB
  if dir == 0
    docs = files_path(AT_P_DOCS)
    n = atext(AT_F_NOTES)
    s = slice t 0 n
    dir = vfs_make(docs, s, VKIND_DIR)
  end
  if dir == 0
    nt_say(win, AT_NOTE_NOROOM)
    ret
  end
  num = 1
  if nt_list() > 0
    num = nt_number(nt_at(0)) + 1
  end
  b = static NTH
  n = atext(AT_F_NOTE)
  for i 0 n
    b[i] = t[i]
  end
  n = uw_itoa(b, n, num)
  for i 0 4
    b[n + i] = (0x7478742e >> (i * 8)) & 255
  end
  n2 = n + 4
  s2 = slice b 0 n2
  ino = vfs_make(dir, s2, VKIND_FILE)
  if ino == 0
    nt_say(win, AT_NOTE_NOROOM)
    ret
  end
  nt_load(win, ino)
  as_set(win, N_LTOP, 0)
endfn

fn nt_delete win:i64
  nt_save(win)
  ino = as_get(win, N_INO)
  if ino == 0
    ret
  end
  bin = files_bin(1)
  m = files_free_name(ino, bin)
  nb = static FTMP
  s = slice nb 0 m
  if m == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  from = vget(ino, V_PARENT)
  files_push(FU_MOVED, ino, from)
  vset(ino, V_FROM, from)
  if vfs_move(ino, bin, s) == 0
    nt_say(win, AT_FILES_NOROOM)
    ret
  end
  as_set(win, N_INO, 0)
  as_set(win, N_LEN, 0)
  as_set(win, N_CUR, 0)
  if nt_list() > 0
    nt_load(win, nt_at(0))
  end
  nt_say(win, AT_NOTE_BINNED)
endfn

; break the note into lines no wider than N_W, at spaces where it can; NTL gets the start of each; returns how many
fn nt_wrap win:i64 -> i64
  b = static NTB
  l = static NTL
  at = win * 4096
  n = as_get(win, N_LEN)
  wide = imax(as_get(win, N_W), 60)
  p = 0
  ln = 0
  while ln < 250
    l.u64[ln] = p
    ln += 1
    e = p
    while e < n
      if b[at + e] == 10
        break
      end
      e += 1
    end
    e = imin(e, p + 240)
    if nt_width(win, p, e) > wide
      lo = p + 1
      hi = e
      while lo < hi
        mid = (lo + hi + 1) / 2
        if nt_width(win, p, mid) <= wide
          lo = mid
        else
          hi = mid - 1
        end
      end
      e = lo
      k = e
      while k > p
        if b[at + k - 1] == 32
          break
        end
        k -= 1
      end
      if k > p
        e = k
      end
      p = e
    else
      if e >= n
        break
      end
      p = e
      if b[at + e] == 10
        p = e + 1
      end
    end
  end
  l.u64[ln] = n + 1
  ret ln
endfn

fn nt_width win:i64 p:i64 e:i64 -> i64
  b = static NTB
  at = win * 4096 + p
  n = e - p
  s = slice b at n
  ret dtw(F_BODY, s)
endfn

; the line the caret is on, after nt_wrap
fn nt_line win:i64 lines:i64 -> i64
  l = static NTL
  cur = as_get(win, N_CUR)
  r = 0
  for i 0 lines
    if l.u64[i] <= cur
      r = i
    end
  end
  ret r
endfn

; the end of line i: before its line break
fn nt_end win:i64 i:i64 -> i64
  l = static NTL
  b = static NTB
  e = l.u64[i + 1]
  n = as_get(win, N_LEN)
  if e > n
    ret n
  end
  if e > l.u64[i]
    if b[win * 4096 + e - 1] == 10
      e -= 1
    end
  end
  ret e
endfn

; the place in line i nearest to px pixels from its start
fn nt_near win:i64 i:i64 px:i64 -> i64
  l = static NTL
  p = l.u64[i]
  e = nt_end(win, i)
  k = p
  while k < e
    if (nt_width(win, p, k) + nt_width(win, p, k + 1)) / 2 >= px
      break
    end
    k += 1
  end
  ret k
endfn

fn nt_vert win:i64 d:i64
  lines = nt_wrap(win)
  i = nt_line(win, lines)
  l = static NTL
  j = i + d
  if j < 0
    as_set(win, N_CUR, 0)
    ret
  end
  if j >= lines
    as_set(win, N_CUR, as_get(win, N_LEN))
    ret
  end
  px = nt_width(win, l.u64[i], as_get(win, N_CUR))
  as_set(win, N_CUR, nt_near(win, j, px))
endfn

fn nt_put win:i64 c:i64
  if as_get(win, N_INO) == 0
    nt_new(win)
    if as_get(win, N_INO) == 0
      ret
    end
  end
  n = as_get(win, N_LEN)
  if n >= NT_CAP
    nt_say(win, AT_NOTE_FULL)
    ret
  end
  b = static NTB
  at = win * 4096
  cur = as_get(win, N_CUR)
  k = n
  while k > cur
    b[at + k] = b[at + k - 1]
    k -= 1
  end
  b[at + cur] = c
  as_set(win, N_LEN, n + 1)
  as_set(win, N_CUR, cur + 1)
  as_set(win, N_DIRTY, 20)
endfn

; take out the character before place p
fn nt_cut win:i64 p:i64
  n = as_get(win, N_LEN)
  if p < 1
    ret
  end
  if p > n
    ret
  end
  b = static NTB
  at = win * 4096
  for k p n
    b[at + k - 1] = b[at + k]
  end
  as_set(win, N_LEN, n - 1)
  as_set(win, N_CUR, p - 1)
  as_set(win, N_DIRTY, 20)
endfn

fn nt_copy win:i64
  b = static NTB
  at = win * 4096
  n = as_get(win, N_LEN)
  if n > 0
    s = slice b at n
    clip_set(s)
    nt_say(win, AT_NOTE_COPIED)
  end
endfn

fn nt_key win:i64 c:i64 mods:i64
  if mods == 4
    if c >= 200
      if c <= 201
        b = static NTB
        at = win * 4096
        n = as_get(win, N_LEN)
        t = slice b at n
        as_set(win, N_CUR, word_step(t, n, as_get(win, N_CUR), c))
      end
    end
    if c == 110
      nt_new(win)
    end
    if c == 99
      nt_copy(win)
    end
    if c == 118
      cb = static CLIP
      m = clip_len()
      for i 0 m
        if cb[i] != 13
          nt_put(win, cb[i])
        end
      end
    end
    ret
  end
  cur = as_get(win, N_CUR)
  n = as_get(win, N_LEN)
  if c == 13
    nt_put(win, 10)
  end
  if c >= 32
    if c <= 126
      nt_put(win, c)
    end
  end
  if c == 8
    nt_cut(win, cur)
  end
  if c == 127
    if cur < n
      nt_cut(win, cur + 1)
    end
  end
  if c == 200
    as_set(win, N_CUR, imax(cur - 1, 0))
  end
  if c == 201
    as_set(win, N_CUR, imin(cur + 1, n))
  end
  if c == 202
    nt_vert(win, 0 - 1)
  end
  if c == 203
    nt_vert(win, 1)
  end
endfn

fn nt_click win:i64 hit:i64 x:i64
  if hit == 1
    nt_new(win)
  end
  if hit == 2
    nt_copy(win)
  end
  if hit == 3
    nt_delete(win)
  end
  if hit >= 10
    if hit < 100
      nt_save(win)
      n = nt_list()
      i = as_get(win, N_LTOP) + hit - 10
      if i < n
        ino = nt_at(i)
        if ino != as_get(win, N_INO)
          nt_leave(win)
          nt_load(win, ino)
        end
      end
    end
  end
  if hit >= 100
    lines = nt_wrap(win)
    i = as_get(win, N_TOP) + hit - 100
    if i < lines
      as_set(win, N_CUR, nt_near(win, i, x - as_get(win, N_TX)))
    else
      as_set(win, N_CUR, as_get(win, N_LEN))
    end
  end
endfn

fn nt_tick win:i64
  t = as_get(win, N_MSGT)
  if t > 0
    as_set(win, N_MSGT, t - 1)
  end
  d = as_get(win, N_DIRTY)
  if d == 1
    nt_save(win)
  end
  if d > 1
    as_set(win, N_DIRTY, d - 1)
  end
endfn

; line `which` of what is written in ino that is not empty, into NTH; returns the length
fn nt_head win:i64 ino:i64 which:i64 -> i64
  h = static NTH
  s = slice h 0 128
  n = 0
  if ino == as_get(win, N_INO)
    b = static NTB
    n = imin(as_get(win, N_LEN), 128)
    for i 0 n
      h[i] = b[win * 4096 + i]
    end
  else
    n = imin(afs_size(ino), 128)
    if n > 0
      n = afs_read(ino, 0, s, n)
    end
  end
  p = 0
  seen = 0 - 1
  while p < n
    e = p
    while e < n
      if h[e] == 10
        break
      end
      e += 1
    end
    if e > p
      seen += 1
      if seen == which
        for i p e
          h[i - p] = h[i]
        end
        ret e - p
      end
    end
    p = e + 1
  end
  ret 0
endfn

fn nt_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  top = y + TITLEH + 12
  side = 260
  if w < 640
    side = 200
  end
  ino = as_get(win, N_INO)
  if ino != 0
    ; it was removed from somewhere else, or put in the bin
    if vfs_kind(ino) != VKIND_FILE
      as_set(win, N_INO, 0)
      as_set(win, N_LEN, 0)
      as_set(win, N_CUR, 0)
      ino = 0
    end
  end
  ; the list
  btni(1, x + 16, top, side - 32, 28 << 16 | AT_NOTE_NEW)
  rrect(x + side, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
  sep(x + 1, top + 47, side - 1)
  n = nt_list()
  ly = top + 56
  vis = imax((y + h - 12 - ly) / 60, 1)
  sel = 0
  for i 0 n
    if nt_at(i) == ino
      sel = i
    end
  end
  lt = uw_scroll_to(as_get(win, N_LTOP), sel, vis, n)
  as_set(win, N_LTOP, lt)
  hb = static NTH
  for r 0 vis
    i = lt + r
    if i < n
      it = nt_at(i)
      ry = ly + r * 60
      row_bg(x + 10, ry, side - 20, 56, sel_flag(it, ino))
      icon(71, x + 20, ry + 16, 24, PU_YELLOW)
      m = nt_head(win, it, 0)
      if m > 0
        t = slice hb 0 m
        dtf(F_BODY, x + 52, ry + 7, t, fit(side - 74, ink))
      else
        dk(F_BODY, x + 52, ry + 7, AT_NOTE_NEW, mut)
      end
      m = nt_head(win, it, 1)
      if m > 0
        t2 = slice hb 0 m
        dtf(F_SMALL, x + 52, ry + 30, t2, fit(side - 74, mut))
      end
      hit(10 + r, x + 10, ry, side - 20, 56)
    end
  end
  if n == 0
    dk(F_SMALL, x + 20, ly + 12, AT_NOTE_NONE, mut)
  end
  ; the note
  px = x + side + 17
  pw = w - side - 33
  btni(2, px, top, 90, 29 << 16 | AT_NOTE_COPY)
  btni(3, px + 98, top, 102, 31 << 16 | AT_NOTE_DEL)
  if as_get(win, N_LEN) == 0
    ux_off(px, top, 90, 36, T_W_NONOTE)
  end
  if ino == 0
    ux_off(px + 98, top, 102, 36, T_W_NONOTE)
  end
  if as_get(win, N_MSGT) > 0
    dkr(F_SMALL, px + pw, top + 9, as_get(win, N_MSG), mut)
  end
  sep(x + side, top + 47, w - side - 1)
  py = top + 60
  ph = y + h - 16 - py
  ; paper: warm, ruled every 28 pixels
  paper = 0xfff8e6
  rule = 0xf0e2c2
  if ss_get(S_DARK) != 0
    ; the same warm paper by lamplight: a little amber in the glass, not an olive sheet
    paper = mix(th_field(), 0xb98a4a, 18)
    rule = mix(th_field(), 0xb98a4a, 52)
  end
  rrect(px - 1, py - 1, pw + 2, ph + 2, pk(9, th_edge(), 256))
  rrect(px, py, pw, ph, pk(8, paper, 256))
  vl = (ph - 20) / 28
  tx = px + 20
  as_set(win, N_TX, tx)
  as_set(win, N_W, pw - 40)
  as_set(win, N_VIS, vl)
  for r 0 vl
    rrect(px + 12, py + 38 + r * 28, pw - 24, 1, pk(0, rule, 256))
  end
  lines = nt_wrap(win)
  cl = nt_line(win, lines)
  tp = uw_scroll_to(as_get(win, N_TOP), cl, vl, lines)
  as_set(win, N_TOP, tp)
  b = static NTB
  l = static NTL
  at = win * 4096
  for r 0 vl
    i = tp + r
    ry = py + 10 + r * 28
    if i < lines
      p = l.u64[i]
      m = nt_end(win, i) - p
      a = at + p
      t3 = slice b a m
      dt(F_BODY, tx, ry + 4, t3, ink)
      if i == cl
        if (gget(G_TICK) / 18) % 2 == 0
          rrect(tx + nt_width(win, p, as_get(win, N_CUR)), ry + 4, 2, 20, pk(1, ink, 256))
        end
      end
    end
    hit(100 + r, px, ry, pw, 28)
    cur_area(px, ry, pw, 28, CU_TEXT)
  end
  if as_get(win, N_LEN) == 0
    dk(F_BODY, tx + 6, py + 14, AT_NOTE_HINT, mut)
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn nt_bar win:i64 m:i64
  ctx_new()
  if m == 1
    ctx_hit(AT_CX_NEWNOTE, 28, 1, 0)
    ctx_hit(AT_CX_DELNOTE, 31, 3, ctx_if(as_get(win, N_INO), T_W_NONOTE))
  end
  if m == 2
    ctx_ctrl(AT_CX_COPY, 57, 99, ctx_if(as_get(win, N_LEN), T_W_NONOTE))
    ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): on a note in the list, which it opens, or on the paper
fn nt_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    nt_bar(win, ctx_bar(hit))
    ret
  end
  if hit >= 10
    if hit < 100
      nt_click(win, hit, 0)
    end
  end
  no = ctx_if(as_get(win, N_LEN), T_W_NONOTE)
  ctx_new()
  ctx_ctrl(AT_CX_COPY, 57, 99, no)
  ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  ctx_sep()
  ctx_hit(AT_CX_NEWNOTE, 28, 1, 0)
  ctx_hit(AT_CX_DELNOTE, 31, 3, ctx_if(as_get(win, N_INO), T_W_NONOTE))
  ctx_show(win)
endfn
