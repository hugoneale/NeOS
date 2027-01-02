; pkg/usbdrive/c_app.p: the window. Browse the stick, choose files and folders, copy them into a folder of the home folder.
; Cells of the window (as_get, as_set):
const USD_PHASE 0     ; 0 no stick, 1 its files are shown, 2 looking what is to be copied, 3 copying, 4 it cannot be read, 5 a start-up disc
const USD_DRV 1       ; which drive (0 to 7)
const USD_GEN 2       ; how often it came: another number is another stick, or the same one after it was away
const USD_SEL 3
const USD_TOP 4
const USD_NSEL 5      ; how many are chosen
const USD_DEST 6      ; 0 Documents, 1 Pictures, 2 Music, 3 Videos, 4 Downloads
const USD_NOTE 7      ; what the last copy came to: 0 nothing to say, 1 it is done, 2 stopped by the user, 3 the stick, 4 no room
const USD_OK 8        ; files copied
const USD_HAD 9       ; files that were there already
const USD_BAD 10      ; files the stick could not give whole
const USD_LEFT 11     ; left out: too large, too many, or a folder too deep
const USD_PTR 12      ; the item the search or the copy is at
const USD_ITEMS 13
const USD_TOTAL 14
const USD_DONE 15
const USD_FILE 16     ; the file being written, 0 none
const USD_WAIT 17     ; bytes of the pieces that are on their way
const USD_INTO 20     ; the folder everything goes to
const USD_DEEP 21     ; folders below the stick's top
const USD_OWN 22      ; the user has chosen where to
const USD_SHORT 24    ; the folder could not be read to its end, or holds more than is listed
const USD_VIS 25      ; rows that fit
const USD_FILES 26    ; files among the items
const USD_KIND 27     ; the volume's kind
const USD_IMAX 4096
; an item to copy, 12 words: 0 kind, 1 size, 2 cluster, 3 flags, 4 bytes written, 5 the item of its folder + 1 (0 none), 6 length of its name,
; 7 to 10 the name as it will be saved, 11 bit 0: that is not the name it has on the stick; for a folder, once made, its number << 1
static USD_I 393216
static USD_ORD 32768
static USD_SELB 4096
static USD_PATH 2048   ; 32 folders deep, 8 words each: 0 cluster, 1 flags, 2 size, 3 length of the name, from byte 32 the name
static USD_N1 96
static USD_N2 96
static USD_NS 32
static USD_LT 64
static USD_NUM 64
static USD_LAST 8

fn usd_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  t = static USD_LT
  t.u64[0] = 0x4341414141414141
  t.u64[1] = 0x4949494945454545
  t.u64[2] = 0x784f4f4f4f4f4e44
  t.u64[3] = 0x735459555555554f
  t.u64[4] = 0x6361616161616161
  t.u64[5] = 0x6969696965656565
  t.u64[6] = 0x2d6f6f6f6f6f6e64
  t.u64[7] = 0x797479757575756f
  usd_find(win)
endfn

; ---------------------------------------------------------------- names
; the name of entry i as NeOS can show it, plain letters: accents are taken off, a letter of another alphabet becomes _ . Its length;
; USD_NS word 0 is 1 when anything was changed
fn usd_plain i:i64 dst:buf -> i64
  raw = static USD_N2
  f = static USD_NS
  t = static USD_LT
  f.u64[0] = 0
  n = usd_ename(i, raw)
  o = 0
  k = 0
  while k < n
    c = raw[k]
    k += 1
    if c >= 0x80
      f.u64[0] = 1
      u = 0
      if c < 0xe0
        if k < n
          u = ((c & 31) << 6) | (raw[k] & 63)
        end
      end
      if c >= 0xe0
        if c < 0xf0
          if k + 1 < n
            u = ((c & 15) << 12) | ((raw[k] & 63) << 6) | (raw[k + 1] & 63)
          end
        end
      end
      while k < n
        if (raw[k] & 0xc0) != 0x80
          break
        end
        k += 1
      end
      c = 95
      if u >= 0xc0
        if u < 0x100
          c = t[u - 0xc0]
        end
      end
      ; dashes and quotation marks as a word processor writes them
      if u >= 0x2010
        if u <= 0x2015
          c = 45
        end
      end
      if u == 0x2018
        c = 39
      end
      if u == 0x2019
        c = 39
      end
      ; an accent that stands for itself after its letter (as a Mac writes them) is dropped
      if u >= 0x300
        if u < 0x370
          c = 0
        end
      end
    end
    if c == 127
      c = 95
    end
    if c != 0
      dst[o] = c
      o += 1
    end
  end
  if o == 0
    dst[0] = 95
    o = 1
  end
  ret o
endfn

; where the ending of a name starts (its dot), or n when it has none worth keeping
fn usd_dot s:buf n:i64 -> i64
  for k 1 9
    if k < n
      if s[n - k] == 46
        ret n - k
      end
    end
  end
  ret n
endfn

