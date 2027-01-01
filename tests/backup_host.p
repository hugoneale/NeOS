; Backup (shell/backup.p) as a Linux program, for tests/test_backup.py: the same source as in the desktop, with a home folder of
; its own (apps/vfs.p) and a file as the drive (file descriptor 3). Standard input: commands, one a line, words parted by a blank.
;   f PW COST       make the drive a backup drive      o PW        open it with the password      c    forget it
;   s               the drive's key, in hex            k HEX       open it with the key
;   m PATH          a folder                           w PATH SIZE SEED   a file of made-up bytes
;   d PATH          take away                          n PATH NAME        another name
;   T SECONDS       what time it is                    b           a backup
;   l               the backups                        v I         look at backup I         t    its files
;   r PATH MODE     put back (PATH - for everything)   h           the home folder
;   q               how often the drive was written to so far
;   x N             the drive is pulled out at the Nth write from now, half of that write done (0: it is back)
;   i K PATH SIZE SEED    when the home folder is asked for the Kth time from now, that file is written first
; Each command answers with a line that starts with its letter.
const G_TICK 0
static HIN 4194304
static HW 256
static OUT 65536
static HT 256
static HT2 256
static HB 65536
static HK 64
static HPW 64
static HSALT 16
; HW: 0 where reading the commands stands, 1 their length, 2 bytes waiting in OUT, 3 the time, 4 writes until the drive goes (0
; never), 5 the drive is gone, 6 the count for versions, 7 asks until the file of HW 8.. is written, 8 its size, 9 its seed,
; 10 the length of its path (in HT2)

fn irq_save -> i64
  ret 0
endfn
fn irq_restore f:i64
endfn
fn mem_copy dst:i64 src:i64 n:i64 !hw
  if n == 0
    ret
  end
  s = phys src n
  d = phys dst n
  for i 0 n
    d[i] = s[i]
  end
endfn
fn mem_zero dst:i64 n:i64 !hw
  if n == 0
    ret
  end
  d = phys dst n
  for i 0 n
    d[i] = 0
  end
endfn
fn imin a:i64 b:i64 -> i64
  if a < b
    ret a
  end
  ret b
endfn
fn imax a:i64 b:i64 -> i64
  if a > b
    ret a
  end
  ret b
endfn
fn gget k:i64 -> i64
  w = static HW
  ret w.u64[3]
endfn
fn pst_bump -> i64
  w = static HW
  w.u64[6] = w.u64[6] + 1
  ret w.u64[6]
endfn
fn pst_drop
endfn
fn uw_eq a:buf an:i64 b:buf bn:i64 -> i64
  if an != bn
    ret 0
  end
  for i 0 an
    if a[i] != b[i]
      ret 0
    end
  end
  ret 1
endfn

fn flush !os
  o = static OUT
  w = static HW
  k = w.u64[2]
  if k != 0
    s = slice o 0 k
    r = syscall 1 1 s
  end
  w.u64[2] = 0
endfn
fn putc c:i64 !os
  o = static OUT
  w = static HW
  k = w.u64[2]
  o[k] = c
  w.u64[2] = k + 1
  if k u>= 60000
    flush()
  end
endfn
fn putn v:i64 !os
  if v < 0
    putc(45)
    v = 0 - v
  end
  if v >= 10
    putn(v / 10)
  end
  putc(48 + v % 10)
endfn
fn puthex b:i64 !os
  h = b >> 4
  l = b & 15
  if h > 9
    h += 39
  end
  if l > 9
    l += 39
  end
  putc(48 + h)
  putc(48 + l)
endfn
fn sp !os
  putc(32)
endfn

; ---------------------------------------------------------------- what the engine asks for
; the map's memory is there from the start (shell/backup_os.p asks for it)
fn bkp_map -> i64
  ret 1
endfn
fn bkh_size -> i64 !os
  r = syscall 8 3 0 2
  ret r / 512
