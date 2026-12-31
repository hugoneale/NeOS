; apps/files.p: Files. Folder tree on the left, sorted listing, toolbar (back, up, new folder, new file, rename,
; copy, paste, delete), keyboard (arrows, Enter opens, Backspace goes up, Delete, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+Z). Delete moves
; to the Recycle bin, where things can be put back or deleted for good; Undo takes back one change after the other, and what was
; done to several files at once in one step. Ctrl or Shift with a click, Shift with an arrow and Ctrl+A select several files.
; Search (Ctrl+F) looks through the current folder and everything under it. Up to four tabs (Ctrl+T, Ctrl+W,
; Ctrl+1..4), each with its own folder and history. A click on the selected row opens it
; (folders open here, text opens in the Editor, images in the Image Viewer). Everything goes through the vfs_* interface.
; Copying, moving and deleting are jobs of apps/fileop.p: a small one is done at once, a long one shows its window.
const F_DIR 0
const F_SEL 1
const F_TOP 2
const F_N 3
const F_MODE 4
const F_HD 5
const F_MSG 6
const F_MSGT 7
const F_NLEN 8
const F_NTAB 9      ; tabs open besides the first
const F_TAB 10
const F_QFOC 11     ; the search field takes the keys
const F_QLEN 12
const F_SORT 13     ; 0 name, 1 name backwards, 2 largest first, 3 smallest first
const F_HIST 16
static FQ 512       ; 32 bytes of search text per window
static FTAB 6144    ; per window, four tabs of 12 cells: folder, history depth, selection, scroll, 8 history
static FLIST 1048576     ; per window, VMAXINO numbers of files
static FNB 64
static FTMP 96
static FSZ 32
; several files at once: a bit for each file, per window; FPK what the next step is for, two bytes a file
static FMK 16384
static FMKN 1024
static FPK 16384
static FBN 64
static FSU 16
; what was copied or cut: word 0 how many, 1 cut, then two bytes a file
static FCB 4112
const F_MARKS 24    ; how many are selected together, 0 when only the row F_SEL is
const F_ANCH 25     ; the row a selection with Shift begins at
const F_NOTE 26     ; the last word of a file job this window has shown
const PICK_MAX 2048
; the words a file job leaves for the status line: numbers of their own, because a program's strings are numbered apart from the desktop's
const FN_NOROOM 1
const FN_CHANGED 2
const FN_NODRIVE 3
const FN_STOPPED 4
const FN_PASTED 5
const FN_MOVED 6
const FN_BINNED 7
const FN_RESTORED 8
const FN_GONE 9
const FN_UNDONE 10
const FN_BUSY 11

fn files_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, F_DIR, files_path(AT_P_HOME))
  as_set(win, F_NOTE, fop_note())
endfn

; inode for an app-string path
fn files_path k:i64 -> i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ret afs_resolve(1, s)
endfn

fn files_lower c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; does the name of ino contain the search text of this window, ignoring case?
fn files_match win:i64 ino:i64 -> i64
  q = static FQ
  qn = as_get(win, F_QLEN)
  nb = static FTMP
  n = vfs_name(ino, nb)
  at = 0
  while at + qn <= n
    k = 0
    good = 1
    while k < qn
      if files_lower(nb[at + k]) != files_lower(q[win * 32 + k])
        good = 0
      end
      k += 1
    end
    if good != 0
      ret 1
    end
    at += 1
  end
  ret 0
endfn

; everything under dir whose name matches; the bin is only searched from inside it
fn files_search win:i64 dir:i64 -> i64
  l = static FLIST
  bin = files_path(AT_P_BIN)
  inb = 0
  if bin != 0
    inb = vfs_is_under(dir, bin)
  end
  n = 0
  for i 2 VMAXINO
    keep = 0
    if vget(i, V_KIND) != 0
      if i != dir
        keep = vfs_is_under(i, dir)
      end
    end
    if keep != 0
      if inb == 0
        if bin != 0
          if vfs_is_under(i, bin) != 0
            keep = 0
          end
        end
      end
    end
    if keep != 0
      if files_match(win, i) != 0
        l.u64[win * VMAXINO + n] = i
        n += 1
      end
    end
  end
  ret n
endfn

; put the list in the order chosen by a click on a column: folders always come first
fn files_sort win:i64 n:i64
  how = as_get(win, F_SORT)
  if how == 0
    ret
  end
  l = static FLIST
  off = win * VMAXINO
  if how == 1
    half = n / 2
    for i 0 half
      t = l.u64[off + i]
      l.u64[off + i] = l.u64[off + n - 1 - i]
      l.u64[off + n - 1 - i] = t
    end
  end
  for i 1 n
    ino = l.u64[off + i]
    me = files_rank(ino, how)
    j = i
    while j > 0
      if files_rank(l.u64[off + j - 1], how) <= me
        break
      end
      l.u64[off + j] = l.u64[off + j - 1]
      j -= 1
    end
    l.u64[off + j] = ino
  end
endfn
fn files_rank ino:i64 how:i64 -> i64
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  if how == 2
    ret (1 << 40) - afs_size(ino)
  end
  if how == 3
    ret 1 + afs_size(ino)
  end
  ret 1
endfn

fn files_list win:i64 -> i64
  l = static FLIST
  off = win * VMAXINO * 8
  s = slice l off 65536
  n = 0
  if as_get(win, F_QLEN) > 0
    n = files_search(win, as_get(win, F_DIR))
  else
    n = vfs_list(as_get(win, F_DIR), s)
  end
  files_sort(win, n)
  as_set(win, F_N, n)
  files_marks_keep(win, n)
  ret n
endfn

fn files_ino win:i64 idx:i64 -> i64
  l = static FLIST
  ret l.u64[win * VMAXINO + idx]
endfn

; 1 when the name of ino ends in .ext (3 letters, lower case)
fn name_ext ino:i64 a:i64 b:i64 c:i64 -> i64
  t = static FTMP
  n = vfs_name(ino, t)
  if n < 5
    ret 0
  end
  if t[n - 4] != 46
    ret 0
  end
  if t[n - 3] != a
    ret 0
  end
  if t[n - 2] != b
    ret 0
  end
  if t[n - 1] != c
    ret 0
  end
  ret 1
endfn

; the last three letters of a name of n bytes as one number
fn name_tail t:buf n:i64 -> i64
  ret (t[n - 3] << 16) | (t[n - 2] << 8) | t[n - 1]
endfn

