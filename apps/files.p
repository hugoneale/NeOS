; apps/files.p: Files. Folder tree on the left, sorted listing, toolbar (back, up, new folder, new file, rename,
; copy, paste, delete), keyboard (arrows, Enter opens, Backspace goes up, Delete, Ctrl+C, Ctrl+X, Ctrl+V, Ctrl+Z). Delete moves
; to the Recycle bin, where things can be put back or deleted for good; Undo takes back the last eight changes.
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
static FLIST 262144     ; per window, VMAXINO numbers of files
static FCB 16
static FNB 64
static FTMP 96
static FSZ 32
; undo: cell 0 count, then 8 entries of 8 cells: kind (1 moved, 2 made), inode, old folder, name length, name (4 cells)
static FUN 520
static FUNM 32
const FU_MOVED 1
const FU_MADE 2

fn files_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  as_set(win, F_DIR, files_path(AT_P_HOME))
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
  s = slice l off 16384
  n = 0
  if as_get(win, F_QLEN) > 0
    n = files_search(win, as_get(win, F_DIR))
  else
    n = vfs_list(as_get(win, F_DIR), s)
  end
  files_sort(win, n)
  as_set(win, F_N, n)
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

; a name for ino that is free in dir, into FTMP: the name itself, else "name 2" ... "name 9"; returns the length or 0
fn files_free_name ino:i64 dir:i64 -> i64
  nb = static FTMP
  n = vfs_name(ino, nb)
  s = slice nb 0 n
  if vfs_find(dir, s) == 0
    ret n
  end
  n = imin(n, 29)
  nb[n] = 32
  for k 2 10
    nb[n + 1] = 48 + k
    m2 = n + 2
    s2 = slice nb 0 m2
    if vfs_find(dir, s2) == 0
      ret n + 2
    end
  end
  ret 0
endfn

fn files_push kind:i64 ino:i64 dir:i64
  u = static FUN
  c = u.u64[0]
  if c == 8
    for k 8 64
      u.u64[1 + k - 8] = u.u64[1 + k]
    end
    c = 7
  end
  at = 1 + c * 8
  u.u64[at] = kind
  u.u64[at + 1] = ino
  u.u64[at + 2] = dir
  nb = static FTMP
  n = vfs_name(ino, nb)
  u.u64[at + 3] = n
  for k 0 n
    u.u8[(at + 4) * 8 + k] = nb[k]
  end
  u.u64[0] = c + 1
endfn

; the last entry goes again when it is about ino: its move did not happen, or was taken back
fn files_pop ino:i64
  u = static FUN
  c = u.u64[0]
  if c == 0
    ret
  end
  if u.u64[1 + (c - 1) * 8 + 1] == ino
    u.u64[0] = c - 1
  end
endfn

; nothing can be taken back any more
fn files_forget
  u = static FUN
  u.u64[0] = 0
endfn

; 1, and a word in the status line, while a file job runs: one at a time
fn files_wait win:i64 -> i64
  if fop_busy() != 0
    files_say(win, AT_FILES_BUSY)
    ret 1
  end
  ret 0
endfn

fn files_can_undo -> i64
  u = static FUN
  ret u.u64[0]
endfn

fn files_undo win:i64
  u = static FUN
  c = u.u64[0]
  if c == 0
    ret
  end
  u.u64[0] = c - 1
  at = 1 + (c - 1) * 8
  kind = u.u64[at]
  ino = u.u64[at + 1]
  if vget(ino, V_KIND) == 0
    ret
  end
  if kind == FU_MADE
    ; something made by mistake goes to the bin, so even this can be taken back from there
    bin = files_bin(1)
    n = files_free_name(ino, bin)
    nb = static FTMP
    s = slice nb 0 n
    if n > 0
      vset(ino, V_FROM, vget(ino, V_PARENT))
      vfs_move(ino, bin, s)
      files_say(win, AT_FILES_UNDONE)
    end
    ret
  end
  old = u.u64[at + 2]
  nl = u.u64[at + 3]
  m = static FUNM
  for k 0 nl
    m[k] = u.u8[(at + 4) * 8 + k]
  end
  s2 = slice m 0 nl
  if vfs_move(ino, old, s2) != 0
    files_say(win, AT_FILES_UNDONE)
  else
    files_say(win, AT_FILES_NOROOM)
  end