endfn
fn bkh_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !os
  w = static HW
  if w.u64[5] != 0
    ret 0 - 19
  end
  off = lba * 512
  if wr == 0
    r = syscall 17 3 b off
    if r != n * 512
      ret 0 - 5
    end
    ret 0
  end
  left = w.u64[4]
  if left != 0
    w.u64[4] = left - 1
    if left == 1
      w.u64[5] = 1
      half = (n / 2) * 512
      if half != 0
        p = slice b 0 half
        r = syscall 18 3 p off
      end
      ret 0 - 19
    end
  end
  r = syscall 18 3 b off
  if r != n * 512
    ret 0 - 5
  end
  ret 0
endfn
fn bkh_flush -> i64
  w = static HW
  if w.u64[5] != 0
    ret 0 - 19
  end
  ret 0
endfn
fn bkh_rand b:buf !os
  r = syscall 318 b 0
endfn
fn bkh_now -> i64
  w = static HW
  ret w.u64[3]
endfn
; the key of a password and the salt in the header (BKH 32) to BKK 176
fn bkh_kdf pw:buf n:i64 cost:i64
  p = static PW
  bh = static BKH
  out = static BKK
  pn = static PWN
  h = static HDR
  kk = static KEK
  for i 0 n
    p[i] = pw[i]
  end
  pn.u64[0] = n
  for i 0 16
    h[32 + i] = bh[32 + i]
  end
  kdf(cost)
  for i 0 32
    out[176 + i] = kk[i]
  end
endfn

; made-up bytes: n of them from the seed, into file f from the start
fn h_fill f:i64 n:i64 seed:i64
  b = static HB
  s = seed
  at = 0
  while at < n
    m = imin(n - at, 65536)
    q = 0
    while q < m
      s = s * 6364136223846793005 + 1442695040888963407
      b.u64[q / 8] = s
      q += 8
    end
    w = slice b 0 m
    afs_write(f, at, w, m)
    at += m
  end
endfn

; the folder a path lies in (the path is n bytes of t), and in HW 11 where its last name starts
fn h_dir t:buf n:i64 -> i64
  w = static HW
  cut = 0
  for i 0 n
    if t[i] == 47
      cut = i
    end
  end
  w.u64[11] = cut + 1
  if cut == 0
    ret 1
  end
  p = slice t 0 cut
  ret afs_resolve(1, p)
endfn

; write the file of a path: new, or over what is there
fn h_write t:buf n:i64 size:i64 seed:i64 -> i64
  w = static HW
  d = h_dir(t, n)
  if d == 0
    ret 0
  end
  o = w.u64[11]
  nn = n - o
  nm = slice t o nn
  f = vfs_find(d, nm)
  if f == 0
    f = vfs_make(d, nm, VKIND_FILE)
  else
    vfs_trunc(f, 0)
  end
  if f == 0
    ret 0
  end
  h_fill(f, size, seed)
  ret f
endfn

fn bkh_enter
  w = static HW
  t = static HT2
  k = w.u64[7]
  if k != 0
    w.u64[7] = k - 1
    if k == 1
      h_write(t, w.u64[10], w.u64[8], w.u64[9])
    end
  end
endfn
fn bkh_leave
endfn
fn bkh_home -> i64
  w = static HW
  ret w.u64[12]
endfn
fn bkh_tree v:buf -> i64
  t = static VN
  n = VMAXINO * VSTRIDE
  for i 0 n
    v.u64[i] = t.u64[i]
  end
  ret bkh_home()
endfn
fn bkh_node i:i64 k:i64 -> i64
  ret vget(i, k)
endfn
fn bkh_read i:i64 off:i64 dst:buf n:i64 -> i64
  ret afs_read(i, off, dst, n)
endfn
fn bkh_find dir:i64 name:buf -> i64
  ret vfs_find(dir, name)
endfn
fn bkh_make dir:i64 name:buf kind:i64 -> i64
  ret vfs_make(dir, name, kind)
endfn
fn bkh_write i:i64 off:i64 src:buf n:i64 -> i64
  ret afs_write(i, off, src, n)
endfn
fn bkh_remove i:i64
  vfs_remove(i)
