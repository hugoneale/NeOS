; apps/editor.p: Text Editor. One document in a 16 KiB buffer, line numbers, monospace text, caret you can move with the
; arrow keys or the mouse, insert/delete/Enter/Tab, Ctrl+S save, Ctrl+F find (Enter = next match), New and Save as in the
; toolbar. Shift+arrows or Ctrl+A select; Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste; Ctrl+Z undoes (32 steps kept
; for small files, 8 for the largest). Unsaved work is asked about before it is closed or replaced.
; Files and the Terminal open documents here with app_open_file.
const E_INO 0
const E_CUR 1
const E_LEN 2
const E_TOP 3
const E_MODE 4
const E_DIRTY 5
const E_PCOL 6
const E_QLEN 7
const E_NLEN 8
const E_MSG 9
const E_MSGT 10
const E_VISL 11
const E_LEFTW 12
const E_SEL 13
const E_GRP 14
const E_NEXT 15
const ECAP 16384
static EBUF 16384
static EQ 40
static EN 40
static ETMP 64
; undo: 8 copies of the text, and per copy its length and caret; EUC = count
static EU 131072
static EUM 128
static EUC 8

fn edit_init win:i64
  for k 0 16
    as_set(win, k, 0)
  end
  u = static EUC
  u.u64[0] = 0
  e = static EBUF
  for i 0 ECAP
    e[i] = 0
  end
endfn

; keep the text as it is now, before a change; grp joins a run of typing into one step
fn edit_mark win:i64 grp:i64
  cur = as_get(win, E_CUR)
  if grp != 0
    if as_get(win, E_GRP) == cur + 1
      ret
    end
  end
  u = static EU
  m = static EUM
  uc = static EUC
  c = uc.u64[0]
  if c == 8
    for k 16384 131072
      u[k - 16384] = u[k]
    end
    for k 2 16
      m.u64[k - 2] = m.u64[k]
    end
    c = 7
  end
  e = static EBUF
  n = as_get(win, E_LEN)
  base = c * 16384
  for k 0 n
    u[base + k] = e[k]
  end
  m.u64[c * 2] = n
  m.u64[c * 2 + 1] = cur
  uc.u64[0] = c + 1
endfn

fn edit_undo win:i64
  uc = static EUC
  c = uc.u64[0]
  if c == 0
    edit_say(win, AT_EDIT_NOUNDO)
    ret
  end
  c -= 1
  uc.u64[0] = c
  u = static EU
  m = static EUM
  e = static EBUF
  n = m.u64[c * 2]
  base = c * 16384
  for k 0 n
    e[k] = u[base + k]
  end
  as_set(win, E_LEN, n)
  as_set(win, E_CUR, m.u64[c * 2 + 1])
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  as_set(win, E_DIRTY, 1)
endfn

; the selection is between the anchor (E_SEL - 1) and the caret
fn edit_sel0 win:i64 -> i64
  a = as_get(win, E_SEL)
  cur = as_get(win, E_CUR)
  if a == 0
    ret cur
  end
  ret imin(a - 1, cur)
endfn

fn edit_sel1 win:i64 -> i64
  a = as_get(win, E_SEL)
  cur = as_get(win, E_CUR)
  if a == 0
    ret cur
  end
  ret imax(a - 1, cur)
endfn

fn edit_has_sel win:i64 -> i64
  if edit_sel1(win) > edit_sel0(win)
    ret 1
  end
  ret 0
endfn

fn edit_cut_sel win:i64
  a = edit_sel0(win)
  b = edit_sel1(win)
  e = static EBUF
  n = as_get(win, E_LEN)
  d = b - a
  if d > 0
    for k b n
      e[k - d] = e[k]
    end
    as_set(win, E_LEN, n - d)
    as_set(win, E_DIRTY, 1)
  end
  as_set(win, E_CUR, a)
  as_set(win, E_SEL, 0)
endfn

fn edit_copy win:i64
  if edit_has_sel(win) == 0
    ret
  end
  e = static EBUF
  a = edit_sel0(win)
  m = edit_sel1(win) - a
  s = slice e a m
  clip_set(s)
endfn

fn edit_paste win:i64
  n = clip_len()
  if n == 0
    ret
  end
  edit_mark(win, 0)
  edit_cut_sel(win)
  c = static CLIP
  for i 0 n
    edit_insert(win, c[i])
  end
  as_set(win, E_GRP, 0)
