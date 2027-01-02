; apps/files.p: Files. Folder tree on the left, sorted listing, toolbar (back, up, new folder, new file, rename,
; copy, paste, delete), keyboard (arrows, Enter opens, Backspace goes up, Delete, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+Z). Delete moves
; to the Recycle bin, where things can be put back or deleted for good; Undo takes back one change after the other, and what was
; done to several files at once in one step. Ctrl or Shift with a click, Shift with an arrow and Ctrl+A select several files.
; Search (Ctrl+F) looks through the current folder and everything under it, names first, then what is in the files (apps/seek.p). Up to four tabs (Ctrl+T, Ctrl+W,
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
const F_QFOC 11     ; the search field takes the keys
const F_QLEN 12
const F_SORT 13     ; 0 name, 1 name backwards, 2 largest first, 3 smallest first
const F_HIST 16
static FQ 512       ; 32 bytes of search text per window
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
; what was on the clipboard when FCB was filled (files_clipno)
static FCK 8
const F_MARKS 24    ; how many are selected together, 0 when only the row F_SEL is
const F_ANCH 25     ; the row a selection with Shift begins at
const F_VIEW 27     ; 0 a list, 1 tiles
const F_COLS 28     ; how many tiles stand side by side, 1 in a list
const F_FD 29       ; how many folders Forward can go to; they are in F_FWD, the nearest last
const F_FWD 32
const F_CRMB 40     ; the folders of the path as it is drawn, eight at most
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
    n = seek_add(win, n)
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

; the app that claims files whose names end like this one (`opens` in an app's app.txt, prog/OPENS for the desktop's own), or the Editor
fn file_app ino:i64 -> i64
  t = static FTMP
  n = vfs_name(ino, t)
  k = 0
  i = n - 1
  lim = n - 8
  while i > 0
    if i < lim
      break
    end
    if t[i] == 46
      k = 1
      break
    end
    i -= 1
  end
  if k != 0
    k = 0
    i += 1
    while i < n
      c = t[i]
      if c >= 65
        if c <= 90
          c += 32
        end
      end
      k = (k << 8) | c
      i += 1
    end
    a = pkg_opens(k)
    if a != 0
      ret a
    end
  end
  ret A_EDIT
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
  if n >= 1073741824
    u = 71
    v = n / 1048576 * 10 / 1024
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
  seek_stop(win)
  files_unmark(win)
  as_set(win, F_QLEN, 0)
  as_set(win, F_QFOC, 0)
endfn

; ---------------------------------------------------------------- its tabs (apps/tabs.p): the folder, the way there and back, what was searched
fn files_pack win:i64 o:buf -> i64
  if len(o) < 384
    ret 0 - 1
  end
  at = tk_put(win, 0, 40, o, 0)
  q = static FQ
  for i 0 32
    o[at + i] = q[win * 32 + i]
  end
  ret at + 32
endfn
fn files_unpack win:i64 s:buf
  files_unsearch(win)
  if len(s) < 352
    files_init(win)
    ret
  end
  at = tk_got(win, 0, 40, s, 0)
  q = static FQ
  for i 0 32
    q[win * 32 + i] = s[at + i]
  end
  as_set(win, F_QFOC, 0)
  as_set(win, F_MODE, 0)
  as_set(win, F_MSGT, 0)
  as_set(win, F_MARKS, 0)
  as_set(win, F_NOTE, fop_note())
  if tk_drove() != 0
    ; folders that are not there any more
    home = files_path(AT_P_HOME)
    for k 0 17
      i = files_file(s, k)
      if as_get(win, i) == 0
        as_set(win, i, home)
      end
    end
  end
  ; the folder may have gone meanwhile
  if as_get(win, F_DIR) > 1
    if vfs_kind(as_get(win, F_DIR)) != VKIND_DIR
      as_set(win, F_DIR, files_path(AT_P_HOME))
      as_set(win, F_SEL, 0)
      as_set(win, F_TOP, 0)
    end
  end
endfn
; what is kept after a restart (apps/tabs.p): all of it, with the folders by their paths
fn files_keep win:i64 b:buf -> i64
  b.u64[F_MODE] = 0
  b.u64[F_MSGT] = 0
  b.u64[F_MARKS] = 0
  ret len(b)
endfn
fn files_file b:buf k:i64 -> i64
  if k == 0
    ret F_DIR
  end
  if k <= 8
    ret F_HIST + k - 1
  end
  if k <= 16
    ret F_FWD + k - 9
  end
  ret 0 - 1
endfn
; a new tab begins at home, sorted and shown as the last one
fn files_fresh win:i64
  so = as_get(win, F_SORT)
  v = as_get(win, F_VIEW)
  files_unsearch(win)
  files_init(win)
  as_set(win, F_SORT, so)
  as_set(win, F_VIEW, v)
endfn
fn files_tabname win:i64 o:buf -> i64
  d = as_get(win, F_DIR)
  n = crumb_name(d)
  if n < 0
    n = tk_text(0 - 1 - n, o)
  else
    t = static FTMP
    for i 0 n
      o[i] = t[i]
    end
  end
  o[n] = 0
  n += 1
  b = static TKN
  m = vfs_path(d, b)
  for i 0 m
    o[n + i] = b[i]
  end
  ret n + m
endfn
; folder ino in a tab of its own
fn files_tab_at win:i64 ino:i64
  if tabs_new(win) != 0
    as_set(win, F_DIR, ino)
  end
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
  as_set(win, F_FD, 0)
  files_unmark(win)
  as_set(win, F_DIR, ino)
  as_set(win, F_SEL, 0)
  as_set(win, F_TOP, 0)
  files_unsearch(win)
endfn

; the folder that Back left
fn files_forward win:i64
  f = as_get(win, F_FD)
  if f == 0
    ret
  end
  to = as_get(win, F_FWD + f - 1)
  files_go(win, to)
  as_set(win, F_FD, f - 1)
endfn

fn files_back win:i64
  d = as_get(win, F_HD)
  if d == 0
    ret
  end
  f = as_get(win, F_FD)
  if f < 8
    as_set(win, F_FWD + f, as_get(win, F_DIR))
    as_set(win, F_FD, f + 1)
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

; a program for some system, by how the file begins (Windows and MS-DOS, Linux, macOS, a Windows installer package): it is
; handed to Program Check (apps/check.p), never to the Editor
fn file_is_prog ino:i64 -> i64
  t = static FTMP
  s = slice t 0 8
  if afs_read(ino, 0, s, 8) < 4
    ret 0
  end
  a = t[0] | (t[1] << 8) | (t[2] << 16) | (t[3] << 24)
  if (a & 0xffff) == 0x5a4d
    ret 1
  end
  if a == 0x464c457f
    ret 1
  end
  if a == 0xfeedface
    ret 1
  end
  if a == 0xfeedfacf
    ret 1
  end
  if a == 0xe011cfd0
    ret 1
  end
  ret 0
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
  ; an app that claims the file's ending opens it; a program by what is in it is looked at, never run (Program Check)
  a = file_app(ino)
  if a == A_EDIT
    if file_is_prog(ino) != 0
      a = A_CHECK
    end
  end
  app_open_file(a, ino)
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

; what is selected goes on the clipboard: its names as text, and as the second form the folder and the names, a line each, a folder again
; where it changes. Files keeps the numbers too, and whether the next paste moves them (cut): that holds as long as the clipboard does
fn files_hold win:i64 n:i64 cut:i64
  p = static FPK
  c = static FCB
  c.u64[0] = n
  c.u64[1] = cut
  for i 0 n
    c.u16[8 + i] = p.u16[i]
  end
  f = static FLB
  m = 0
  for i 0 n
    if m > 16000
      break
    end
    d = slice f m 128
    k = vfs_name(c.u16[8 + i], d)
    m += k
    f[m] = 10
    m += 1
  end
  m = imax(m - 1, 0)
  s = slice f 0 m
  clip_set(s)
  q = static FCK
  q.u64[0] = files_clipno()
  m = 0
  dir = 0
  for i 0 n
    if m > 15000
      ; too many to name them all: they can be pasted in Files alone
      ret
    end
    ino = c.u16[8 + i]
    if vget(ino, V_PARENT) != dir
      dir = vget(ino, V_PARENT)
      d = slice f m 1024
      m += vfs_path(dir, d)
      f[m] = 10
      m += 1
    end
    d = slice f m 128
    m += vfs_name(ino, d)
    f[m] = 10
    m += 1
  end
  s = slice f 0 m
  clip_form(2, s, 0)
endfn
static FLB 18432
; the n files that window win carries are to be pasted into another app: they go on the clipboard. 0 when they are gone
fn files_clip win:i64 n:i64 -> i64
  fop_offer(win, n)
  q = static FOQ
  w = static FOW
  n = imin(w.u64[1], 2048)
  w.u64[1] = 0
  p = static FPK
  for i 0 n
    p.u16[i] = q.u16[i]
  end
  if n > 0
    files_hold(win, n, 0)
  end
  ret n
endfn
; a number that says what text is on the clipboard
fn files_clipno -> i64
  t = static CLIP
  n = clip_len()
  h = n + 1
  for i 0 n
    h = h * 31 + t[i]
  end
  ret h
endfn
; the files that are on the clipboard are in FCB, from whichever app they come: how many
fn files_held -> i64
  c = static FCB
  h = files_clipno()
  q = static FCK
  if q.u64[0] == h
    ret c.u64[0]
  end
  c.u64[0] = 0
  c.u64[1] = 0
  if clip_kind() != 2
    ret 0
  end
  q.u64[0] = h
  m = clip_rich()
  r = static CLIPR
  dir = 0
  n = 0
  a = 0
  while a < m
    e = a
    while e < m
      if r[e] == 10
        break
      end
      e += 1
    end
    if e > a
      w = e - a
      s = slice r a w
      if r[a] == 47
        dir = afs_resolve(1, s)
      else
        ino = 0
        if dir != 0
          ino = vfs_find(dir, s)
        end
        if ino != 0
          if n < 2048
            c.u16[8 + n] = ino
            n += 1
          end
        end
      end
    end
    a = e + 1
  end
  c.u64[0] = n
  ret n
endfn
; a picture on the clipboard becomes a file in folder dir: "Picture.png", "Picture 2.png" ...
fn files_paste_pic win:i64 dir:i64
  b = static FLB
  h = slice b 1024 16
  r = clip_pic_read(0, h)
  a = static ATB
  for k 1 1000
    n = atext(AT_CL_PICT)
    for i 0 n
      b[i] = a[i]
    end
    if k > 1
      b[n] = 32
      n = uw_utoa(b, n + 1, k)
    end
    ; the ending says what its first bytes are: PNG, JPEG, BMP or NeOS's own
    x = 0x676e702e
    if b[1024] == 255
      x = 0x67706a2e
    end
    if b[1024] == 66
      x = 0x706d622e
    end
    if b[1024] == 78
      x = 0x6d696e2e
    end
    for i 0 4
      b[n + i] = (x >> (i * 8)) & 255
    end
    n += 4
    s = slice b 0 n
    if vfs_find(dir, s) == 0
      ino = vfs_make(dir, s, VKIND_FILE)
      if ino == 0
        files_say(win, AT_FILES_NOROOM)
        ret
      end
      if clip_pic_into(ino) == 0
        r = vfs_remove(ino)
        files_say(win, AT_FILES_NOROOM)
        ret
      end
      files_say(win, AT_FILES_PASTED)
      ret
    end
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
  if clip_kind() == 1
    ret 1
  end
  c = static FCB
  n = files_held()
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
  n = files_held()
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
  if clip_kind() == 1
    files_paste_pic(win, dir)
    ret
  end
  if files_wait(win) != 0
    ret
  end
  c = static FCB
  p = static FPK
  n = files_held()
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
; files are picked up from row id: the chosen ones when it is one of them, else that one alone
fn files_drag win:i64 id:i64
  if as_get(win, F_MODE) == 6
    so_drag(win, id)
    ret
  end
  if as_get(win, F_MODE) != 0
    ret
  end
  n = files_list(win)
  idx = as_get(win, F_TOP) + id - 100
  if idx >= n
    ret
  end
  ino = files_ino(win, idx)
  if files_marked(win, ino) == 0
    files_unmark(win)
  end
  if as_get(win, F_MARKS) == 0
    as_set(win, F_SEL, idx)
  end
  n = files_pick_own(win)
  if n == 0
    ret
  end
  if files_send(win, n) != 0
    carry_give(win, ino, n)
  end
endfn

; the folder of area id: a place, a step of the path, a folder in the list, or the list itself
fn files_drop_dir win:i64 id:i64 -> i64
  if id == 16
    ret files_bin(1)
  end
  if id >= 100
    idx = as_get(win, F_TOP) + id - 100
    if idx >= files_list(win)
      ret 0
    end
    ret files_ino(win, idx)
  end
  if id >= 50
    if id < 58
      ret as_get(win, F_CRMB + id - 50)
    end
    ret as_get(win, F_DIR)
  end
  ret files_path(AT_P_HOME + clamp(id - 10, 0, 4))
endfn

; files were let go over area id: they move there; with Ctrl they are copied; over the bin they are deleted
fn files_drop win:i64 id:i64 mods:i64
  if as_get(win, F_MODE) == 6
    so_drop(win, id)
    ret
  end
  dir = files_drop_dir(win, id)
  p = static FPK
  n = 0
  loop
    a = n * 2
    s = slice p a 4032
    all = fop_picked(n, s)
    if all <= 0
      break
    end
    n = imin(all, n + 2016)
    if n >= all
      break
    end
    if n + 2016 > 8192
      break
    end
  end
  if n == 0
    ret
  end
  if as_get(win, F_MODE) != 0
    ret
  end
  if vfs_kind(dir) != VKIND_DIR
    ret
  end
  kind = FOK_MOVE
  if files_in_bin(dir) != 0
    kind = FOK_BIN
    dir = files_bin(1)
  else
    if mods & 4 != 0
      kind = FOK_COPY
    end
    if files_writable(dir) == 0
      files_say(win, AT_FILES_NODEL)
      ret
    end
  end
  m = 0
  for i 0 n
    ino = p.u16[i]
    ; onto one of them, or into what is inside one of them: nothing to do
    if vfs_is_under(dir, ino) != 0
      ret
    end
    ok = 1
    if kind == FOK_BIN
      if files_in_bin(ino) != 0
        ok = 0
      end
    end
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
  if files_wait(win) != 0
    ret
  end
  if files_job(win, kind, m, dir) != 0
    files_unmark(win)
  end
endfn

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
  if mode == 6
    if hit >= 18
      so_click(win, hit)
      ret
    end
    ; another place: the preview is over
    as_set(win, F_MODE, 0)
    mode = 0
  end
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
    r = tabs_new(win)
  end
  if hit >= 550
    if hit <= 557
      ; one of the places
      if tabs_new(win) != 0
        files_click(win, hit - 540, x, y)
        as_set(win, F_HD, 0)
      end
      ret
    end
  end
  if hit == 32
    ino = files_ino(win, as_get(win, F_SEL))
    if vfs_kind(ino) == VKIND_DIR
      files_tab_at(win, ino)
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
  if hit == 47
    so_open(win, 0)
  end
  if hit == 48
    so_open(win, 1)
  end
  if hit == 42
    files_forward(win)
  end
  if hit == 43
    as_set(win, F_VIEW, 0)
  end
  if hit == 44
    as_set(win, F_VIEW, 1)
  end
  if hit == 45
    ; New: what can be made here
    no = ctx_if(files_writable(as_get(win, F_DIR)), T_W_FIXED)
    ctx_new()
    ctx_hit(AT_CX_NEWF, 1, 3, no)
    ctx_hit(AT_CX_NEWFI, 5, 4, no)
    ctx_sep()
    ctx_hit(AT_CX_NEWTAB, 22, 31, 0)
    ctx_show(win)
  end
  if hit == 46
    files_open(win)
  end
  if hit >= 50
    if hit < 58
      to = as_get(win, F_CRMB + hit - 50)
      if to != as_get(win, F_DIR)
        files_go(win, to)
      end
    end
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
  if c == 205
    ; F2
    if mode == 0
      files_start_edit(win, 3)
    end
    ret
  end
  if mode == 6
    so_key(win, c, mods)
    ret
  end
  if as_get(win, F_QFOC) != 0
    if mode == 0
      if ln_takes(c) != 0
        qb = static FQ
        off = win * 32
        qs = slice qb off 32
        was = as_get(win, F_QLEN)
        qn = ln_edit(qs, was, 24, c)
        if either(c, 200, 201) == 0
          if ln(0) & 4 == 0
            was = 0 - 1
          end
        end
        if qn != was
          as_set(win, F_QLEN, qn)
          seek_start(win, as_get(win, F_DIR), qs, qn)
          as_set(win, F_SEL, 0)
          as_set(win, F_TOP, 0)
        end
        ret
      end
    end
  end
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
      ret
    end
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
    as_set(win, F_NLEN, ln_edit(nb, as_get(win, F_NLEN), 31, c))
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
  end
  n = files_list(win)
  was = as_get(win, F_SEL)
  cols = imax(as_get(win, F_COLS), 1)
  k2 = c
  if cols > 1
    if c == 200
      k2 = 202
    end
    if c == 201
      k2 = 203
    end
  end
  sel = uw_list_key(was, n, k2)
  if cols > 1
    if c == 202
      sel = was
      if was >= cols
        sel = was - cols
      end
    end
    if c == 203
      sel = was
      if was + cols < n
        sel = was + cols
      end
    end
  end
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
  seek_tick()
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

; ---------------------------------------------------------------- the path, the tiles and the pane of what is chosen
const FP_W 280      ; the pane at the right, where the window is wide enough for it
fn files_wide w:i64 -> i64
  if w >= 1040
    ret 1
  end
  ret 0
endfn

; the path as places to press: from Home, or from the drive for what lies outside it. fw = x << 16 | its width
fn files_path_bar win:i64 y:i64 fw:i64
  x = fw >> 16
  w = fw & 65535
  field_box(x, y, w, 0)
  ink = th_ink()
  mut = th_muted()
  home = files_path(AT_P_HOME)
  cur = as_get(win, F_DIR)
  if cur == 0
    cur = 1
  end
  ; from the folder that is open upwards
  c = static FCRB
  n = 0
  a = cur
  while n < 8
    c.u64[n] = a
    n += 1
    if a == home
      break
    end
    if a <= 1
      break
    end
    a = vfs_parent(a)
  end
  ; as many of the last ones as there is room for
  room = w - 44
  m = 0
  while m < n
    f = F_BODY
    tw = crumb_w(c.u64[m]) + 26
    if tw > room
      if m > 0
        break
      end
    end
    room = room - tw
    m += 1
  end
  g = 50
  if c.u64[n - 1] == home
    g = 33
  end
  ic(g, x + 12, y + 8, 20, mut)
  px = x + 40
  for i 0 m
    ino = c.u64[m - 1 - i]
    as_set(win, F_CRMB + i, ino)
    if i > 0
      ic(86, px + 4, y + 11, 14, mut)
      px += 22
    end
    col = mut
    if i == m - 1
      col = ink
    end
    tw = crumb_draw(ino, px, y + 7, fit(imax(x + w - 10 - px, 20), col))
    hit(50 + i, px - 4, y + 2, tw + 8, 32)
    carry_area(50 + i, px - 4, y + 2, tw + 8, 32, 2)
    px += tw + 4
  end
  for j m 8
    as_set(win, F_CRMB + j, cur)
  end
endfn
static FCRB 64
fn crumb_name ino:i64 -> i64
  t = static FTMP
  if ino == files_path(AT_P_HOME)
    ret 0 - 1 - AT_FILES_HOME
  end
  if ino <= 1
    ret 0 - 1 - AT_FILES_DRIVE
  end
  ret vfs_name(ino, t)
endfn
fn crumb_w ino:i64 -> i64
  n = crumb_name(ino)
  if n < 0
    ret dkw(F_BODY, 0 - 1 - n)
  end
  t = static FTMP
  s = slice t 0 n
  ret tbuf_w(F_BODY, s)
endfn
fn crumb_draw ino:i64 x:i64 y:i64 wc:i64 -> i64
  n = crumb_name(ino)
  if n < 0
    ret dk(F_BODY, x, y, 0 - 1 - n, wc & 0xffffff)
  end
  t = static FTMP
  s = slice t 0 n
  ret dtf(F_BODY, x, y, s, wc)
endfn

; the picture of a file or folder at size s
fn files_pic ino:i64 x:i64 y:i64 s:i64
  if vfs_kind(ino) == VKIND_DIR
    icon(1, x, y, s, PU_AMBER)
    ret
  end
  if file_kind(ino) == 2
    icon(8, x, y, s, PU_ROSE)
    ret
  end
  icon(71, x, y, s, PU_SLATE)
endfn
fn files_kind_word ino:i64 -> i64
  if vfs_kind(ino) == VKIND_DIR
    ret AT_FILES_KFOLDER
  end
  if name_ext(ino, 122, 105, 112) != 0
    ret AT_FILES_ZIP
  end
  if file_kind(ino) == 2
    ret AT_FILES_KIMAGE
  end
  ret AT_FILES_KTEXT
endfn

; a small button with a picture alone: its word shows when it is pointed at
; one tile of the folder, w wide: its picture, and its name under it
fn files_tile win:i64 id:i64 x:i64 y:i64 w:i64 si:i64
  ino = si & 0xffffffff
  if si >> 32 != 0
    row_bg(x + 3, y + 3, w - 6, FT_H - 6, 1)
  end
  files_pic(ino, x + (w - 64) / 2, y + 10, 64)
  t = static FTMP
  n = vfs_name(ino, t)
  col = th_ink()
  if files_is_cut(ino) != 0
    col = th_muted()
  end
  s = slice t 0 n
  ; in the middle when it fits, from the left edge when it is cut
  tw = tbuf_w(F_SMALL, s)
  tx = x + 10
  if tw < w - 20
    tx = x + (w - tw) / 2
  end
  dtf(F_SMALL, tx, y + 78, s, fit(w - 20, col))
  hit(id, x + 3, y + 3, w - 6, FT_H - 6)
endfn
const FT_H 112

; the first lines of a text, kept until it is another file or it has changed; how many bytes, 0 when it is no plain text
static FPV 768
static FPVK 32
fn files_peek ino:i64 -> i64
  k = static FPVK
  b = static FPV
  v = vget(ino, V_VER) + 1
  if k.u64[0] == ino
    if k.u64[1] == v
      ret k.u64[2]
    end
  end
  n = afs_read(ino, 0, b, 760)
  n = imax(n, 0)
  bad = 0
  for i 0 n
    c = b[i]
    if c < 32
      if c != 10
        if c != 13
          if c != 9
            bad = 1
          end
        end
      end
    end
  end
  if bad != 0
    n = 0
  end
  k.u64[0] = ino
  k.u64[1] = v
  k.u64[2] = n
  ret n
endfn

; a line of the pane: what it is, and at 84 px its value
fn pane_word x:i64 y:i64 k:i64
  dk(F_SMALL, x, y, k, th_muted())
endfn

; how a file looks, in a frame: the first lines of a text, else its picture
fn file_view ino:i64 x:i64 y:i64 w:i64 h:i64
  n = 0
  if vfs_kind(ino) != VKIND_DIR
    if files_kind_word(ino) == AT_FILES_KTEXT
      n = files_peek(ino)
    end
  end
  edged(x, y, w, h, 8)
  if n <= 0
    files_pic(ino, x + w / 2 - 32, y + h / 2 - 32, 64)
    ret
  end
  b = static FPV
  ly = y + 9
  at = 0
  lines = (h - 14) / 21
  for l 0 lines
    if at < n
      e = at
      while e < n
        if b[e] == 10
          break
        end
        e += 1
      end
      ln = e - at
      s = slice b at ln
      ; a long line goes on below, broken after a word
      while ln > 0
        s = slice b at ln
        if tbuf_w(F_SMALL, s) <= w - 24
          break
        end
        ln -= 1
        while ln > 1
          if b[at + ln] == 32
            break
          end
          ln -= 1
        end
      end
      if at + ln < n
        ln = imax(u8_back(b, at + ln + 1) - at, 1)
        s = slice b at ln
      end
      dt(F_SMALL, x + 12, ly, s, th_muted())
      ly += 21
      at += ln
      if at < n
        if b[at] <= 32
          at += 1
        end
      end
    end
  end
endfn

; the pane: what is chosen, and what can be done with it. sc = how many are marked << 32 | the row under the keys, -1 for none
fn files_pane win:i64 x:i64 y:i64 h:i64 sc:i64
  ink = th_ink()
  mut = th_muted()
  marks = sc >> 32
  ino = as_get(win, F_DIR)
  if sc & 0xffffffff != 0xffffffff
    ino = files_ino(win, sc & 0xffffffff)
  end
  if ino == 0
    ino = 1
  end
  some = 1
  if marks == 0
    if sc & 0xffffffff == 0xffffffff
      some = 0
    end
  end
  w = FP_W - 40
  dir = 0
  if vfs_kind(ino) == VKIND_DIR
    dir = 1
  end
  px = x + 20
  py = y + 18
  if marks < 2
    file_view(ino, px, py, w, 140)
  else
    edged(px, py, w, 140, 8)
    files_pic(ino, px + w / 2 - 32, py + 38, 64)
  end
  py += 154
  t = static FTMP
  if marks > 1
    n2 = uw_utoa(t, 0, marks)
    s2 = slice t 0 n2
    tw = dt(F_ROWT, px, py, s2, ink)
    dk(F_ROWT, px + tw, py, AT_FILES_SELECTED, ink)
    py += 34
  else
    wc = fit(w, ink)
    n3 = crumb_name(ino)
    if n3 < 0
      dk(F_ROWT, px, py, 0 - 1 - n3, ink)
    else
      s3 = slice t 0 n3
      dtf(F_ROWT, px, py, s3, wc)
    end
    dk(F_SMALL, px, py + 27, files_kind_word(ino), mut)
    py += 57
    if dir == 0
      pane_word(px, py, AT_FILES_SIZE)
      z = static FSZ
      zn = fsize(afs_size(ino), z)
      zs = slice z 0 zn
      dt(F_SMALL, px + 84, py, zs, ink)
      py += 26
    end
    if some != 0
      pane_word(px, py, AT_FILES_WHERE)
      wd = crumb_draw(vfs_parent(ino), px + 84, py - 1, fit(w - 84, ink))
      py += 26
    end
  end
  py += 12
  if some == 0
    files_tool2(7, px, py, w, 30 << 16 | AT_FILES_PASTE, ctx_if(files_can_paste(), T_W_NOPASTE))
    ret
  end
  hw = (w - 8) / 2
  if files_in_bin(as_get(win, F_DIR)) != 0
    hot_set(1)
    btn(20, px, py, w, AT_FILES_RESTORE)
    btn(8, px, py + 44, hw, AT_FILES_DELETE)
    btn(21, px + hw + 8, py + 44, hw, AT_FILES_EMPTYBIN)
    ret
  end
  if marks < 2
    hot_set(1)
    btn(46, px, py, w, AT_CX_OPEN)
    py += 44
  end
  if py + 124 > y + h
    ret
  end
  own = ctx_if(files_writable(ino), T_W_FIXED)
  files_tool2(18, px, py, hw, 78 << 16 | AT_FILES_CUTB, own)
  files_tool2(6, px + hw + 8, py, hw, 29 << 16 | AT_FILES_COPY, 0)
  py += 44
  files_tool2(7, px, py, hw, 30 << 16 | AT_FILES_PASTE, ctx_if(files_can_paste(), T_W_NOPASTE))
  one = own
  if marks > 1
    one = T_W_ONEFILE
  end
  files_tool2(5, px + hw + 8, py, hw, 28 << 16 | AT_FILES_RENAME, one)
  py += 44
  files_tool2(19, px, py, hw, 91 << 16 | AT_FILES_ZIP, 0)
  files_tool2(8, px + hw + 8, py, hw, 31 << 16 | AT_FILES_DELETE, own)
  if marks > 1
    if py + 90 < y + h
      files_tool2(47, px, py + 44, w, 82 << 16 | AT_SO_MENU, files_why_sort(win, 2))
    end
  end
endfn
; why n files (or folders) cannot be organised now, or 0
fn files_why_sort win:i64 n:i64 -> i64
  if as_get(win, F_QLEN) > 0
    ret T_W_INSEARCH
  end
  if files_writable(as_get(win, F_DIR)) == 0
    ret T_W_FIXED
  end
  if n < 2
    ret T_W_TWO
  end
  ret 0
endfn
fn files_tool2 id:i64 x:i64 y:i64 w:i64 ki:i64 no:i64
  btni(id, x, y, w, ki)
  if no != 0
    ux_off(x, y, w, 36, no)
  end
endfn

; the places at the side are parts 10 to 17: six folders, the bin and the drive
const FL_SIDE 212
const FL_THIN 58          ; of a narrow window: pictures alone
fn files_side_tree w:i64 h:i64
  sw = FL_SIDE
  if w < 560
    sw = FL_THIN
  end
  i = el_open(EK_COL, 1)
  el_pad(i, 3, 3, 1)
  el(i, EC_MW, sw)
  el(i, EC_MAXW, sw)
  if sw == FL_SIDE
    i = fm_part(2, 100, 180, 20)
  end
  for k 10 17
    i = fm_part(k, 34, sw - 24, 34)
    el(i, EC_GROW, 1)
  end
  if h >= 440
    if sw == FL_SIDE
      i = fm_part(3, 100, 180, 32)
      el(i, EC_GROW, 1)
    end
    i = fm_part(17, 34, sw - 24, 34)
    el(i, EC_GROW, 1)
  end
  i = fm_part(8, 1, 1, 0)
  el(i, EC_GROWY, 1)
  el_flag(i, EF_LOCK)
  if sw == FL_SIDE
    i = fm_part(4, 100, 180, 36)
    el(i, EC_GROW, 1)
  end
  el_close()
endfn
; the first row: back, forward, where it is, the search, tiles or a list, New. Or what is asked
fn files_top_tree win:i64 w:i64
  mode = as_get(win, F_MODE)
  i = el_open(EK_ROW, 6)
  el_pad(i, 4, 3, 2)
  el(i, EC_GROW, 1)
  i = fm_tool(1, 40, 85 << 16)
  i = fm_tool(42, 40, 86 << 16)
  if mode == 0
    fw = w - 128
    qw = 190
    nw = 86
    if fw < 560
      qw = 140
      nw = 40
    end
    if fw < 420
      ; no room for both: the search is a button, and takes the path's place while it is used
      qw = 40
      if as_get(win, F_QLEN) + as_get(win, F_QFOC) != 0
        qw = 400
      end
    end
    if qw != 400
      i = fm_part(23, 90, 200, 36)
      el(i, EC_GROW, 1)
      el(i, EC_RANK, 5)
    end
    i = fm_part(24, imin(qw, 60), qw, 36)
    if qw == 400
      el(i, EC_GROW, 1)
    end
    i = fm_part(25, 76, 76, 36)
    el(i, EC_RANK, 6)
    hot_set(1)
    i = fm_tool(45, nw, 83 << 16 | AT_FILES_NEW)
  else
    k = files_ask(mode)
    n = dkw(F_BODY, k) + 8
    i = fm_part(27, n, n, 36)
    el(i, EC_RANK, 5)
    el(i, EC_TAG, k)
    i = fm_part(28, 20, 60, 36)
    el(i, EC_GROW, 1)
    hot_set(1)
    if mode >= 4
      i = fm_tool(300, 90, AT_FILES_DELETE)
    else
      i = fm_tool(300, 60, AT_FILES_OK)
    end
    i = fm_tool(301, 90, AT_FILES_CANCEL)
  end
  el_close()
endfn
; what is asked in mode: a name, or whether it is meant
fn files_ask mode:i64 -> i64
  if mode == 1
    ret AT_FILES_NEWDIR
  end
  if mode == 2
    ret AT_FILES_NEWFILE
  end
  if mode == 3
    ret AT_FILES_RENAME
  end
  if mode == 5
    ret AT_FILES_SUREALL
  end
  ret AT_FILES_SURE
endfn
; the second row: what can be done with a file, where there is no pane for it
fn files_do_tree bin:i64 w:i64
  i = el_open(EK_ROW, 7)
  el_pad(i, 4, 3, 2)
  el(i, EC_GROW, 1)
  if bin != 0
    i = fm_tool(20, 100, AT_FILES_RESTORE)
    i = fm_tool(8, 92, AT_FILES_DELETE)
    i = fm_tool(21, 116, AT_FILES_EMPTYBIN)
  else
    ; words where they fit, pictures alone in a narrow window
    a = 0
    if w < 860
      a = 200
    end
    i = fm_tool(3, 132, 1 << 16 | AT_FILES_NEWDIR)
    i = fm_tool(4, 116, 5 << 16 | AT_FILES_NEWFILE)
    el(i, EC_RANK, 6)
    i = fm_tool(18, imax(80 - a, 40), 78 << 16 | AT_FILES_CUTB)
    i = fm_tool(6, imax(90 - a, 40), 29 << 16 | AT_FILES_COPY)
    i = fm_tool(7, imax(96 - a, 40), 30 << 16 | AT_FILES_PASTE)
    i = fm_tool(5, imax(112 - a, 40), 28 << 16 | AT_FILES_RENAME)
    i = fm_tool(8, 102, 31 << 16 | AT_FILES_DELETE)
    i = fm_tool(19, 76, 91 << 16 | AT_FILES_ZIP)
    el(i, EC_RANK, 7)
  end
  el_close()
endfn
fn files_tree win:i64 w:i64 h:i64
  fm_begin()
  r = el_open(EK_ROW, 255)
  el_pad(r, 0, 0, 0)
  files_side_tree(w, h)
  if as_get(win, F_MODE) != 6
    i = el_open(EK_COL, 5)
    el_pad(i, 0, 0, 0)
    el(i, EC_GROW, 1)
    mw = w - FL_SIDE - 40
    if w < 560
      mw = w - FL_THIN - 40
    end
    files_top_tree(win, mw)
    if files_wide(w) == 0
      files_do_tree(files_in_bin(imax(as_get(win, F_DIR), 1)), mw)
    end
    i = el_open(EK_ROW, 9)
    el_pad(i, 0, 0, 0)
    el(i, EC_GROW, 1)
    el(i, EC_GROWY, 1)
    i = fm_part(29, 180, 400, 120)
    el(i, EC_GROW, 1)
    el(i, EC_GROWY, 1)
    if files_wide(w) != 0
      i = fm_part(30, FP_W, FP_W, 120)
      el(i, EC_MAXW, FP_W)
      el(i, EC_GROWY, 1)
    end
    el_close()
    i = fm_part(31, 180, 400, 47)
    el(i, EC_GROW, 1)
    el_close()
  else
    i = fm_part(32, 180, 400, 120)
    el(i, EC_GROW, 1)
    el_flag(i, EF_LOCK)
  end
  el_close()
endfn
; one place at the side: folder 0 to 5, 6 the bin, 7 the drive
fn files_place n:i64 cur:i64
  i = fm_at(10 + n)
  w = fm_w(i)
  if w == 0
    ret
  end
  x = fm_x(i)
  y = fm_y(i)
  k = AT_FILES_HOME + n
  ino = 1
  if n < 5
    ino = files_path(AT_P_HOME + n)
  end
  if n == 5
    k = AT_FILES_SYS
    ino = files_path(AT_P_SYSTEM)
  end
  if n == 6
    k = AT_FILES_BIN
    ino = files_bin(0)
    if ino == 0
      ino = 0 - 1
    end
  end
  if n == 7
    k = AT_FILES_DRIVE
  end
  row_bg(x, y, w, 34, sel_flag(ino, cur))
  if w < 100
    place_icon(n, x + (w - 22) / 2, y + 6)
    ux_hint(x, y, w, 34, 512 + k)
  else
    place_icon(n, x + 9, y + 6)
    fm_word(F_BODY, x + 44, y + 5, k, fit(w - 50, th_ink()))
  end
  hit(10 + n, x, y, w, 34)
  if n != 5
    if n != 7
      carry_area(10 + n, x, y, w, 34, 2)
    end
  end
endfn
; how full the drive is: the sealed drive as the kernel measured it; without one, what the files in memory take
fn files_usage sx:i64 uy:i64 w:i64
  mut = th_muted()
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
  rrect(sx, uy + 27, w, 6, pk(3, th_ink(), 34))
  tip_area(1, sx, uy, w, 36)
  rrect(sx, uy + 27, imax(w * pct / 100, 6), 6, pk(3, th_soft(), 256))
endfn
fn files_side win:i64 cur:i64
  mut = th_muted()
  i = fm_at(2)
  if fm_w(i) != 0
    fm_word(F_SMALL, fm_x(i) + 8, fm_y(i), AT_FILES_PLACES, fit(fm_w(i), mut))
  end
  for n 0 8
    files_place(n, cur)
  end
  i = fm_at(3)
  if fm_w(i) != 0
    sep(fm_x(i) + 6, fm_y(i) + 4, fm_w(i) - 12)
    fm_word(F_SMALL, fm_x(i) + 8, fm_y(i) + 12, AT_FILES_DEVICES, fit(fm_w(i), mut))
  end
  i = fm_at(4)
  if fm_w(i) != 0
    files_usage(fm_x(i) + 8, fm_y(i), imax(fm_w(i) - 16, 8))
  end
endfn
; what stands in the first row and is no button
fn files_top win:i64
  ink = th_ink()
  i = fm_at(FM_TOOL | 1)
  if fm_w(i) != 0
    ux_hint(fm_x(i), fm_y(i), fm_w(i), 36, T_W_BACK)
  end
  i = fm_at(FM_TOOL | 42)
  if fm_w(i) != 0
    ux_hint(fm_x(i), fm_y(i), fm_w(i), 36, T_W_FORWARD)
  end
  if as_get(win, F_HD) == 0
    fm_off(1, T_W_NOBACK)
  end
  if as_get(win, F_FD) == 0
    fm_off(42, T_W_NOFWD)
  end
  if files_can_paste() == 0
    fm_off(7, T_W_NOPASTE)
  end
  i = fm_at(23)
  if fm_w(i) != 0
    files_path_bar(win, fm_y(i), fm_x(i) << 16 | fm_w(i))
  end
  i = fm_at(24)
  qw = fm_w(i)
  if qw != 0
    qx = fm_x(i)
    top = fm_y(i)
    if qw < 60
      btn_box(qx, top, qw, 36, 0)
      ic(19, qx + (qw - 18) / 2, top + 9, 18, ink)
      ux_hint(qx, top, qw, 36, 512 + AT_FILES_SEARCH)
    else
      qb = static FQ
      off = win * 32
      qn = as_get(win, F_QLEN)
      qs = slice qb off qn
      sfield(qx, top, qw, qs, as_get(win, F_QFOC))
    end
    hit(30, qx, top, qw, 36)
  end
  i = fm_at(25)
  if fm_w(i) != 0
    vx = fm_x(i)
    top = fm_y(i)
    track(vx, top, 76, 36, 9)
    view = as_get(win, F_VIEW)
    seg_pill(vx, top, vx + (1 - view) * 38, 38)
    ic(22, vx + 10, top + 9, 18, ink)
    ic(84, vx + 48, top + 9, 18, ink)
    hit(44, vx, top, 38, 36)
    hit(43, vx + 38, top, 38, 36)
    ux_hint(vx, top, 38, 36, T_W_ASTILES)
    ux_hint(vx + 38, top, 38, 36, T_W_ASLIST)
  end
  i = fm_at(27)
  if fm_w(i) != 0
    dk(F_BODY, fm_x(i), fm_y(i) + 7, el_get(i, EC_TAG), ink)
  end
  i = fm_at(28)
  if as_get(win, F_MODE) < 4
    if fm_w(i) != 0
      tb2 = static FNB
      nl = as_get(win, F_NLEN)
      ns = slice tb2 0 nl
      tfield(fm_x(i), fm_y(i), fm_w(i), ns, 1)
    end
  end
endfn
; the line under a row of the frame, as wide as it
fn files_rule key:i64
  i = fm_at(key)
  if fm_w(i) != 0
    sep(fm_x(i), fm_y(i) + fm_h(i) - 1, fm_w(i))
  end
endfn
fn files_draw win:i64 x:i64 y:i64 w:i64 h:i64
  tip_page(as_get(win, F_MODE))
  files_note(win)
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  cur = as_get(win, F_DIR)
  if cur == 0
    cur = 1
  end
  files_tree(win, w, h - TITLEH)
  fm_solve(A_FILES, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_FILES, win)
  files_side(win, cur)
  ; the line between the places and the folder
  i = fm_at(1)
  side = fm_w(i)
  if side != 0
    rrect(fm_x(i) + side, y + TITLEH, 1, h - TITLEH - 1, pk(0, th_line(), 256))
  end
  if as_get(win, F_MODE) == 6
    so_draw(win, x + side - FL_SIDE, y, w - side + FL_SIDE, h)
    ret
  end
  files_top(win)
  files_rule(6)
  files_rule(7)
  i = fm_at(29)
  lx = fm_x(i)
  lw = fm_w(i)
  if lw == 0
    ret
  end
  lb = fm_y(i) + fm_h(i)     ; where the list ends
  mx = lx + 15
  mw = lw - 38
  hy = fm_y(i) + 8
  how = as_get(win, F_SORT)
  c2 = mx + mw - 236
  c3 = mx + mw - 126
  if mw < 440
    ; a narrow window: the name keeps its room, and what kind of file it is goes
    c2 = mx + mw - 96
    c3 = 0
  end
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
  if c3 != 0
    rrect(c3 - 12, hy - 1, 1, 24, pk(0, th_line(), 256))
    dk(F_SMALL, c3, hy, khead, mut)
  end
  sep(lx, hy + 28, lw)
  ly = hy + 29
  view = as_get(win, F_VIEW)
  cols = 1
  cw2 = lw
  rh = 44
  if view != 0
    cols = imax((lw - 16) / 124, 1)
    cw2 = (lw - 16) / cols
    rh = FT_H
    ly += 6
  end
  as_set(win, F_COLS, cols)
  vis = (lb - ly) / rh
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    sel = imax(cnt - 1, 0)
    as_set(win, F_SEL, sel)
  end
  tp = uw_scroll_to(as_get(win, F_TOP) / cols, sel / cols, vis, (cnt + cols - 1) / cols) * cols
  as_set(win, F_TOP, tp)
  if cnt == 0
    none = AT_FILES_EMPTY
    if as_get(win, F_QLEN) > 0
      none = AT_FILES_NOMATCH
      if seek_busy(win) != 0
        none = AT_FILES_LOOKING
      end
    end
    dk(F_BODY, mx + 44, ly + 12, none, mut)
  end
  if as_get(win, F_QLEN) == 0
    carry_area(60, lx, ly, lw, lb - ly, 14)
  end
  nm = static FTMP
  marks = as_get(win, F_MARKS)
  shown = vis * cols
  for i 0 shown
    idx = tp + i
    if idx < cnt
      ino = files_ino(win, idx)
      ry2 = ly + i / cols * rh
      takes = 1
      if vfs_kind(ino) == VKIND_DIR
        takes = 3
      end
      carry_area(100 + i, lx + i % cols * cw2, ry2, cw2, rh, takes)
      selflag = 0
      if marks == 0
        if idx == sel
          selflag = 1
        end
      else
        selflag = files_marked(win, ino)
      end
      if view != 0
        files_tile(win, 100 + i, lx + 8 + i % cols * cw2, ry2, cw2, selflag << 32 | ino)
      else
        if selflag != 0
          if st_dark() != 0
            rrect(lx, ry2, lw, 44, pk(0, th_sel(), 256))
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
        ; found by what is in it: the line it was found in stands below its name
        found = seek_line(win, ino)
        ny = 11
        if found != 0
          ny = 3
        end
        dtf(F_BODY, mx + 44, ry2 + ny, ns2, fit(c2 - mx - 64, nc))
        if found != 0
          seek_show(found - 1, mx + 44, ry2 + 24, c2 - mx - 64)
        end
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
        if c3 == 0
          kk = 0
        end
        if kk * as_get(win, F_QLEN) > 0
          ; a search result says which folder it is in
          fb2 = static FTMP
          fl = vfs_name(vget(ino, V_PARENT), fb2)
          fs2 = slice fb2 0 fl
          dtf(F_SMALL, c3, ry2 + 12, fs2, fit(126, mut))
        else
          if kk != 0
            dk(F_SMALL, c3, ry2 + 12, kk, mut)
          end
        end
        hit(100 + i, lx, ry2, lw, 44)
      end
    end
  end
  ; status line
  i = fm_at(30)
  if fm_w(i) != 0
    rrect(fm_x(i), fm_y(i), 1, fm_h(i), pk(0, th_line(), 256))
    row = sel
    if cnt == 0
      row = 0xffffffff
    end
    files_pane(win, fm_x(i), fm_y(i), fm_h(i), marks << 32 | row)
  end
  i = fm_at(31)
  if fm_w(i) == 0
    ret
  end
  st = fm_y(i) + 9
  mx = fm_x(i) + 15
  mw = fm_w(i) - 38
  sep(fm_x(i), st - 9, fm_w(i))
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
  else
    if cnt > 0
      if seek_busy(win) != 0
        dk(F_SMALL, mx + imax(160, tw + 24), st, AT_FILES_LOOKING, mut)
      end
    end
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
    ctx_hit(AT_SO_MENUALL, 82, 48, files_why_sort(win, n))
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
    ctx_hit(AT_CX_TILES, 22, 44, 0)
    ctx_hit(AT_CX_LIST, 84, 43, 0)
    ctx_sep()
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
  if as_get(win, F_MODE) == 6
    so_right(win, hit)
    ret
  end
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
      ctx_hit(AT_CX_OPENTAB, 22, 540 + hit, 0)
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
    if vfs_kind(ino) == VKIND_DIR
      ctx_hit(AT_CX_OPENTAB, 22, 32, 0)
    end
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
    ctx_hit(AT_SO_MENU, 82, 47, files_why_sort(win, as_get(win, F_MARKS)))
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
  ctx_hit(AT_SO_MENUALL, 82, 48, files_why_sort(win, n))
  ctx_sep()
  ctx_hit(AT_CX_NEWTAB, 22, 31, 0)
  ctx_show(win)
endfn