endfn
fn bkh_rename i:i64 name:buf -> i64
  ret afs_rename(i, name)
endfn

; ---------------------------------------------------------------- the commands
; the next word of the line into t: its length (0 at the end of the line)
fn tok t:buf -> i64
  s = static HIN
  w = static HW
  at = w.u64[0]
  lim = w.u64[1]
  while at < lim
    if s[at] != 32
      break
    end
    at += 1
  end
  n = 0
  while at < lim
    c = s[at]
    if c == 32
      break
    end
    if c == 10
      break
    end
    if n < 250
      t[n] = c
      n += 1
    end
    at += 1
  end
  w.u64[0] = at
  ret n
endfn
static HNUM 256
fn num -> i64
  t = static HNUM
  n = tok(t)
  v = 0
  for i 0 n
    v = v * 10 + t[i] - 48
  end
  ret v
endfn
fn eol
  s = static HIN
  w = static HW
  at = w.u64[0]
  lim = w.u64[1]
  while at < lim
    at += 1
    if s[at - 1] == 10
      break
    end
  end
  w.u64[0] = at
endfn

; the path of entry e of list m, with a line feed
fn h_epath m:buf e:i64 !os
  par = bk_eparent(m, e)
  if par != BK_NONE
    h_epath(m, par)
  end
  putc(47)
  nl = (bk_ew(m, e, 0) >> 8) & 255
  for q 0 nl
    putc(m[(16 + e * 16) * 8 + q])
  end
endfn

; the path of file or folder i of the home folder, from the home folder on
fn h_path i:i64 !os
  w = static HW
  b = static HK
  if i == w.u64[12]
    ret
  end
  h_path(vget(i, V_PARENT))
  putc(47)
  n = vfs_name(i, b)
  for q 0 n
    putc(b[q])
  end
endfn

fn h_home dir:i64 !os !hw
  b = static HB
  g = static BKDG
  ba = addr b
  for i 2 VMAXINO
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == dir
        if vget(i, V_KIND) == VKIND_DIR
          putc(68)
          sp()
          h_path(i)
          putc(10)
          h_home(i)
        else
          putc(70)
          sp()
          h_path(i)
          sp()
          size = afs_size(i)
          putn(size)
          sp()
          bk_sha_begin()
          at = 0
          while at < size
            m = imin(size - at, 65536)
            x = afs_read(i, at, b, m)
            bk_sha_add(b, 0, m)
            at += m
          end
          bk_sha_end(0)
          for q 0 32
            puthex(g[q])
          end
          putc(10)
        end
      end
    end
  end
endfn

; the entry of the backup being looked at that has the path in t (n bytes, from the home folder on), or -1
fn h_entry t:buf n:i64 -> i64
  m = static BKM2
  cnt = m.u64[1]
  par = BK_NONE
  at = 1
  found = 0 - 1
  while at < n
    e2 = at
    while e2 < n
      if t[e2] == 47
        break
      end
      e2 += 1
    end
    found = 0 - 1
    for e 0 cnt
      if found < 0
        if bk_eparent(m, e) == par
          if bk_ekind(m, e) != 0
            nl = (bk_ew(m, e, 0) >> 8) & 255
            if nl == e2 - at
              same = 1
              for q 0 nl
                if m[(16 + e * 16) * 8 + q] != t[at + q]
                  same = 0
                end
              end
              if same != 0
                found = e
              end
            end
          end
        end
      end
    end
    if found < 0
      ret 0 - 1
    end
    par = found
    at = e2 + 1
  end
  ret found
endfn

