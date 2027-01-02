; apps/sorting.p: Organise in Files. The chosen files, or all of a folder, are shown in the folders they would go to; nothing moves until
; Move is pressed, and then one Undo brings everything back and takes the new folders away again.
;   apps/organise.p decides who belongs together. Here is what the user sees and does with it: another way to sort, a sentence instead
;   (so_say), a file carried to another folder of the picture, or chosen and put there with a press on the folder.
;   Everything happens on this PC and no language model is asked. The words so_say knows are in apps/strings.txt (SO_Q...).
; One preview at a time: another window that asks for one takes it over.
static SO 128
const SO_WIN 0       ; the window, + 1
const SO_DIR 1
const SO_HOW 2       ; OR_ABOUT, OR_KIND, OR_MONTH
const SO_WORD 3      ; the sentence above the folders, a string + 1
const SO_QN 4
const SO_FOC 5
const SO_TOP 6       ; the first line that shows
const SO_SEL 7       ; the chosen file, + 1
const SO_WIDE 8      ; a bit for each folder that shows all its files
const SO_DRAG 9      ; the file that is carried, + 1
const SO_LAST 10     ; how far down it goes
const SO_ROWS 11
const SO_DATES 12    ; how many names say a month
static SOI 16384     ; the file of each entry
static SOV 1600      ; the entry on each line that shows
static SOH 512       ; how far down each column is
static SOQ 64        ; the sentence that is typed
static SOW 64        ; the same in small letters
static SON 320       ; a name
static SOB 64
static SOL 65536     ; what is in the place
const SO_LINE 30
const SO_FEW 6       ; files that a folder shows at first
const SO_STAY 24     ; the place of the files that stay, behind the folders
const SO_IDF 320     ; what can be pressed: a folder,
const SO_IDM 350     ; its "and 12 more"
const SO_IDW 400     ; the three ways, the field, Say it

fn so k:i64 -> i64
  s = static SO
  ret s.u64[k]
endfn
fn so_set k:i64 v:i64
  s = static SO
  s.u64[k] = v
endfn
fn so_ino e:i64 -> i64
  t = static SOI
  ret t.u64[e]
endfn

; the chosen files of the window, or with all = 1 everything in its folder
fn so_open win:i64 all:i64
  dir = as_get(win, F_DIR)
  if files_wait(win) != 0
    ret
  end
  n = 0
  if all != 0
    files_unmark(win)
    n = files_list(win)
    if n > PICK_MAX
      files_say(win, AT_FILES_MANY)
      ret
    end
    p = static FPK
    for i 0 n
      p.u16[i] = files_ino(win, i)
    end
  else
    n = files_pick_own(win)
  end
  if n == 0
    ret
  end
  old = so(SO_WIN)
  if old > 0
    if old - 1 != win
      if as_get(old - 1, F_MODE) == 6
        as_set(old - 1, F_MODE, 0)
      end
    end
  end
  for k 0 16
    so_set(k, 0)
  end
  so_set(SO_WIN, win + 1)
  so_set(SO_DIR, dir)
  or_begin()
  so_place(dir)
  t = static SOI
  b = static SON
  p = static FPK
  c = 0
  for i 0 n
    ino = p.u16[i]
    ; only what lies in this folder: a search also shows what is further down
    ; and folders stay what they are
    ok = 0
    if vfs_parent(ino) == dir
      if vfs_kind(ino) != VKIND_DIR
        ok = 1
      end
    end
    if ok != 0
      l = vfs_name(ino, b)
      m = or_month(b, l)
      if m > 0
        so_set(SO_DATES, so(SO_DATES) + 1)
      end
      e = or_add(b, l, 0, m)
      if e >= 0
        t.u64[e] = ino
        c += 1
      end
    end
  end
  if c == 0
    so_set(SO_WIN, 0)
    files_say(win, AT_SO_NOFILES)
    ret
  end
  as_set(win, F_MODE, 6)
  as_set(win, F_MSGT, 0)
  so_run(OR_ABOUT)
endfn
; what the place has already, so that a folder that is there is used: all folders, and the files without an ending, which alone can
; have a folder's name
fn so_place dir:i64
  o = static SOL
  b = static SON
  n = vfs_list(dir, o)
  for i 0 n
    ino = o.u64[i]
    l = vfs_name(ino, b)
    if vfs_kind(ino) == VKIND_DIR
      or_seen(b, l, 1, ino)
    else
      if or_dot(b, l) == l
        or_seen(b, l, 0, ino)
      end
    end
  end
