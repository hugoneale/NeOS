; box/win_file.p: files for the program in the box (after box/win_crt.p). It sees one drive with one folder, C:\Program, which is the
; folder the user allowed it (apps/perm.p), or nothing at all: then every request is refused as Windows refuses it (error 5, access
; denied) and the window says so. No path leads anywhere else: names are looked up one after the other from that folder, .. stops at
; it, and the desktop checks every request again (ud_ino in shell/deskcalls.p), so this code is not what the user's files rest on.
; As on Windows, capitals make no difference in a name. Names have at most 31 letters, as everywhere in NeOS.
;
; The file that includes this one brings the file calls of prog/sdk.p and apps/vfs.p, and wh_root -> i64, the folder or 0.
; Fifteen files can be open. WBFT, eight words each: 0 the file + 1, 1 where it stands, 2 how it was opened (WFO_), 3 a letter put
; back + 1
const WFO_READ 1
const WFO_WRITE 2
const WFO_APPEND 4
const WFO_TEXT 8
const WFO_EOF 16
const WFO_ERR 32
const WF_N 15
static WBFT 960
; a search, twelve words each: 0 the folder + 1, 1 the next number to look at, 2 the pattern's length, 4 to 11 the pattern
static WBFS 768
; the path being looked at; what wb_walk found: 0 the folder, 1 the file or folder there or 0, 2 where its name starts in WBP, 3 its length
static WBP 520
static WBX 32
static WBNB 64
; bytes read ahead: 0 the file + 1, 1 where they start, 2 how many; bytes not written yet, the same three
static WBRB 4032
static WBRS 24
static WBWB 4032
static WBWS 24
; 0 the program asked for files, 1 it was refused for want of permission
static WBFA 16

fn wf_asked k:i64 -> i64
  a = static WBFA
  ret a.u64[k]
endfn

; Windows' error number e, and what the C library calls it
fn wf_err e:i64 !hw
  s = static WB
  teb = s.u64[WB_CTEB]
  wp32(teb + 0x68, e)
  c = 22
  if e == 2
    c = 2
  end
  if e == 3
    c = 2
  end
  if e == 4
    c = 24
  end
  if e == 5
    c = 13
  end
  if e == 32
    c = 13
  end
  if e == 80
    c = 17
  end
  if e == 183
    c = 17
  end
  if e == 112
    c = 28
  end
  if e == 145
    c = 41
  end
  wp32(teb + 4096 + 0xa00, c)
endfn

fn wf_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; the path at address a into WBP, wide or not; its length, or -1
fn wf_path a:i64 wide:i64 -> i64 !hw
  p = static WBP
  n = 0
  loop
    c = 0
    if wide != 0
      if wg_ok(a + n * 2, 2) == 0
        ret -1
      end
      c = wg16(a + n * 2)
    else
      if wg_ok(a + n, 1) == 0
        ret -1
      end
      c = wg8(a + n)
    end
    if c == 0 break
    if n >= 510
      ret -1
    end
    if c > 255
      ret -1
    end
    if c == 47
      c = 92
    end
    p[n] = c
    n += 1
  end
  ret n
endfn

; the child of dir whose name is the m bytes of WBP from o, capitals or not; 0 when there is none
fn wf_child dir:i64 o:i64 m:i64 -> i64
  p = static WBP
  b = static WBNB
  for i 1 VMAXINO
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == dir
        if vget(i, V_NLEN) == m
          k = vfs_name(i, b)
          same = 1
          for j 0 m
            if wf_low(b[j]) != wf_low(p[o + j])
              same = 0
            end
          end
          if same != 0
            ret i
          end
        end
      end
    end
  end
  ret 0
endfn

; may it have files at all? 1, or 0 with the error set
fn wf_may -> i64 !hw
  a = static WBFA
  a.u64[0] = 1
  if wh_root() == 0
    a.u64[1] = 1
    wf_err(5)
    ret 0
  end
  ret 1
endfn

; one name of a path, the m bytes of WBP from o, looked up from where the walk stands (WBX): 1, or 0 with the error set
fn wf_step o:i64 m:i64 -> i64 !hw
  p = static WBP
  x = static WBX
  root = wh_root()
  cur = x.u64[0]
  if x.u64[1] == 0
    ; something is to lie in a folder that is not there
    wf_err(3)
    ret 0
  end
  if x.u64[1] != cur
    cur = x.u64[1]
    if vfs_kind(cur) != VKIND_DIR
      wf_err(3)
      ret 0
    end
  end
  dots = 0
  if p[o] == 46
    if m == 1
      dots = 1
    end
    if m == 2
      if p[o + 1] == 46
        dots = 2
      end
    end
  end
  if dots == 2
    if cur == root
      wf_err(3)
      ret 0
    end
    cur = vfs_parent(cur)
  end
  x.u64[0] = cur
  if dots != 0
    x.u64[1] = cur
    x.u64[3] = 0
  else
    for j 0 m
      c = p[o + j]
      bad = 0
      if c < 32
        bad = 1
      end
      ; " * : < > ? |
      if c == 34
        bad = 1
      end
      if c == 42
        bad = 1
      end
      if c == 58
        bad = 1
      end
      if c == 60
        bad = 1
      end
      if c == 62
        bad = 1
      end
      if c == 63
        bad = 1
      end
      if c == 124
        bad = 1
      end
      if bad != 0
        wf_err(123)
        ret 0
      end
    end
    if m > 31
      wf_err(206)
      ret 0
    end
    x.u64[1] = wf_child(cur, o, m)
    x.u64[2] = o
    x.u64[3] = m
  end
  ret 1
