; apps/files.p: Files. Folder tree on the left, sorted listing, toolbar (back, up, new folder, new file, rename,
; copy, paste, delete), keyboard (arrows, Enter opens, Backspace goes up, Delete, Ctrl+C, Ctrl+V, Ctrl+Z). Delete moves
; to the Recycle bin, where things can be put back or deleted for good; Undo takes back the last eight changes. A click on the selected row opens it
; (folders open here, text opens in the Editor, images in the Image Viewer). Everything goes through the vfs_* interface.
const F_DIR 0
const F_SEL 1
const F_TOP 2
const F_N 3
const F_MODE 4
const F_HD 5
const F_MSG 6
const F_MSGT 7
const F_NLEN 8
const F_HIST 16
static FLIST 20480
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

fn files_list win:i64 -> i64
  l = static FLIST
  off = win * 1280
  s = slice l off 1280
  n = vfs_list(as_get(win, F_DIR), s)
  as_set(win, F_N, n)
  ret n
endfn

fn files_ino win:i64 idx:i64 -> i64
  l = static FLIST
  ret l.u64[win * 160 + idx]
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
  if n > 0
    files_push(FU_MOVED, ino, vget(ino, V_PARENT))
    vfs_move(ino, to, s)
    files_say(win, AT_FILES_RESTORED)
  else
    files_say(win, AT_FILES_NOROOM)
  end
endfn

fn files_empty_bin win:i64
  b = files_bin(0)
  if b == 0
    ret
  end
  for i 2 VMAXINO
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == b
        vfs_remove(i)
      end
    end
  end
  u = static FUN
  u.u64[0] = 0
  files_say(win, AT_FILES_GONE)
endfn