endfn

fn so_run how:i64
  if how == OR_MONTH
    if so(SO_DATES) == 0
      so_set(SO_WORD, AT_SO_NODATE + 1)
      ret
    end
  end
  g = or_run(how)
  so_set(SO_HOW, how)
  so_set(SO_TOP, 0)
  so_set(SO_SEL, 0)
  so_set(SO_WIDE, 0)
  k = AT_SO_SAY1 + how - 1
  if g == 0
    k = AT_SO_NOTHING
  end
  so_set(SO_WORD, k + 1)
endfn

fn so_end win:i64
  as_set(win, F_MODE, 0)
  so_set(SO_WIN, 0)
endfn

; the string k into SON at n; the new length
fn so_put n:i64 k:i64 -> i64
  b = static SON
  a = static ATB
  m = atext(k)
  for i 0 m
    b[n + i] = a[i]
  end
  ret n + m
endfn
; the name of folder g into SON, 31 bytes at most: its length, + 256 when the place has this folder already
fn so_name g:i64 -> i64
  b = static SON
  k = or_gkind(g)
  n = 0
  if k == OR_G_KIND
    n = so_put(0, AT_SO_K1 + or_gval(g) - 1)
  end
  if k == OR_G_MONTH
    v = or_gval(g)
    n = uw_utoa(b, 0, v / 12)
    m = v % 12 + 1
    b[n] = 45
    b[n + 1] = 48 + m / 10
    b[n + 2] = 48 + m % 10
    b[n + 3] = 32
    n = so_put(n + 4, AT_MON1 + m - 1)
  end
  if n == 0
    n = or_gname(g, b)
  end
  if n > 29
    n = 29
    while n > 1
      if b[n] & 192 != 128
        break
      end
      n -= 1
    end
  end
  t = or_taken(b, n)
  if t == 2
    n = vfs_name(or_dirid(b, n), b)
    ret n + 256
  end
  if t == 1
    ; a file has this name
    b[n] = 32
    b[n + 1] = 50
    n += 2
  end
  ret n
endfn

; how many files go
fn so_going -> i64
  n = or_groups()
  c = 0
  for g 0 n
    c += or_gcount(g)
  end
  ret c
endfn

; ---------------------------------------------------------------- move them
; 1 when every file is still what and where it was when the preview was made
fn so_fresh win:i64 -> i64
  n = or_count()
  a = static SON
  b = static FTMP
  for e 0 n
    ino = so_ino(e)
    if vfs_kind(ino) == 0
      ret 0
    end
    if vfs_parent(ino) != so(SO_DIR)
      ret 0
    end
    l = or_ename(e, a)
    if vfs_name(ino, b) != l
      ret 0
    end
    for i 0 l
      if a[i] != b[i]
        ret 0
      end
    end
  end
  ret 1
endfn

fn so_go win:i64
  m = so_going()
  if m == 0
    ret
  end
  if files_wait(win) != 0
    ret
  end
  if so_fresh(win) == 0
    so_end(win)
    files_say(win, AT_SO_STALE)
    ret
  end
  p = static FPK
  n = or_count()
  c = 0
  for e 0 n
    if or_of(e) >= 0
      p.u16[c] = so_ino(e)
      c += 1
    end
  end
  if files_send(win, c) == 0
    ret
  end
  ; then the folder of each, and the names of the folders (fop_sort in apps/fileop.p)
  c = 0
  for e 0 n
    g = or_of(e)
    if g >= 0
      p.u16[c] = g
      c += 1
    end
  end
  at = 0
  while at < c
    k = imin(c - at, 2016)
    a2 = at * 2
    k2 = k * 2
    s = slice p a2 k2
    if fop_pick(win, FSO_WHERE + at, s) != k
      ret
    end
    at += k
  end
  gs = or_groups()
  b = static SON
  for g 0 gs
    l = so_name(g) & 255
    p[g * 32] = l
    for i 0 l
      p[g * 32 + 1 + i] = b[i]
    end
  end
  k2 = gs * 32
  s = slice p 0 k2
  if fop_pick(win, FSO_NAMES, s) != gs * 16
    ret
  end
  r = fop_sort(win, c, gs, so(SO_DIR))
  so_end(win)
  files_unmark(win)
  as_set(win, F_SEL, 0)
  if r == 0
    files_say(win, AT_FILES_NOROOM)
  end