endfn

; ask about unsaved work; then: 0 close the window, 1 start a new document, 2+ open that file
fn edit_ask win:i64 next:i64
  as_set(win, E_MODE, 3)
  as_set(win, E_NEXT, next)
endfn

fn edit_carry_on win:i64
  nx = as_get(win, E_NEXT)
  as_set(win, E_DIRTY, 0)
  as_set(win, E_MODE, 0)
  if nx == 0
    wm_close(win)
    ret
  end
  if nx == 1
    edit_new(win)
  else
    edit_load(win, nx)
  end
endfn

fn edit_say win:i64 k:i64
  as_set(win, E_MSG, k + 1)
  as_set(win, E_MSGT, 120)
endfn

; write the document back to its file; a new document needs a name first
fn edit_save win:i64
  ino = as_get(win, E_INO)
  if ino == 0
    as_set(win, E_MODE, 2)
    as_set(win, E_NLEN, 0)
    ret
  end
  if files_writable(ino) == 0
    edit_say(win, AT_FILES_NODEL)
    ret
  end
  e = static EBUF
  n = as_get(win, E_LEN)
  s = slice e 0 n
  if afs_put(ino, s, n) == 0
    edit_say(win, AT_NOROOM)
    ret
  end
  as_set(win, E_DIRTY, 0)
  ; a save is a step of the user's work, when they have asked for that to be noticed (apps/traces.p)
  d_tr_saved(ino)
endfn

; load file ino (called from apps_load); asks first when the current document has unsaved changes
fn edit_load win:i64 ino:i64
  if as_get(win, E_DIRTY) != 0
    if as_get(win, E_INO) != ino
      edit_ask(win, ino)
    end
    ret
  end
  e = static EBUF
  sz = afs_size(ino)
  if sz > ECAP
    edit_say(win, AT_EDIT_TOOBIG)
    ret
  end
  s = slice e 0 sz
  n = afs_read(ino, 0, s, sz)
  as_set(win, E_INO, ino)
  as_set(win, E_LEN, n)
  as_set(win, E_CUR, 0)
  as_set(win, E_TOP, 0)
  as_set(win, E_DIRTY, 0)
  as_set(win, E_MODE, 0)
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  u = static EUC
  u.u64[0] = 0
endfn

fn edit_new win:i64
  if as_get(win, E_DIRTY) != 0
    edit_ask(win, 1)
    ret
  end
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  u = static EUC
  u.u64[0] = 0
  as_set(win, E_INO, 0)
  as_set(win, E_LEN, 0)
  as_set(win, E_CUR, 0)
  as_set(win, E_TOP, 0)
  as_set(win, E_DIRTY, 0)
  as_set(win, E_MODE, 0)
endfn

fn edit_insert win:i64 c:i64
  e = static EBUF
  n = as_get(win, E_LEN)
  cur = as_get(win, E_CUR)
  if n >= ECAP - 1
    ret
  end
  k = n
  while k > cur
    e[k] = e[k - 1]
    k -= 1
  end
  e[cur] = c
  as_set(win, E_LEN, n + 1)
  as_set(win, E_CUR, cur + 1)
  as_set(win, E_DIRTY, 1)
endfn

fn edit_delete win:i64 at:i64
  e = static EBUF
  n = as_get(win, E_LEN)
  if at < 0
    ret
  end
  if at >= n
    ret
  end
  for k at n
    e[k] = e[k + 1]
  end
  as_set(win, E_LEN, n - 1)
  as_set(win, E_DIRTY, 1)
endfn

; start of the line holding offset p
fn edit_ls p:i64 -> i64
  e = static EBUF
  while p > 0
    if e[p - 1] == 10
      break
    end
    p -= 1
  end
  ret p
endfn

; end of the line holding offset p (the offset of its newline or the buffer end)
fn edit_le win:i64 p:i64 -> i64
  e = static EBUF
  n = as_get(win, E_LEN)
  while p < n
    if e[p] == 10
      break
    end
    p += 1
  end
  ret p
endfn

fn edit_line_of win:i64 p:i64 -> i64
  e = static EBUF
  ln = 0
  for i 0 p
    if e[i] == 10
      ln += 1
    end
  end
  ret ln
endfn

