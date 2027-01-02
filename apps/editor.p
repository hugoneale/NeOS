; apps/editor.p: Text Editor. One document of up to 256 KiB, line numbers, monospace text, a caret you move with the
; arrow keys or the mouse, insert/delete/Enter/Tab, Ctrl+S save, Ctrl+F find (Enter = next match), Ctrl+H replace (Tab moves
; between the two fields, Enter replaces and goes on, All replaces every one), Ctrl+G go to a line, Home, New and Save as.
; Wrap in the toolbar folds long lines at the window's edge, at a space where there is one; without it the text slides sideways
; to keep the caret in sight. Shift+arrows or Ctrl+A select; Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste; Ctrl+Z undoes:
; up to 32 steps, as many as fit in 1 MiB (a step is a copy of the text). Unsaved work is asked about before it is closed
; or replaced. Files and the Terminal open documents here with app_open_file.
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
const E_WRAP 16
const E_RLEN 17
const E_FOC 18
const E_TOPO 19
const E_MAXC 20
const E_HOFF 21
const E_GLEN 22
const ECAP 262144
const EUPOOL 1048576
static EBUF 262144
static EQ 40
static EN 40
static ER 40
static EG 16
static ETMP 64
; where each row on screen starts in the text (a click finds its place here)
static EROW 1040
; undo: copies of the text one after another; per copy its length and caret (EUM); EUC = how many, and the bytes they take
static EU 1048576
static EUM 800
static EUC 16

fn edit_init win:i64
  for k 0 24
    as_set(win, k, 0)
  end
  u = static EUC
  u.u64[0] = 0
  u.u64[1] = 0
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
  used = uc.u64[1]
  n = as_get(win, E_LEN)
  ; the oldest steps make room
  while c > 0
    if c < 32
      if used + n <= EUPOOL
        break
      end
    end
    l0 = m.u64[0]
    for k l0 used
      u[k - l0] = u[k]
    end
    used -= l0
    last = c * 2
    for k 2 last
      m.u64[k - 2] = m.u64[k]
    end
    c -= 1
  end
  e = static EBUF
  for k 0 n
    u[used + k] = e[k]
  end
  m.u64[c * 2] = n
  m.u64[c * 2 + 1] = cur
  uc.u64[0] = c + 1
  uc.u64[1] = used + n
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
  base = uc.u64[1] - n
  uc.u64[1] = base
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
  edit_puts(win, c, n)
  as_set(win, E_GRP, 0)
endfn

; m bytes of s go in at the caret, in one move
fn edit_puts win:i64 s:buf m:i64
  e = static EBUF
  n = as_get(win, E_LEN)
  cur = as_get(win, E_CUR)
  if n + m > ECAP - 1
    m = ECAP - 1 - n
  end
  if m <= 0
    ret
  end
  k = n
  while k > cur
    k -= 1
    e[k + m] = e[k]
  end
  for i 0 m
    e[cur + i] = s[i]
  end
  as_set(win, E_LEN, n + m)
  as_set(win, E_CUR, cur + m)
  as_set(win, E_DIRTY, 1)
endfn

; ask about unsaved work; then: 0 close the window, 1 start a new document, 2+ open that file, -2 close the tab
fn edit_ask win:i64 next:i64
  as_set(win, E_MODE, 3)
  as_set(win, E_NEXT, next)
endfn

fn edit_carry_on win:i64
  nx = as_get(win, E_NEXT)
  as_set(win, E_DIRTY, 0)
  as_set(win, E_MODE, 0)
  if nx == 0
    ; the other tabs of the window may have unsaved work too: one after the other
    if edit_leave(win) != 0
      wm_close(win)
    end
    ret
  end
  if nx == 0 - 2
    tabs_close(win)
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

; may the window close? A tab with unsaved work comes forward and asks
fn edit_leave win:i64 -> i64
  if tk_cur(win) >= 0
    if as_get(win, E_DIRTY) != 0
      edit_ask(win, 0)
      ret 0
    end
  end
  s = tabs_unsaved(win)
  if s < 0
    ret 1
  end
  tabs_go(win, s)
  edit_ask(win, 0)
  ret 0
endfn
; nothing in it yet
fn edit_blank win:i64 -> i64
  if as_get(win, E_INO) + as_get(win, E_LEN) + as_get(win, E_DIRTY) == 0
    ret 1
  end
  ret 0