endfn

; ---------------------------------------------------------------- the sentence
fn so_letter c:i64 -> i64
  if c >= 97
    if c <= 122
      ret 1
    end
  end
  if c >= 48
    if c <= 57
      ret 1
    end
  end
  ret 0
endfn
; the word of SOW that begins at or after at and before z: where it begins | its length << 16, or -1
fn so_next at:i64 z:i64 -> i64
  w = static SOW
  while at < z
    if so_letter(w[at]) != 0
      break
    end
    at += 1
  end
  if at >= z
    ret -1
  end
  e = at
  while e < z
    if so_letter(w[e]) == 0
      break
    end
    e += 1
  end
  ret at | (e - at) << 16
endfn
; is the word (so_next) one of string k, which has words with spaces between them?
fn so_is v:i64 k:i64 -> i64
  w = static SOW
  a = static ATB
  n = atext(k)
  at = v & 65535
  l = v >> 16
  i = 0
  while i < n
    e = i
    while e < n
      if a[e] == 32
        break
      end
      e += 1
    end
    if e - i == l
      ok = 1
      for q 0 l
        if a[i + q] != w[at + q]
          ok = 0
        end
      end
      if ok != 0
        ret 1
      end
    end
    i = e + 1
  end
  ret 0
endfn
; the first word from at to z that is one of string k, or -1; the last with last = 1
fn so_word at:i64 z:i64 k:i64 last:i64 -> i64
  r = -1
  loop
    v = so_next(at, z)
    if v < 0
      break
    end
    if so_is(v, k) != 0
      r = v
      if last == 0
        break
      end
    end
    at = (v & 65535) + (v >> 16)
  end
  ret r
endfn
; does entry e belong to what the words from at to z say? Words with "and" between them are another choice, words side by side all count.
; A word is a kind of file or in the name
fn so_match e:i64 at:i64 z:i64 -> i64
  w = static SOW
  all = 1
  some = 0
  loop
    v = so_next(at, z)
    stop = 0
    if v < 0
      stop = 1
    else
      if so_is(v, AT_SO_QAND) != 0
        stop = 1
      end
    end
    if stop != 0
      if some != 0
        if all != 0
          ret 1
        end
      end
      all = 1
      some = 0
      if v < 0
        break
      end
    else
      if so_is(v, AT_SO_QTHE) == 0
        some = 1
        a = v & 65535
        l = v >> 16
        ok = 0
        for k 0 5
          if so_is(v, AT_SO_QK1 + k) != 0
            if or_ekind(e) == k + 1
              ok = 1
            end
          end
        end
        ; one or many: invoices finds invoice
        if l > 3
          if w[a + l - 1] == 115
            l -= 1
          end
        end
        t = slice w a l
        if or_has(e, t, l) != 0
          ok = 1
        end
        if ok == 0
          all = 0
        end
      end
    end
    at = (v & 65535) + (v >> 16)
  end
  ret 0
endfn
; the folder of the picture with the n bytes of s as its name, or a new one; -1 when there are too many
fn so_folder s:buf n:i64 -> i64
  gs = or_groups()
  b = static SON
  for g 0 gs
    l = so_name(g) & 255
    if l == n
      ok = 1
      for i 0 n
        if or_low(b[i]) != or_low(s[i])
          ok = 0
        end
      end
      if ok != 0
        ret g
      end
    end
  end
  ret or_named(s, n)
endfn
; what the sentence names goes to folder g, or stays with g = -1. How many files that are
fn so_all at:i64 z:i64 g:i64 -> i64
  n = or_count()
  c = 0
  for e 0 n
    if so_match(e, at, z) != 0
      or_move(e, g)
      c += 1
    end
  end
  ret c