endfn

; walk the n bytes of WBP: 1 when the folder it names is there (WBX), 0 with the error set
fn wf_walk n:i64 -> i64 !hw
  if wf_may() == 0
    ret 0
  end
  p = static WBP
  x = static WBX
  root = wh_root()
  cur = root
  i = 0
  ; \\?\ and \\.\ before a path change nothing here
  if n >= 4
    if p[0] == 92
      if p[1] == 92
        if p[3] == 92
          i = 4
        end
      end
    end
  end
  top = 0
  if n - i >= 2
    if p[i + 1] == 58
      if wf_low(p[i]) != 99
        wf_err(3)
        ret 0
      end
      i += 2
    end
  end
  if i < n
    if p[i] == 92
      top = 1
    end
  end
  x.u64[0] = cur
  x.u64[1] = cur
  x.u64[2] = 0
  x.u64[3] = 0
  while i < n
    while i < n
      if p[i] != 92 break
      i += 1
    end
    if i >= n break
    o = i
    while i < n
      if p[i] == 92 break
      i += 1
    end
    m = i - o
    if top == 1
      ; the first name of a whole path has to be Program
      top = 0
      ok = 0
      if m == 7
        w = 0x6d6172676f7270
        ok = 1
        for j 0 7
          if wf_low(p[o + j]) != (w >> (j * 8)) & 255
            ok = 0
          end
        end
      end
      if ok == 0
        wf_err(3)
        ret 0
      end
    else
      if wf_step(o, m) == 0
        ret 0
      end
    end
  end
  if top == 1
    ; C:\ itself
    wf_err(5)
    ret 0
  end
  ret 1
endfn

; ---- bytes, a few thousand at a time
; up to 4032 bytes to the desktop; how many it took. The list of files is not fetched again for this (afs_write in prog/sdk.p does
; that, and a program that saves megabytes would wait for the list after every 4 KB): the one thing that changes in it is known
fn wf_store i:i64 off:i64 s:buf n:i64 -> i64
  r = d_afs_write(i, off, s, n)
  if r > 0
    if off + r > afs_size(i)
      t = static VN
      t.u64[i * VSTRIDE + V_SIZE] = off + r
    end
  end
  ret r
endfn

; what is waiting goes to the desktop: 1, or 0 when there is no room for it
fn wf_flush -> i64 !hw
  w = static WBWS
  r = static WBRS
  if w.u64[0] == 0
    ret 1
  end
  i = w.u64[0] - 1
  n = w.u64[2]
  off = w.u64[1]
  w.u64[0] = 0
  w.u64[2] = 0
  r.u64[0] = 0
  if n == 0
    ret 1
  end
  b = static WBWB
  ; a program may go on past the end of a file: what lies between is zeros
  sz = afs_size(i)
  if sz < off
    z = static WBRB
    for k 0 504
      z.u64[k] = 0
    end
    while sz < off
      m = imin(off - sz, 4032)
      t = slice z 0 m
      if wf_store(i, sz, t, m) != m
        wf_err(112)
        ret 0
      end
      sz += m
    end
  end
  t = slice b 0 n
  if wf_store(i, off, t, n) != n
    wf_err(112)
    ret 0
  end
  ret 1
endfn

; what was read ahead is no longer so
fn wf_forget
  r = static WBRS
  r.u64[0] = 0
endfn

; how long file i is, with what waits
fn wf_size i:i64 -> i64
  w = static WBWS
  n = afs_size(i)
  if w.u64[0] == i + 1
    n = imax(n, w.u64[1] + w.u64[2])
  end
  ret n
endfn

; the byte at off in file i, or -1
fn wf_get i:i64 off:i64 -> i64 !hw
  r = static WBRS
  w = static WBWS
  b = static WBRB
  if w.u64[0] == i + 1
    k = wf_flush()
  end
  if r.u64[0] == i + 1
    k = off - r.u64[1]
    if k u< r.u64[2]
      ret b[k]
    end
  end
  n = afs_read(i, off, b, 4032)
  r.u64[0] = i + 1
  r.u64[1] = off
  r.u64[2] = imax(n, 0)
  if n <= 0
    ret -1
  end
  ret b[0]
endfn

fn wf_put i:i64 off:i64 v:i64 -> i64 !hw
  w = static WBWS
  b = static WBWB
  ok = 1
  if w.u64[0] != 0
    same = 0
    if w.u64[0] == i + 1
      if w.u64[1] + w.u64[2] == off
        if w.u64[2] < 4032
          same = 1
        end
      end
    end
    if same == 0
      ok = wf_flush()
    end
  end
  if off > 8388608
    wf_err(112)
    ret 0
  end
  if w.u64[0] == 0
    w.u64[0] = i + 1
    w.u64[1] = off
    w.u64[2] = 0
  end
  b[w.u64[2]] = v
  w.u64[2] = w.u64[2] + 1
  ret ok