endfn
; ---------------------------------------------------------------- its tabs (apps/tabs.p): the cells, the search fields, the text, the undo steps
fn edit_pack win:i64 o:buf -> i64
  n = as_get(win, E_LEN)
  if len(o) < n + 1024
    ret 0 - 1
  end
  at = tk_put(win, 0, 24, o, 0)
  q = static EQ
  for i 0 40
    o[at + i] = q[i]
  end
  q = static EN
  at += 40
  for i 0 40
    o[at + i] = q[i]
  end
  q = static ER
  at += 40
  for i 0 40
    o[at + i] = q[i]
  end
  at += 40
  e = static EBUF
  for i 0 n
    o[at + i] = e[i]
  end
  at += (n + 7) / 8 * 8
  tk_short(at)
  uc = static EUC
  c = uc.u64[0]
  used = uc.u64[1]
  if len(o) < at + used + 900
    ret at
  end
  o.u64[at / 8] = c
  o.u64[at / 8 + 1] = used
  m = static EUM
  for i 0 100
    o.u64[at / 8 + 2 + i] = m.u64[i]
  end
  at += 816
  u = static EU
  for i 0 used
    o[at + i] = u[i]
  end
  ret at + used
endfn
fn edit_unpack win:i64 s:buf
  edit_init(win)
  if len(s) < 312
    ret
  end
  if tk_drove() != 0
    if s.u64[E_DIRTY] == 0
      edit_back(win, s)
      ret
    end
  end
  at = tk_got(win, 0, 24, s, 0)
  q = static EQ
  for i 0 40
    q[i] = s[at + i]
  end
  q = static EN
  at += 40
  for i 0 40
    q[i] = s[at + i]
  end
  q = static ER
  at += 40
  for i 0 40
    q[i] = s[at + i]
  end
  at += 40
  n = clamp(as_get(win, E_LEN), 0, imin(ECAP, len(s) - at))
  as_set(win, E_LEN, n)
  as_set(win, E_CUR, clamp(as_get(win, E_CUR), 0, n))
  e = static EBUF
  for i 0 n
    e[i] = s[at + i]
  end
  at += (n + 7) / 8 * 8
  if len(s) < at + 816
    ret
  end
  c = s.u64[at / 8]
  used = s.u64[at / 8 + 1]
  if used > len(s) - at - 816
    ret
  end
  uc = static EUC
  uc.u64[0] = c
  uc.u64[1] = used
  m = static EUM
  for i 0 100
    m.u64[i] = s.u64[at / 8 + 2 + i]
  end
  at += 816
  u = static EU
  for i 0 used
    u[i] = s[at + i]
  end
endfn
; what is kept after a restart (apps/tabs.p): a text that is saved is read from its file again, one that was not is kept whole. A text
; without a file that is not "unsaved" was given up when the Editor asked
fn edit_keep win:i64 b:buf -> i64
  b.u64[E_MODE] = 0
  b.u64[E_MSGT] = 0
  b.u64[E_NEXT] = 0
  if b.u64[E_DIRTY] != 0
    ret len(b)
  end
  if b.u64[E_INO] == 0
    ret 0
  end
  ret 312
endfn
fn edit_file b:buf k:i64 -> i64
  if k == 0
    ret E_INO
  end
  ret 0 - 1
endfn
; a saved text comes back after a restart: as its file is now, and where it was read to. Without the file the tab is empty
fn edit_back win:i64 s:buf
  ino = s.u64[E_INO]
  if ino == 0
    ret
  end
  n = afs_size(ino)
  if n > ECAP
    ret
  end
  at = tk_got(win, 0, 24, s, 0)
  q = static EQ
  for i 0 40
    q[i] = s[at + i]
  end
  q = static EN
  at += 40
  for i 0 40
    q[i] = s[at + i]
  end
  q = static ER
  at += 40
  for i 0 40
    q[i] = s[at + i]
  end
  e = static EBUF
  o = slice e 0 n
  n = afs_read(ino, 0, o, n)
  as_set(win, E_LEN, n)
  as_set(win, E_CUR, clamp(as_get(win, E_CUR), 0, n))
  if as_get(win, E_SEL) > n + 1
    as_set(win, E_SEL, 0)
  end
endfn
; an empty tab: only the way lines are folded stays
fn edit_fresh win:i64
  w = as_get(win, E_WRAP)
  edit_init(win)
  as_set(win, E_WRAP, w)