; offset of the start of line number ln
fn edit_line_start win:i64 ln:i64 -> i64
  e = static EBUF
  n = as_get(win, E_LEN)
  cur = 0
  p = 0
  while cur < ln
    if p >= n
      break
    end
    if e[p] == 10
      cur += 1
    end
    p += 1
  end
  ret p
endfn

fn edit_find win:i64 from:i64 -> i64
  e = static EBUF
  q = static EQ
  ql = as_get(win, E_QLEN)
  n = as_get(win, E_LEN)
  if ql == 0
    ret 0 - 1
  end
  if n == 0
    ret 0 - 1
  end
  for k 0 n
    p = (from + k) % n
    if p + ql <= n
      ok = 1
      for j 0 ql
        a = e[p + j]
        b = q[j]
        if a >= 65
          if a <= 90
            a += 32
          end
        end
        if b >= 65
          if b <= 90
            b += 32
          end
        end
        if a != b
          ok = 0
          break
        end
      end
      if ok != 0
        ret p
      end
    end
  end
  ret 0 - 1
endfn

; where a caret at cur goes by one word: c 200 to the start of the word before, 201 to the start of the next one
fn word_step b:buf n:i64 cur:i64 c:i64 -> i64
  if c == 201
    while cur < n
      if word_gap(b[cur]) != 0
        break
      end
      cur += 1
    end
    while cur < n
      if word_gap(b[cur]) == 0
        break
      end
      cur += 1
    end
    ret cur
  end
  while cur > 0
    if word_gap(b[cur - 1]) == 0
      break
    end
    cur -= 1
  end
  while cur > 0
    if word_gap(b[cur - 1]) != 0
      break
    end
    cur -= 1
  end
  ret cur
endfn
fn word_gap ch:i64 -> i64
  if ch == 32
    ret 1
  end
  if ch == 10
    ret 1
  end
  ret 0
endfn

fn edit_key win:i64 c:i64 mods:i64
  mode = as_get(win, E_MODE)
  if mods == 4
    if c == 115
      if mode != 3
        as_set(win, E_NEXT, 0 - 1)
      end
      edit_save(win)
      ret
    end
    if c == 102
      as_set(win, E_MODE, 1)
      ret
    end
    if mode == 0
      ; Ctrl with left and right goes by whole words
      if c >= 200
        if c <= 201
          e = static EBUF
          as_set(win, E_CUR, word_step(e, as_get(win, E_LEN), as_get(win, E_CUR), c))
          as_set(win, E_SEL, 0)
          as_set(win, E_PCOL, 0 - 1)
          as_set(win, E_GRP, 0)
        end
      end
      if c == 97
        as_set(win, E_SEL, 1)
        as_set(win, E_CUR, as_get(win, E_LEN))
      end
      if c == 99
        edit_copy(win)
      end
      if c == 120
        if edit_has_sel(win) != 0
          edit_mark(win, 0)
          edit_copy(win)
          edit_cut_sel(win)
          as_set(win, E_GRP, 0)
        end
      end
      if c == 118
        edit_paste(win)
      end
      if c == 122
        edit_undo(win)
      end
    end
    ret
  end
  if mode == 3
    if c == 27
      as_set(win, E_MODE, 0)
    end
    if c == 13
      edit_click(win, 6, 0, 0)
    end
    ret
  end
  if mode == 1
    if c == 27
      as_set(win, E_MODE, 0)
      ret
    end
    if c == 13
      cur = as_get(win, E_CUR)
      f = edit_find(win, cur + 1)
      if f >= 0
        as_set(win, E_CUR, f)
        as_set(win, E_MSGT, 0)
      else
        edit_say(win, AT_EDIT_NOTFOUND)
      end
      ret
    end
    q = static EQ
    as_set(win, E_QLEN, uw_edit(q, as_get(win, E_QLEN), 38, c))
    ret
  end
  if mode == 2
    if c == 27
      as_set(win, E_MODE, 0)
      ret
    end
    if c == 13
      edit_saveas(win)
      ret
    end
    nb = static EN
    as_set(win, E_NLEN, uw_edit(nb, as_get(win, E_NLEN), 31, c))
    ret
  end
  cur = as_get(win, E_CUR)
  n = as_get(win, E_LEN)
  e = static EBUF
  if c >= 200
    if c <= 203
      if mods == 8
        if as_get(win, E_SEL) == 0
          as_set(win, E_SEL, cur + 1)
        end
      else
        as_set(win, E_SEL, 0)
      end
    end
  end
  if c >= 32
    if c <= 126
      ; a word typed in one go is one undo step
      if edit_has_sel(win) != 0
        edit_mark(win, 0)
        edit_cut_sel(win)
      else
        edit_mark(win, 1)
      end
      edit_insert(win, c)
      g = as_get(win, E_CUR) + 1
      if c == 32
        g = 0
      end
      as_set(win, E_GRP, g)
      as_set(win, E_PCOL, 0 - 1)
      ret
    end
  end
  if c == 13
    edit_mark(win, 0)
    edit_cut_sel(win)
    edit_insert(win, 10)
    as_set(win, E_GRP, 0)
    ret
  end
  if c == 9
    edit_mark(win, 0)
    edit_cut_sel(win)
    edit_insert(win, 32)
    edit_insert(win, 32)
    as_set(win, E_GRP, 0)
    ret
  end
  if c == 8
    if edit_has_sel(win) != 0
      edit_mark(win, 0)
      edit_cut_sel(win)
    else
      if cur > 0
        edit_mark(win, 0)
        edit_delete(win, cur - 1)
        as_set(win, E_CUR, cur - 1)
      end
    end
    as_set(win, E_GRP, 0)
    ret
  end
  if c == 127
    if edit_has_sel(win) != 0
      edit_mark(win, 0)
      edit_cut_sel(win)
    else
      if cur < n
        edit_mark(win, 0)
        edit_delete(win, cur)
      end
    end
    as_set(win, E_GRP, 0)
    ret
  end
  if c == 200
    if cur > 0
      as_set(win, E_CUR, cur - 1)
    end
    as_set(win, E_PCOL, 0 - 1)
  end
  if c == 201
    if cur < n
      as_set(win, E_CUR, cur + 1)
    end
    as_set(win, E_PCOL, 0 - 1)
  end
  if c == 202
    edit_vert(win, 0 - 1)
  end
  if c == 203
    edit_vert(win, 1)
  end