endfn

; put a binned item back where it came from, or in the home folder when that is gone
fn files_restore win:i64
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    ret
  end
  ino = files_ino(win, sel)
  if files_in_bin(ino) == 0
    ret
  end
  if files_wait(win) != 0
    ret
  end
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
  n = files_free_name(ino, to)
  nb = static FTMP
  s = slice nb 0 n
  ok = 0
  if n > 0
    ok = fop_move(win, FOK_BACK, ino, to, s)
  end
  if ok == 0
    files_say(win, AT_FILES_NOROOM)
  end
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
      cnt = files_list(win)
      sel = as_get(win, F_SEL)
      if sel < cnt
        fop_delete(win, FOK_DEL, files_ino(win, sel))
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
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    ret
  end
  ino = files_ino(win, sel)
  if files_writable(ino) == 0
    files_say(win, AT_FILES_NODEL)
    ret
  end
  if ino == files_bin(0)
    files_say(win, AT_FILES_NODEL)
    ret
  end
  if files_in_bin(ino) != 0
    as_set(win, F_MODE, 4)
    ret
  end
  if files_wait(win) != 0
    ret
  end
  bin = files_bin(1)
  m = files_free_name(ino, bin)
  nb = static FTMP
  s = slice nb 0 m
  if m == 0
    files_say(win, AT_FILES_NOROOM)
    ret
  end
  if fop_move(win, FOK_BIN, ino, bin, s) != 0
    if sel > 0
      as_set(win, F_SEL, sel - 1)
    end
  end
endfn

fn files_copy win:i64
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    ret
  end
  c = static FCB
  c.u64[0] = files_ino(win, sel)
  c.u64[1] = 0
  files_say(win, AT_FILES_COPIED)
endfn

; Ctrl+X: the next paste moves it instead of copying it
fn files_cut win:i64
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    ret
  end
  ino = files_ino(win, sel)
  if files_writable(ino) == 0
    files_say(win, AT_FILES_NODEL)
    ret
  end
  if ino == files_bin(0)
    files_say(win, AT_FILES_NODEL)
    ret
  end
  c = static FCB
  c.u64[0] = ino
  c.u64[1] = 1
  files_say(win, AT_FILES_CUT)
endfn

; 1 when a file that still exists has been copied
fn files_can_paste -> i64
  c = static FCB
  if c.u64[0] == 0
    ret 0
  end
  if vget(c.u64[0], V_KIND) == 0
    ret 0
  end
  ret 1
endfn

fn files_paste win:i64
  c = static FCB
  src = c.u64[0]
  dir = as_get(win, F_DIR)
  if src == 0
    ret
  end
  if vget(src, V_KIND) == 0
    ret
  end
  if files_writable(dir) == 0
    files_say(win, AT_FILES_NODEL)
    ret
  end
  if files_wait(win) != 0
    ret
  end
  nb = static FTMP
  if c.u64[1] != 0
    ; it was cut: it moves here. Pasting it into the folder it is in changes nothing
    if vget(src, V_PARENT) == dir
      ret
    end
    m = files_free_name(src, dir)
    ms = slice nb 0 m
    ok = 0
    if m > 0
      ok = fop_move(win, FOK_MOVE, src, dir, ms)
    end
    if ok == 0
      files_say(win, AT_FILES_NOROOM)
    else
      c.u64[0] = 0
      c.u64[1] = 0
    end
    ret
  end
  n = vfs_name(src, nb)
  s = slice nb 0 n
  if vfs_find(dir, s) != 0
    if n < 25
      nb[n] = 45
      nb[n + 1] = 99
      nb[n + 2] = 111
      nb[n + 3] = 112
      nb[n + 4] = 121
      n += 5
      s = slice nb 0 n
      ; and when that copy is there too: "-copy 2" up to "-copy 9"
      for k 2 10
        if vfs_find(dir, s) != 0
          nb[n] = 32
          nb[n + 1] = 48 + k
          m2 = n + 2
          s = slice nb 0 m2
        end
      end
    end
  end
  if fop_copy(win, src, dir, s) == 0
    files_say(win, AT_FILES_NOROOM)
  end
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
      if idx == as_get(win, F_SEL)
        files_open(win)
      else
        as_set(win, F_SEL, idx)
      end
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
  sel = uw_list_key(as_get(win, F_SEL), n, c)
  as_set(win, F_SEL, sel)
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