endfn

; ---- open files
; open what WBP says (n bytes). disp as CreateFile counts: 1 a new one only, 2 new or emptied, 3 there already, 4 there or new, 5 there
; already and emptied. Its place in WBFT, or -1 with the error set
fn wf_open n:i64 how:i64 disp:i64 -> i64 !hw
  if n < 0
    wf_err(3)
    ret -1
  end
  if wf_walk(n) == 0
    ret -1
  end
  x = static WBX
  t = static WBFT
  p = static WBP
  k = 0
  while k < WF_N
    if t.u64[k * 8] == 0 break
    k += 1
  end
  if k == WF_N
    wf_err(4)
    ret -1
  end
  i = x.u64[1]
  there = i
  if i != 0
    if disp == 1
      wf_err(80)
      ret -1
    end
    if vfs_kind(i) != VKIND_FILE
      wf_err(5)
      ret -1
    end
    z = 0
    if disp == 2
      z = 1
    end
    if disp == 5
      z = 1
    end
    if z != 0
      z = wf_flush()
      vfs_trunc(i, 0)
      wf_forget()
    end
  else
    z = 0
    if disp == 3
      z = 1
    end
    if disp == 5
      z = 1
    end
    if z != 0
      wf_err(2)
      ret -1
    end
    o = x.u64[2]
    m = x.u64[3]
    if m == 0
      wf_err(123)
      ret -1
    end
    s = slice p o m
    i = vfs_make(x.u64[0], s, VKIND_FILE)
    if i == 0
      wf_err(112)
      ret -1
    end
  end
  t.u64[k * 8] = i + 1
  t.u64[k * 8 + 1] = 0
  t.u64[k * 8 + 2] = how
  t.u64[k * 8 + 3] = 0
  ; "there was one" is told by the error number, also when it went well
  if there != 0
    if disp == 2
      wf_err(183)
    end
    if disp == 4
      wf_err(183)
    end
  else
    s = static WB
    wp32(s.u64[WB_CTEB] + 0x68, 0)
  end
  ret k
endfn

fn wf_isopen i:i64 -> i64
  t = static WBFT
  for k 0 WF_N
    if t.u64[k * 8] == i + 1
      ret 1
    end
  end
  ret 0
endfn

; the open file behind a handle, or behind a stream of the C library; -1 when it is none of these
fn wf_h h:i64 -> i64
  t = static WBFT
  k = (h - 0x100) >> 2
  if h & 3 != 0
    ret -1
  end
  if k u>= WF_N
    ret -1
  end
  if t.u64[k * 8] == 0
    ret -1
  end
  ret k
endfn

fn wf_stream f:i64 -> i64
  s = static WB
  t = static WBFT
  o = f - (s.u64[WB_TEB] + 4096 + 0xd30)
  if o u>= WF_N * 48
    ret -1
  end
  if o % 48 != 0
    ret -1
  end
  k = o / 48
  if t.u64[k * 8] == 0
    ret -1
  end
  ret k
endfn

; one byte from open file k, as the program sees it: in a text file the pair 13 10 is one 10. -1 at the end
fn wf_getc k:i64 -> i64 !hw
  t = static WBFT
  q = k * 8
  if t.u64[q + 3] != 0
    c = t.u64[q + 3] - 1
    t.u64[q + 3] = 0
    ret c
  end
  if t.u64[q + 2] & WFO_READ == 0
    t.u64[q + 2] = t.u64[q + 2] | WFO_ERR
    ret -1
  end
  i = t.u64[q] - 1
  at = t.u64[q + 1]
  c = wf_get(i, at)
  if c < 0
    t.u64[q + 2] = t.u64[q + 2] | WFO_EOF
    ret -1
  end
  if c == 13
    if t.u64[q + 2] & WFO_TEXT != 0
      if wf_get(i, at + 1) == 10
        at += 1
        c = 10
      end
    end
  end
  t.u64[q + 1] = at + 1
  ret c
endfn

fn wf_putc k:i64 v:i64 -> i64 !hw
  t = static WBFT
  q = k * 8
  how = t.u64[q + 2]
  if how & WFO_WRITE == 0
    t.u64[q + 2] = how | WFO_ERR
    wf_err(5)
    ret 0
  end
  i = t.u64[q] - 1
  t.u64[q + 3] = 0
  if how & WFO_APPEND != 0
    t.u64[q + 1] = wf_size(i)
  end
  r = 1
  if v == 10
    if how & WFO_TEXT != 0
      r = wf_put(i, t.u64[q + 1], 13)
      t.u64[q + 1] = t.u64[q + 1] + 1
    end
  end
  if r != 0
    r = wf_put(i, t.u64[q + 1], v)
  end
  if r == 0
    t.u64[q + 2] = how | WFO_ERR
    ret 0
  end
  t.u64[q + 1] = t.u64[q + 1] + 1
  ret 1