endfn
fn edit_tabname win:i64 o:buf -> i64
  ino = as_get(win, E_INO)
  f = 0
  if as_get(win, E_DIRTY) != 0
    f = 2
  end
  tk_look(f)
  if ino == 0
    ; a text that has no file is called by its first words
    e = static EBUF
    m = as_get(win, E_LEN)
    i = 0
    while i < m
      if e[i] > 32
        break
      end
      i += 1
    end
    n = 0
    while i < m
      c = e[i]
      if c < 32
        break
      end
      if n >= 40
        break
      end
      o[n] = c
      n += 1
      i += 1
    end
    while n > 0
      if o[n - 1] > 32
        break
      end
      n -= 1
    end
    if n > 0
      ret n
    end
    ret tk_text(AT_EDIT_UNTITLED, o)
  end
  n = vfs_name(ino, o)
  o[n] = 0
  r = tk_path(ino, o, n + 1)
  ret r
endfn
fn edit_tabask win:i64 -> i64
  if as_get(win, E_DIRTY) == 0
    ret 1
  end
  edit_ask(win, 0 - 2)
  ret 0
endfn

; open file ino (called from apps_load): in the tab that has it already, in one with nothing in it, or in a new one
fn edit_load win:i64 ino:i64
  if as_get(win, E_INO) != ino
    s = tabs_find(win, ino)
    if s >= 0
      tabs_go(win, s)
      ret
    end
    if afs_size(ino) > ECAP
      edit_say(win, AT_EDIT_TOOBIG)
      ret
    end
    if edit_blank(win) == 0
      r = tabs_new(win)
    end
  end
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
  as_set(win, E_TOPO, 0)
  as_set(win, E_HOFF, 0)
  u = static EUC
  u.u64[0] = 0
  u.u64[1] = 0
endfn

fn edit_new win:i64
  if edit_blank(win) == 0
    if tabs_new(win) != 0
      ret
    end
  end
  if as_get(win, E_DIRTY) != 0
    edit_ask(win, 1)
    ret
  end
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  u = static EUC
  u.u64[0] = 0
  u.u64[1] = 0
  as_set(win, E_TOPO, 0)
  as_set(win, E_HOFF, 0)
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

; 1 when what is looked for stands at p (capitals and small letters are the same)
fn edit_match win:i64 p:i64 -> i64
  e = static EBUF
  q = static EQ
  ql = as_get(win, E_QLEN)
  if ql == 0
    ret 0
  end
  if p + ql > as_get(win, E_LEN)
    ret 0
  end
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
      ret 0
    end
  end
  ret 1
endfn

fn edit_find win:i64 from:i64 -> i64
  n = as_get(win, E_LEN)
  if as_get(win, E_QLEN) == 0
    ret 0 - 1
  end
  if n == 0
    ret 0 - 1
  end
  for k 0 n
    p = (from + k) % n
    if edit_match(win, p) != 0
      ret p
    end
  end
  ret 0 - 1
endfn

; the next match from the caret on, selected; says so when there is none
fn edit_next win:i64
  f = edit_find(win, as_get(win, E_CUR))
  if f >= 0
    as_set(win, E_SEL, f + 1)
    as_set(win, E_CUR, f + as_get(win, E_QLEN))
    as_set(win, E_MSGT, 0)
    as_set(win, E_PCOL, 0 - 1)
  else
    edit_say(win, AT_EDIT_NOTFOUND)
  end
endfn

; the match that is selected becomes the other text, then the next one is found
fn edit_repl win:i64
  ql = as_get(win, E_QLEN)
  a = edit_sel0(win)
  if edit_sel1(win) - a == ql
    if edit_match(win, a) != 0
      edit_mark(win, 0)
      edit_cut_sel(win)
      r = static ER
      edit_puts(win, r, as_get(win, E_RLEN))
      as_set(win, E_GRP, 0)
    end
  end
  edit_next(win)
endfn

; every match, from the top, in one undo step
fn edit_repl_all win:i64
  ql = as_get(win, E_QLEN)
  if ql == 0
    ret
  end
  r = static ER
  rl = as_get(win, E_RLEN)
  p = 0
  did = 0
  while p + ql <= as_get(win, E_LEN)
    if edit_match(win, p) != 0
      if did == 0
        edit_mark(win, 0)
        did = 1
      end
      as_set(win, E_SEL, p + 1)
      as_set(win, E_CUR, p + ql)
      edit_cut_sel(win)
      edit_puts(win, r, rl)
      p = as_get(win, E_CUR)
    else
      p += 1
    end
  end
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  if did != 0
    edit_say(win, AT_EDIT_REPLD)
  else
    edit_say(win, AT_EDIT_NOTFOUND)
  end