fn files_draw win:i64 x:i64 y:i64 w:i64 h:i64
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
    btni(3, mx, ry, 132, 1 << 16 | AT_FILES_NEWDIR)
    btni(4, mx + 140, ry, 116, 5 << 16 | AT_FILES_NEWFILE)
    btni(5, mx + 264, ry, 112, 28 << 16 | AT_FILES_RENAME)
    btni(6, mx + 384, ry, 90, 29 << 16 | AT_FILES_COPY)
    btni(7, mx + 482, ry, 96, 30 << 16 | AT_FILES_PASTE)
    if files_can_paste() == 0
      ux_off(mx + 482, ry, 96, 36, T_W_NOPASTE)
    end
    btni(8, mx + 586, ry, 102, 31 << 16 | AT_FILES_DELETE)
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
  for i 0 vis
    idx = tp + i
    if idx < cnt
      ino = files_ino(win, idx)
      ry2 = ly + i * 44
      selflag = 0
      if idx == sel
        selflag = 1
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
      dtf(F_BODY, mx + 44, ry2 + 11, ns2, fit(mw - 300, ink))
      kk = AT_FILES_KFOLDER
      if kd == VKIND_FILE
        kk = AT_FILES_KTEXT
        fk = file_kind(ino)
        if fk == 2
          kk = AT_FILES_KIMAGE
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
  dk(F_SMALL, mx + tw, st, kk2, mut)
  if files_can_undo() != 0
    btn(9, mx + mw - 90, st - 6, 90, AT_FILES_UNDO)
  end
  if as_get(win, F_MSGT) > 0
    dk(F_SMALL, mx + 160, st, as_get(win, F_MSG) - 1, th_acc_text())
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
  end
  if m == 2
    ctx_hit(AT_CX_UNDO, 56, 9, ctx_if(files_can_undo(), T_W_NOUNDO))
    ctx_sep()
    ctx_ctrl(AT_CX_CUT, 78, 120, own)
    ctx_ctrl(AT_CX_COPY, 57, 99, one)
    ctx_hit(AT_CX_PASTE, 75, 7, ctx_if(files_can_paste(), T_W_NOPASTE))
  end
  if m == 3
    ctx_hit(AT_CX_BYNAME, 80, 40, 0)
    ctx_hit(AT_CX_BYSIZE, 80, 41, 0)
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
      as_set(win, F_SEL, as_get(win, F_TOP) + hit - 100)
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
    ctx_show(win)
    ret
  end
  ctx_hit(AT_CX_NEWF, 1, 3, wr)
  ctx_hit(AT_CX_NEWFI, 5, 4, wr)
  ctx_sep()
  ctx_hit(AT_CX_PASTE, 75, 7, paste)
  ctx_hit(AT_CX_UNDO, 56, 9, ctx_if(files_can_undo(), T_W_NOUNDO))
  ctx_sep()
  ctx_hit(AT_CX_BYNAME, 80, 40, 0)
  ctx_hit(AT_CX_BYSIZE, 80, 41, 0)
  ctx_sep()
  ctx_hit(AT_CX_NEWTAB, 22, 31, 0)
  ctx_show(win)
endfn