endfn

; move open file k: from 0 its start, 1 where it stands, 2 its end. The new place, or -1
fn wf_seek k:i64 by:i64 from:i64 -> i64 !hw
  t = static WBFT
  q = k * 8
  at = by
  if from == 1
    at += t.u64[q + 1]
    if t.u64[q + 3] != 0
      at -= 1
    end
  end
  if from == 2
    at += wf_size(t.u64[q] - 1)
  end
  if from u> 2
    wf_err(87)
    ret -1
  end
  if at < 0
    wf_err(131)
    ret -1
  end
  t.u64[q + 1] = at
  t.u64[q + 2] = t.u64[q + 2] & (WFO_EOF ^ 63)
  t.u64[q + 3] = 0
  ret at
endfn

fn wf_close k:i64 -> i64 !hw
  t = static WBFT
  r = wf_flush()
  t.u64[k * 8] = 0
  ret r
endfn

; before a program starts, and after it has ended
fn wf_reset
  t = static WBFT
  for k 0 120
    t.u64[k] = 0
  end
  f = static WBFS
  for k 0 96
    f.u64[k] = 0
  end
  wf_forget()
  w = static WBWS
  w.u64[0] = 0
  w.u64[2] = 0
  a = static WBFA
  a.u64[0] = 0
  a.u64[1] = 0
endfn

; ---- names: delete, rename, folders, what is there. n is the length of the path in WBP; 1, or 0 with the error set
; dir 1 a folder (it has to be empty), 0 a file
fn wf_remove n:i64 dir:i64 -> i64 !hw
  if n < 0
    wf_err(3)
    ret 0
  end
  if wf_walk(n) == 0
    ret 0
  end
  x = static WBX
  i = x.u64[1]
  if i == 0
    wf_err(2)
    ret 0
  end
  if i == wh_root()
    wf_err(5)
    ret 0
  end
  if dir != 0
    if vfs_kind(i) != VKIND_DIR
      wf_err(267)
      ret 0
    end
    for c 1 VMAXINO
      if vget(c, V_KIND) != 0
        if vget(c, V_PARENT) == i
          wf_err(145)
          ret 0
        end
      end
    end
  else
    if vfs_kind(i) != VKIND_FILE
      wf_err(5)
      ret 0
    end
    if wf_isopen(i) != 0
      wf_err(32)
      ret 0
    end
  end
  if vfs_remove(i) == 0
    wf_err(5)
    ret 0
  end
  wf_forget()
  ret 1
endfn

fn wf_mkdir n:i64 -> i64 !hw
  if n < 0
    wf_err(3)
    ret 0
  end
  if wf_walk(n) == 0
    ret 0
  end
  x = static WBX
  if x.u64[1] != 0
    wf_err(183)
    ret 0
  end
  p = static WBP
  o = x.u64[2]
  m = x.u64[3]
  s = slice p o m
  if vfs_make(x.u64[0], s, VKIND_DIR) == 0
    wf_err(112)
    ret 0
  end
  ret 1
endfn

fn wf_rename a:i64 b:i64 wide:i64 -> i64 !hw
  n = wf_path(a, wide)
  if n < 0
    wf_err(3)
    ret 0
  end
  if wf_walk(n) == 0
    ret 0
  end
  x = static WBX
  i = x.u64[1]
  if i == 0
    wf_err(2)
    ret 0
  end
  if wf_isopen(i) != 0
    wf_err(32)
    ret 0
  end
  if i == wh_root()
    wf_err(5)
    ret 0
  end
  n = wf_path(b, wide)
  if n < 0
    wf_err(3)
    ret 0
  end
  if wf_walk(n) == 0
    ret 0
  end
  if x.u64[1] != 0
    if x.u64[1] != i
      wf_err(183)
      ret 0
    end
  end
  p = static WBP
  o = x.u64[2]
  m = x.u64[3]
  if m == 0
    wf_err(123)
    ret 0
  end
  s = slice p o m
  if vfs_move(i, x.u64[0], s) == 0
    wf_err(5)
    ret 0
  end
  ret 1
endfn

; its attributes as Windows counts them, or -1
fn wf_attr n:i64 -> i64 !hw
  if n < 0
    wf_err(3)
    ret -1
  end
  if wf_walk(n) == 0
    ret -1
  end
  x = static WBX
  if x.u64[1] == 0
    wf_err(2)
    ret -1
  end
  if vfs_kind(x.u64[1]) == VKIND_DIR
    ret 0x10
  end
  ret 0x20
endfn

; does the name of n bytes in WBNB fit the pattern of search k? * any letters, ? one
fn wf_match k:i64 n:i64 -> i64
  f = static WBFS
  b = static WBNB
  po = (k * 12 + 4) * 8
  m = f.u64[k * 12 + 2]
  i = 0
  j = 0
  star = -1
  back = 0
  while i < n
    c = 0
    if j < m
      c = f[po + j]
    end
    if c == 42
      star = j
      back = i
      j += 1
    else
      ok = 0
      if c != 0
        if c == 63
          ok = 1
        end
        if c == wf_low(b[i])
          ok = 1
        end
      end
      if ok != 0
        i += 1
        j += 1
      else
        if star < 0
          ret 0
        end
        back += 1
        i = back
        j = star + 1
      end
    end
  end
  while j < m
    if f[po + j] != 42
      ret 0
    end
    j += 1
  end
  ret 1
