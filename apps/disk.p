; apps/disk.p: Disk Utility. How full the NeOS drive is and with what, where your files are, how fast the drive is working now,
; and a check that reads every file from start to end. The sizes come from the kernel (sys_get) when a drive is mounted;
; without one the files are in memory, in the memory apps/vfs.p has for them.
const D_CHECKED 0   ; files read by the last check + 1
const D_BAD 1
static DUB 4096

fn du_kind_size what:i64 -> i64
  t = 0
  for i 2 VMAXINO
    if vfs_kind(i) == VKIND_FILE
      k = 1
      if file_kind(i) == 2
        k = 2
      end
      if k == what
        t += afs_size(i)
      end
    end
  end
  ret t
endfn

fn du_folder ino:i64 -> i64
  if ino == 0
    ret 0
  end
  t = 0
  for i 2 VMAXINO
    if vfs_kind(i) == VKIND_FILE
      if vfs_is_under(i, ino) != 0
        t += afs_size(i)
      end
    end
  end
  ret t
endfn

; every file has a folder that leads to the root, and gives back as many bytes as it says it holds
fn du_check win:i64
  b = static DUB
  s = slice b 0 4096
  n = 0
  bad = 0
  for i 2 VMAXINO
    if vfs_kind(i) == VKIND_FILE
      n += 1
      if vfs_is_under(i, 1) == 0
        bad += 1
      end
      got = 0
      sz = afs_size(i)
      while got < sz
        r = afs_read(i, got, s, 4096)
        if r <= 0
          break
        end
        got += r
      end
      if got != sz
        bad += 1
      end
    end
  end
  as_set(win, D_CHECKED, n + 1)
  as_set(win, D_BAD, bad)
endfn

fn du_click win:i64 hit:i64
  if hit == 1
    du_check(win)
  end
  if hit == 2
    id = wm_find(A_FILES)
    if id == 0
      id = wm_open(A_FILES)
    else
      wm_restore(id)
    end
    if id != 0
      wm_raise(id)
      files_go(id, files_bin(1))
    end
  end
  if hit >= 10
    if hit < 14
      id = wm_find(A_FILES)
      if id == 0
        id = wm_open(A_FILES)
      else
        wm_restore(id)
      end
      if id != 0
        wm_raise(id)
        files_go(id, files_path(AT_P_DOCS + hit - 10))
      end
    end
  end
endfn

; kib as "12.3 MB" or "340 KB"; returns the width
fn du_size f:i64 x:i64 y:i64 kib:i64 col:i64 -> i64
  if kib >= 1024
    a = dnum(f, x, y, kib / 1024, col)
    dot = static NB2
    dot[0] = 46
    dot[1] = 48 + kib % 1024 * 10 / 1024
    s = slice dot 0 2
    a += dt(f, x + a, y, s, col)
    ret a + dk(f, x + a, y, AT_DU_MB, col)
  end
  a = dnum(f, x, y, kib, col)
  ret a + dk(f, x + a, y, AT_DU_KB, col)
endfn

fn du_key x:i64 y:i64 k:i64 kib:i64 col:i64
  rrect(x, y + 5, 10, 10, pk(5, col, 256))
  dk(F_SMALL, x + 18, y, k, th_ink())
  du_size(F_SMALL, x + 18, y + 20, kib, th_muted())
endfn