; 0 other, 1 text, 2 image
fn file_kind ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret 0
  end
  if name_ext(ino, 110, 105, 109) != 0
    ret 2
  end
  if name_ext(ino, 98, 109, 112) != 0
    ret 2
  end
  if name_ext(ino, 112, 110, 103) != 0
    ret 2
  end
  if name_ext(ino, 106, 112, 103) != 0
    ret 2
  end
  ; .jpeg
  t = static FTMP
  n = vfs_name(ino, t)
  if n > 5
    if t[n - 5] == 46
      if t[n - 4] == 106
        if name_tail(t, n) == 0x706567
          ret 2
        end
      end
    end
  end
  ret 1
endfn

; "812 B", "3.4 KB", "1.2 MB" into dst
fn fsize n:i64 dst:buf -> i64
  if n < 1024
    p = uw_utoa(dst, 0, n)
    dst[p] = 32
    dst[p + 1] = 66
    ret p + 2
  end
  u = 75
  v = n * 10 / 1024
  if n >= 1048576
    u = 77
    v = n * 10 / 1048576
  end
  p = uw_utoa(dst, 0, v / 10)
  dst[p] = 46
  dst[p + 1] = 48 + v % 10
  dst[p + 2] = 32
  dst[p + 3] = u
  dst[p + 4] = 66
  ret p + 5
endfn

fn files_unsearch win:i64
  files_unmark(win)
  as_set(win, F_QLEN, 0)
  as_set(win, F_QFOC, 0)
endfn

; keep the tab on screen in FTAB, or bring one back
fn files_tab_save win:i64
  t = static FTAB
  at = (win * 4 + as_get(win, F_TAB)) * 12
  t.u64[at] = as_get(win, F_DIR)
  t.u64[at + 1] = as_get(win, F_HD)
  t.u64[at + 2] = as_get(win, F_SEL)
  t.u64[at + 3] = as_get(win, F_TOP)
  for k 0 8
    t.u64[at + 4 + k] = as_get(win, F_HIST + k)
  end
endfn

fn files_tab_load win:i64 i:i64
  t = static FTAB
  at = (win * 4 + i) * 12
  files_unmark(win)
  as_set(win, F_TAB, i)
  as_set(win, F_DIR, t.u64[at])
  as_set(win, F_HD, t.u64[at + 1])
  as_set(win, F_SEL, t.u64[at + 2])
  as_set(win, F_TOP, t.u64[at + 3])
  for k 0 8
    as_set(win, F_HIST + k, t.u64[at + 4 + k])
  end
  files_unsearch(win)
  as_set(win, F_MODE, 0)
endfn

fn files_tab_go win:i64 i:i64
  if i > as_get(win, F_NTAB)
    ret
  end
  if i == as_get(win, F_TAB)
    ret
  end
  files_tab_save(win)
  files_tab_load(win, i)
endfn

; a new tab opens on the folder being looked at, with no history
fn files_tab_new win:i64
  n = as_get(win, F_NTAB)
  if n >= 3
    ret
  end
  files_tab_save(win)
  as_set(win, F_NTAB, n + 1)
  as_set(win, F_TAB, n + 1)
  as_set(win, F_HD, 0)
  as_set(win, F_SEL, 0)
  as_set(win, F_TOP, 0)
  files_unsearch(win)
  files_tab_save(win)
endfn

fn files_tab_close win:i64 i:i64
  n = as_get(win, F_NTAB)
  if n == 0
    ret
  end
  if i > n
    ret
  end
  cur = as_get(win, F_TAB)
  files_tab_save(win)
  t = static FTAB
  base = win * 48
  lo = i * 12
  hi = n * 12
  for k lo hi
    t.u64[base + k] = t.u64[base + k + 12]
  end
  as_set(win, F_NTAB, n - 1)
  if cur > i
    cur -= 1
  end
  files_tab_load(win, imin(cur, n - 1))
endfn

fn files_go win:i64 ino:i64
  if ino == 0
    ret
  end
  d = as_get(win, F_HD)
  cur = as_get(win, F_DIR)
  if d < 8
    as_set(win, F_HIST + d, cur)
    as_set(win, F_HD, d + 1)
  else
    for k 1 8
      as_set(win, F_HIST + k - 1, as_get(win, F_HIST + k))
    end
    as_set(win, F_HIST + 7, cur)
  end
  files_unmark(win)
  as_set(win, F_DIR, ino)
  as_set(win, F_SEL, 0)
  as_set(win, F_TOP, 0)
  files_unsearch(win)
endfn

fn files_back win:i64
  d = as_get(win, F_HD)
  if d == 0
    ret
  end
  d -= 1
  files_unmark(win)
  as_set(win, F_HD, d)
  as_set(win, F_DIR, as_get(win, F_HIST + d))
  as_set(win, F_SEL, 0)
  as_set(win, F_TOP, 0)
  files_unsearch(win)
endfn

fn files_up win:i64
  cur = as_get(win, F_DIR)
  if cur > 1
    files_go(win, vfs_parent(cur))
  end
endfn

fn files_say win:i64 k:i64
  as_set(win, F_MSG, k + 1)
  as_set(win, F_MSGT, 90)
endfn

fn files_open win:i64
  n = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= n
    ret
  end
  ino = files_ino(win, sel)
  if vfs_kind(ino) == VKIND_DIR
    files_go(win, ino)
    ret
  end
  if name_ext(ino, 122, 105, 112) != 0
    app_open_file(A_ZIP, ino)
    ret
  end
  k = file_kind(ino)
  if k == 2
    app_open_file(A_IMG, ino)
  else
    app_open_file(A_EDIT, ino)
  end
endfn

; may this inode be changed? the system folder is read-only
fn files_writable ino:i64 -> i64
  sysd = files_path(AT_P_SYSTEM)
  if sysd != 0
    if vfs_is_under(ino, sysd) != 0
      ret 0
    end
  end
  ret 1
endfn

fn files_bin make:i64 -> i64
  b = files_path(AT_P_BIN)
  if b == 0
    if make != 0
      h = files_path(AT_P_HOMES)
      nb = static ATB
      n = atext(AT_F_BIN)
      s = slice nb 0 n
      b = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret b
endfn

fn files_in_bin ino:i64 -> i64
  b = files_bin(0)
  if b == 0
    ret 0
  end
  ret vfs_is_under(ino, b)
endfn