endfn

; the next that fits, written out as WIN32_FIND_DATA at address o; 0 with error 18 when there is no more
fn wf_next k:i64 o:i64 wide:i64 -> i64 !hw
  f = static WBFS
  b = static WBNB
  z = 320
  if wide != 0
    z = 592
  end
  if wg_ok(o, z) == 0
    wf_err(87)
    ret 0
  end
  dir = f.u64[k * 12] - 1
  i = f.u64[k * 12 + 1]
  while i < VMAXINO
    fit = 0
    n = 0
    if vget(i, V_KIND) != 0
      if vget(i, V_PARENT) == dir
        n = vfs_name(i, b)
        fit = wf_match(k, n)
      end
    end
    if fit != 0
      f.u64[k * 12 + 1] = i + 1
      wb_zero(o, z)
      if vfs_kind(i) == VKIND_DIR
        wp32(o, 0x10)
      else
        wp32(o, 0x20)
        wp32(o + 32, wf_size(i))
      end
      for j 0 n
        if wide != 0
          wp8(o + 44 + j * 2, b[j])
        else
          wp8(o + 44 + j, b[j])
        end
      end
      ret 1
    end
    i += 1
  end
  f.u64[k * 12 + 1] = VMAXINO
  wf_err(18)
  ret 0
endfn

; a search for the path in WBP, whose last name may hold * and ?: its handle, or -1
fn wf_find n:i64 o:i64 wide:i64 -> i64 !hw
  p = static WBP
  f = static WBFS
  x = static WBX
  if n < 0
    wf_err(3)
    ret -1
  end
  at = n
  while at > 0
    if p[at - 1] == 92 break
    if p[at - 1] == 58 break
    at -= 1
  end
  m = n - at
  if m > 60
    wf_err(2)
    ret -1
  end
  if m == 0
    wf_err(2)
    ret -1
  end
  k = 0
  while k < 8
    if f.u64[k * 12] == 0 break
    k += 1
  end
  if k == 8
    wf_err(4)
    ret -1
  end
  po = (k * 12 + 4) * 8
  for i 0 m
    f[po + i] = wf_low(p[at + i])
  end
  ; *.* is everything, also what has no point in its name
  if m == 3
    if f[po] == 42
      if f[po + 1] == 46
        if f[po + 2] == 42
          m = 1
        end
      end
    end
  end
  if wf_walk(at) == 0
    ret -1
  end
  if x.u64[1] == 0
    wf_err(3)
    ret -1
  end
  f.u64[k * 12] = x.u64[1] + 1
  f.u64[k * 12 + 1] = 1
  f.u64[k * 12 + 2] = m
  if wf_next(k, o, wide) == 0
    f.u64[k * 12] = 0
    if wg32(wb_get(WB_TEB) + 0x68) == 18
      wf_err(2)
    end
    ret -1
  end
  ret 0x300 + k * 4
endfn

; ---- what the program asks. 1 answered, 2 the program has ended, 0 not about files
fn wf_ret v:i64 -> i64
  c = static WBC
  c.u64[14] = v
  ret 1
endfn

; a truth value of 32 bits as the C library gives it: 0 when it went well, -1 when not
fn wf_ret0 ok:i64 -> i64
  if ok != 0
    ret wf_ret(0)
  end
  ret wf_ret(0xffffffff)
endfn

fn wf_create wide:i64 -> i64 !hw
  c = static WBC
  acc = c.u64[12]
  how = 0
  if acc & 0x90000000 != 0
    how = WFO_READ
  end
  if acc & 1 != 0
    how = how | WFO_READ
  end
  if acc & 0x50000000 != 0
    how = how | WFO_WRITE
  end
  if acc & 6 != 0
    how = how | WFO_WRITE
  end
  if acc & 0x50000006 == 4
    how = how | WFO_APPEND
  end
  disp = wb_sarg(0) & 0xffffffff
  k = -1
  if disp - 1 u< 5
    n = wf_path(c.u64[13], wide)
    k = wf_open(n, how, disp)
  else
    wf_err(87)
  end
  if k < 0
    ret wf_ret(-1)
  end
  ret wf_ret(0x100 + k * 4)
endfn

; n bytes between open file k and address a (in: 1 read, 0 write); how many it were
fn wf_io k:i64 a:i64 n:i64 in:i64 -> i64 !hw
  g = 0
  while g u< n
    if in != 0
      v = wf_getc(k)
      if v < 0 break
      wp8(a + g, v)
    else
      if wf_putc(k, wg8(a + g)) == 0 break
    end
    g += 1
  end
  ret g
endfn