; the name in USD_N1, n bytes, as it can be saved: no slash, no dot at its start, at most 31 letters with its ending kept. The new
; length; USD_NS word 0 is set to 1 when anything was changed
fn usd_safe n:i64 -> i64
  s = static USD_N1
  f = static USD_NS
  for k 0 n
    c = s[k]
    bad = 0
    if c == 47
      bad = 1
    end
    if c == 92
      bad = 1
    end
    if k == 0
      if c == 46
        bad = 1
      end
    end
    if bad != 0
      s[k] = 95
      f.u64[0] = 1
    end
  end
  if n <= 31
    ret n
  end
  f.u64[0] = 1
  d = usd_dot(s, n)
  e = n - d
  for k 0 e
    s[31 - e + k] = s[d + k]
  end
  ret 31
endfn

; the ending of a name in small letters, up to four, as one number
fn usd_ext s:buf n:i64 -> i64
  d = usd_dot(s, n)
  e = 0
  at = d + 1
  if n - at > 4
    ret 0
  end
  k = 0
  while at + k < n
    e = e | (files_lower(s[at + k]) << (k * 8))
    k += 1
  end
  ret e
endfn

; what a file is, by its ending: 1 a picture, 2 sound, 3 a film, 0 anything else (the numbers of USD_DEST)
fn usd_what e:i64 -> i64
  if e == 0x67706a      ; jpg
    ret 1
  end
  if e == 0x6765706a      ; jpeg
    ret 1
  end
  if e == 0x676e70      ; png
    ret 1
  end
  if e == 0x706d62      ; bmp
    ret 1
  end
  if e == 0x666967      ; gif
    ret 1
  end
  if e == 0x70626577      ; webp
    ret 1
  end
  if e == 0x63696568      ; heic
    ret 1
  end
  if e == 0x6d696e      ; nim
    ret 1
  end
  if e == 0x666974      ; tif
    ret 1
  end
  if e == 0x66666974      ; tiff
    ret 1
  end
  if e == 0x33706d      ; mp3
    ret 2
  end
  if e == 0x766177      ; wav
    ret 2
  end
  if e == 0x67676f      ; ogg
    ret 2
  end
  if e == 0x63616c66      ; flac
    ret 2
  end
  if e == 0x61346d      ; m4a
    ret 2
  end
  if e == 0x636161      ; aac
    ret 2
  end
  if e == 0x7375706f      ; opus
    ret 2
  end
  if e == 0x34706d      ; mp4
    ret 3
  end
  if e == 0x766b6d      ; mkv
    ret 3
  end
  if e == 0x697661      ; avi
    ret 3
  end
  if e == 0x766f6d      ; mov
    ret 3
  end
  if e == 0x67706d      ; mpg
    ret 3
  end
  if e == 0x6765706d      ; mpeg
    ret 3
  end
  if e == 0x6d626577      ; webm
    ret 3
  end
  if e == 0x76346d      ; m4v
    ret 3
  end
  if e == 0x73746d      ; mts
    ret 3
  end
  ret 0
endfn

; ---------------------------------------------------------------- the list on the screen
fn usd_at row:i64 -> i64
  o = static USD_ORD
  ret o.u64[row]
endfn

; does entry a come before entry b: folders first, then by name, capitals and small letters alike
fn usd_before a:i64 b:i64 -> i64
  ka = usd_e(a, USD_K)
  kb = usd_e(b, USD_K)
  if ka != kb
    if ka == 2
      ret 1
    end
    ret 0
  end
  e = static USD_E
  na = usd_e(a, USD_NLEN)
  nb = usd_e(b, USD_NLEN)
  m = imin(na, nb)
  for k 0 m
    ca = files_lower(e[a * 128 + 48 + k])
    cb = files_lower(e[b * 128 + 48 + k])
    if ca != cb
      if ca < cb
        ret 1
      end
      ret 0
    end
  end
  if na < nb
    ret 1
  end
  ret 0
endfn

fn usd_sort n:i64
  o = static USD_ORD
  for i 0 n
    o.u64[i] = i
  end
  gap = 1
  while gap < n / 3
    gap = gap * 3 + 1
  end
  while gap > 0
    for i gap n
      v = o.u64[i]
      j = i
      while j >= gap
        if usd_before(v, o.u64[j - gap]) == 0
          break
        end
        o.u64[j] = o.u64[j - gap]
        j -= gap
      end
      o.u64[j] = v
    end
    gap = gap / 3
  end
endfn

fn usd_none win:i64
  b = static USD_SELB
  for i 0 USD_MAXE
    b[i] = 0
  end
  as_set(win, USD_NSEL, 0)
endfn

; read the folder the path stands at
fn usd_show win:i64
  p = static USD_PATH
  d = as_get(win, USD_DEEP)
  r = 0
  if d == 0
    r = usd_list_root()
  else
    w = (d - 1) * 8
    r = usd_list_dir(p.u64[w], p.u64[w + 1], p.u64[w + 2])
  end
  short = usd_more()
  if r < 0
    short = 2
  end
  as_set(win, USD_SHORT, short)
  usd_sort(usd_count())
  usd_none(win)
endfn