endfn


fn edit_key win:i64 c:i64 mods:i64
  mode = as_get(win, E_MODE)
  ; a key for the line that is typed in (find, replace, a name, a line's number) is that line's
  own = 0
  if either(mode, 1, 2) + either(mode, 4, 5) != 0
    own = ln_takes(c)
  end
  if mods & 4 * (1 - own) == 4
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
    if c == 104
      as_set(win, E_MODE, 4)
      as_set(win, E_FOC, 0)
      ret
    end
    if c == 103
      as_set(win, E_MODE, 5)
      as_set(win, E_GLEN, 0)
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
      edit_next(win)
      ret
    end
    q = static EQ
    as_set(win, E_QLEN, ln_edit(q, as_get(win, E_QLEN), 38, c))
    ret
  end
  if mode == 4
    if c == 27
      as_set(win, E_MODE, 0)
      ret
    end
    if c == 9
      as_set(win, E_FOC, 1 - as_get(win, E_FOC))
      ret
    end
    if c == 13
      edit_repl(win)
      ret
    end
    if as_get(win, E_FOC) == 0
      q = static EQ
      as_set(win, E_QLEN, ln_edit(q, as_get(win, E_QLEN), 38, c))
    else
      q = static ER
      as_set(win, E_RLEN, ln_edit(q, as_get(win, E_RLEN), 38, c))
    end
    ret
  end
  if mode == 5
    if c == 27
      as_set(win, E_MODE, 0)
      ret
    end
    g = static EG
    gl = as_get(win, E_GLEN)
    if c == 13
      ln = 0
      for i 0 gl
        ln = ln * 10 + g[i] - 48
      end
      if ln > 0
        as_set(win, E_CUR, edit_line_start(win, ln - 1))
        as_set(win, E_SEL, 0)
        as_set(win, E_PCOL, 0 - 1)
        as_set(win, E_GRP, 0)
      end
      as_set(win, E_MODE, 0)
      ret
    end
    gl = ln_edit(g, gl, 7, c)
    ; only digits stay
    for ch 32 256
      if ch - 48 u>= 10
        gl = ln_without(g, gl, ch)
      end
    end
    as_set(win, E_GLEN, gl)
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
    as_set(win, E_NLEN, ln_edit(nb, as_get(win, E_NLEN), 31, c))
    ret
  end
  cur = as_get(win, E_CUR)
  n = as_get(win, E_LEN)
  e = static EBUF
  if c == 208
    c = 199
  end
  if c == 214
    c = 198
  end
  if c >= 198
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
    if (c - 127) * (LN_CHAR - 1 - c) < 0
      ; a word typed in one go is one undo step
      if edit_has_sel(win) != 0
        edit_mark(win, 0)
        edit_cut_sel(win)
      else
        edit_mark(win, 1)
      end
      if c >= LN_CHAR
        t = static ETMP
        edit_puts(win, t, u8_put(t, c & 0x1fffff))
      else
        edit_insert(win, c)
      end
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
        k = u8_back(e, cur)
        for i k cur
          edit_delete(win, k)
        end
        as_set(win, E_CUR, k)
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
        k = u8_on(e, n, cur)
        for i cur k
          edit_delete(win, cur)
        end
      end
    end
    as_set(win, E_GRP, 0)
    ret
  end
  if c == 198
    ; End: the end of the row
    as_set(win, E_CUR, edit_rowend(win, edit_rowstart(win, cur)))
    as_set(win, E_PCOL, 0 - 1)
    as_set(win, E_GRP, 0)
  end
  if c == 199
    ; Home: the start of the row
    as_set(win, E_CUR, edit_rowstart(win, cur))
    as_set(win, E_PCOL, 0 - 1)
    as_set(win, E_GRP, 0)
  end
  if c == 200
    if cur > 0
      as_set(win, E_CUR, u8_back(e, cur))
    end
    as_set(win, E_PCOL, 0 - 1)
  end
  if c == 201
    if cur < n
      as_set(win, E_CUR, u8_on(e, n, cur))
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
  if as_get(win, E_WRAP) != 0
    edit_vwrap(win, d)
    ret
  end
  ls = edit_ls(cur)
  e = static EBUF
  col = as_get(win, E_PCOL)
  if col < 0
    col = mono_w(e, ls, cur)
    as_set(win, E_PCOL, col)
  end
  if d < 0
    if ls == 0
      ret
    end
    ps = edit_ls(ls - 1)
    as_set(win, E_CUR, mono_at(e, ps, ls - 1, col))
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
  if as_get(win, E_NEXT) != 0 - 1
    edit_carry_on(win)
  end
endfn

fn edit_click win:i64 hit:i64 x:i64 y:i64
  ph = hit >> 12
  hit = hit & 4095
  h = static EDHELD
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
  if hit == 8
    if as_get(win, E_MODE) == 4
      as_set(win, E_MODE, 0)
    else
      as_set(win, E_MODE, 4)
      as_set(win, E_FOC, 0)
    end
  end
  if hit == 9
    as_set(win, E_WRAP, 1 - as_get(win, E_WRAP))
    as_set(win, E_HOFF, 0)
    as_set(win, E_TOPO, edit_ls(as_get(win, E_CUR)))
  end
  if hit == 10
    edit_repl(win)
  end
  if hit == 11
    edit_repl_all(win)
  end
  if hit == 12
    as_set(win, E_FOC, 0)
  end
  if hit == 13
    as_set(win, E_FOC, 1)
  end
  if hit >= 200
    ; a click in the text: the row's start was kept when it was drawn, the column comes from the monospace advance
    rows = static EROW
    row = imin(hit - 200, 127)
    if ph >= 2
      row = imin(imax(y - h.u64[3], 0) / imax(h.u64[4], 1), 127)
    end
    ls = rows.u64[row]
    n = as_get(win, E_LEN)
    if ls > n
      edit_to(win, n, ph, x, y)
      ret
    end
    re = edit_rowend(win, ls)
    cw1 = edit_cw()
    col = (x - as_get(win, E_LEFTW) + cw1 / 2) / cw1
    if col < 0
      col = 0
    end
    col += as_get(win, E_HOFF)
    e = static EBUF
    edit_to(win, mono_at(e, ls, re, col), ph, x, y)
  end
endfn
; the pointer is at place at of the text. ph: 0 a press, or of the held pointer 1 down, 2 moved, 3 up: it chooses text, or drags away
; what is chosen. EDHELD: 0 what it does (1 chooses, 2 is on what is chosen), 1 2 where it went down, 3 4 the top of the rows and their height
static EDHELD 40
fn edit_to win:i64 at:i64 ph:i64 x:i64 y:i64
  h = static EDHELD
  k = h.u64[0]
  if ph >= 2
    dx = x - h.u64[1]
    dy = y - h.u64[2]
    if ph == 3
      h.u64[0] = 0
      if k != 2
        ret
      end
    else
      if dx * dx + dy * dy < 36
        ret
      end
      if k == 2
        h.u64[0] = 0
        edit_copy(win)
        carry_clip(win)
      end
      if k == 1
        if as_get(win, E_SEL) == 0
          as_set(win, E_SEL, as_get(win, E_CUR) + 1)
        end
        as_set(win, E_CUR, at)
      end
      ret
    end
  end
  h.u64[0] = ph
  h.u64[1] = x
  h.u64[2] = y
  if ph == 1
    if at >= edit_sel0(win)
      if at < edit_sel1(win)
        h.u64[0] = 2
        ret
      end
    end
  end
  as_set(win, E_SEL, 0)
  as_set(win, E_GRP, 0)
  as_set(win, E_PCOL, 0 - 1)
  as_set(win, E_CUR, at)
  if ph == 3
    h.u64[0] = 0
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

; what stands in the row under the tools: a word, a field, and its buttons. Parts 4 and 5 are words, 6 and 7 fields
fn edit_word key:i64 k:i64
  n = dkw(F_SMALL, k) + 4
  i = fm_part(key, n, n, 36)
  el(i, EC_TAG, k)
  el(i, EC_RANK, 5)
endfn
fn edit_line key:i64 likes:i64
  i = fm_part(key, 70, likes, 36)
  el(i, EC_GROW, 1)
  el(i, EC_MAXW, likes + 100)
endfn
fn edit_asks mode:i64
  if mode == 1
    edit_word(4, AT_EDIT_FINDQ)
    edit_line(6, 320)
  end
  if mode == 2
    edit_word(4, AT_EDIT_SAVEAS)
    edit_line(6, 320)
    hot_set(1)
    i = fm_tool(4, 80, AT_EDIT_SAVE)
    i = fm_tool(5, 90, AT_FILES_CANCEL)
  end
  if mode == 4
    edit_word(4, AT_EDIT_FINDQ)
    edit_line(6, 220)
    edit_word(5, AT_EDIT_WITH)
    edit_line(7, 220)
    hot_set(1)
    i = fm_tool(10, 92, AT_EDIT_REPL)
    i = fm_tool(11, 60, AT_EDIT_ALL)
  end
  if mode == 5
    edit_word(4, AT_EDIT_GOTO)
    edit_line(6, 120)
  end
  if mode == 3
    ; the question, and its three answers beside it, or below it when the window is narrow
    edit_word(4, AT_EDIT_KEEPQ)
    el(le_at(4), EC_RANK, 0)
    i = el_open(EK_ROW, 252)
    el_pad(i, 0, 0, 2)
    el_flag(i, EF_END)
    hot_set(1)
    i = fm_tool(6, 100, AT_EDIT_SAVE)
    i = fm_tool(7, 100, AT_EDIT_DISCARD)
    i = fm_tool(5, 100, AT_FILES_CANCEL)
    el_close()
  end
endfn
fn edit_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  ino = as_get(win, E_INO)
  mode = as_get(win, E_MODE)
  ; the tools, what is asked for, the text, and the line at the foot
  fm_begin()
  r = el_open(EK_COL, 254)
  el_pad(r, 4, 3, 3)
  i = fm_tools()
  i = fm_tool(1, 82, 5 << 16 | AT_EDIT_NEW)
  i = fm_tool(2, 84, 34 << 16 | AT_EDIT_SAVE)
  i = fm_tool(3, 82, 19 << 16 | AT_EDIT_FIND)
  i = fm_tool(8, 88, AT_EDIT_REPL)
  el(i, EC_RANK, 2)
  hot_set(as_get(win, E_WRAP))
  i = fm_tool(9, 70, AT_EDIT_WRAP)
  el(i, EC_RANK, 3)
  i = fm_part(1, 120, 300, 36)
  el(i, EC_GROW, 1)
  el(i, EC_RANK, 4)
  el_close()
  if mode != 0
    i = el_open(EK_ROW, 253)
    el_pad(i, 0, 0, 2)
    el(i, EC_GROW, 1)
    el_flag(i, EF_LOCK)
    if mode == 3
      el_flag(i, EF_STACK)
    end
    edit_asks(mode)
    el_close()
  end
  i = fm_part(2, 200, 600, 120)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = fm_part(3, 200, 600, 20)
  el(i, EC_GROW, 1)
  el_close()
  fm_solve(A_EDIT, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_EDIT, win)
  ; document name and state, where there is room; the tab says both too
  i = fm_at(1)
  nw = fm_w(i)
  if nw != 0
    nm = static ETMP
    nx = fm_x(i) + 8
    top = fm_y(i)
    if ino == 0
      dk(F_BODY, nx, top + 8, AT_EDIT_UNTITLED, ink)
    else
      nn = vfs_name(ino, nm)
      ns = slice nm 0 nn
      dtf(F_BODY, nx, top + 8, ns, fit(nw - 36, ink))
    end
    if as_get(win, E_DIRTY) != 0
      rrect(nx + nw - 24, top + 13, 10, 10, pk(5, th_acc(), 256))
    end
  end
  ; find, save-as and the others: their words and fields
  foc = 0
  if mode == 4
    foc = as_get(win, E_FOC)
  end
  for k 4 6
    i = fm_at(k)
    if fm_w(i) != 0
      dk(F_SMALL, fm_x(i), fm_y(i) + 8, el_get(i, EC_TAG), mut)
    end
  end
  i = fm_at(6)
  if fm_w(i) != 0
    q = static EQ
    _sl = as_get(win, E_QLEN)
    if mode == 2
      q = static EN
      _sl = as_get(win, E_NLEN)
    end
    if mode == 5
      q = static EG
      _sl = as_get(win, E_GLEN)
    end
    qs = slice q 0 _sl
    tfield(fm_x(i), fm_y(i), fm_w(i), qs, 1 - foc)
    if mode == 4
      hit(12, fm_x(i), fm_y(i), fm_w(i), 36)
    end
  end
  i = fm_at(7)
  if fm_w(i) != 0
    rb = static ER
    _sl = as_get(win, E_RLEN)
    rs2 = slice rb 0 _sl
    tfield(fm_x(i), fm_y(i), fm_w(i), rs2, foc)
    hit(13, fm_x(i), fm_y(i), fm_w(i), 36)
  end
  ; text area
  i = fm_at(2)
  tw = fm_w(i)
  tx = fm_x(i)
  ty0 = fm_y(i)
  th = fm_h(i)
  edged(tx, ty0, tw, th, 8)
  cw1 = edit_cw()
  gutter = 56
  textx = tx + gutter
  as_set(win, E_LEFTW, textx)
  lh = 22
  vis = imin((th - 12) / lh, 128)
  as_set(win, E_VISL, vis)
  e = static EBUF
  n = as_get(win, E_LEN)
  cur = as_get(win, E_CUR)
  curline = edit_line_of(win, cur)
  maxc = (tw - gutter - 16) / cw1
  as_set(win, E_MAXC, maxc)
  hoff = 0
  tp = 0
  p = 0
  if as_get(win, E_WRAP) == 0
    tp = uw_scroll_to(as_get(win, E_TOP), curline, vis, edit_line_of(win, n) + 1)
    as_set(win, E_TOP, tp)
    p = edit_line_start(win, tp)
    ; a long line slides sideways to keep the caret in sight
    col = mono_w(e, edit_ls(cur), cur)
    hoff = imin(as_get(win, E_HOFF), col)
    if col > hoff + maxc - 1
      hoff = col - maxc + 1
    end
    as_set(win, E_HOFF, hoff)
  else
    p = edit_wraptop(win, vis)
    tp = edit_line_of(win, p)
  end
  crow = edit_rowstart(win, cur)
  ln = tp
  rows = static EROW
  lb = static ETMP
  blink = (tick_real() / 18) % 2
  eh_ = static EDHELD
  eh_.u64[3] = ty0 + 7
  eh_.u64[4] = lh
  drag_rows(200, imin(vis, 128), x + 16, ty0 + 7, w - 32, vis * lh)
  for r 0 vis
    ry = ty0 + 8 + r * lh
    rows.u64[r] = n + 1
    if p <= n
      rows.u64[r] = p
      re = edit_rowend(win, p)
      if ln == curline
        rrect(tx + 4, ry - 1, tw - 8, lh, pk(5, th_ink(), 14))
      end
      ; the line's number, on its first row
      first = 1
      if p > 0
        if e[p - 1] != 10
          first = 0
        end
      end
      if first != 0
        lnn = uw_utoa(lb, 0, ln + 1)
        ln_note = slice lb 0 lnn
        dsr(F_MONO, tx + gutter - 14, ry, ln_note, mut)
      end
      a0 = p
      if hoff > 0
        a0 = mono_at(e, p, re, hoff)
      end
      shown = mono_at(e, a0, re, maxc) - a0
      ts = slice e a0 shown
      nl = 0
      if re < n
        if e[re] == 10
          nl = 1
        end
      end
      sa = imax(edit_sel0(win), p)
      sb2 = imin(edit_sel1(win), re + nl)
      if sb2 > sa
        c0 = imin(imax(mono_w(e, p, sa) - hoff, 0), maxc)
        c1 = imin(imax(mono_w(e, p, sb2) - hoff, 0), maxc + 1)
        if c1 > c0
          rrect(textx + c0 * cw1, ry - 1, (c1 - c0) * cw1, lh, pk(3, th_soft(), 90))
        end
      end
      dt(F_MONO, textx, ry, ts, ink)
      if p == crow
        if mode == 0
          if blink == 0
            col = mono_w(e, p, cur) - hoff
            if col >= 0
              if col <= maxc
                rrect(textx + col * cw1, ry, 2, lh - 4, pk(1, th_acc(), 256))
              end
            end
          end
        end
      end
      hit(200 + r, tx, ry - 1, tw, lh)
      cur_area(tx, ry - 1, tw, lh, CU_TEXT)
      if nl != 0
        p = re + 1
        ln += 1
      else
        if re >= n
          p = n + 1
        else
          p = re
        end
      end
    end
  end
  ; status bar
  i = fm_at(3)
  fw = fm_w(i)
  if fw == 0
    ret
  end
  x = fm_x(i) + 12
  w = fw - 24
  sy = fm_y(i)
  n2 = 0
  col2 = mono_w(e, edit_ls(cur), cur)
  for i 0 n
    ; letters, not bytes
    if u8_in(e[i]) != 0
      n2 += 1
    end
  end
  dk(F_SMALL, x, sy, AT_EDIT_LN, mut)
  wl = dkw(F_SMALL, AT_EDIT_LN)
  sb = static ETMP
  a1 = dnum(F_SMALL, x + wl, sy, curline + 1, mut)
  wc = dkw(F_SMALL, AT_EDIT_COL)
  dk(F_SMALL, x + wl + a1, sy, AT_EDIT_COL, mut)
  a2 = dnum(F_SMALL, x + wl + a1 + wc, sy, col2 + 1, mut)
  a3 = dnum(F_SMALL, x + 192, sy, n - n2, mut)
  dk(F_SMALL, x + 192 + a3, sy, AT_EDIT_CHARS, mut)
  k2 = AT_EDIT_SAVED
  if as_get(win, E_DIRTY) != 0
    k2 = AT_EDIT_MODIFIED
  end
  dkr(F_SMALL, x + w, sy, k2, mut)
  if as_get(win, E_MSGT) > 0
    dk(F_SMALL, x + 392, sy, as_get(win, E_MSG) - 1, th_acc_text())
  end
endfn

; ---------------------------------------------------------------- rows: a line, or a piece of one when Wrap is on
; where the row that starts at p ends: at the end of its line, or where it folds (after a space when the row has one)
fn edit_rowend win:i64 p:i64 -> i64
  lnend = edit_le(win, p)
  if as_get(win, E_WRAP) == 0
    ret lnend
  end
  mc = as_get(win, E_MAXC)
  if mc < 8
    mc = 80
  end
  if lnend - p <= mc
    ret lnend
  end
  e = static EBUF
  top = mono_at(e, p, lnend, mc)
  if top == lnend
    ret lnend
  end
  k = top
  while k > p + 1
    if e[k - 1] == 32
      ret k
    end
    k -= 1
  end
  ret top
endfn

; where the row after the one that starts at p starts (past the end of the text when there is none)
fn edit_rownext win:i64 p:i64 -> i64
  re = edit_rowend(win, p)
  n = as_get(win, E_LEN)
  if re >= n
    ret n + 1
  end
  e = static EBUF
  if e[re] == 10
    ret re + 1
  end
  ret re
endfn

; the start of the row the caret at cur stands in
fn edit_rowstart win:i64 cur:i64 -> i64
  p = edit_ls(cur)
  lnend = edit_le(win, cur)
  while 1 == 1
    re = edit_rowend(win, p)
    if cur < re
      ret p
    end
    if re >= lnend
      ret p
    end
    p = re
  end
  ret p
endfn

; with Wrap on: the row at the top of the window, moved as little as keeps the caret's row in sight
fn edit_wraptop win:i64 vis:i64 -> i64
  n = as_get(win, E_LEN)
  topo = edit_rowstart(win, imin(as_get(win, E_TOPO), n))
  rs = edit_rowstart(win, as_get(win, E_CUR))
  if rs < topo
    topo = rs
  else
    cnt = 0
    p = topo
    while p < rs
      p = edit_rownext(win, p)
      cnt += 1
    end
    while cnt >= vis
      topo = edit_rownext(win, topo)
      cnt -= 1
    end
  end
  as_set(win, E_TOPO, topo)
  ret topo
endfn

; up or down one row with Wrap on
fn edit_vwrap win:i64 d:i64
  cur = as_get(win, E_CUR)
  n = as_get(win, E_LEN)
  rs = edit_rowstart(win, cur)
  e = static EBUF
  col = as_get(win, E_PCOL)
  if col < 0
    col = mono_w(e, rs, cur)
    as_set(win, E_PCOL, col)
  end
  ns = 0
  if d < 0
    if rs == 0
      ret
    end
    ns = edit_rowstart(win, rs - 1)
  else
    ns = edit_rownext(win, rs)
    if ns > n
      ret
    end
  end
  nend = edit_rowend(win, ns)
  ; a row that folds keeps its last place for the row below
  if nend < n
    if e[nend] != 10
      nend = imax(u8_back(e, nend), ns)
    end
  end
  as_set(win, E_CUR, mono_at(e, ns, nend, col))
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