; a name for ino that is free in dir, into FTMP; returns the length, or 0 when 999 of them are taken. It is the name itself, else
; "name 2.txt", "name 3.txt" and so on; for a copy (how 1) "name-copy.txt", "name-copy 2.txt". What the file ends in stays
fn files_new_name ino:i64 dir:i64 how:i64 -> i64
  nb = static FTMP
  n = vfs_name(ino, nb)
  ret files_fit_name(dir, n, vfs_kind(ino), how)
endfn

; the same for the name of n letters that is in FTMP, of a thing of this kind
fn files_fit_name dir:i64 n:i64 kind:i64 how:i64 -> i64
  nb = static FTMP
  s = slice nb 0 n
  if vfs_find(dir, s) == 0
    ret n
  end
  o = static FBN
  for i 0 n
    o[i] = nb[i]
  end
  e = n
  if kind == VKIND_FILE
    j = n - 1
    while j > 0
      if n - j > 8
        break
      end
      if o[j] == 46
        e = j
        break
      end
      j -= 1
    end
  end
  x = n - e
  su = static FSU
  sl0 = 0
  k = 2
  if how != 0
    su[0] = 45
    su[1] = 99
    su[2] = 111
    su[3] = 112
    su[4] = 121
    sl0 = 5
    k = 1
  end
  while k < 1000
    sl = sl0
    if k > 1
      su[sl] = 32
      sl = uw_utoa(su, sl + 1, k)
    end
    b = imin(e, 31 - x - sl)
    for i2 0 b
      nb[i2] = o[i2]
    end
    for i3 0 sl
      nb[b + i3] = su[i3]
    end
    for i4 0 x
      nb[b + sl + i4] = o[e + i4]
    end
    m = b + sl + x
    s2 = slice nb 0 m
    if vfs_find(dir, s2) == 0
      ret m
    end
    k += 1
  end
  ret 0
endfn

fn files_free_name ino:i64 dir:i64 -> i64
  ret files_new_name(ino, dir, 0)
endfn

; ---------------------------------------------------------------- several files at once
fn files_marked win:i64 ino:i64 -> i64
  m = static FMK
  w = m.u64[(win & 15) * 128 + ino / 64]
  ret (w >> (ino & 63)) & 1
endfn

fn files_mark win:i64 ino:i64 on:i64
  if files_marked(win, ino) == on
    ret
  end
  m = static FMK
  at = (win & 15) * 128 + ino / 64
  m.u64[at] = m.u64[at] ^ (1 << (ino & 63))
  as_set(win, F_MARKS, as_get(win, F_MARKS) + on * 2 - 1)
endfn

fn files_unmark win:i64
  if as_get(win, F_MARKS) == 0
    ret
  end
  m = static FMK
  at = (win & 15) * 128
  for i 0 128
    m.u64[at + i] = 0
  end
  as_set(win, F_MARKS, 0)
endfn

; the rows from a to b, and no others
fn files_mark_range win:i64 a:i64 b:i64
  files_unmark(win)
  lo = imin(a, b)
  hi = imax(a, b) + 1
  n = as_get(win, F_N)
  hi = imin(hi, n)
  for i lo hi
    files_mark(win, files_ino(win, i), 1)
  end
endfn

; a file that has left the list is not selected any more
fn files_marks_keep win:i64 n:i64
  c = as_get(win, F_MARKS)
  if c == 0
    ret
  end
  l = static FLIST
  k = static FMKN
  for z 0 128
    k.u64[z] = 0
  end
  m = static FMK
  at = (win & 15) * 128
  c = 0
  for i 0 n
    ino = l.u64[win * VMAXINO + i]
    if files_marked(win, ino) != 0
      k.u64[ino / 64] = k.u64[ino / 64] | (1 << (ino & 63))
      c += 1
    end
  end
  for y 0 128
    m.u64[at + y] = k.u64[y]
  end
  as_set(win, F_MARKS, c)
endfn

; what the next step is for, into FPK: the selected files in the order of the list, or the one row; returns how many
fn files_pick win:i64 -> i64
  cnt = files_list(win)
  p = static FPK
  if as_get(win, F_MARKS) == 0
    sel = as_get(win, F_SEL)
    if sel >= cnt
      ret 0
    end
    p.u16[0] = files_ino(win, sel)
    ret 1
  end
  n = 0
  for i 0 cnt
    ino = files_ino(win, i)
    if files_marked(win, ino) != 0
      if n < 8192
        p.u16[n] = ino
        n += 1
      end
    end
  end
  if n > PICK_MAX
    files_say(win, AT_FILES_MANY)
    ret 0
  end
  ret n
endfn

; like files_pick, for a change: 0, and the reason in the status line, when one of them may not be changed
fn files_pick_own win:i64 -> i64
  n = files_pick(win)
  p = static FPK
  b = files_bin(0)
  for i 0 n
    ino = p.u16[i]
    ok = files_writable(ino)
    if ino == b
      ok = 0
    end
    if ok == 0
      files_say(win, AT_FILES_NODEL)
      ret 0
    end
  end
  ret n
endfn

; hand the first n files of FPK to a file job
fn files_job win:i64 kind:i64 n:i64 dir:i64 -> i64
  if files_send(win, n) == 0
    ret 0
  end
  if fop_batch(win, kind, n, dir) == 0
    files_say(win, AT_FILES_NOROOM)
    ret 0
  end
  ret 1
endfn

fn files_send win:i64 n:i64 -> i64
  p = static FPK
  at = 0
  while at < n
    m = imin(n - at, 2016)
    a2 = at * 2
    m2 = m * 2
    s = slice p a2 m2
    if fop_pick(win, at, s) != m
      ret 0
    end
    at += m
  end
  ret 1
endfn

; 1, and a word in the status line, while a file job runs: one at a time
fn files_wait win:i64 -> i64
  if fop_busy() != 0
    files_say(win, AT_FILES_BUSY)
    ret 1
  end
  ret 0
endfn

; where a binned item came from, or the home folder when that is gone
fn files_home_of ino:i64 -> i64
  to = vget(ino, V_FROM)
  if to != 0
    if vget(to, V_KIND) != VKIND_DIR
      to = 0
    else
      if files_in_bin(to) != 0
        to = 0
      end
    end
  end
  if to == 0
    to = files_path(AT_P_HOME)
  end
  ret to
endfn

fn files_restore win:i64
  n = files_pick(win)
  if n == 0
    ret
  end
  p = static FPK
  if files_in_bin(p.u16[0]) == 0
    ret
  end
  if files_wait(win) != 0
    ret
  end
  files_job(win, FOK_BACK, n, files_path(AT_P_HOME))
endfn