fn main -> i64 !os !hw
  s = static HIN
  w = static HW
  t = static HT
  t2 = static HT2
  m2 = static BKM2
  k = static BKK
  hk = static HK
  got = 0
  loop
    room = 4194304 - got
    if room == 0
      break
    end
    p = slice s got room
    r = syscall 0 0 p
    if r <= 0
      break
    end
    got += r
  end
  w.u64[1] = got
  vset(1, V_KIND, VKIND_DIR)
  t[0] = 104
  t[1] = 111
  t[2] = 109
  t[3] = 101
  nm = slice t 0 4
  w.u64[12] = vfs_make(1, nm, VKIND_DIR)
  while w.u64[0] < got
    n = tok(t)
    c = 0
    if n != 0
      c = t[0]
    end
    if c != 0
      putc(c)
      sp()
    end
    if c == 102
      n = tok(t)
      pw = slice t 0 n
      bk_set(BK_COST, num())
      putn(bk_format(pw, n))
    end
    if c == 111
      n = tok(t)
      pw = slice t 0 n
      putn(bk_open(pw, n))
    end
    if c == 99
      bk_shut()
    end
    if c == 115
      for q 0 32
        puthex(k[q])
      end
    end
    if c == 107
      n = tok(t)
      for q 0 32
        a = t[q * 2] - 48
        if a > 9
          a -= 39
        end
        b = t[q * 2 + 1] - 48
        if b > 9
          b -= 39
        end
        k[q] = a * 16 + b
      end
      key = slice hk 0 32
      putn(bk_open(key, 0))
    end
    if c == 109
      n = tok(t)
      d = h_dir(t, n)
      o = w.u64[11]
      nn = n - o
      nm = slice t o nn
      putn(vfs_make(d, nm, VKIND_DIR))
    end
    if c == 119
      n = tok(t2)
      size = num()
      seed = num()
      putn(h_write(t2, n, size, seed))
    end
    if c == 100
      n = tok(t)
      pp = slice t 0 n
      putn(vfs_remove(afs_resolve(1, pp)))
    end
    if c == 110
      n = tok(t)
      pp = slice t 0 n
      f = afs_resolve(1, pp)
      n = tok(t)
      nm = slice t 0 n
      putn(afs_rename(f, nm))
    end
    if c == 84
      w.u64[3] = num()
    end
    if c == 98
      bk_set(BK_STOP, 0)
      putn(bk_backup())
      sp()
      putn(bk_count())
      sp()
      putn(bk_s(BK_NEW))
      sp()
      putn(bk_s(BK_PRUNED))
      sp()
      putn(bk_s(BK_SKIPPED))
      sp()
      putn(bk_s(BK_FREE))
    end
    if c == 108
      cnt = bk_count()
      putn(cnt)
      for i 0 cnt
        for q 0 5
          sp()
          putn(bk_rec(i, q))
        end
        putc(59)
      end
    end
    if c == 118
      putn(bk_view(num()))
    end
    if c == 116
      cnt = 0
      if bk_s(BK_VIEW) != 0
        cnt = m2.u64[1]
      end
      putn(cnt)
      putc(10)
      for e 0 cnt
        kd = bk_ekind(m2, e)
        if kd == 2
          putc(68)
          sp()
          h_epath(m2, e)
          putc(10)
        end
        if kd == 1
          putc(70)
          sp()
          h_epath(m2, e)
          sp()
          putn(bk_ew(m2, e, 1))
          sp()
          for q 0 32
            puthex(m2[(8 + e * 16 + 4) * 8 + q])
          end
          putc(10)
        end
      end
      putc(46)
    end
    if c == 114
      n = tok(t)
      sel = 0 - 1
      bad = 0
      if t[0] != 45
        sel = h_entry(t, n)
        if sel < 0
          bad = 1
        end
      end
      mode = num()
      if bad != 0
        putn(0 - 1)
      else
        putn(bk_restore(sel, mode))
        for q 24 28
          sp()
          putn(bk_s(q))
        end
      end
    end
    if c == 104
      putc(10)
      h_home(w.u64[12])
      putc(46)
    end
    if c == 113
      putn(bk_s(BK_WRITES))
    end
    if c == 120
      w.u64[4] = num()
      w.u64[5] = 0
    end
    if c == 105
      w.u64[7] = num()
      w.u64[10] = tok(t2)
      w.u64[8] = num()
      w.u64[9] = num()
    end
    if c != 0
      putc(10)
    end
    eol()
  end
  flush()
  ret 0
endfn