; open drive d
fn usd_drive win:i64 d:i64
  as_set(win, USD_DRV, d)
  as_set(win, USD_GEN, stick_get(d, 2))
  as_set(win, USD_DEEP, 0)
  as_set(win, USD_SEL, 0)
  as_set(win, USD_TOP, 0)
  as_set(win, USD_OWN, 0)
  as_set(win, USD_DEST, 0)
  usd_none(win)
  usd_io_drive(d)
  kind = usd_mount(stick_get(d, 1))
  as_set(win, USD_KIND, kind)
  if kind == 0
    as_set(win, USD_PHASE, 4)
    ret
  end
  as_set(win, USD_PHASE, 1)
  usd_show(win)
endfn

; is the stick that is shown still there? If not, show another one, or say that there is none
fn usd_find win:i64
  ph = as_get(win, USD_PHASE)
  d = as_get(win, USD_DRV)
  if ph != 0
    st = stick_get(d, 0)
    if ph == 5
      if st == 2
        ret
      end
    else
      if st == 1
        if stick_get(d, 2) == as_get(win, USD_GEN)
          ret
        end
      end
    end
  end
  boot = 0 - 1
  for i 0 8
    st = stick_get(i, 0)
    if st == 1
      usd_drive(win, i)
      ret
    end
    if st == 2
      boot = i
    end
  end
  as_set(win, USD_PHASE, 0)
  if boot >= 0
    as_set(win, USD_DRV, boot)
    as_set(win, USD_PHASE, 5)
  end
endfn

; the next stick, when several are plugged in
fn usd_other win:i64
  d = as_get(win, USD_DRV)
  for k 1 8
    i = (d + k) & 7
    if stick_get(i, 0) == 1
      as_set(win, USD_NOTE, 0)
      usd_drive(win, i)
      ret
    end
  end
endfn

fn usd_enter win:i64 i:i64
  p = static USD_PATH
  d = as_get(win, USD_DEEP)
  if d >= 31
    ret
  end
  w = d * 8
  p.u64[w] = usd_e(i, USD_CLUS)
  p.u64[w + 1] = usd_e(i, USD_FLAGS)
  p.u64[w + 2] = usd_e(i, USD_SIZE)
  nb = static USD_N1
  n = imin(usd_plain(i, nb), 32)
  p.u64[w + 3] = n
  for k 0 n
    p[w * 8 + 32 + k] = nb[k]
  end
  as_set(win, USD_DEEP, d + 1)
  as_set(win, USD_SEL, 0)
  as_set(win, USD_TOP, 0)
  as_set(win, USD_NOTE, 0)
  usd_show(win)
endfn

fn usd_up win:i64
  d = as_get(win, USD_DEEP)
  if d == 0
    ret
  end
  as_set(win, USD_DEEP, d - 1)
  as_set(win, USD_SEL, 0)
  as_set(win, USD_TOP, 0)
  as_set(win, USD_NOTE, 0)
  usd_show(win)
endfn

; choose entry i, or take the choice back. The first file chosen says which folder is offered, until the user has picked one
fn usd_pick win:i64 i:i64
  b = static USD_SELB
  n = as_get(win, USD_NSEL)
  as_set(win, USD_NOTE, 0)
  if b[i] != 0
    b[i] = 0
    as_set(win, USD_NSEL, n - 1)
    ret
  end
  b[i] = 1
  as_set(win, USD_NSEL, n + 1)
  if n == 0
    if as_get(win, USD_OWN) == 0
      if usd_e(i, USD_K) == 1
        nb = static USD_N1
        m = usd_plain(i, nb)
        as_set(win, USD_DEST, usd_what(usd_ext(nb, m)))
      end
    end
  end
endfn

fn usd_all win:i64
  cnt = usd_count()
  if as_get(win, USD_NSEL) == cnt
    usd_none(win)
    ret
  end
  b = static USD_SELB
  for r 0 cnt
    if b[usd_at(r)] == 0
      usd_pick(win, usd_at(r))
    end
  end
endfn

; ---------------------------------------------------------------- copying
fn usd_i i:i64 k:i64 -> i64
  t = static USD_I
  ret t.u64[i * 12 + k]
endfn

; entry e of the list becomes something to copy, into the folder of item up - 1
fn usd_item win:i64 e:i64 up:i64
  n = as_get(win, USD_ITEMS)
  k = usd_e(e, USD_K)
  size = usd_e(e, USD_SIZE)
  ; the drive's own file system ends at a gigabyte
  no = 0
  if k == 1
    if size u>= 0x40000000
      no = 1
    end
  end
  if n >= USD_IMAX
    no = 1
  end
  if no != 0
    as_set(win, USD_LEFT, as_get(win, USD_LEFT) + 1)
    ret
  end
  t = static USD_I
  w = n * 12
  t.u64[w] = k
  t.u64[w + 1] = size
  t.u64[w + 2] = usd_e(e, USD_CLUS)
  t.u64[w + 3] = usd_e(e, USD_FLAGS)
  t.u64[w + 4] = usd_e(e, USD_VALID)
  t.u64[w + 5] = up
  nb = static USD_N1
  f = static USD_NS
  m = usd_safe(usd_plain(e, nb))
  t.u64[w + 6] = m
  for j 0 m
    t[w * 8 + 56 + j] = nb[j]
  end
  t.u64[w + 11] = f.u64[0]
  if k == 1
    as_set(win, USD_TOTAL, as_get(win, USD_TOTAL) + size)
    as_set(win, USD_FILES, as_get(win, USD_FILES) + 1)
  else
    t.u64[w + 11] = 0
  end
  as_set(win, USD_ITEMS, n + 1)