fn files_empty_bin win:i64
  b = files_bin(0)
  if b == 0
    ret
  end
  fop_delete(win, FOK_EMPTY, b)
endfn

fn files_confirm win:i64
  mode = as_get(win, F_MODE)
  if mode >= 4
    if files_wait(win) != 0
      as_set(win, F_MODE, 0)
      ret
    end
    if mode == 4
      n4 = files_pick(win)
      if n4 > 0
        files_job(win, FOK_DEL, n4, files_bin(0))
      end
    else
      files_empty_bin(win)
    end
    as_set(win, F_MODE, 0)
    ret
  end
  n = as_get(win, F_NLEN)
  nb = static FNB
  s = slice nb 0 n
  dir = as_get(win, F_DIR)
  if n > 0
    f = 0
    if mode == 1
      f = vfs_make(dir, s, VKIND_DIR)
    end
    if mode == 2
      f = vfs_make(dir, s, VKIND_FILE)
    end
    if f != 0
      files_push(FU_MADE, f, dir)
    end
    if mode == 3
      cnt = files_list(win)
      sel = as_get(win, F_SEL)
      if sel < cnt
        r = files_ino(win, sel)
        if files_writable(r) != 0
          files_push(FU_MOVED, r, vget(r, V_PARENT))
          if afs_rename(r, s) != 0
            vfs_touch(r)
          end
        end
      end
    end
  end
  as_set(win, F_MODE, 0)
endfn

fn files_start_edit win:i64 mode:i64
  if files_writable(as_get(win, F_DIR)) == 0
    files_say(win, AT_FILES_NODEL)
    ret
  end
  as_set(win, F_MODE, mode)
  as_set(win, F_NLEN, 0)
  if mode == 3
    cnt = files_list(win)
    sel = as_get(win, F_SEL)
    if sel >= cnt
      as_set(win, F_MODE, 0)
      ret
    end
    if mode >= 4
      ret
    end
    nb = static FNB
    as_set(win, F_NLEN, vfs_name(files_ino(win, sel), nb))
  end
endfn

fn files_delete win:i64
  n = files_pick_own(win)
  if n == 0
    ret
  end
  p = static FPK
  if files_in_bin(p.u16[0]) != 0
    as_set(win, F_MODE, 4)
    ret
  end
  if files_wait(win) != 0
    ret
  end
  one = 0
  if as_get(win, F_MARKS) == 0
    one = 1
  end
  if files_job(win, FOK_BIN, n, files_bin(1)) != 0
    sel = as_get(win, F_SEL)
    if one != 0
      if sel > 0
        as_set(win, F_SEL, sel - 1)
      end
    end
  end
endfn

; what is selected goes on Files' own clipboard; cut 1: the next paste moves it instead of copying it
fn files_hold win:i64 n:i64 cut:i64
  p = static FPK
  c = static FCB
  c.u64[0] = n
  c.u64[1] = cut
  for i 0 n
    c.u16[8 + i] = p.u16[i]
  end
endfn

; the selected files in one .zip beside them: the Zip app makes it
fn files_zip win:i64
  n = files_pick(win)
  if n == 0
    ret
  end
  if files_wait(win) != 0
    ret
  end
  files_send(win, n)
  r = fop_zip(win, n)
endfn

fn files_copy win:i64
  n = files_pick(win)
  if n == 0
    ret
  end
  files_hold(win, n, 0)
  files_say(win, AT_FILES_COPIED)
endfn

fn files_cut win:i64
  n = files_pick_own(win)
  if n == 0
    ret
  end
  files_hold(win, n, 1)
  files_say(win, AT_FILES_CUT)
endfn

; 1 when a file that still exists has been copied
fn files_can_paste -> i64
  c = static FCB
  n = c.u64[0]
  for i 0 n
    if vget(c.u16[8 + i], V_KIND) != 0
      ret 1
    end
  end
  ret 0
endfn

; is ino waiting to be moved: it is drawn paler
fn files_is_cut ino:i64 -> i64
  c = static FCB
  if c.u64[1] == 0
    ret 0
  end
  n = c.u64[0]
  for i 0 n
    if c.u16[8 + i] == ino
      ret 1
    end
  end
  ret 0
endfn

fn files_paste win:i64
  if files_can_paste() == 0
    ret
  end
  dir = as_get(win, F_DIR)
  if files_writable(dir) == 0
    files_say(win, AT_FILES_NODEL)
    ret
  end
  if files_wait(win) != 0
    ret
  end
  c = static FCB
  p = static FPK
  n = c.u64[0]
  kind = FOK_COPY
  if c.u64[1] != 0
    kind = FOK_MOVE
  end
  m = 0
  for i 0 n
    ino = c.u16[8 + i]
    ok = vget(ino, V_KIND)
    ; pasting what was cut into the folder it is in changes nothing
    if kind == FOK_MOVE
      if vget(ino, V_PARENT) == dir
        ok = 0
      end
    end
    if ok != 0
      p.u16[m] = ino
      m += 1
    end
  end
  if m == 0
    ret
  end
  if files_job(win, kind, m, dir) != 0
    files_unmark(win)
    if kind == FOK_MOVE
      c.u64[0] = 0
      c.u64[1] = 0
    end
  end
endfn

; the word a file job left for Files, shown once
fn files_note win:i64
  v = fop_note()
  if v != as_get(win, F_NOTE)
    as_set(win, F_NOTE, v)
    v = v & 0xffff
    if v == FN_NOROOM
      files_say(win, AT_FILES_NOROOM)
    end
    if v == FN_CHANGED
      files_say(win, AT_FILES_CHANGED)
    end
    if v == FN_NODRIVE
      files_say(win, AT_FILES_NODRIVE)
    end
    if v == FN_STOPPED
      files_say(win, AT_FILES_STOPPED)
    end
    if v == FN_PASTED
      files_say(win, AT_FILES_PASTED)
    end
    if v == FN_MOVED
      files_say(win, AT_FILES_MOVED)
    end
    if v == FN_BINNED
      files_say(win, AT_FILES_BINNED)
    end
    if v == FN_RESTORED
      files_say(win, AT_FILES_RESTORED)
    end
    if v == FN_GONE
      files_say(win, AT_FILES_GONE)
    end
    if v == FN_UNDONE
      files_say(win, AT_FILES_UNDONE)
    end
    if v == FN_BUSY
      files_say(win, AT_FILES_BUSY)
    end
  end
endfn