fn files_confirm win:i64
  mode = as_get(win, F_MODE)
  if mode >= 4
    if mode == 4
      cnt = files_list(win)
      sel = as_get(win, F_SEL)
      if sel < cnt
        vfs_remove(files_ino(win, sel))
        files_say(win, AT_FILES_GONE)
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
          files_push(FU_MOVED, r, dir)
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
  bin = files_bin(1)
  m = files_free_name(ino, bin)
  nb = static FTMP
  s = slice nb 0 m
  if m == 0
    files_say(win, AT_FILES_NOROOM)
    ret
  end
  from = vget(ino, V_PARENT)
  files_push(FU_MOVED, ino, from)
  vset(ino, V_FROM, from)
  if vfs_move(ino, bin, s) != 0
    files_say(win, AT_FILES_BINNED)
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
  files_say(win, AT_FILES_COPIED)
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
  nb = static FTMP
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
    end
  end
  j = vfs_copy(src, dir, s)
  if j != 0
    files_push(FU_MADE, j, dir)
  else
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
      if c == 118
        files_paste(win)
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
    row_bg(sx - 6, py - 4, 178, 34, sel)
    ic = IC_DIR
    file_icon(sx + 2, py, ic)
    dk(F_BODY, sx + 38, py + 2, k, ink)
    hit(10 + i, sx - 6, py - 4, 178, 34)
  end
  bin = files_bin(0)
  bsel = 0
  if bin != 0
    if bin == cur
      bsel = 1
    end
  end
  by = top + 28 + 6 * 38
  row_bg(sx - 6, by - 4, 178, 34, bsel)
  file_icon(sx + 2, by, IC_DIR)
  dk(F_BODY, sx + 38, by + 2, AT_FILES_BIN, ink)
  hit(16, sx - 6, by - 4, 178, 34)
  ; drive usage
  uy = y + h - 96
  sep(sx, uy - 12, 160)
  dk(F_SMALL, sx, uy, AT_FILES_DRIVE, mut)
  ; the sealed drive as the kernel measured it; without one, what the files in memory take
  disk = 0
  if sys_get(SYS_OK) != 0
    disk = sys_get(SYS_DISK)
  end
  if disk > 0
    free = sys_get(SYS_DISKFREE)
    bar(sx, uy + 28, 160, imax((disk - free) * 100 / disk, 2), th_acc())
    nw = dnum(F_SMALL, sx, uy + 44, free / 1024, mut)
    dk(F_SMALL, sx + nw, uy + 44, AT_FILES_MBFREE, mut)
  else
    used = vfs_used()
    pct = used * 100 / 1048576
    bar(sx, uy + 28, 160, imax(pct, 2), th_acc())
    tb = static FTMP
    n = fsize(used, tb)
    s = slice tb 0 n
    dt(F_SMALL, sx, uy + 44, s, mut)
  end
  ; toolbar
  mx = x + 212
  mw = w - 212 - 24
  mode = as_get(win, F_MODE)
  tb2 = static FNB
  bk = static FTMP
  bk[0] = 143
  s1 = slice bk 0 1
  btns(1, mx, top, 40, s1)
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
    tfield(fx, top - 1, fw, ps, 0)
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
    tfield(fx, top - 1, fw - 196, ns, 1)
    dk(F_SMALL, fx + 8, top - 18, kk, mut)
    hot_set(1)
    btn(300, fx + fw - 188, top, 90, AT_FILES_OK)
    btn(301, fx + fw - 90, top, 90, AT_FILES_CANCEL)
   end
  end
  ry = top + 50
  bw = 104
  inbin = files_in_bin(cur)
  if inbin != 0
    btn(20, mx, ry, 100, AT_FILES_RESTORE)
    btn(8, mx + 108, ry, 92, AT_FILES_DELETE)
    btn(21, mx + 208, ry, 116, AT_FILES_EMPTYBIN)
  else
    btn(3, mx, ry, 132, AT_FILES_NEWDIR)
    btn(4, mx + 140, ry, 112, AT_FILES_NEWFILE)
    btn(5, mx + 260, ry, 100, AT_FILES_RENAME)
    btn(6, mx + 368, ry, 80, AT_FILES_COPY)
    btn(7, mx + 456, ry, 88, AT_FILES_PASTE)
    btn(8, mx + 552, ry, 92, AT_FILES_DELETE)
  end
  ; list
  hy = ry + 54
  dk(F_SMALL, mx + 44, hy, AT_FILES_NAME, mut)
  dk(F_SMALL, mx + mw - 250, hy, AT_FILES_SIZE, mut)
  dk(F_SMALL, mx + mw - 130, hy, AT_FILES_KIND, mut)
  sep(mx, hy + 26, mw)
  ly = hy + 34
  vis = (y + h - 64 - ly) / 34
  cnt = files_list(win)
  sel = as_get(win, F_SEL)
  if sel >= cnt
    sel = imax(cnt - 1, 0)
    as_set(win, F_SEL, sel)
  end
  tp = uw_scroll_to(as_get(win, F_TOP), sel, vis, cnt)
  as_set(win, F_TOP, tp)
  if cnt == 0
    dk(F_BODY, mx + 44, ly + 12, AT_FILES_EMPTY, mut)
  end
  nm = static FTMP
  for i 0 vis
    idx = tp + i
    if idx < cnt
      ino = files_ino(win, idx)
      ry2 = ly + i * 34
      selflag = 0
      if idx == sel
        selflag = 1
      end
      row_bg(mx - 6, ry2, mw + 12, 32, selflag)
      kd = vfs_kind(ino)
      file_icon(mx + 4, ry2 + 4, kd - 1)
      nn = vfs_name(ino, nm)
      ns2 = slice nm 0 nn
      dtf(F_BODY, mx + 44, ry2 + 4, ns2, fit(mw - 320, ink))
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
        dt(F_SMALL, mx + mw - 250, ry2 + 7, ss, mut)
      end
      dk(F_SMALL, mx + mw - 130, ry2 + 7, kk, mut)
      hit(100 + i, mx - 6, ry2, mw + 12, 32)
    end
  end
  ; status line
  st = y + h - 44
  sep(mx, st - 8, mw)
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
    btn(9, mx + mw - 90, st - 4, 90, AT_FILES_UNDO)
  end
  if as_get(win, F_MSGT) > 0
    dk(F_SMALL, mx + 160, st, as_get(win, F_MSG) - 1, th_acc())
  end
endfn