endfn

fn usd_begin win:i64
  if as_get(win, USD_NSEL) == 0
    ret
  end
  for k USD_NOTE USD_DEEP
    as_set(win, k, 0)
  end
  as_set(win, USD_FILES, 0)
  b = static USD_SELB
  cnt = usd_count()
  for r 0 cnt
    e = usd_at(r)
    if b[e] != 0
      usd_item(win, e, 0)
    end
  end
  as_set(win, USD_PHASE, 2)
endfn

; the copy is over: 1 done, 2 stopped, 3 the stick, 4 no room. The folder that was shown is shown again
fn usd_over win:i64 why:i64
  as_set(win, USD_NOTE, why)
  as_set(win, USD_FILE, 0)
  as_set(win, USD_WAIT, 0)
  usd_runs_none()
  as_set(win, USD_PHASE, 1)
  d = as_get(win, USD_DRV)
  same = 0
  if stick_get(d, 0) == 1
    if stick_get(d, 2) == as_get(win, USD_GEN)
      same = 1
    end
  end
  if same != 0
    usd_show(win)
  else
    usd_find(win)
  end
endfn

; the file that was being written is not whole: it is taken away again
fn usd_undo win:i64
  f = as_get(win, USD_FILE)
  if f != 0
    r = vfs_remove(f)
  end
  as_set(win, USD_FILE, 0)
  as_set(win, USD_WAIT, 0)
  usd_runs_none()
endfn

; KiB the home folder can still take
fn usd_room -> i64
  if sys_get(SYS_OK) != 0
    if sys_get(SYS_DISK) > 0
      ret sys_get(SYS_DISKFREE)
    end
  end
  ret (VARENA - vfs_used()) / 1024
endfn

; the folder called for by USD_DEST, made when it is not there yet
fn usd_target win:i64 -> i64
  b = static ATB
  n = atext(AT_USD_HOME)
  s = slice b 0 n
  home = afs_resolve(1, s)
  if home == 0
    ret 0
  end
  n = atext(AT_USD_D0 + as_get(win, USD_DEST))
  s = slice b 0 n
  i = vfs_find(home, s)
  if i == 0
    i = vfs_make(home, s, VKIND_DIR)
  end
  if vfs_kind(i) != VKIND_DIR
    ret 0
  end
  ret i
endfn

; one folder more is looked through. 1 to go on, 0 when the copy has begun or was refused
fn usd_plan win:i64 -> i64
  p = as_get(win, USD_PTR)
  if p < as_get(win, USD_ITEMS)
    if usd_i(p, 0) == 2
      r = usd_list_dir(usd_i(p, 2), usd_i(p, 3), usd_i(p, 1))
      if r < 0
        as_set(win, USD_BAD, as_get(win, USD_BAD) + 1)
      end
      if usd_more() != 0
        as_set(win, USD_LEFT, as_get(win, USD_LEFT) + 1)
      end
      cnt = usd_count()
      for e 0 cnt
        usd_item(win, e, p + 1)
      end
    end
    as_set(win, USD_PTR, p + 1)
    ret 1
  end
  ; everything is known now: does it fit?
  if as_get(win, USD_TOTAL) / 1024 >= usd_room()
    usd_over(win, 4)
    ret 0
  end
  t = usd_target(win)
  if t == 0
    usd_over(win, 4)
    ret 0
  end
  as_set(win, USD_INTO, t)
  as_set(win, USD_PTR, 0)
  as_set(win, USD_PHASE, 3)
  ret 0
endfn

; a name in dir that is free: the one in USD_N1 (n bytes), or with 2, 3 ... before its ending. Its length, 0 when there is none
fn usd_free dir:i64 n:i64 -> i64
  s = static USD_N1
  o = static USD_N2
  t = slice s 0 n
  if vfs_find(dir, t) == 0
    ret n
  end
  d = usd_dot(s, n)
  e = n - d
  for k 0 n
    o[k] = s[k]
  end
  for v 2 1000
    dg = 1
    if v > 9
      dg = 2
    end
    if v > 99
      dg = 3
    end
    base = imin(d, 31 - e - dg - 1)
    s[base] = 32
    m = uw_itoa(s, base + 1, v)
    for k 0 e
      s[m + k] = o[d + k]
    end
    m += e
    t = slice s 0 m
    if vfs_find(dir, t) == 0
      ret m
    end
    for k 0 n
      s[k] = o[k]
    end
  end
  ret 0
endfn