; a click on row idx: with Ctrl it joins or leaves what is selected, with Shift everything from the row before to it is selected;
; without either it is the one selected row, and a second click opens it
fn files_click_row win:i64 idx:i64
  n = files_list(win)
  if idx >= n
    ret
  end
  sel = as_get(win, F_SEL)
  md = click_mods()
  if md & 8 != 0
    if as_get(win, F_MARKS) == 0
      as_set(win, F_ANCH, sel)
    end
    files_mark_range(win, as_get(win, F_ANCH), idx)
    as_set(win, F_SEL, idx)
    ret
  end
  if md & 4 != 0
    if as_get(win, F_MARKS) == 0
      if sel < n
        files_mark(win, files_ino(win, sel), 1)
      end
      if sel == idx
        as_set(win, F_ANCH, idx)
        ret
      end
    end
    ino = files_ino(win, idx)
    files_mark(win, ino, 1 - files_marked(win, ino))
    as_set(win, F_SEL, idx)
    as_set(win, F_ANCH, idx)
    ret
  end
  if as_get(win, F_MARKS) == 0
    if idx == sel
      files_open(win)
      ret
    end
  end
  files_unmark(win)
  as_set(win, F_SEL, idx)
endfn

fn files_click win:i64 hit:i64 x:i64 y:i64
  if hit == 0
    ret
  end
  mode = as_get(win, F_MODE)
  if mode != 0
    if hit == 300
      files_confirm(win)
    end
    if hit == 301
      as_set(win, F_MODE, 0)
    end
    ret
  end
  as_set(win, F_QFOC, 0)
  if hit == 30
    as_set(win, F_QFOC, 1)
  end
  if hit == 31
    files_tab_new(win)
  end
  if hit >= 32
    if hit <= 35
      files_tab_go(win, hit - 32)
    end
  end
  if hit >= 36
    if hit <= 39
      files_tab_close(win, hit - 36)
    end
  end
  if hit == 40
    how = 0
    if as_get(win, F_SORT) == 0
      how = 1
    end
    as_set(win, F_SORT, how)
  end
  if hit == 41
    how = 2
    if as_get(win, F_SORT) == 2
      how = 3
    end
    as_set(win, F_SORT, how)
  end
  if hit == 17
    files_go(win, 1)
  end
  if hit == 1
    files_back(win)
  end
  if hit == 2
    files_up(win)
  end
  if hit == 3
    files_start_edit(win, 1)
  end
  if hit == 4
    files_start_edit(win, 2)
  end
  if hit == 5
    files_start_edit(win, 3)
  end
  if hit == 6
    files_copy(win)
  end
  if hit == 7
    files_paste(win)
  end
  if hit == 8
    files_delete(win)
  end
  if hit == 9
    files_undo(win)
  end
  if hit == 20
    files_restore(win)
  end
  if hit == 21
    as_set(win, F_MODE, 5)
  end
  if hit == 19
    files_zip(win)
  end
  if hit == 18
    files_cut(win)
  end
  if hit == 16
    files_go(win, files_bin(1))
  end
  if hit >= 10
    if hit <= 15
      k = AT_P_HOME + hit - 10
      if hit == 15
        k = AT_P_SYSTEM
      end
      files_go(win, files_path(k))
    end
  end
  if hit >= 100
    if hit < 300
      idx = as_get(win, F_TOP) + hit - 100
      files_click_row(win, idx)
    end
  end
endfn

fn files_key win:i64 c:i64 mods:i64
  mode = as_get(win, F_MODE)
  if mods == 4
    if mode == 0
      if c == 122
        files_undo(win)
      end
      if c == 97
        n9 = files_list(win)
        if n9 > 0
          as_set(win, F_ANCH, 0)
          files_mark_range(win, 0, n9 - 1)
        end
      end
      if c == 99
        files_copy(win)
      end
      if c == 120
        files_cut(win)
      end
      if c == 118
        files_paste(win)
      end
      if c == 102
        as_set(win, F_QFOC, 1)
      end
      if c == 116
        files_tab_new(win)
      end
      if c == 119
        files_tab_close(win, as_get(win, F_TAB))
      end
      if c >= 49
        if c <= 52
          files_tab_go(win, c - 49)
        end
      end
    end
    ret
  end
  if mode != 0
    if c == 13
      files_confirm(win)
      ret
    end
    if c == 27
      as_set(win, F_MODE, 0)
      ret
    end
    nb = static FNB
    as_set(win, F_NLEN, uw_edit(nb, as_get(win, F_NLEN), 31, c))
    ret
  end
  if c == 27
    if as_get(win, F_MARKS) != 0
      files_unmark(win)
      ret
    end
    files_unsearch(win)
    ret
  end
  if as_get(win, F_QFOC) != 0
    if c == 13
      as_set(win, F_QFOC, 0)
      ret
    end
    if c < 200
      qb = static FQ
      off = win * 32
      qs = slice qb off 32
      as_set(win, F_QLEN, uw_edit(qs, as_get(win, F_QLEN), 24, c))
      as_set(win, F_SEL, 0)
      as_set(win, F_TOP, 0)
      ret
    end
  end
  n = files_list(win)
  was = as_get(win, F_SEL)
  sel = uw_list_key(was, n, c)
  as_set(win, F_SEL, sel)
  if sel != was
    if mods & 8 != 0
      if as_get(win, F_MARKS) == 0
        as_set(win, F_ANCH, was)
      end
      files_mark_range(win, as_get(win, F_ANCH), sel)
    else
      files_unmark(win)
    end
  end
  if c == 13
    files_open(win)
  end
  if c == 8
    files_up(win)
  end
  if c == 127
    files_delete(win)
  end
endfn

fn files_tick win:i64
  t = as_get(win, F_MSGT)
  if t > 0
    as_set(win, F_MSGT, t - 1)
  end
endfn

; the line icon of a place, in its purpose colour (a 3D picture fades at this size: DESIGN.md, 7): home, documents, pictures, desktop, downloads, system, recycle bin, drive
fn place_icon i:i64 x:i64 y:i64
  g = 33
  p = PU_SLATE
  if i == 0
    p = PU_ROSE
  end
  if i == 1
    g = 5
    p = PU_AMBER
  end
  if i == 2
    g = 8
    p = PU_ROSE
  end
  if i == 3
    g = 27
  end
  if i == 4
    g = 34
    p = PU_BLUE
  end
  if i == 5
    g = 4
  end
  if i == 6
    g = 31
  end
  if i == 7
    g = 50
  end
  ic(g, x, y + 1, 20, pu_ink(p))