endfn
; the name of a folder: the words from at to z as they were typed, without "the", "a folder called"; into SOB, its length
fn so_title at:i64 z:i64 -> i64
  q = static SOQ
  o = static SOB
  loop
    v = so_next(at, z)
    if v < 0
      break
    end
    if so_is(v, AT_SO_QTHE) == 0
      at = v & 65535
      break
    end
    at = (v & 65535) + (v >> 16)
  end
  while z > at
    if q[z - 1] > 46
      break
    end
    z -= 1
  end
  n = 0
  while at < z
    if n >= 29
      break
    end
    if q[at] != 47
      o[n] = q[at]
      n += 1
    end
    at += 1
  end
  if n > 0
    if o[0] >= 97
      if o[0] <= 122
        o[0] = o[0] - 32
      end
    end
  end
  ret n
endfn

; do what was typed. What it could not make out it says, and then nothing has changed
fn so_say
  q = static SOQ
  w = static SOW
  n = so(SO_QN)
  for i 0 n
    w[i] = or_low(q[i])
  end
  so_set(SO_SEL, 0)
  k = so_do(n)
  so_set(SO_WORD, k + 1)
  if k != AT_SO_WHAT
    if k != AT_SO_NONE
      if k != AT_SO_NODATE
        so_set(SO_QN, 0)
      end
    end
  end
endfn
fn so_do n:i64 -> i64
  o = static SOB
  v = so_word(0, n, AT_SO_QPUT, 0)
  if v >= 0
    a = (v & 65535) + (v >> 16)
    to = so_word(a, n, AT_SO_QIN, 1)
    if to >= 0
      z = to & 65535
      if so_count(a, z) == 0
        ret AT_SO_NONE
      end
      l = so_title(z + (to >> 16), n)
      if l == 0
        ret AT_SO_WHAT
      end
      s = slice o 0 l
      g = so_folder(s, l)
      if g < 0
        ret AT_SO_FULL
      end
      so_all(a, z, g)
      ret AT_SO_PUT
    end
  end
  v = so_word(0, n, AT_SO_QLEAVE, 0)
  if v >= 0
    if so_all((v & 65535) + (v >> 16), n, -1) == 0
      ret AT_SO_NONE
    end
    ret AT_SO_LEFT
  end
  v = so_word(0, n, AT_SO_QONLY, 0)
  if v >= 0
    a = (v & 65535) + (v >> 16)
    if so_count(a, n) == 0
      ret AT_SO_NONE
    end
    or_clear()
    l = so_title(a, n)
    s = slice o 0 l
    g = so_folder(s, l)
    so_all(a, n, g)
    so_set(SO_TOP, 0)
    ret AT_SO_JUST
  end
  how = 0
  for k 0 3
    if how == 0
      if so_word(0, n, AT_SO_QH1 + 2 - k, 0) >= 0
        how = 3 - k
      end
    end
  end
  if how == 0
    ret AT_SO_WHAT
  end
  so_run(how)
  ret so(SO_WORD) - 1
endfn
fn so_count at:i64 z:i64 -> i64
  n = or_count()
  c = 0
  for e 0 n
    c += so_match(e, at, z)
  end
  ret c
endfn

; ---------------------------------------------------------------- what is pressed
; the chosen file goes to folder g (SO_STAY: it stays)
fn so_to e:i64 g:i64
  if e < 0
    ret
  end
  if g == SO_STAY
    g = -1
  end
  if g >= or_groups()
    ret
  end
  or_move(e, g)
  so_set(SO_SEL, 0)
  so_set(SO_WORD, AT_SO_YOURS + 1)
endfn
fn so_entry id:i64 -> i64
  if id < 100
    ret -1
  end
  if id >= 300
    ret -1
  end
  v = static SOV
  ret v.u64[id - 100] - 1
endfn
fn so_click win:i64 hit:i64
  if so(SO_WIN) != win + 1
    as_set(win, F_MODE, 0)
    ret
  end
  so_set(SO_FOC, 0)
  if hit == 300
    so_go(win)
    ret
  end
  if hit == 301
    so_end(win)
    ret
  end
  if hit >= SO_IDW
    if hit < SO_IDW + 3
      so_run(hit - SO_IDW + 1)
    end
    if hit == SO_IDW + 3
      so_set(SO_FOC, 1)
    end
    if hit == SO_IDW + 4
      so_set(SO_FOC, 1)
      so_say()
    end
    ret
  end
  if hit >= SO_IDM
    if hit <= SO_IDM + SO_STAY
      so_set(SO_WIDE, so(SO_WIDE) ^ (1 << (hit - SO_IDM)))
    end
    ret
  end
  if hit >= SO_IDF
    so_to(so(SO_SEL) - 1, hit - SO_IDF)
    ret
  end
  e = so_entry(hit)
  if e >= 0
    if so(SO_SEL) == e + 1
      e = -1
    end
    so_set(SO_SEL, e + 1)
  end