endfn

fn edit_vert win:i64 d:i64
  cur = as_get(win, E_CUR)
  ls = edit_ls(cur)
  col = as_get(win, E_PCOL)
  if col < 0
    col = cur - ls
    as_set(win, E_PCOL, col)
  end
  if d < 0
    if ls == 0
      ret
    end
    ps = edit_ls(ls - 1)
    pl = ls - 1 - ps
    as_set(win, E_CUR, ps + imin(col, pl))
  else
    lnend = edit_le(win, cur)
    if lnend >= as_get(win, E_LEN)
      ret
    end
    ns = lnend + 1
    nl = edit_le(win, ns) - ns
    as_set(win, E_CUR, ns + imin(col, nl))
  end
endfn

fn edit_saveas win:i64
  n = as_get(win, E_NLEN)
  if n == 0
    ret
  end
  nb = static EN
  s = slice nb 0 n
  dir = files_path(AT_P_DOCS)
  f = vfs_make(dir, s, VKIND_FILE)
  if f == 0
    ret
  end
  as_set(win, E_INO, f)
  as_set(win, E_MODE, 0)
  edit_save(win)
  if as_get(win, E_NEXT) >= 0
    edit_carry_on(win)
  end
endfn

fn edit_click win:i64 hit:i64 x:i64 y:i64
  if hit == 1
    edit_new(win)
  end
  if hit == 2
    as_set(win, E_NEXT, 0 - 1)
    edit_save(win)
  end
  if hit == 3
    if as_get(win, E_MODE) == 1
      as_set(win, E_MODE, 0)
    else
      as_set(win, E_MODE, 1)
    end
  end
  if hit == 4
    edit_saveas(win)
  end
  if hit == 5
    as_set(win, E_MODE, 0)
    as_set(win, E_NEXT, 0 - 1)
  end
  if hit == 6
    ; Save: a new document needs its name first, then carries on from there
    if as_get(win, E_INO) == 0
      as_set(win, E_MODE, 2)
      as_set(win, E_NLEN, 0)
    else
      edit_save(win)
      if as_get(win, E_DIRTY) == 0
        edit_carry_on(win)
      end
    end
  end
  if hit == 7
    edit_carry_on(win)
  end
  if hit >= 200
    ; a click in the text: line = top + row, column from the monospace advance
    row = hit - 200
    ln = as_get(win, E_TOP) + row
    as_set(win, E_SEL, 0)
    as_set(win, E_GRP, 0)
    ls = edit_line_start(win, ln)
    lnend = edit_le(win, ls)
    cw1 = edit_cw()
    col = (x - as_get(win, E_LEFTW) + cw1 / 2) / cw1
    if col < 0
      col = 0
    end
    as_set(win, E_CUR, ls + imin(col, lnend - ls))
    as_set(win, E_PCOL, 0 - 1)
  end
