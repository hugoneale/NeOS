; apps/perm.p: what the user has allowed a Windows program (docs/WINAPPS.md, W.3). Everything is off until it is switched on in
; Program Check. A permission belongs to exactly one file: it is kept under the SHA-256 of its bytes, so a program that has changed
; by one byte is another program and has to be allowed again. The list is a text file the user can read, /home/neo/Programs/
; permissions.txt, one line each: 64 hexadecimal digits, what is allowed, the file's name.
; Bit 0 files: a folder of its own, /home/neo/Programs/<name> <the first 8 digits>, and nothing else of the user's.
; This runs in the desktop. A program reaches it only as bp_get and bp_set (prog/desk.txt); the box itself reaches neither.
const BP_FILES 1
const BP_ROOM 32768
static BPT BP_ROOM
static BPC 1088
static BPTAIL 128
static BPHEX 64
static BPN 64
; the file BPHEX is of + 1, and which version of it
static BPS 16

; the digits of file ino into BPHEX, worked out again only when the file has changed. 0 when it is no file
fn bp_hash ino:i64 -> i64
  if vfs_kind(ino) != VKIND_FILE
    ret 0
  end
  q = static BPS
  if q.u64[0] == ino + 1
    if q.u64[1] == vget(ino, V_VER)
      ret 1
    end
  end
  c = static BPC
  sha_k(c)
  sha_h(c)
  d = static VD
  sz = afs_size(ino)
  off = vget(ino, V_OFF)
  full = sz & -64
  if full > 0
    s = slice d off full
    sha256(c, s)
  end
  t = static BPTAIL
  for i 0 128
    t[i] = 0
  end
  k = sz - full
  for i 0 k
    t[i] = d[off + full + i]
  end
  t[k] = 128
  m = 64
  if k >= 56
    m = 128
  end
  bits = sz << 3
  for i 0 8
    t[m - 1 - i] = (bits >> (i * 8)) & 255
  end
  s = slice t 0 m
  sha256(c, s)
  h = static BPHEX
  for w 0 8
    v = c.u32[w]
    for i 0 8
      g = (v >> (28 - i * 4)) & 15
      if g > 9
        g += 39
      end
      h[w * 8 + i] = 48 + g
    end
  end
  q.u64[0] = ino + 1
  q.u64[1] = vget(ino, V_VER)
  ret 1
endfn

fn bp_top make:i64 -> i64
  p = files_path(AT_BP_PATH)
  if p == 0
    if make != 0
      h = files_path(AT_P_HOME)
      nb = static ATB
      n = atext(AT_BP_NAME)
      s = slice nb 0 n
      p = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret p
endfn

; the list into BPT; its length
fn bp_list -> i64
  f = files_path(AT_BP_LIST)
  if f == 0
    ret 0
  end
  t = static BPT
  ret afs_read(f, 0, t, BP_ROOM)
endfn

; where the line for the digits in BPHEX starts in the n bytes of BPT, or -1
fn bp_line n:i64 -> i64
  t = static BPT
  h = static BPHEX
  p = 0
  while p + 65 < n
    same = 1
    for i 0 64
      if t[p + i] != h[i]
        same = 0
      end
    end
    if t[p + 64] != 32
      same = 0
    end
    if same != 0
      ret p
    end
    while p < n
      p += 1
      if t[p - 1] == 10 break
    end
  end
  ret -1
endfn

; what file ino is allowed: bits BP_
fn bp_get ino:i64 -> i64
  if bp_hash(ino) == 0
    ret 0
  end
  n = bp_list()
  p = bp_line(n)
  if p < 0
    ret 0
  end
  t = static BPT
  w = static ATB
  m = atext(AT_BP_WFILES)
  if p + 65 + m >= n
    ret 0
  end
  for i 0 m
    if t[p + 65 + i] != w[i]
      ret 0
    end
  end
  if t[p + 65 + m] != 32
    ret 0
  end
  ret BP_FILES
endfn

; the folder of file ino, made when make is 1; 0 when there is none
fn bp_dir ino:i64 make:i64 -> i64
  if bp_hash(ino) == 0
    ret 0
  end
  p = bp_top(make)
  if p == 0
    ret 0
  end
  nb = static BPN
  n = vfs_name(ino, nb)
  ; its name without .exe, as much of it as leaves room for the digits
  if n > 4
    if nb[n - 4] == 46
      n -= 4
    end
  end
  n = imin(n, 22)
  h = static BPHEX
  nb[n] = 32
  for i 0 8
    nb[n + 1 + i] = h[i]
  end
  n += 9
  s = slice nb 0 n
  r = vfs_find(p, s)
  if r == 0
    if make != 0
      r = vfs_make(p, s, VKIND_DIR)
    end
  end
  if r != 0
    if vfs_kind(r) != VKIND_DIR
      ret 0
    end
  end
  ret r
endfn

; allow file ino what bits say, or nothing with 0. What it has written stays in its folder. 1 when it is done
fn bp_set ino:i64 bits:i64 -> i64
  if bp_hash(ino) == 0
    ret 0
  end
  if bits & BP_FILES != 0
    if bp_dir(ino, 1) == 0
      ret 0
    end
  end
  t = static BPT
  n = bp_list()
  p = bp_line(n)
  if p >= 0
    e = p
    while e < n
      e += 1
      if t[e - 1] == 10 break
    end
    for i e n
      t[p + i - e] = t[i]
    end
    n -= e - p
  end
  if bits & BP_FILES != 0
    if n + 160 > BP_ROOM
      ret 0
    end
    h = static BPHEX
    for i 0 64
      t[n + i] = h[i]
    end
    t[n + 64] = 32
    n += 65
    w = static ATB
    m = atext(AT_BP_WFILES)
    for i 0 m
      t[n + i] = w[i]
    end
    t[n + m] = 32
    n += m + 1
    nb = static BPN
    m = vfs_name(ino, nb)
    for i 0 m
      t[n + i] = nb[i]
    end
    t[n + m] = 10
    n += m + 1
  end
  f = files_path(AT_BP_LIST)
  if f == 0
    if n == 0
      ret 1
    end
    p = bp_top(1)
    if p == 0
      ret 0
    end
    w = static ATB
    m = atext(AT_BP_LNAME)
    s = slice w 0 m
    f = vfs_make(p, s, VKIND_FILE)
    if f == 0
      ret 0
    end
  end
  s = slice t 0 n
  ret afs_put(f, s, n)
endfn