endfn
fn so_key win:i64 c:i64 mods:i64
  if so(SO_WIN) != win + 1
    as_set(win, F_MODE, 0)
    ret
  end
  top = so(SO_TOP)
  if c == 212
    top -= imax(mods >> 8, 1) * 2
  end
  if c == 213
    top += imax(mods >> 8, 1) * 2
  end
  if c == 202
    top -= 1
  end
  if c == 203
    top += 1
  end
  if c == 206
    top -= so(SO_ROWS)
  end
  if c == 207
    top += so(SO_ROWS)
  end
  so_set(SO_TOP, clamp(top, 0, so(SO_LAST)))
  if c >= 200
    if ln_takes(c) == 0
      ret
    end
  end
  if c == 27
    if so(SO_QN) > 0
      so_set(SO_QN, 0)
      ret
    end
    so_end(win)
    ret
  end
  if c == 13
    if so(SO_QN) > 0
      so_say()
    end
    ret
  end
  ; letters are the sentence, wherever the keys were
  q = static SOQ
  so_set(SO_QN, ln_edit(q, so(SO_QN), 60, c))
  so_set(SO_FOC, 1)
endfn
fn so_right win:i64 hit:i64
  e = so_entry(hit)
  if e >= 0
    so_set(SO_SEL, e + 1)
    no = 0
    if or_of(e) < 0
      no = T_W_STAYS
    end
    ctx_hit(AT_SO_LEAVE, 40, SO_IDF + SO_STAY, no)
    ctx_sep()
  end
  no = ctx_if(so(SO_DATES), T_W_NOMONTH)
  ctx_hit(AT_SO_H1, 5, SO_IDW, 0)
  ctx_hit(AT_SO_H2, 22, SO_IDW + 1, 0)
  ctx_hit(AT_SO_H3, 24, SO_IDW + 2, no)
  ctx_sep()
  ctx_hit(AT_FILES_CANCEL, 54, 301, 0)
  ctx_show(win)
endfn

; a file is carried from one folder of the picture to another. For the desktop no file is on its way: let go anywhere else, nothing
; happens
fn so_drag win:i64 id:i64
  e = so_entry(id)
  if e < 0
    ret
  end
  p = static FPK
  p.u16[0] = 0
  s = slice p 0 2
  k = fop_pick(win, 0, s)
  so_set(SO_DRAG, e + 1)
  carry_give(win, so_ino(e), 1)
endfn
fn so_drop win:i64 id:i64
  e = so(SO_DRAG) - 1
  so_set(SO_DRAG, 0)
  if so(SO_WIN) != win + 1
    ret
  end
  if id >= SO_IDF
    if id <= SO_IDF + SO_STAY
      so_to(e, id - SO_IDF)
    end
  end
endfn

; ---------------------------------------------------------------- the picture
; number v and string k (one of it) or k + 1 (more) at x: the width
fn so_num x:i64 y:i64 v:i64 k:i64 -> i64
  if v != 1
    k += 1
  end
  a = dnum(F_SMALL, x, y, v, th_ink())
  a += dk(F_SMALL, x + a, y, k, th_muted())
  ret a