fn wf_kernel f:i64 -> i64 !hw
  c = static WBC
  t = static WBFT
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  a3 = c.u64[6]
  if f == WBF_CREATE_FILE_A
    ret wf_create(0)
  end
  if f == WBF_CREATE_FILE_W
    ret wf_create(1)
  end
  in = 2
  if f == WBF_READ_FILE
    in = 1
  end
  if f == WBF_WRITE_FILE
    in = 0
  end
  if in != 2
    n = a2 & 0xffffffff
    if a3 != 0
      if wg_ok(a3, 4) == 0
        ret wf_ret(0)
      end
      wp32(a3, 0)
    end
    k = wf_h(a0)
    if k < 0
      ; nobody types into a box yet: its input is at its end
      if in == 1
        if a0 == 0x11
          ret wf_ret(1)
        end
      end
      wf_err(6)
      ret wf_ret(0)
    end
    if n != 0
      if wg_ok(a1, n) == 0
        wf_err(998)
        ret wf_ret(0)
      end
    end
    need = WFO_WRITE
    if in == 1
      need = WFO_READ
    end
    if t.u64[k * 8 + 2] & need == 0
      wf_err(5)
      ret wf_ret(0)
    end
    g = wf_io(k, a1, n, in)
    ok = 1
    if in == 0
      ; WriteFile says at once whether there was room
      ok = wf_flush()
      if g != n
        ok = 0
      end
    end
    if ok != 0
      if a3 != 0
        wp32(a3, g)
      end
    end
    ret wf_ret(ok)
  end
  if f == WBF_CLOSE_HANDLE
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0)
    end
    ret wf_ret(wf_close(k))
  end
  if f == WBF_GET_FILE_TYPE
    if wf_h(a0) >= 0
      ret wf_ret(1)
    end
    if a0 - 0x11 u< 3
      ret wf_ret(2)
    end
    wf_err(6)
    ret wf_ret(0)
  end
  if f == WBF_SET_FILE_POINTER
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0xffffffff)
    end
    by = ((a1 & 0xffffffff) << 32) >> 32
    if a1 & 0x80000000 != 0
      by = (a1 & 0xffffffff) - 0x100000000
    end
    if a2 != 0
      if wg_ok(a2, 4) == 0
        ret wf_ret(0xffffffff)
      end
      by = (wg32(a2) << 32) | (a1 & 0xffffffff)
    end
    r = wf_seek(k, by, a3 & 0xffffffff)
    if r >= 0
      if a2 != 0
        wp32(a2, r >> 32)
      end
    end
    ret wf_ret(r & 0xffffffff)
  end
  if f == WBF_SET_FILE_POINTER_EX
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0)
    end
    r = wf_seek(k, a1, a3 & 0xffffffff)
    if r < 0
      ret wf_ret(0)
    end
    if a2 != 0
      if wg_ok(a2, 8) != 0
        wp64(a2, r)
      end
    end
    ret wf_ret(1)
  end
  if f == WBF_GET_FILE_SIZE
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0xffffffff)
    end
    if a1 != 0
      if wg_ok(a1, 4) != 0
        wp32(a1, 0)
      end
    end
    ret wf_ret(wf_size(t.u64[k * 8] - 1))
  end
  if f == WBF_GET_FILE_SIZE_EX
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0)
    end
    if wg_ok(a1, 8) == 0
      ret wf_ret(0)
    end
    wp64(a1, wf_size(t.u64[k * 8] - 1))
    ret wf_ret(1)
  end
  if f == WBF_SET_END_OF_FILE
    k = wf_h(a0)
    if k < 0
      wf_err(6)
      ret wf_ret(0)
    end
    if t.u64[k * 8 + 2] & WFO_WRITE == 0
      wf_err(5)
      ret wf_ret(0)
    end
    i = t.u64[k * 8] - 1
    at = t.u64[k * 8 + 1]
    ok = 1
    if at > wf_size(i)
      ; longer than it was: one zero at the new end brings the ones before it along
      ok = wf_put(i, at - 1, 0)
    end
    if wf_flush() == 0
      ok = 0
    end
    vfs_trunc(i, at)
    wf_forget()
    ret wf_ret(ok)
  end
  if f == WBF_FLUSH_FILE_BUFFERS
    ret wf_ret(wf_flush())
  end
  ret 0
endfn