fn du_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  bx = x + 24
  bw = w - 48
  yy = y + TITLEH + 18
  total = sys_get(SYS_DISK)
  free = sys_get(SYS_DISKFREE)
  real = 1
  if total == 0
    real = 0
    total = VARENA / 1024
    free = (VARENA - vfs_used()) / 1024
  end
  used = total - free
  tile(66, bx, yy, 44, PU_SLATE)
  tip_area(1, bx, yy, bw, 48)
  dk(F_ROWT, bx + 58, yy, AT_FILES_DRIVE, ink)
  k = AT_DU_MEM
  if real != 0
    k = AT_DU_SEALED
  end
  dk(F_SMALL, bx + 58, yy + 26, k, mut)
  btni(1, bx + bw - 134, yy + 4, 134, 19 << 16 | AT_DU_CHECK)
  yy += 62
  a = du_size(F_BODY, bx, yy, used, ink)
  a += dk(F_BODY, bx + a, yy, AT_DU_USED, mut)
  du_size(F_BODY, bx + a, yy, total, mut)
  ; the bar: pictures, text, NeOS itself, and what is free
  yy += 30
  tip_area(2, bx, yy - 30, bw, 100)
  pics = (du_kind_size(2) + 1023) / 1024
  txt = (du_kind_size(1) + 1023) / 1024
  sysk = imax(used - pics - txt, 0)
  rrect(bx, yy, bw, 22, pk(11, ink, 30))
  p1 = bw * pics / total
  p2 = p1 + bw * txt / total
  p3 = p2 + bw * sysk / total
  if p3 > 0
    rrect(bx, yy, imax(p3, 22), 22, pk(11, pu_bar(PU_SLATE), 256))
  end
  if p2 > 0
    rrect(bx, yy, imax(p2, 22), 22, pk(11, pu_bar(PU_AMBER), 256))
  end
  if p1 > 0
    rrect(bx, yy, imax(p1, 22), 22, pk(11, pu_bar(PU_ROSE), 256))
  end
  yy += 36
  q = bw / 4
  du_key(bx, yy, AT_DU_PICS, pics, pu_bar(PU_ROSE))
  du_key(bx + q, yy, AT_DU_TEXT, txt, pu_bar(PU_AMBER))
  du_key(bx + q * 2 + 20, yy, AT_DU_SYS, sysk, pu_bar(PU_SLATE))
  du_key(bx + q * 3 + 20, yy, AT_DU_FREE, free, mix(mut, th_card(), 140))
  yy += 58
  sep(bx, yy, bw)
  yy += 14
  dk(F_SMALL, bx, yy, AT_DU_WHERE, mut)
  yy += 26
  most = 1
  for i 0 4
    most = imax(most, du_folder(files_path(AT_P_DOCS + i)))
  end
  bin = du_folder(files_bin(0))
  most = imax(most, bin)
  for i 0 5
    ry = yy + i * 38
    v = bin
    n = AT_FILES_BIN
    g = 6
    id = 2
    if i < 4
      v = du_folder(files_path(AT_P_DOCS + i))
      n = AT_FILES_DOCS + i
      g = i + 1
      id = 10 + i
    end
    place_icon(g, bx + 2, ry + 5)
    dk(F_BODY, bx + 38, ry + 4, n, ink)
    rrect(bx + 190, ry + 13, bw - 300, 6, pk(3, ink, 30))
    if v > 0
      rrect(bx + 190, ry + 13, imax((bw - 300) * v / most, 6), 6, pk(3, th_soft(), 256))
    end
    du_size(F_SMALL, bx + bw - 90, ry + 6, (v + 1023) / 1024, mut)
    hit(id, bx - 6, ry, bw + 12, 34)
  end
  ; the line at the foot: the last check, or what the drive is doing
  fy = y + h - 36
  c = as_get(win, D_CHECKED)
  if imax(c, real) > 0
    sep(x + 1, fy - 9, w - 2)
  end
  if c > 0
    bad = as_get(win, D_BAD)
    if bad == 0
      a = dnum(F_SMALL, bx, fy, c - 1, mut)
      dk(F_SMALL, bx + a, fy, AT_DU_OK, mut)
    else
      a = dnum(F_SMALL, bx, fy, bad, th_acc_text())
      dk(F_SMALL, bx + a, fy, AT_DU_BAD, th_acc_text())
    end
  end
  if real != 0
    rx = bx + bw - 330
    tip_area(3, rx, fy - 6, 330, 32)
    a = dk(F_SMALL, rx, fy, AT_DU_READ, mut) + 6
    a += dnum(F_SMALL, rx + a, fy, sys_get(SYS_RDB) / 1024, ink)
    dk(F_SMALL, rx + a, fy, AT_DU_SEC, mut)
    rx += 170
    a = dk(F_SMALL, rx, fy, AT_DU_WRITE, mut) + 6
    a += dnum(F_SMALL, rx + a, fy, sys_get(SYS_WRB) / 1024, ink)
    dk(F_SMALL, rx + a, fy, AT_DU_SEC, mut)
  end
endfn