endfn

; the little arrow beside the column the list is sorted by, pointing up for the smallest first
fn sort_mark x:i64 y:i64 up:i64 col:i64
  ic_at(x, y, 12, col)
  if up != 0
    ic_l(4, 16, 12, 8)
    ic_l(12, 8, 20, 16)
  else
    ic_l(4, 8, 12, 16)
    ic_l(12, 16, 20, 8)
  end
endfn

; a button of the tool bar: with its word where there is room, else its picture alone, which says its word when pointed at;
; returns where the next one goes
fn files_tool id:i64 x:i64 y:i64 w:i64 ki:i64 -> i64
  if w > 40
    btni(id, x, y, w, ki)
  else
    btn_box(x, y, 40, 36, 0)
    ic(ki >> 16, x + 11, y + 9, 18, th_ink())
    hit(id, x, y, 40, 36)
    ux_hint(x, y, 40, 36, 512 + (ki & 65535))
  end
  ret x + w + 8
endfn

fn files_draw win:i64 x:i64 y:i64 w:i64 h:i64
  files_note(win)
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  cur = as_get(win, F_DIR)
  if cur == 0
    cur = 1
  end
  sx = x + 20
  top = y + TITLEH + 12
  ; sidebar
  dk(F_SMALL, sx, top, AT_FILES_PLACES, mut)
  home = files_path(AT_P_HOME)
  for i 0 6
    py = top + 28 + i * 38
    k = AT_FILES_HOME + i
    ino = files_path(AT_P_HOME + i)
    if i == 5
      k = AT_FILES_SYS
      ino = files_path(AT_P_SYSTEM)
    end
    sel = 0
    if ino == cur
      sel = 1
    end
    row_bg(sx - 6, py - 4, 190, 34, sel)
    place_icon(i, sx + 3, py + 2)
    dk(F_BODY, sx + 38, py + 1, k, ink)
    hit(10 + i, sx - 6, py - 4, 190, 34)
  end
  bin = files_bin(0)
  bsel = 0
  if bin != 0
    if bin == cur
      bsel = 1
    end
  end
  by = top + 28 + 6 * 38
  row_bg(sx - 6, by - 4, 190, 34, bsel)
  place_icon(6, sx + 3, by + 2)
  dk(F_BODY, sx + 38, by + 1, AT_FILES_BIN, ink)
  hit(16, sx - 6, by - 4, 190, 34)
  ; devices
  uy = y + h - 58
  dy = by + 46
  if dy + 66 < uy
    sep(sx, dy, 178)
    dk(F_SMALL, sx, dy + 12, AT_FILES_DEVICES, mut)
    dsel = 0
    if cur == 1
      dsel = 1
    end
    row_bg(sx - 6, dy + 36, 190, 34, dsel)
    place_icon(7, sx + 3, dy + 42)
    dk(F_BODY, sx + 38, dy + 41, AT_FILES_DRIVE, ink)
    hit(17, sx - 6, dy + 36, 190, 34)
  end
  ; drive usage: the sealed drive as the kernel measured it; without one, what the files in memory take
  pct = 0
  disk = 0
  if sys_get(SYS_OK) != 0
    disk = sys_get(SYS_DISK)
  end
  uw = dk(F_SMALL, sx, uy, AT_FILES_DRIVE, mut)
  rrect(sx + uw + 7, uy + 8, 4, 4, pk(2, mut, 256))
  if disk > 0
    free = sys_get(SYS_DISKFREE)
    pct = (disk - free) * 100 / disk
    ; the desktop holds the files of the home folder in memory: no more than that can be added now
    free = imin(free, (VARENA - vfs_used()) / 1024)
    free = free / 1024
    k = AT_FILES_MBFREE
    if free >= 10240
      free = free / 1024
      k = AT_FILES_GBFREE
    end
    nw = dnum(F_SMALL, sx + uw + 18, uy, free, mut)
    dk(F_SMALL, sx + uw + 18 + nw, uy, k, mut)
  else
    used = vfs_used()
    pct = used * 100 / VARENA
    nw = dnum(F_SMALL, sx + uw + 18, uy, (VARENA - used) >> 20, mut)
    dk(F_SMALL, sx + uw + 18 + nw, uy, AT_FILES_MBFREE, mut)
  end
  rrect(sx, uy + 27, 184, 6, pk(3, th_ink(), 34))
  rrect(sx, uy + 27, imax(184 * pct / 100, 6), 6, pk(3, th_soft(), 256))
  ; the line between the places and the folder
  rrect(x + 212, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
  ; toolbar
  mx = x + 228
  mw = w - 228 - 24
  lx = x + 213
  lw = w - 213 - 1
  mode = as_get(win, F_MODE)
  tabs = as_get(win, F_NTAB)
  if tabs > 0
    tw2 = imin(190, (mw - 8) / (tabs + 1))
    t = static FTAB
    ntab = tabs + 1
  for i 0 ntab
      d = t.u64[(win * 4 + i) * 12]
      sel2 = 0
      if i == as_get(win, F_TAB)
        d = cur
        sel2 = 1
      end
      tx = mx + i * tw2
      row_bg(tx, top - 4, tw2 - 6, 34, sel2)
      tn = static FTMP
      nl2 = vfs_name(d, tn)
      ts = slice tn 0 nl2
      dtf(F_SMALL, tx + 10, top + 4, ts, fit(tw2 - 54, ink))
      hit(32 + i, tx, top - 4, tw2 - 38, 34)
      cx = static FSZ
      cx[0] = 120
      cs = slice cx 0 1
      dt(F_SMALL, tx + tw2 - 28, top + 3, cs, mut)
      hit(36 + i, tx + tw2 - 38, top - 4, 32, 34)
    end
    top += 42
  end
  tb2 = static FNB
  bk = static FTMP
  bk[0] = 143
  s1 = slice bk 0 1
  btns(1, mx, top, 40, s1)
  if as_get(win, F_HD) == 0
    ux_off(mx, top, 40, 36, T_W_NOBACK)
  end
  bk[0] = 130
  btns(2, mx + 48, top, 40, s1)
  fx = mx + 96
  fw = mw - 96
  if mode >= 4
    q = AT_FILES_SURE
    if mode == 5
      q = AT_FILES_SUREALL
    end
    dk(F_BODY, fx + 8, top + 6, q, ink)
    hot_set(1)
    btn(300, fx + fw - 188, top, 90, AT_FILES_DELETE)
    btn(301, fx + fw - 90, top, 90, AT_FILES_CANCEL)
  end
  if mode == 0
    pb = static FTMP
    pn = vfs_path(cur, pb)
    ps = slice pb 0 pn
    pw = fw - 236
    tfield(fx, top, pw, ps, 0)
    qb = static FQ
    off = win * 32
    qn = as_get(win, F_QLEN)
    qs = slice qb off qn
    qx = fx + pw + 8
    sfield(qx, top, 180, qs, as_get(win, F_QFOC))
    hit(30, qx, top, 180, 36)
    pl = static FSZ
    pl[0] = 43
    ps1 = slice pl 0 1
    btns(31, fx + fw - 40, top, 40, ps1)
  end
  if mode >= 1
   if mode <= 3
    nl = as_get(win, F_NLEN)
    ns = slice tb2 0 nl
    kk = AT_FILES_NEWDIR
    if mode == 2
      kk = AT_FILES_NEWFILE
    end
    if mode == 3
      kk = AT_FILES_RENAME
    end
    tfield(fx, top, fw - 196, ns, 1)
    dk(F_SMALL, fx + 8, top - 18, kk, mut)
    hot_set(1)
    btn(300, fx + fw - 188, top, 90, AT_FILES_OK)
    btn(301, fx + fw - 90, top, 90, AT_FILES_CANCEL)
   end
  end
  sep(lx, top + 47, lw)
  ry = top + 58
  inbin = files_in_bin(cur)
  if inbin != 0
    btn(20, mx, ry, 100, AT_FILES_RESTORE)
    btn(8, mx + 108, ry, 92, AT_FILES_DELETE)
    btn(21, mx + 208, ry, 116, AT_FILES_EMPTYBIN)
  else
    ; words where they fit, pictures alone in a narrow window
    r1 = 40
    r2 = 40
    r3 = 40
    r4 = 40
    if mw >= 860
      r1 = 80
      r2 = 90
      r3 = 96
      r4 = 112
    end
    bx = files_tool(3, mx, ry, 132, 1 << 16 | AT_FILES_NEWDIR)
    bx = files_tool(4, bx, ry, 116, 5 << 16 | AT_FILES_NEWFILE)
    bx = files_tool(18, bx, ry, r1, 78 << 16 | AT_FILES_CUTB)
    bx = files_tool(6, bx, ry, r2, 29 << 16 | AT_FILES_COPY)
    px = bx
    bx = files_tool(7, bx, ry, r3, 30 << 16 | AT_FILES_PASTE)
    if files_can_paste() == 0
      ux_off(px, ry, r3, 36, T_W_NOPASTE)
    end
    bx = files_tool(5, bx, ry, r4, 28 << 16 | AT_FILES_RENAME)
    bx = files_tool(8, bx, ry, 102, 31 << 16 | AT_FILES_DELETE)
    bx = files_tool(19, bx, ry, 76, 91 << 16 | AT_FILES_ZIP)
  end
  ; list
  sep(lx, ry + 47, lw)
  hy = ry + 56
  how = as_get(win, F_SORT)
  c2 = mx + mw - 236
  c3 = mx + mw - 126
  dk(F_SMALL, mx + 44, hy, AT_FILES_NAME, mut)
  if how < 2
    sort_mark(c2 - 32, hy + 4, 1 - how, mut)
  end
  hit(40, mx + 30, hy - 8, c2 - mx - 44, 34)
  rrect(c2 - 12, hy - 1, 1, 24, pk(0, th_line(), 256))
  szw = dk(F_SMALL, c2, hy, AT_FILES_SIZE, mut)
  if how >= 2
    sort_mark(c2 + szw + 10, hy + 4, how - 2, mut)
  end
  hit(41, c2 - 10, hy - 8, 104, 34)
  khead = AT_FILES_KIND
  if as_get(win, F_QLEN) > 0
    khead = AT_FILES_IN
  end
  rrect(c3 - 12, hy - 1, 1, 24, pk(0, th_line(), 256))
  dk(F_SMALL, c3, hy, khead, mut)
  sep(lx, hy + 28, lw)
  ly = hy + 29
  vis = (y + h - 48 - ly) / 44
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    sel = imax(cnt - 1, 0)
    as_set(win, F_SEL, sel)
  end
  tp = uw_scroll_to(as_get(win, F_TOP), sel, vis, cnt)
  as_set(win, F_TOP, tp)
  if cnt == 0
    none = AT_FILES_EMPTY
    if as_get(win, F_QLEN) > 0
      none = AT_FILES_NOMATCH
    end
    dk(F_BODY, mx + 44, ly + 12, none, mut)
  end
  nm = static FTMP
  marks = as_get(win, F_MARKS)
  for i 0 vis
    idx = tp + i
    if idx < cnt
      ino = files_ino(win, idx)
      ry2 = ly + i * 44
      selflag = 0
      if marks == 0
        if idx == sel
          selflag = 1
        end
      else
        selflag = files_marked(win, ino)
      end
      if selflag != 0
        if ss_get(S_DARK) != 0
          rrect(lx, ry2, lw, 44, pk(0, th_acc(), row_a()))
        else
          rrect(lx, ry2, lw, 44, pk(0, th_ink(), 30))
        end
      end
      kd = vfs_kind(ino)
      file_icon(mx + 6, ry2 + 10, kd - 1)
      nn = vfs_name(ino, nm)
      ns2 = slice nm 0 nn
      nc = ink
      if files_is_cut(ino) != 0
        nc = mut
      end
      dtf(F_BODY, mx + 44, ry2 + 11, ns2, fit(mw - 300, nc))
      kk = AT_FILES_KFOLDER
      if kd == VKIND_FILE
        kk = AT_FILES_KTEXT
        fk = file_kind(ino)
        if fk == 2
          kk = AT_FILES_KIMAGE
        end
        if name_ext(ino, 122, 105, 112) != 0
          kk = AT_FILES_ZIP
        end
        sb = static FSZ
        sn = fsize(afs_size(ino), sb)
        ss = slice sb 0 sn
        dt(F_SMALL, c2, ry2 + 12, ss, mut)
      end
      if as_get(win, F_QLEN) > 0
        ; a search result says which folder it is in
        fb2 = static FTMP
        fl = vfs_name(vget(ino, V_PARENT), fb2)
        fs2 = slice fb2 0 fl
        dtf(F_SMALL, c3, ry2 + 12, fs2, fit(126, mut))
      else
        dk(F_SMALL, c3, ry2 + 12, kk, mut)
      end
      hit(100 + i, lx, ry2, lw, 44)
    end
  end
  ; status line
  st = y + h - 38
  sep(lx, st - 9, lw)
  stb = static FTMP
  sn2 = uw_utoa(stb, 0, cnt)
  ss2 = slice stb 0 sn2
  tw = dt(F_SMALL, mx, st, ss2, mut)
  kk2 = AT_FILES_ITEMS
  if cnt == 1
    kk2 = AT_FILES_ITEM
  end
  tw += dk(F_SMALL, mx + tw, st, kk2, mut)
  if marks > 0
    sn3 = uw_utoa(stb, 0, marks)
    ss3 = slice stb 0 sn3
    tw += dt(F_SMALL, mx + tw + 16, st, ss3, ink) + 16
    tw += dk(F_SMALL, mx + tw, st, AT_FILES_SELECTED, ink)
  end
  if files_can_undo() != 0
    btn(9, mx + mw - 90, st - 6, 90, AT_FILES_UNDO)
  end
  if as_get(win, F_MSGT) > 0
    dk(F_SMALL, mx + imax(160, tw + 24), st, as_get(win, F_MSG) - 1, th_acc_text())
  end
endfn

; its part of the File (1), Edit (2) and View (3) menus of the top bar
fn files_bar win:i64 m:i64
  if as_get(win, F_MODE) != 0
    ; a name is being typed
    if m == 2
      ctx_line(win)
      ret
    end
    ctx_new()
    ctx_show(win)
    ret
  end
  if m == 2
    if as_get(win, F_QFOC) != 0
      ctx_line(win)
      ret
    end
  end
  n = files_list(win)
  sel = as_get(win, F_SEL)
  no = ctx_if(files_writable(as_get(win, F_DIR)), T_W_FIXED)
  own = T_W_NOFILE
  one = T_W_NOFILE
  if sel < n
    one = 0
    ino = files_ino(win, sel)
    own = ctx_if(files_writable(ino), T_W_FIXED)
    if files_in_bin(ino) != 0
      own = T_W_FIXED
    end
  end
  ctx_new()
  if m == 1
    ctx_hit(AT_CX_NEWF, 1, 3, no)
    ctx_hit(AT_CX_NEWFI, 5, 4, no)
    ctx_hit(AT_CX_NEWTAB, 22, 31, 0)
    ctx_sep()
    ctx_put(AT_CX_OPEN, 1, CT_KEY << 32 | 13, one)
    ctx_hit(AT_CX_REN, 28, 5, own)
    ctx_hit(AT_CX_DEL, 31, 8, own)
    ctx_hit(AT_FILES_ZIP, 91, 19, one)
  end
  if m == 2
    ctx_hit(AT_CX_UNDO, 56, 9, ctx_if(files_can_undo(), T_W_NOUNDO))
    ctx_sep()
    ctx_ctrl(AT_CX_CUT, 78, 120, own)
    ctx_ctrl(AT_CX_COPY, 57, 99, one)
    ctx_hit(AT_CX_PASTE, 75, 7, ctx_if(files_can_paste(), T_W_NOPASTE))
    ctx_sep()
    ctx_ctrl(AT_CX_ALL, 79, 97, 0)
  end
  if m == 3
    ctx_hit(AT_CX_BYNAME, 82, 40, 0)
    ctx_hit(AT_CX_BYSIZE, 82, 41, 0)
  end
  ctx_show(win)
endfn
; the right button (apps/sdk.p, ctx_show): on a file or folder, on a place, or where nothing is
fn files_right win:i64 hit:i64
  if ctx_bar(hit) != 0
    files_bar(win, ctx_bar(hit))
    ret
  end
  ctx_new()
  if as_get(win, F_MODE) != 0
    ctx_line(win)
    ret
  end
  if hit == 30
    as_set(win, F_QFOC, 1)
    ctx_line(win)
    ret
  end
  as_set(win, F_QFOC, 0)
  n = files_list(win)
  row = 0
  if hit < 0
    row = 1
  end
  if hit >= 100
    if hit < 300
      row = as_get(win, F_TOP) + hit - 100
      if row < n
        ; one of several that are selected keeps them all; another one takes their place
        if files_marked(win, files_ino(win, row)) == 0
          files_unmark(win)
        end
      end
      as_set(win, F_SEL, row)
      row = 1
    end
  end
  sel = as_get(win, F_SEL)
  if sel >= n
    row = 0
  end
  wr = ctx_if(files_writable(as_get(win, F_DIR)), T_W_FIXED)
  paste = ctx_if(files_can_paste(), T_W_NOPASTE)
  if hit >= 10
    if hit <= 17
      ctx_hit(AT_CX_OPEN, 1, hit, 0)
      if hit == 16
        ctx_sep()
        ctx_hit(AT_CX_EMPTY, 31, 21, 0)
      end
      ctx_show(win)
      ret
    end
  end
  if row != 0
    ino = files_ino(win, sel)
    own = ctx_if(files_writable(ino), T_W_FIXED)
    ctx_put(AT_CX_OPEN, 1, CT_KEY << 32 | 13, 0)
    ctx_sep()
    if files_in_bin(ino) != 0
      ctx_hit(AT_CX_BACK, 56, 20, 0)
      ctx_hit(AT_CX_DEL, 31, 8, 0)
      ctx_show(win)
      ret
    end
    ctx_ctrl(AT_CX_CUT, 78, 120, own)
    ctx_ctrl(AT_CX_COPY, 57, 99, 0)
    ctx_hit(AT_CX_PASTE, 75, 7, paste)
    ctx_sep()
    ctx_hit(AT_CX_REN, 28, 5, own)
    ctx_hit(AT_CX_DEL, 31, 8, own)
    ctx_hit(AT_FILES_ZIP, 91, 19, 0)
    ctx_show(win)
    ret
  end
  ctx_hit(AT_CX_NEWF, 1, 3, wr)
  ctx_hit(AT_CX_NEWFI, 5, 4, wr)
  ctx_sep()
  ctx_hit(AT_CX_PASTE, 75, 7, paste)
  ctx_hit(AT_CX_UNDO, 56, 9, ctx_if(files_can_undo(), T_W_NOUNDO))
  ctx_sep()
  ctx_hit(AT_CX_BYNAME, 82, 40, 0)
  ctx_hit(AT_CX_BYSIZE, 82, 41, 0)
  ctx_sep()
  ctx_hit(AT_CX_NEWTAB, 22, 31, 0)
  ctx_show(win)
endfn