; item p is begun: a folder is made, a file is made empty and opened on the stick
fn usd_item_begin win:i64 p:i64
  t = static USD_I
  s = static USD_N1
  w = p * 12
  dir = as_get(win, USD_INTO)
  up = t.u64[w + 5]
  if up != 0
    dir = t.u64[(up - 1) * 12 + 11] >> 1
  end
  k = t.u64[w]
  n = t.u64[w + 6]
  for j 0 n
    s[j] = t[w * 8 + 56 + j]
  end
  size = t.u64[w + 1]
  if dir == 0
    ; its folder could not be made
    if k == 1
      as_set(win, USD_LEFT, as_get(win, USD_LEFT) + 1)
      as_set(win, USD_DONE, as_get(win, USD_DONE) + size)
    end
    ret
  end
  nm = slice s 0 n
  old = vfs_find(dir, nm)
  if k == 2
    if vfs_kind(old) == VKIND_DIR
      t.u64[w + 11] = old << 1
      ret
    end
    m = usd_free(dir, n)
    nm = slice s 0 m
    f = vfs_make(dir, nm, VKIND_DIR)
    t.u64[w + 11] = f << 1
    ret
  end
  if old != 0
    ; the same name and the same size: it was copied before. Not so when the name had to be changed, because two names may become one
    if t.u64[w + 11] == 0
      if vfs_kind(old) == VKIND_FILE
        if afs_size(old) == size
          as_set(win, USD_HAD, as_get(win, USD_HAD) + 1)
          as_set(win, USD_DONE, as_get(win, USD_DONE) + size)
          ret
        end
      end
    end
  end
  m = usd_free(dir, n)
  f = 0
  if m != 0
    nm = slice s 0 m
    f = vfs_make(dir, nm, VKIND_FILE)
  end
  if f == 0
    as_set(win, USD_LEFT, as_get(win, USD_LEFT) + 1)
    as_set(win, USD_DONE, as_get(win, USD_DONE) + size)
    ret
  end
  usd_f_open2(1, t.u64[w + 2], t.u64[w + 3], size, t.u64[w + 4])
  as_set(win, USD_FILE, f)
endfn

; the stick could not give this file whole
fn usd_item_bad win:i64
  p = as_get(win, USD_PTR) - 1
  usd_undo(win)
  as_set(win, USD_BAD, as_get(win, USD_BAD) + 1)
  if stick_get(as_get(win, USD_DRV), 0) != 1
    usd_over(win, 3)
  end
endfn

; the pieces that were on their way have ended, as r says. 1 go on, 0 the copy is over
fn usd_landed win:i64 r:i64 -> i64
  wt = as_get(win, USD_WAIT)
  as_set(win, USD_WAIT, 0)
  if r == 0
    as_set(win, USD_DONE, as_get(win, USD_DONE) + wt)
    ret 1
  end
  if r == 1
    usd_item_bad(win)
    ret 1
  end
  usd_undo(win)
  usd_over(win, 4)
  ret 0
endfn

; one step of the copy: 1 go on at once, 0 the desktop is at work, or the copy is over. Pieces are asked for until the desktop has
; enough of them; when they are written it is asked for more
fn usd_step win:i64 -> i64
  t = static USD_IO
  f = as_get(win, USD_FILE)
  if f == 0
    p = as_get(win, USD_PTR)
    if p >= as_get(win, USD_ITEMS)
      usd_over(win, 1)
      ret 0
    end
    as_set(win, USD_PTR, p + 1)
    usd_item_begin(win, p)
    ret 1
  end
  u = static USD_RUN
  if t.u64[6] == t.u64[5]
    if t.u64[7] == 0
      ; the next pieces of the file, a megabyte or 64 of them: handed on together, because each call may cost a round of the desktop
      a = static USD_AT
      got = 0
      sum = 0
      n = 1
      while got < 64
        if sum > 524288
          break
        end
        n = usd_f_piece(1)
        if n <= 0
          break
        end
        u.u64[got * 2] = a.u64[0]
        u.u64[got * 2 + 1] = n
        got += 1
        sum += n
      end
      if n < 0
        usd_settle()
        usd_item_bad(win)
        ret 1
      end
      if n == 0
        t.u64[7] = 1
      end
      t.u64[5] = got
      t.u64[6] = 0
    end
  end
  ; pieces asked for before a part of the cluster table was read have ended by now
  if t.u64[3] == 2
    t.u64[3] = 0
    ret usd_landed(win, t.u64[4])
  end
  wt = as_get(win, USD_WAIT)
  if wt > 0
    r = stick_state()
    if r >= 0
      t.u64[3] = 0
      ret usd_landed(win, r)
    end
    ; what is written by now
    still = imax(imin(0 - 1 - r, wt), 1)
    as_set(win, USD_DONE, as_get(win, USD_DONE) + wt - still)
    as_set(win, USD_WAIT, still)
  end
  h = t.u64[6]
  left = t.u64[5] - h
  if left > 0
    ho = h * 16
    hn = left * 16
    s = slice u ho hn
    r = stick_copy(as_get(win, USD_DRV), f, s)
    if r > 0
      sum = 0
      for k 0 r
        sum += u.u64[(h + k) * 2 + 1]
      end
      t.u64[3] = 1
      t.u64[6] = h + r
      as_set(win, USD_WAIT, as_get(win, USD_WAIT) + sum)
      ret 1
    end
    if r < 0
      usd_settle()
      usd_item_bad(win)
      ret 1
    end
    if as_get(win, USD_WAIT) == 0
      ; the desktop is busy with something else, or an older failure was never heard of: it is now
      r = stick_state()
      ret 0
    end
  end
  if as_get(win, USD_WAIT) > 0
    ret 0
  end
  as_set(win, USD_FILE, 0)
  usd_runs_none()
  as_set(win, USD_OK, as_get(win, USD_OK) + 1)
  ret 1