endfn

fn edit_tick win:i64
  t = as_get(win, E_MSGT)
  if t > 0
    as_set(win, E_MSGT, t - 1)
  end
endfn

fn edit_cw -> i64
  b = static ETMP
  b[0] = 77
  s = slice b 0 1
  ret dtw(F_MONO, s)
endfn

fn edit_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  ino = as_get(win, E_INO)
  mode = as_get(win, E_MODE)
  top = y + TITLEH + 12
  ; toolbar
  bx = x + 24
  btni(1, bx, top, 82, 5 << 16 | AT_EDIT_NEW)
  btni(2, bx + 90, top, 84, 34 << 16 | AT_EDIT_SAVE)
  btni(3, bx + 182, top, 82, 19 << 16 | AT_EDIT_FIND)
  ; document name and state
  nm = static ETMP
  nx = bx + 284
  if ino == 0
    dk(F_BODY, nx, top + 5, AT_EDIT_UNTITLED, ink)
  else
    nn = vfs_name(ino, nm)
    ns = slice nm 0 nn
    dtf(F_BODY, nx, top + 5, ns, fit(w - 480, ink))
  end
  if as_get(win, E_DIRTY) != 0
    rrect(x + w - 44, top + 12, 10, 10, pk(5, th_acc(), 256))
  end
  ; find or save-as bar
  ty0 = top + 48
  if mode == 1
    q = static EQ
    _so = 0
    _sl = as_get(win, E_QLEN)
    qs = slice q _so _sl
    dk(F_SMALL, bx + 4, ty0 + 8, AT_EDIT_FINDQ, mut)
    tfield(bx + 56, ty0, 320, qs, 1)
    ty0 += 46
  end
  if mode == 2
    nb = static EN
    _so = 0
    _sl = as_get(win, E_NLEN)
    ns2 = slice nb _so _sl
    dk(F_SMALL, bx + 4, ty0 + 8, AT_EDIT_SAVEAS, mut)
    tfield(bx + 56, ty0, 320, ns2, 1)
    hot_set(1)
    btn(4, bx + 388, ty0 + 1, 80, AT_EDIT_SAVE)
    btn(5, bx + 476, ty0 + 1, 90, AT_FILES_CANCEL)
    ty0 += 46
  end
  if mode == 3
    dk(F_BODY, bx + 4, ty0 + 6, AT_EDIT_KEEPQ, ink)
    hot_set(1)
    btn(6, x + w - 340, ty0, 100, AT_EDIT_SAVE)
    btn(7, x + w - 232, ty0, 100, AT_EDIT_DISCARD)
    btn(5, x + w - 124, ty0, 100, AT_FILES_CANCEL)
    ty0 += 46
  end
  ; text area
  edged(x + 16, ty0, w - 32, y + h - 48 - ty0, 8)
  cw1 = edit_cw()
  gutter = 56
  textx = x + 16 + gutter
  as_set(win, E_LEFTW, textx)
  lh = 22
  vis = (y + h - 48 - ty0 - 12) / lh
  as_set(win, E_VISL, vis)
  e = static EBUF
  n = as_get(win, E_LEN)
  cur = as_get(win, E_CUR)
  curline = edit_line_of(win, cur)
  tp = uw_scroll_to(as_get(win, E_TOP), curline, vis, edit_line_of(win, n) + 1)
  as_set(win, E_TOP, tp)
  ls = edit_line_start(win, tp)
  p = ls
  maxc = (w - 32 - gutter - 16) / cw1
  lb = static ETMP
  blink = (gget(G_TICK) / 18) % 2
  for r 0 vis
    ry = ty0 + 8 + r * lh
    if p <= n
      lnend = edit_le(win, p)
      ln = tp + r
      if ln == curline
        rrect(x + 20, ry - 1, w - 40, lh, pk(5, th_ink(), 14))
      end
      ; line number
      lnn = uw_utoa(lb, 0, ln + 1)
      lns = slice lb 0 lnn
      dsr(F_MONO, x + 16 + gutter - 14, ry, lns, mut)
      ll = lnend - p
      shown = imin(ll, maxc)
      ts = slice e p shown
      sa = imax(edit_sel0(win), p)
      sb2 = imin(edit_sel1(win), lnend + 1)
      if sb2 > sa
        c0 = imin(sa - p, maxc)
        c1 = imin(sb2 - p, maxc + 1)
        rrect(textx + c0 * cw1, ry - 1, (c1 - c0) * cw1, lh, pk(3, th_soft(), 90))
      end
      dt(F_MONO, textx, ry, ts, ink)
      if ln == curline
        if mode == 0
          if blink == 0
            col = cur - p
            if col <= maxc
              rrect(textx + col * cw1, ry, 2, lh - 4, pk(1, th_acc(), 256))
            end
          end
        end
      end
      hit(200 + r, x + 16, ry - 1, w - 32, lh)
      cur_area(x + 16, ry - 1, w - 32, lh, CU_TEXT)
      p = lnend + 1
    end
  end
  ; status bar
  sy = y + h - 40
  col2 = cur - edit_ls(cur)
  dk(F_SMALL, x + 28, sy, AT_EDIT_LN, mut)
  wl = dkw(F_SMALL, AT_EDIT_LN)
  sb = static ETMP
  a1 = dnum(F_SMALL, x + 28 + wl, sy, curline + 1, mut)
  wc = dkw(F_SMALL, AT_EDIT_COL)
  dk(F_SMALL, x + 28 + wl + a1, sy, AT_EDIT_COL, mut)
  a2 = dnum(F_SMALL, x + 28 + wl + a1 + wc, sy, col2 + 1, mut)
  a3 = dnum(F_SMALL, x + 220, sy, n, mut)
  dk(F_SMALL, x + 220 + a3, sy, AT_EDIT_CHARS, mut)
  k2 = AT_EDIT_SAVED
  if as_get(win, E_DIRTY) != 0
    k2 = AT_EDIT_MODIFIED
  end
  dkr(F_SMALL, x + w - 28, sy, k2, mut)
  if as_get(win, E_MSGT) > 0
    dk(F_SMALL, x + 420, sy, as_get(win, E_MSG) - 1, th_acc_text())
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn edit_bar win:i64 m:i64
  ctx_new()
  if as_get(win, E_MODE) != 0
    if m == 2
      ctx_line(win)
      ret
    end
    ctx_show(win)
    ret
  end
  if m == 1
    ctx_hit(AT_CX_NEWFI, 5, 1, 0)
    ctx_ctrl(AT_CX_SAVE, 55, 115, 0)
  end
  if m == 2
    sel = ctx_if(edit_has_sel(win), T_W_NOSEL)
    ctx_ctrl(AT_CX_UNDO, 56, 122, 0)
    ctx_sep()
    ctx_ctrl(AT_CX_CUT, 78, 120, sel)
    ctx_ctrl(AT_CX_COPY, 57, 99, sel)
    ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
    ctx_ctrl(AT_CX_ALL, 79, 97, 0)
    ctx_sep()
    ctx_ctrl(AT_CX_FIND, 19, 102, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show)
fn edit_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    edit_bar(win, ctx_bar(hit))
    ret
  end
  if as_get(win, E_MODE) != 0
    ctx_line(win)
    ret
  end
  sel = ctx_if(edit_has_sel(win), T_W_NOSEL)
  ctx_new()
  ctx_ctrl(AT_CX_UNDO, 56, 122, 0)
  ctx_sep()
  ctx_ctrl(AT_CX_CUT, 78, 120, sel)
  ctx_ctrl(AT_CX_COPY, 57, 99, sel)
  ctx_ctrl(AT_CX_PASTE, 75, 118, ctx_noclip())
  ctx_ctrl(AT_CX_ALL, 79, 97, 0)
  ctx_sep()
  ctx_ctrl(AT_CX_FIND, 19, 102, 0)
  ctx_ctrl(AT_CX_SAVE, 55, 115, 0)
  ctx_show(win)
endfn