endfn
fn so_draw win:i64 x:i64 y:i64 w:i64 h:i64
  if so(SO_WIN) != win + 1
    as_set(win, F_MODE, 0)
    ret
  end
  if so(SO_DIR) != as_get(win, F_DIR)
    so_end(win)
    ret
  end
  ink = th_ink()
  mut = th_muted()
  mx = x + 228
  mw = w - 228 - 24
  y1 = y + TITLEH + 12
  ; how: three ways, then Cancel and Move
  sw = 96
  if mw < 560
    sw = 80
  end
  segs(SO_IDW, mx, y1, 3 << 32 | sw, AT_SO_H1 << 8 | (so(SO_HOW) - 1))
  if so(SO_DATES) == 0
    ux_off(mx + sw * 2, y1, sw, 36, T_W_NOMONTH)
  end
  go = so_going()
  nb = static SOB
  bw = 84
  if mw >= 500
    ; the button says how many
    b = static SON
    n = so_put(0, AT_SO_MOVE)
    b[n] = 32
    n = uw_utoa(b, n + 1, go)
    k = AT_SO_FILES
    if go == 1
      k = AT_SO_FILE
    end
    n = so_put(n, k)
    s = slice b 0 n
    bw = tbuf_w(F_BTN, s) + 32
    hot_set(1)
    btns(300, mx + mw - bw, y1, bw, s)
  else
    hot_set(1)
    btn(300, mx + mw - bw, y1, bw, AT_SO_MOVE)
  end
  if go == 0
    ux_off(mx + mw - bw, y1, bw, 36, T_W_NOMOVE)
  end
  slim = 0
  if mw < 460
    slim = 1
  else
    btn(301, mx + mw - bw - 92, y1, 84, AT_FILES_CANCEL)
  end
  sep(x + 213, y1 + 47, w - 214)
  ; the sentence
  y2 = y1 + 58
  q = static SOQ
  qn = so(SO_QN)
  qs = slice q 0 qn
  foc = so(SO_FOC)
  tfield(mx, y2, mw - 88, qs, foc)
  if qn == 0
    ex = AT_SO_EX
    if mw < 560
      ex = AT_SO_EXS
    end
    dk(F_SMALL, mx + 18, y2 + 9, ex, mut)
  end
  hit(SO_IDW + 3, mx, y2, mw - 88, 36)
  if slim != 0
    ; no room beside Move: Cancel is here, and Enter says it
    btn(301, mx + mw - 80, y2, 80, AT_FILES_CANCEL)
  else
    btn(SO_IDW + 4, mx + mw - 80, y2, 80, AT_SO_SAYIT)
    if qn == 0
      ux_off(mx + mw - 80, y2, 80, 36, T_W_NOWORDS)
    end
  end
  b = static ATB
  n = atext(so(SO_WORD) - 1)
  s = slice b 0 n
  dtf(F_SMALL, mx, y2 + 46, s, fit(imax(mw, 0), ink))
  ; the folders
  vy = y2 + 78
  st = y + h - 38
  rows = imax((st - 14 - vy) / SO_LINE, 0)
  so_set(SO_ROWS, rows)
  so_cards(vy, mx << 16 | mw)
  ; what would happen
  sep(x + 213, st - 9, w - 214)
  gs = or_groups()
  fresh = 0
  for g 0 gs
    if or_gcount(g) > 0
      if so_name(g) < 256
        fresh += 1
      end
    end
  end
  if as_get(win, F_MSGT) > 0
    dk(F_SMALL, mx, st, as_get(win, F_MSG) - 1, th_acc_text())
    ret
  end
  a = mx + so_num(mx, st, go, AT_SO_C1) + 18
  a += so_num(a, st, fresh, AT_SO_D1) + 18
  a += so_num(a, st, or_count() - go, AT_SO_E1) + 18
  if a + dkw(F_SMALL, AT_SO_NOTYET) < mx + mw
    dkr(F_SMALL, mx + mw, st, AT_SO_NOTYET, mut)
  end
endfn