endfn

fn usd_cancel win:i64
  ph = as_get(win, USD_PHASE)
  if ph < 2
    ret
  end
  if ph > 3
    ret
  end
  ; the pieces on their way end first
  usd_settle()
  usd_undo(win)
  usd_over(win, 2)
endfn

; is there time left in this tick? A third of a second, or on a slow machine up to two until 24 steps are done: then the window
; is drawn and hears its keys
fn usd_time t0:i64 did:i64 -> i64
  d = stick_clock() - t0
  if d < 33
    ret 1
  end
  if d < 200
    if did < 24
      ret 1
    end
  end
  ret 0
endfn

; a program is called once for each 30th of a second that has passed, all of them in a row: the first one does the work
fn usd_tick win:i64
  t = static USD_LAST
  c = stick_clock()
  if c != 0
    if c - t.u64[0] < 5
      ret
    end
  end
  usd_work(win)
  t.u64[0] = stick_clock()
endfn

fn usd_work win:i64
  ph = as_get(win, USD_PHASE)
  t0 = stick_clock()
  if ph == 2
    for k 0 8
      if as_get(win, USD_PHASE) == 2
        if usd_time(t0, 24) != 0
          r = usd_plan(win)
        end
      end
    end
    ret
  end
  if ph == 3
    did = 0
    for k 0 500
      if as_get(win, USD_PHASE) != 3
        break
      end
      if usd_time(t0, did) == 0
        break
      end
      if usd_step(win) == 0
        stick_nap()
      else
        did += 1
      end
    end
    ret
  end
  usd_find(win)
endfn

fn usd_may_close win:i64 -> i64
  usd_cancel(win)
  ret 1
endfn

; ---------------------------------------------------------------- the window
; a number and a word: "12 files"; the width
fn usd_say x:i64 y:i64 v:i64 k:i64 col:i64 -> i64
  w = dnum(F_SMALL, x, y, v, col)
  ret w + dk(F_SMALL, x + w, y, k, col)
endfn

; the sentence of an empty window: a picture, what is so, what to do
fn usd_empty x:i64 y:i64 w:i64 h:i64 k:i64
  cy = y + h / 2 - 70
  app_tile(A_USBDRIVE, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_USD_E0 + k * 2, th_ink())
  dkc(F_SMALL, x, w, cy + 116, AT_USD_E0 + k * 2 + 1, th_muted())
endfn

fn usd_box x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 20, 20, pk(5, th_acc(), 256))
    ic_at(x, y, 20, 0xffffff)
    ic_l(6, 12, 10, 17)
    ic_l(10, 17, 18, 7)
  else
    edged(x, y, 20, 20, 5)
  end
endfn

fn usd_draw_copy win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  cx = x + 40
  cw2 = w - 80
  cy = y + h / 2 - 90
  k = AT_USD_LOOKING
  if as_get(win, USD_PHASE) == 3
    k = AT_USD_COPYING
  end
  tw = dk(F_H2, cx, cy, k, ink)
  if as_get(win, USD_PHASE) == 2
    r = usd_say(cx, cy + 40, as_get(win, USD_FILES), AT_USD_FOUND, mut)
    btn(3, cx + cw2 - 110, cy + 120, 110, AT_USD_CANCEL)
    ret
  end
  p = as_get(win, USD_PTR)
  if p > 0
    t = static USD_I
    n = usd_i(p - 1, 6)
    nb = static USD_N1
    for j 0 n
      nb[j] = t[(p - 1) * 96 + 56 + j]
    end
    s = slice nb 0 n
    dtf(F_BODY, cx, cy + 40, s, fit(cw2, ink))
  end
  tot = as_get(win, USD_TOTAL)
  dn = as_get(win, USD_DONE)
  pct = 100
  if tot > 0
    pct = dn * 100 / tot
  end
  bar(cx, cy + 76, cw2, pct, th_far())
  b = static USD_NUM
  n = fsize(dn, b)
  s = slice b 0 n
  q = cx + dt(F_SMALL, cx, cy + 94, s, mut)
  q += dk(F_SMALL, q, cy + 94, AT_USD_OF, mut) + 5
  n = fsize(tot, b)
  s = slice b 0 n
  q += dt(F_SMALL, q, cy + 94, s, mut)
  btn(3, cx + cw2 - 110, cy + 120, 110, AT_USD_CANCEL)
endfn

; what the last copy came to, in a line
fn usd_draw_note win:i64 x:i64 y:i64
  why = as_get(win, USD_NOTE)
  col = th_ink()
  q = x
  q += dk(F_SMALL, q, y, AT_USD_N1 + why - 1, col) + 5
  if why == 4
    ret
  end
  q += usd_say(q, y, as_get(win, USD_OK), AT_USD_COPIED, col) + 5
  if as_get(win, USD_HAD) > 0
    q += usd_say(q, y, as_get(win, USD_HAD), AT_USD_HADM, col) + 5
  end
  if as_get(win, USD_BAD) > 0
    q += usd_say(q, y, as_get(win, USD_BAD), AT_USD_BADM, col) + 5
  end
  if as_get(win, USD_LEFT) > 0
    q += usd_say(q, y, as_get(win, USD_LEFT), AT_USD_LEFTM, col) + 5
  end