fn wf_names f:i64 -> i64 !hw
  c = static WBC
  s = static WB
  a0 = c.u64[13]
  a1 = c.u64[12]
  if f == WBF_DELETE_FILE_A
    n = wf_path(a0, 0)
    ret wf_ret(wf_remove(n, 0))
  end
  if f == WBF_DELETE_FILE_W
    n = wf_path(a0, 1)
    ret wf_ret(wf_remove(n, 0))
  end
  if f == WBF_REMOVE_DIRECTORY_A
    n = wf_path(a0, 0)
    ret wf_ret(wf_remove(n, 1))
  end
  if f == WBF_REMOVE_DIRECTORY_W
    n = wf_path(a0, 1)
    ret wf_ret(wf_remove(n, 1))
  end
  if f == WBF_CREATE_DIRECTORY_A
    n = wf_path(a0, 0)
    ret wf_ret(wf_mkdir(n))
  end
  if f == WBF_CREATE_DIRECTORY_W
    n = wf_path(a0, 1)
    ret wf_ret(wf_mkdir(n))
  end
  if f == WBF_MOVE_FILE_A
    ret wf_ret(wf_rename(a0, a1, 0))
  end
  if f == WBF_MOVE_FILE_W
    ret wf_ret(wf_rename(a0, a1, 1))
  end
  if f == WBF_GET_FILE_ATTRIBUTES_A
    n = wf_path(a0, 0)
    ret wf_ret(wf_attr(n) & 0xffffffff)
  end
  if f == WBF_GET_FILE_ATTRIBUTES_W
    n = wf_path(a0, 1)
    ret wf_ret(wf_attr(n) & 0xffffffff)
  end
  if f == WBF_FIND_FIRST_FILE_A
    n = wf_path(a0, 0)
    ret wf_ret(wf_find(n, a1, 0))
  end
  if f == WBF_FIND_FIRST_FILE_W
    n = wf_path(a0, 1)
    ret wf_ret(wf_find(n, a1, 1))
  end
  m = 0
  if f == WBF_FIND_NEXT_FILE_A
    m = 1
  end
  if f == WBF_FIND_NEXT_FILE_W
    m = 2
  end
  if f == WBF_FIND_CLOSE
    m = 3
  end
  if m != 0
    t = static WBFS
    k = (a0 - 0x300) >> 2
    ok = 0
    if k u< 8
      if t.u64[k * 12] != 0
        ok = 1
      end
    end
    if ok == 0
      wf_err(6)
      ret wf_ret(0)
    end
    if m == 3
      t.u64[k * 12] = 0
      ret wf_ret(1)
    end
    ret wf_ret(wf_next(k, a1, m - 1))
  end
  m = 0
  if f == WBF_GET_CURRENT_DIRECTORY_A
    m = 1
  end
  if f == WBF_GET_CURRENT_DIRECTORY_W
    m = 2
  end
  if m != 0
    ; C:\Program, whether it may write there or not
    n = a0 & 0xffffffff
    if n < 11
      ret wf_ret(11)
    end
    if wg_ok(a1, 11 * m) == 0
      ret wf_ret(0)
    end
    lo = 0x6172676f72505c3a
    for i 0 11
      v = 67
      if i > 0
        v = (lo >> ((i - 1) * 8)) & 255
      end
      if i == 9
        v = 109
      end
      if i == 10
        v = 0
      end
      wp8(a1 + i * m, v)
      if m == 2
        wp8(a1 + i * 2 + 1, 0)
      end
    end
    ret wf_ret(10)
  end
  ret 0
endfn

; the C library's fopen: mode is the address of its letters
fn wf_fopen a:i64 mode:i64 wide:i64 -> i64 !hw
  s = static WB
  how = WFO_TEXT
  disp = 0
  for i 0 8
    o = mode + (i << wide)
    if wg_ok(o, 1) == 0
      ret wb_bad(o)
    end
    m = wg8(o)
    if m == 0 break
    if i == 0
      if m == 114
        how = how | WFO_READ
        disp = 3
      end
      if m == 119
        how = how | WFO_WRITE
        disp = 2
      end
      if m == 97
        how = how | WFO_WRITE | WFO_APPEND
        disp = 4
      end
    else
      if m == 43
        how = how | WFO_READ | WFO_WRITE
      end
      if m == 98
        how = how & (WFO_TEXT ^ 63)
      end
    end
  end
  if disp == 0
    wf_err(87)
    ret wf_ret(0)
  end
  n = wf_path(a, wide)
  k = wf_open(n, how, disp)
  if k < 0
    ret wf_ret(0)
  end
  ret wf_ret(s.u64[WB_TEB] + 4096 + 0xd30 + k * 48)
endfn