; the folders side by side, each in the column that is shortest so far, in lines of SO_LINE. mm = x << 16 | width
fn so_cards vy:i64 mm:i64
  mx = mm >> 16
  mw = mm & 65535
  cols = clamp((mw + 14) / 230, 1, 6)
  cwd = (mw + 14) / cols
  ht = static SOH
  for i 0 cols
    ht.u64[i] = 0
  end
  vis = static SOV
  for i 0 200
    vis.u64[i] = 0
  end
  rows = so(SO_ROWS)
  top = imin(so(SO_TOP), so(SO_LAST))
  so_set(SO_TOP, top)
  gs = or_groups()
  n = or_count()
  line = 0
  jn = gs + 1
  for j 0 jn
    g = j
    c = 0
    if j == gs
      g = SO_STAY
      c = n - so_going()
    else
      c = or_gcount(j)
    end
    show = c
    more = 0
    if c > SO_FEW + 1
      more = 1
      if (so(SO_WIDE) >> g) & 1 == 0
        show = SO_FEW
      end
    end
    col = 0
    for i 1 cols
      if ht.u64[i] < ht.u64[col]
        col = i
      end
    end
    at = ht.u64[col] - top
    tall = 1 + show + more
    if g != SO_STAY
      if c == 0
        ; its files went elsewhere: it takes no place and is not drawn
        tall = -1
      end
    end
    ht.u64[col] = ht.u64[col] + tall + 1
    cx = mx + col * cwd
    w = cwd - 14
    ; the part of it that is in view
    a = imax(at, 0)
    z = imin(at + tall, rows)
    if z > a
      cy = vy + a * SO_LINE
      ch = (z - a) * SO_LINE + 8
      edged(cx, cy, w, ch, 10)
      if g != SO_STAY
        rrect(cx, cy, w, ch, pk(10, th_acc(), 22))
      end
      hit(SO_IDF + g, cx, cy, w, ch)
      carry_area(SO_IDF + g, cx, cy, w, ch, 2)
      if at >= 0
        so_head(g, cx, cy, w, c)
      end
      ; the files: only those in view are drawn
      k = 0
      e = 0
      want = g
      if g == SO_STAY
        want = -1
      end
      while e < n
        if k >= show
          break
        end
        if or_of(e) == want
          r = at + 1 + k
          if r >= a
            if r < z
              if line < 199
                vis.u64[line] = e + 1
                so_file(e, 100 + line, cx, vy + r * SO_LINE + 2, w)
                line += 1
              end
            end
          end
          k += 1
        end
        e += 1
      end
      if more != 0
        r = at + tall - 1
        if r >= a
          if r < z
            my = vy + r * SO_LINE + 2
            if show < c
              t = dk(F_SMALL, cx + 14, my + 4, AT_SO_AND, th_acc_text())
              t += dnum(F_SMALL, cx + 14 + t, my + 4, c - show, th_acc_text())
              dk(F_SMALL, cx + 14 + t, my + 4, AT_SO_MORE, th_acc_text())
            else
              dk(F_SMALL, cx + 14, my + 4, AT_SO_FEWER, th_acc_text())
            end
            hit(SO_IDM + g, cx + 4, my, w - 8, SO_LINE)
          end
        end
      end
    end
  end
  deep = 0
  for i 0 cols
    deep = imax(deep, ht.u64[i] - 1)
  end
  so_set(SO_LAST, imax(deep - rows, 0))
  ; how far down it is
  if deep > rows
    full = rows * SO_LINE
    bh = imax(full * rows / deep, 24)
    by = (full - bh) * top / imax(deep - rows, 1)
    rrect(mx + mw + 8, vy + by, 5, bh, pk(2, th_ink(), 60))
  end
endfn
fn so_head g:i64 x:i64 y:i64 w:i64 c:i64
  ink = th_ink()
  b = static SOB
  n = uw_utoa(b, 0, c)
  s = slice b 0 n
  cw3 = tbuf_w(F_SMALL, s)
  dsr(F_SMALL, x + w - 14, y + 8, s, th_muted())
  if g == SO_STAY
    dk(F_BTN, x + 14, y + 8, AT_SO_STAY, ink)
    ret
  end
  icon(1, x + 10, y + 5, 24, PU_AMBER)
  m = so_name(g)
  nm = static SON
  l = m & 255
  s = slice nm 0 l
  t = dtf(F_BTN, x + 42, y + 8, s, fit(w - 84, ink))
  if m >= 256
    if t + dkw(F_SMALL, AT_SO_THERE) + cw3 < w - 62
      dk(F_SMALL, x + 50 + t, y + 8, AT_SO_THERE, th_muted())
    end
  end
endfn
fn so_file e:i64 id:i64 x:i64 y:i64 w:i64
  if so(SO_SEL) == e + 1
    row_bg(x + 4, y, w - 8, SO_LINE - 1, 1)
  end
  ino = so_ino(e)
  files_pic(ino, x + 14, y + 5, 20)
  nm = static SON
  l = or_ename(e, nm)
  s = slice nm 0 l
  dtf(F_SMALL, x + 42, y + 5, s, fit(w - 54, th_ink()))
  hit(id, x + 4, y, w - 8, SO_LINE - 1)
  carry_area(id, x + 4, y, w - 8, SO_LINE - 1, 1)
endfn