endfn

; where everything is (apps/frame.p): the way up, 1 where we are and what to choose, 2 what is on the stick, 3 what there is to say,
; 4 where it goes and the button that takes it there
fn usd_tree win:i64
  more = 0
  for i 0 8
    if stick_get(i, 0) == 1
      more += 1
    end
  end
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 3)
  i = fm_tools()
  el_pad(i, 6, 3, 2)
  i = fm_tool(1, 40, 85 << 16)
  i = fm_part(1, 140, 300, 36)
  el(i, EC_GROW, 1)
  if more > 1
    i = fm_word_tool(5, 118, 80 << 16 | AT_USD_OTHER, 0)
  end
  i = fm_word_tool(4, 118, 79 << 16 | AT_USD_ALL, 0)
  el_close()
  i = fm_part(2, 180, 500, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = el_open(EK_COL, 7)
  el_pad(i, 6, 4, 3)
  el(i, EC_GROW, 1)
  i = fm_part(3, 180, 500, 22)
  el(i, EC_GROW, 1)
  i = fm_tools()
  i = fm_part(4, 300, 520, 36)
  el(i, EC_RANK, 0)
  i = fm_part(5, 0, 0, 36)
  el(i, EC_GROW, 1)
  el_flag(i, EF_LOCK)
  k = 0
  if as_get(win, USD_NOTE) != 0
    if as_get(win, USD_NSEL) == 0
      k = 1
    end
  end
  if k != 0
    i = fm_tool(8, 150, AT_USD_OPEN)
  else
    if as_get(win, USD_NSEL) > 0
      hot_set(1)
    end
    i = fm_word_tool(2, 150, 57 << 16 | AT_USD_COPY, sel_flag(imin(as_get(win, USD_NSEL), 1), 1))
  end
  el_close()
  el_close()
  el_close()
endfn
fn usd_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  ph = as_get(win, USD_PHASE)
  y0 = y + TITLEH
  if ph == 0
    usd_empty(x, y0, w, h - TITLEH, 0)
    if as_get(win, USD_NOTE) == 3
      usd_draw_note(win, x + 24, y + h - 40)
    end
    ret
  end
  if ph == 4
    usd_empty(x, y0, w, h - TITLEH, 1)
    ret
  end
  if ph == 5
    usd_empty(x, y0, w, h - TITLEH, 2)
    ret
  end
  if ph != 1
    usd_draw_copy(win, x, y0, w, h - TITLEH)
    ret
  end
  bk = static USD_NUM
  deep = as_get(win, USD_DEEP)
  usd_tree(win)
  fm_solve(A_USBDRIVE, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_USBDRIVE, win)
  if deep == 0
    fm_off(1, T_W_NOBACK)
  end
  if as_get(win, USD_NSEL) == 0
    fm_off(2, T_W_NOPICK)
  end
  ; where we are
  i = fm_at(1)
  top = fm_y(i)
  pw = imax(fm_w(i), 60)
  q = fm_x(i) + 8
  right = q + pw - 8
  field_box(q - 8, top, pw, 0)
  icon(80, q, top + 8, 20, PU_SLATE)
  q += 28
  q += dk(F_BODY, q, top + 8, AT_USD_STICK, ink)
  p = static USD_PATH
  from = 0
  if deep > 3
    from = deep - 3
  end
  for d from deep
    n = p.u64[d * 8 + 3]
    if q < right - 60
      q += dk(F_BODY, q, top + 8, AT_USD_SLASH, mut) + 8
      po = d * 64 + 32
      s = slice p po n
      q += dtf(F_BODY, q, top + 8, s, fit(imax(right - 20 - q, 10), ink))
    end
  end
  i = fm_at(2)
  if fm_w(i) == 0
    ret
  end
  mx = fm_x(i) + 24
  mw = fm_w(i) - 48
  hy = fm_y(i)
  sep(x + 1, hy, w - 2)
  dk(F_SMALL, mx + 72, hy + 8, AT_FILES_NAME, mut)
  dkr(F_SMALL, mx + mw - 12, hy + 8, AT_FILES_SIZE, mut)
  sep(x + 1, hy + 35, w - 2)
  ly = hy + 36
  fy = fm_y(i) + fm_h(i)
  vis = imax((fy - ly) / 40, 1)
  as_set(win, USD_VIS, vis)
  cnt = usd_count()
  sel = as_get(win, USD_SEL)
  tp = uw_scroll_to(as_get(win, USD_TOP), sel, vis, cnt)
  as_set(win, USD_TOP, tp)
  if cnt == 0
    dk(F_BODY, mx + 72, ly + 12, AT_FILES_EMPTY, mut)
  end
  b = static USD_SELB
  nb = static USD_N1
  for i 0 vis
    r = tp + i
    if r < cnt
      e = usd_at(r)
      ry = ly + i * 40
      if r == sel
        rrect(x + 1, ry, w - 2, 40, pk(0, ink, 30))
      end
      hit(100 + i, mx + 32, ry, mw - 32, 40)
      usd_box(mx, ry + 10, b[e])
      hit(200 + i, mx - 8, ry, 38, 40)
      kd = usd_e(e, USD_K)
      n = usd_plain(e, nb)
      g = 71
      if kd == 1
        wh = usd_what(usd_ext(nb, n))
        if wh == 1
          g = 8
        end
      end
      if kd == 2
        icon(1, mx + 36, ry + 8, 24, PU_AMBER)
      else
        icon(g, mx + 36, ry + 8, 24, PU_SLATE)
      end
      s = slice nb 0 n
      dtf(F_BODY, mx + 72, ry + 9, s, fit(mw - 200, ink))
      if kd == 1
        n = fsize(usd_e(e, USD_SIZE), bk)
        s = slice bk 0 n
        dsr(F_SMALL, mx + mw - 12, ry + 10, s, mut)
      end
    end
  end
  ; how far down the list we are: a press above or below the bar turns a page
  if cnt > vis
    th = vis * 40
    bh = imax(th * vis / cnt, 24)
    by = ly + (th - bh) * tp / (cnt - vis)
    rrect(x + w - 10, by, 5, bh, pk(2, ink, 90))
    hit(6, x + w - 16, ly, 16, imax(by - ly, 1))
    hit(7, x + w - 16, by + bh, 16, imax(ly + th - by - bh, 1))
  end
  ; the footer: what is chosen or what happened, and where it goes
  sep(x + 1, fy, w - 2)
  note = as_get(win, USD_NOTE)
  nsel = as_get(win, USD_NSEL)
  i = fm_at(3)
  mx = fm_x(i)
  fy = fm_y(i) - 14
  if note != 0
    usd_draw_note(win, mx, fy + 14)
  else
    if nsel > 0
      r = usd_say(mx, fy + 14, nsel, AT_USD_CHOSEN, ink)
    else
      k = AT_USD_HINT
      if as_get(win, USD_SHORT) != 0
        k = AT_USD_HINT + as_get(win, USD_SHORT)
      end
      fm_word(F_SMALL, mx, fy + 14, k, fit(fm_w(i), mut))
    end
  end
  i = fm_at(4)
  if fm_w(i) != 0
    segs(10, fm_x(i), fm_y(i), 5 << 32 | (fm_w(i) / 5), AT_USD_D0 << 8 | as_get(win, USD_DEST))
  end
endfn

fn usd_click win:i64 hit:i64 x:i64 y:i64
  if hit == 3
    usd_cancel(win)
    ret
  end
  if as_get(win, USD_PHASE) != 1
    ret
  end
  if hit == 1
    usd_up(win)
  end
  if hit == 2
    usd_begin(win)
  end
  if hit == 4
    usd_all(win)
  end
  if hit == 5
    usd_other(win)
  end
  if hit == 6
    usd_page(win, 0 - as_get(win, USD_VIS))
  end
  if hit == 7
    usd_page(win, as_get(win, USD_VIS))
  end
  if hit == 8
    t = usd_target(win)
    if t != 0
      app_open_file(A_FILES, t)
    end
  end
  if hit >= 10
    if hit < 15
      as_set(win, USD_DEST, hit - 10)
      as_set(win, USD_OWN, 1)
    end
  end
  if hit >= 100
    r = as_get(win, USD_TOP) + hit % 100
    if r >= usd_count()
      ret
    end
    e = usd_at(r)
    as_set(win, USD_SEL, r)
    if hit < 200
      if usd_e(e, USD_K) == 2
        usd_enter(win, e)
        ret
      end
    end
    usd_pick(win, e)
  end
endfn

fn usd_page win:i64 by:i64
  as_set(win, USD_SEL, clamp(as_get(win, USD_SEL) + by, 0, imax(usd_count() - 1, 0)))
endfn

; arrows move, Space chooses, Enter opens a folder or chooses a file, Backspace goes up, Ctrl+A chooses all, Ctrl+C copies, Esc stops a copy,
; 1 to 5 say where to
fn usd_key win:i64 c:i64 mods:i64
  ph = as_get(win, USD_PHASE)
  if c == 27
    if ph != 1
      usd_cancel(win)
    else
      usd_none(win)
      as_set(win, USD_NOTE, 0)
    end
    ret
  end
  if ph != 1
    ret
  end
  if mods == 4
    if c == 97
      usd_all(win)
    end
    if c == 99
      usd_begin(win)
    end
    ret
  end
  if c == 8
    usd_up(win)
    ret
  end
  if c >= 49
    if c <= 53
      as_set(win, USD_DEST, c - 49)
      as_set(win, USD_OWN, 1)
      ret
    end
  end
  cnt = usd_count()
  if cnt == 0
    ret
  end
  sel = uw_list_key(as_get(win, USD_SEL), cnt, c)
  as_set(win, USD_SEL, sel)
  e = usd_at(sel)
  if c == 32
    usd_pick(win, e)
  end
  if c == 13
    if usd_e(e, USD_K) == 2
      usd_enter(win, e)
    else
      usd_pick(win, e)
    end
  end
endfn