fn wf_crt f:i64 -> i64 !hw
  c = static WBC
  s = static WB
  t = static WBFT
  a0 = c.u64[13]
  a1 = c.u64[12]
  a2 = c.u64[7]
  a3 = c.u64[6]
  if f == WBF_FOPEN
    ret wf_fopen(a0, a1, 0)
  end
  if f == WBF_U_WFOPEN
    ret wf_fopen(a0, a1, 1)
  end
  if f == WBF_REMOVE
    n = wf_path(a0, 0)
    ret wf_ret0(wf_remove(n, 0))
  end
  if f == WBF_RENAME
    ret wf_ret0(wf_rename(a0, a1, 0))
  end
  if f == WBF_U_MKDIR
    n = wf_path(a0, 0)
    ret wf_ret0(wf_mkdir(n))
  end
  if f == WBF_U_RMDIR
    n = wf_path(a0, 0)
    ret wf_ret0(wf_remove(n, 1))
  end
  ; the stream is the last argument of the ones that carry something, and the first of the others
  if f == WBF_FPUTC
    k = wf_stream(a1)
    if k < 0
      ret 0
    end
    v = a0 & 255
    if wf_putc(k, v) == 0
      v = 0xffffffff
    end
    ret wf_ret(v)
  end
  if f == WBF_FPUTS
    if wg_ok(a0, 1) == 0
      ret wb_bad(a0)
    end
    n = wb_strlen(a0)
    k = wf_stream(a1)
    if k < 0
      if wb_isout(a1) == 0
        ret wf_ret(0xffffffff)
      end
      wb_outn(a0, n)
      ret wf_ret(0)
    end
    g = wf_io(k, a0, n, 0)
    r = 0
    if g != n
      r = 0xffffffff
    end
    ret wf_ret(r)
  end
  m = 2
  if f == WBF_FREAD
    m = 1
  end
  if f == WBF_FWRITE
    m = 0
  end
  if m != 2
    k = wf_stream(a3)
    if k < 0
      ; standard output is not here (wb_crt), and input is at its end
      if m == 0
        ret 0
      end
      ret wf_ret(0)
    end
    if a1 == 0
      ret wf_ret(0)
    end
    if a2 u> udiv(WB_HEAPMAX, a1)
      ret wf_ret(0)
    end
    n = a1 * a2
    if n != 0
      if wg_ok(a0, n) == 0
        ret wb_bad(a0)
      end
    end
    g = wf_io(k, a0, n, m)
    ret wf_ret(udiv(g, a1))
  end
  if f == WBF_FGETS
    n = a1 & 0xffffffff
    k = wf_stream(a2)
    if k < 0
      ret wf_ret(0)
    end
    if n == 0
      ret wf_ret(0)
    end
    g = 0
    while g u< n - 1
      v = wf_getc(k)
      if v < 0 break
      if wg_ok(a0 + g, 2) == 0
        ret wb_bad(a0 + g)
      end
      wp8(a0 + g, v)
      g += 1
      if v == 10 break
    end
    if g == 0
      ret wf_ret(0)
    end
    wp8(a0 + g, 0)
    ret wf_ret(a0)
  end
  if f == WBF_UNGETC
    k = wf_stream(a1)
    v = a0 & 0xffffffff
    if k < 0
      ret wf_ret(0xffffffff)
    end
    if v == 0xffffffff
      ret wf_ret(v)
    end
    if t.u64[k * 8 + 3] != 0
      ret wf_ret(0xffffffff)
    end
    t.u64[k * 8 + 3] = (v & 255) + 1
    t.u64[k * 8 + 2] = t.u64[k * 8 + 2] & (WFO_EOF ^ 63)
    ret wf_ret(v & 255)
  end
  ; the rest have the stream first
  k = wf_stream(a0)
  m = 0
  if f == WBF_FGETC
    m = 1
  end
  if f == WBF_GETC
    m = 1
  end
  if m != 0
    if k < 0
      ret wf_ret(0xffffffff)
    end
    ret wf_ret(wf_getc(k) & 0xffffffff)
  end
  if f == WBF_FCLOSE
    if k < 0
      ret wf_ret(0)
    end
    e = t.u64[k * 8 + 2] & WFO_ERR
    ok = wf_close(k)
    if e != 0
      ok = 0
    end
    ret wf_ret0(ok)
  end
  if f == WBF_FFLUSH
    ret wf_ret0(wf_flush())
  end
  if f == WBF_FSEEK
    if k < 0
      ret wf_ret(0xffffffff)
    end
    by = a1 & 0xffffffff
    if by & 0x80000000 != 0
      by -= 0x100000000
    end
    ok = 1
    if wf_seek(k, by, a2 & 0xffffffff) < 0
      ok = 0
    end
    ret wf_ret0(ok)
  end
  if f == WBF_FTELL
    if k < 0
      ret wf_ret(0xffffffff)
    end
    r = t.u64[k * 8 + 1]
    if t.u64[k * 8 + 3] != 0
      r -= 1
    end
    ret wf_ret(r)
  end
  if f == WBF_REWIND
    if k >= 0
      r = wf_seek(k, 0, 0)
      t.u64[k * 8 + 2] = t.u64[k * 8 + 2] & (WFO_ERR ^ 63)
    end
    ret 1
  end
  if f == WBF_FEOF
    r = 0
    if k >= 0
      r = t.u64[k * 8 + 2] & WFO_EOF
    else
      ; the program's input: at its end
      if a0 == s.u64[WB_TEB] + 4096 + 0xb00
        r = WFO_EOF
      end
    end
    ret wf_ret(r)
  end
  if f == WBF_FERROR
    r = 0
    if k >= 0
      r = t.u64[k * 8 + 2] & WFO_ERR
    end
    ret wf_ret(r)
  end
  if f == WBF_CLEARERR
    if k >= 0
      t.u64[k * 8 + 2] = t.u64[k * 8 + 2] & (WFO_READ | WFO_WRITE | WFO_APPEND | WFO_TEXT)
    end
    ret 1
  end
  ret 0
endfn

fn wb_file f:i64 -> i64 !hw
  r = wf_kernel(f)
  if r != 0
    ret r
  end
  r = wf_names(f)
  if r != 0
    ret r
  end
  ret wf_crt(f)
endfn

; for the printf family (box/win_text.p): the open file behind a stream, and one letter for it
fn wh_stream f:i64 -> i64
  ret wf_stream(f)
endfn

fn wh_putc k:i64 v:i64 -> i64 !hw
  ret wf_putc(k, v & 255)
endfn
