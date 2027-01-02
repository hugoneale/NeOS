; pkg/zip/c_app.p: the window of Zip, the list in a .zip, and the two jobs: unpack into a new folder, pack into a new .zip.
; Cells of the window (as_get, as_set):
const ZIP_PHASE 0     ; 0 nothing is open, 1 what is in the archive, 2 unpacking, 3 packing, 4 it cannot be read
const ZIP_SEL 1
const ZIP_TOP 2
const ZIP_NSEL 3      ; how many are chosen
const ZIP_NOTE 4      ; what the last job came to: 0 nothing to say, 1 unpacked, 2 stopped, 3 no room, 4 packed, 5 not in the home folder,
                      ; 6 too many, 7 a file could not be read
const ZIP_OK 5
const ZIP_BAD 6
const ZIP_LOCK 7
const ZIP_PTR 8       ; the item the job is at
const ZIP_ITEMS 9
const ZIP_TOTAL 10
const ZIP_DID 11      ; bytes done
const ZIP_FILE 12     ; the archive
const ZIP_NOW 13      ; the file being written or read, 0 none
const ZIP_INTO 14     ; the folder everything goes to
const ZIP_BASE 15     ; what stands before the archive in its file
const ZIP_WHOLE 16    ; 1 all of it is unpacked, 0 what is chosen
const ZIP_VIS 17
const ZIP_CUT 18      ; it holds more than is listed
const ZIP_STRIP 19    ; letters at the start of every name that are the folder the archive is named after
const ZIP_NFILES 20
const ZIP_PSIZE 21    ; bytes that were packed
const ZIP_IMAX 4096
const ZIP_CDMAX 786432
; an item, 12 words: 0 kind (1 file, 2 folder), 1 size, 2 packed size, 3 check sum, 4 how it is packed | flags << 16, 5 where it is,
; 6 7 where its name is in ZIP_CD and how long, 8 chosen, 9 its file when it is packed, 10 the item of its folder + 1 (packing)
static ZIP_I 393216
static ZIP_CD 786432
static ZIP_NM 1024
static ZIP_NB 64
static ZIP_LAST 8
static ZIP_PK 4096

fn zip_init win:i64
  for k 0 32
    as_set(win, k, 0)
  end
  zip_crc_init()
  zip_lg_init()
endfn

fn zip_i i:i64 k:i64 -> i64
  t = static ZIP_I
  ret t.u64[i * 12 + k]
endfn
fn zip_i_set i:i64 k:i64 v:i64
  t = static ZIP_I
  t.u64[i * 12 + k] = v
endfn

; ---------------------------------------------------------------- opening an archive
; read the list of archive f; 0 when it is none
fn zip_list win:i64 f:i64 -> i64
  b = static ZIP_OB
  c = static ZIP_CD
  size = afs_size(f)
  r = imin(size, 65557)
  from = size - r
  if afs_read(f, from, b, r) != r
    ret 0
  end
  e = zip_end(r)
  if e < 0
    ret 0
  end
  n = zip_num(b, e + 10, 2)
  len = zip_num(b, e + 12, 4)
  at = zip_num(b, e + 16, 4)
  base = from + e - len - at
  if at == 0xffffffff
    n = 0xffff
  end
  if n == 0xffff
    ; a large archive: the numbers are in a longer record before this one
    if e >= 20
      if zip_num(b, e - 20, 4) == 0x07064b50
        z = zip_num(b, e - 12, 8)
        if z u>= size
          ret 0
        end
        q = static ZIP_NM
        if afs_read(f, z, q, 56) != 56
          ret 0
        end
        if zip_num(q, 0, 4) != 0x06064b50
          ret 0
        end
        n = zip_num(q, 32, 8)
        len = zip_num(q, 40, 8)
        at = zip_num(q, 48, 8)
        base = 0
      end
    end
  end
  if base < 0
    ret 0
  end
  if len u> size
    ret 0
  end
  if at u> size
    ret 0
  end
  cut = 0
  if len > ZIP_CDMAX
    len = ZIP_CDMAX
    cut = 1
  end
  if afs_read(f, base + at, c, len) != len
    ret 0
  end
  as_set(win, ZIP_BASE, base)
  o = 0
  k = 0
  files = 0
  while k u< n
    if o + 46 > len
      cut = 1
      break
    end
    if zip_num(c, o, 4) != 0x02014b50
      ret 0
    end
    if k >= ZIP_IMAX
      cut = 1
      break
    end
    nl = zip_num(c, o + 28, 2)
    xl = zip_num(c, o + 30, 2)
    if o + 46 + nl + xl > len
      cut = 1
      break
    end
    ps = zip_num(c, o + 20, 4)
    us = zip_num(c, o + 24, 4)
    lo = zip_num(c, o + 42, 4)
    ; numbers that do not fit in four bytes stand in an extra field
    x = o + 46 + nl
    xe = x + xl
    while x + 4 <= xe
      id = zip_num(c, x, 2)
      xn = zip_num(c, x + 2, 2)
      if x + 4 + xn > xe
        break
      end
      if id == 1
        y = x + 4
        ye = y + xn
        if us == 0xffffffff
          if y + 8 <= ye
            us = zip_num(c, y, 8)
            y += 8
          end
        end
        if ps == 0xffffffff
          if y + 8 <= ye
            ps = zip_num(c, y, 8)
            y += 8
          end
        end
        if lo == 0xffffffff
          if y + 8 <= ye
            lo = zip_num(c, y, 8)
          end
        end
      end
      x += 4 + xn
    end
    kind = 1
    if nl > 0
      last = c[o + 46 + nl - 1]
      if last == 47
        kind = 2
      end
      if last == 92
        kind = 2
      end
    end
    how = zip_num(c, o + 10, 2)
    ; what cannot be so is not tried
    if ps u> size
      how = 0xffff
    end
    if lo u> size
      how = 0xffff
    end
    if us u>= 0x40000000
      how = 0xffff
      us = 0
    end
    zip_i_set(k, 0, kind)
    zip_i_set(k, 1, us)
    zip_i_set(k, 2, ps)
    zip_i_set(k, 3, zip_num(c, o + 16, 4))
    zip_i_set(k, 4, how | (zip_num(c, o + 8, 2) << 16))
    zip_i_set(k, 5, lo)
    zip_i_set(k, 6, o + 46)
    zip_i_set(k, 7, nl)
    zip_i_set(k, 8, 0)
    if kind == 1
      files += 1
    end
    o += 46 + nl + xl + zip_num(c, o + 32, 2)
    k += 1
  end
  as_set(win, ZIP_ITEMS, k)
  as_set(win, ZIP_NFILES, files)
  as_set(win, ZIP_CUT, cut)
  ret 1
endfn

fn zip_load win:i64 f:i64
  for k 1 24
    if k != ZIP_NOTE
      as_set(win, k, 0)
    end
  end
  as_set(win, ZIP_FILE, f)
  as_set(win, ZIP_PHASE, 4)
  if zip_list(win, f) != 0
    as_set(win, ZIP_PHASE, 1)
  end
endfn

; Files hands over a .zip to look into, or the files that were chosen there to be packed
fn zip_open win:i64 ino:i64
  ph = as_get(win, ZIP_PHASE)
  if ph == 2
    ret
  end
  if ph == 3
    ret
  end
  as_set(win, ZIP_NOTE, 0)
  p = static ZIP_PK
  n = 0
  at = 0
  loop
    all = fop_picked(at, p)
    if all <= 0
      break
    end
    m = imin(all - at, 2016)
    for i 0 m
      zip_i_set(at + i, 9, p.u16[i])
    end
    at += m
    n = at
    if at >= all
      break
    end
  end
  if n > 0
    zip_pack(win, n)
    ret
  end
  if vfs_kind(ino) == VKIND_FILE
    zip_load(win, ino)
  end
endfn

; ---------------------------------------------------------------- names
; the part of item i's name that begins at o (counted in the name), as NeOS can keep it, into FTMP; ZIP_NB word 0 is where the next part
; begins, or 0. The length, 0 for a part that is nothing: "", ".", ".."
fn zip_part i:i64 o:i64 -> i64
  c = static ZIP_CD
  d = static FTMP
  r = static ZIP_NM
  z = static ZIP_NB
  z.u64[0] = 0
  a = zip_i(i, 6)
  n = zip_i(i, 7)
  k = o
  m = 0
  while k < n
    v = c[a + k]
    k += 1
    if v == 47
      z.u64[0] = k
      break
    end
    if v == 92
      z.u64[0] = k
      break
    end
    if v >= 0x80
      ; a letter that is not plain: one _ for all its bytes
      while k < n
        if (c[a + k] & 0xc0) != 0x80
          break
        end
        k += 1
      end
      v = 95
    end
    if v < 32
      v = 95
    end
    if v == 127
      v = 95
    end
    if m < 1000
      r[m] = v
      m += 1
    end
  end
  if m == 0
    ret 0
  end
  if r[0] == 46
    if m == 1
      ret 0
    end
    if m == 2
      if r[1] == 46
        ret 0
      end
    end
    r[0] = 95
  end
  ; at most 31 letters, with the ending kept
  e = 0
  if m > 31
    for q 1 9
      if e == 0
        if r[m - q] == 46
          e = q
        end
      end
    end
    for q2 0 e
      r[31 - e + q2] = r[m - e + q2]
    end
    m = 31
  end
  for q3 0 m
    d[q3] = r[q3]
  end
  ret m
endfn

; the folder item i goes to, made as far as it is missing; its last name is left in FTMP and its length in ZIP_NB word 1. 0 when it
; cannot be made
fn zip_place win:i64 i:i64 -> i64
  z = static ZIP_NB
  d = static FTMP
  dir = as_get(win, ZIP_INTO)
  o = as_get(win, ZIP_STRIP)
  z.u64[1] = 0
  for deep 0 40
    n = zip_part(i, o)
    nx = z.u64[0]
    ; what follows may be nothing: "photos/" ends here
    if nx == 0
      z.u64[1] = n
      ret dir
    end
    if n > 0
      if nx >= zip_i(i, 7)
        if zip_i(i, 0) == 2
          z.u64[1] = n
          ret dir
        end
      end
      s = slice d 0 n
      j = vfs_find(dir, s)
      if j != 0
        if vfs_kind(j) != VKIND_DIR
          j = 0
          n = files_fit_name(dir, n, VKIND_DIR, 0)
          if n == 0
            ret 0
          end
          s = slice d 0 n
        end
      end
      if j == 0
        j = vfs_make(dir, s, VKIND_DIR)
        if j == 0
          ret 0
        end
      end
      dir = j
    end
    o = nx
  end
  ret 0
endfn

; ---------------------------------------------------------------- unpacking
; does every name begin with the folder the archive is named after? Then that folder is the new one, and not another one inside it
fn zip_strip win:i64 n:i64 -> i64
  c = static ZIP_CD
  d = static FTMP
  cnt = as_get(win, ZIP_ITEMS)
  for i 0 cnt
    a = zip_i(i, 6)
    if zip_i(i, 7) < n + 1
      ret 0
    end
    if c[a + n] != 47
      ret 0
    end
    for k 0 n
      if c[a + k] != d[k]
        ret 0
      end
    end
  end
  ret n + 1
endfn

fn zip_unpack win:i64
  cnt = as_get(win, ZIP_ITEMS)
  if cnt == 0
    ret
  end
  whole = 0
  if as_get(win, ZIP_NSEL) == 0
    whole = 1
  end
  f = as_get(win, ZIP_FILE)
  if vfs_kind(f) != VKIND_FILE
    as_set(win, ZIP_PHASE, 4)
    ret
  end
  ; beside the archive, or in the home folder when it is somewhere this app may not write
  b = static ATB
  n = atext(AT_ZIP_HOME)
  s = slice b 0 n
  home = afs_resolve(1, s)
  dir = vfs_parent(f)
  if vfs_is_under(dir, home) == 0
    dir = home
  end
  ; the folder is called what the archive is called, without its ending
  d = static FTMP
  n = vfs_name(f, d)
  if n > 4
    if d[n - 4] == 46
      n -= 4
    end
  end
  strip = zip_strip(win, n)
  n = files_fit_name(dir, n, VKIND_DIR, 0)
  t = 0
  if n > 0
    s = slice d 0 n
    t = vfs_make(dir, s, VKIND_DIR)
  end
  if t == 0
    as_set(win, ZIP_NOTE, 3)
    ret
  end
  tot = 0
  for i 0 cnt
    if zip_i(i, 8) + whole != 0
      tot += zip_i(i, 1)
    end
  end
  as_set(win, ZIP_STRIP, strip)
  as_set(win, ZIP_INTO, t)
  as_set(win, ZIP_WHOLE, whole)
  as_set(win, ZIP_NOTE, 0)
  as_set(win, ZIP_PTR, 0)
  as_set(win, ZIP_TOTAL, tot)
  as_set(win, ZIP_DID, 0)
  as_set(win, ZIP_OK, 0)
  as_set(win, ZIP_BAD, 0)
  as_set(win, ZIP_LOCK, 0)
  as_set(win, ZIP_NOW, 0)
  as_set(win, ZIP_PHASE, 2)
  if tot / 1024 >= zip_room()
    zip_stop(win, 3)
  end
endfn

; KiB the home folder can still take
fn zip_room -> i64
  if sys_get(SYS_OK) != 0
    if sys_get(SYS_DISK) > 0
      ret sys_get(SYS_DISKFREE)
    end
  end
  ret (VARENA - vfs_used()) / 1024
endfn

; the job ends before its end, for reason why: what it has made goes away again
fn zip_stop win:i64 why:i64
  ph = as_get(win, ZIP_PHASE)
  as_set(win, ZIP_NOTE, why)
  as_set(win, ZIP_NOW, 0)
  if ph == 2
    r = vfs_remove(as_get(win, ZIP_INTO))
    as_set(win, ZIP_INTO, 0)
    as_set(win, ZIP_PHASE, 1)
  end
  if ph == 3
    if as_get(win, ZIP_FILE) != 0
      r = vfs_remove(as_get(win, ZIP_FILE))
    end
    as_set(win, ZIP_FILE, 0)
    as_set(win, ZIP_ITEMS, 0)
    as_set(win, ZIP_PHASE, 0)
  end
endfn

; item i could not be unpacked: 1 it is damaged or packed in a way that is not known, 2 it has a password
fn zip_skip win:i64 i:i64 why:i64
  if zip_i(i, 0) == 1
    if why == 2
      as_set(win, ZIP_LOCK, as_get(win, ZIP_LOCK) + 1)
    else
      as_set(win, ZIP_BAD, as_get(win, ZIP_BAD) + 1)
    end
  end
  f = as_get(win, ZIP_NOW)
  if f != 0
    r = vfs_remove(f)
  end
  as_set(win, ZIP_NOW, 0)
endfn

fn zip_begin win:i64 i:i64
  f = as_get(win, ZIP_FILE)
  how = zip_i(i, 4) & 0xffff
  if zip_i(i, 0) == 1
    if (zip_i(i, 4) >> 16) & 1 != 0
      zip_skip(win, i, 2)
      ret
    end
    if how != 0
      if how != 8
        zip_skip(win, i, 1)
        ret
      end
    end
  end
  dir = zip_place(win, i)
  z = static ZIP_NB
  d = static FTMP
  n = z.u64[1]
  if dir == 0
    zip_skip(win, i, 1)
    ret
  end
  if n == 0
    if zip_i(i, 0) == 1
      zip_skip(win, i, 1)
    end
    ret
  end
  s = slice d 0 n
  if zip_i(i, 0) == 2
    if vfs_find(dir, s) == 0
      r = vfs_make(dir, s, VKIND_DIR)
    end
    ret
  end
  ; its bytes come after a second, shorter record
  q = static ZIP_NM
  at = as_get(win, ZIP_BASE) + zip_i(i, 5)
  if afs_read(f, at, q, 30) != 30
    zip_skip(win, i, 1)
    ret
  end
  if zip_num(q, 0, 4) != 0x04034b50
    zip_skip(win, i, 1)
    ret
  end
  at += 30 + zip_num(q, 26, 2) + zip_num(q, 28, 2)
  n = files_fit_name(dir, n, VKIND_FILE, 0)
  t = 0
  if n > 0
    s = slice d 0 n
    t = vfs_make(dir, s, VKIND_FILE)
  end
  if t == 0
    zip_stop(win, 3)
    ret
  end
  as_set(win, ZIP_NOW, t)
  zip_in_open(f, at, zip_i(i, 2), zip_i(i, 1), t)
  if how == 0
    zip_z_set(ZIP_Z_MODE, 2)
    zip_z_set(ZIP_Z_LAST, 1)
    zip_z_set(ZIP_Z_RAW, zip_i(i, 1))
    if zip_i(i, 1) != zip_i(i, 2)
      zip_skip(win, i, 1)
    end
  end
endfn

; one step: a file is begun, or a piece of one is written
fn zip_unpack_step win:i64
  i = as_get(win, ZIP_PTR)
  if as_get(win, ZIP_NOW) == 0
    if i >= as_get(win, ZIP_ITEMS)
      as_set(win, ZIP_NOTE, 1)
      as_set(win, ZIP_PHASE, 1)
      ret
    end
    as_set(win, ZIP_PTR, i + 1)
    if zip_i(i, 8) + as_get(win, ZIP_WHOLE) != 0
      zip_begin(win, i)
    end
    ret
  end
  i -= 1
  was = zip_z(ZIP_Z_OUT)
  m = zip_in_step()
  as_set(win, ZIP_DID, as_get(win, ZIP_DID) + zip_z(ZIP_Z_OUT) - was)
  if zip_z(ZIP_Z_FULL) != 0
    zip_stop(win, 3)
    ret
  end
  if m == 5
    zip_skip(win, i, 1)
    ret
  end
  if m == 4
    ok = 1
    if zip_z(ZIP_Z_OUT) != zip_i(i, 1)
      ok = 0
    end
    if zip_z(ZIP_Z_CRC) != zip_i(i, 3)
      ok = 0
    end
    if ok == 0
      zip_skip(win, i, 1)
      ret
    end
    as_set(win, ZIP_NOW, 0)
    as_set(win, ZIP_OK, as_get(win, ZIP_OK) + 1)
  end
endfn

; ---------------------------------------------------------------- packing
; item n becomes file or folder ino, in the folder of item up - 1
fn zip_add win:i64 n:i64 ino:i64 up:i64
  zip_i_set(n, 9, ino)
  zip_i_set(n, 10, up)
  zip_i_set(n, 8, 0)
  k = 1
  size = 0
  if vfs_kind(ino) == VKIND_DIR
    k = 2
  else
    size = afs_size(ino)
    as_set(win, ZIP_NFILES, as_get(win, ZIP_NFILES) + 1)
  end
  zip_i_set(n, 0, k)
  zip_i_set(n, 1, size)
  zip_i_set(n, 2, 0)
  zip_i_set(n, 3, 0)
  as_set(win, ZIP_TOTAL, as_get(win, ZIP_TOTAL) + size)
endfn

; the name of item i with its folders, into ZIP_NM; its length. A folder's ends with a slash
fn zip_path i:i64 -> i64
  b = static ZIP_NM
  d = static FTMP
  e = 1000
  if zip_i(i, 0) == 2
    e -= 1
    b[e] = 47
  end
  loop
    n = vfs_name(zip_i(i, 9), d)
    if e - n - 1 < 0
      break
    end
    e -= n
    for k 0 n
      b[e + k] = d[k]
    end
    up = zip_i(i, 10)
    if up == 0
      break
    end
    i = up - 1
    e -= 1
    b[e] = 47
  end
  m = 1000 - e
  for k2 0 m
    b[k2] = b[e + k2]
  end
  ret m
endfn

; pack the n files whose numbers stand in the items
fn zip_pack win:i64 n:i64
  for k 5 24
    as_set(win, k, 0)
  end
  as_set(win, ZIP_SEL, 0)
  as_set(win, ZIP_TOP, 0)
  as_set(win, ZIP_NSEL, 0)
  as_set(win, ZIP_PHASE, 0)
  for i 0 n
    if vfs_kind(zip_i(i, 9)) == 0
      as_set(win, ZIP_NOTE, 5)
      ret
    end
  end
  for i 0 n
    zip_add(win, i, zip_i(i, 9), 0)
  end
  i = 0
  while i < n
    if zip_i(i, 0) == 2
      d = zip_i(i, 9)
      for c 2 VMAXINO
        if vfs_kind(c) != 0
          if vfs_parent(c) == d
            if n >= ZIP_IMAX
              as_set(win, ZIP_NOTE, 6)
              ret
            end
            zip_add(win, n, c, i + 1)
            n += 1
          end
        end
      end
    end
    i += 1
  end
  ; one file gives the archive its name, several their folder
  b = static FTMP
  one = zip_i(0, 9)
  dir = vfs_parent(one)
  if n > 1
    if zip_i(1, 10) == 0
      one = dir
    end
  end
  m = vfs_name(one, b)
  if vfs_kind(one) == VKIND_FILE
    j = m - 1
    while j > 0
      if b[j] == 46
        m = j
        break
      end
      j -= 1
    end
  end
  m = imin(m, 27)
  a = static ATB
  x = atext(AT_ZIP_EXT)
  for q 0 x
    b[m + q] = a[q]
  end
  m = files_fit_name(dir, m + x, VKIND_FILE, 0)
  f = 0
  if m > 0
    s = slice b 0 m
    f = vfs_make(dir, s, VKIND_FILE)
  end
  if f == 0
    as_set(win, ZIP_NOTE, 3)
    ret
  end
  as_set(win, ZIP_FILE, f)
  as_set(win, ZIP_ITEMS, n)
  as_set(win, ZIP_PHASE, 3)
  zip_out_open(f)
endfn

; the date and the time as MS-DOS kept them, time | date << 16
fn zip_when -> i64
  v = gget(G_DAY)
  d = 0x5a21       ; the first of January 2025, when there is no clock
  if v > 0
    z = v - 1 + 719468
    era = z / 146097
    doe = z - era * 146097
    yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    mp = (5 * doy + 2) / 153
    y = yoe + era * 400
    mo = mp + 3
    if mo > 12
      mo -= 12
      y += 1
    end
    d = ((y - 1980) << 9) | (mo << 5) | (doy - (153 * mp + 2) / 5 + 1)
  end
  hm = gget(G_HM)
  t = 0
  if hm > 0
    t = ((hm - 1) / 100 << 11) | ((hm - 1) % 100 << 5)
  end
  ret t | (d << 16)
endfn

; the numbers both records of item i share, from "needed to unpack" to the two lengths
fn zip_facts i:i64 nl:i64 whole:i64
  flags = 0
  how = 0
  if zip_i(i, 1) > 0
    ; the sizes follow the packed bytes: they are not known before
    flags = 8
    how = 8
  end
  zip_put(20, 2)
  zip_put(flags, 2)
  zip_put(how, 2)
  zip_put(zip_when(), 4)
  if whole != 0
    zip_put(zip_i(i, 3), 4)
    zip_put(zip_i(i, 2), 4)
    zip_put(zip_i(i, 1), 4)
  else
    zip_put(0, 4)
    zip_put(0, 8)
  end
  zip_put(nl, 2)
  zip_put(0, 2)
endfn

fn zip_pack_step win:i64
  i = as_get(win, ZIP_PTR)
  f = as_get(win, ZIP_NOW)
  if zip_p(ZIP_P_FULL) != 0
    zip_stop(win, 3)
    ret
  end
  nm = static ZIP_NM
  o = static ZIP_O
  if f == 0
    if i >= as_get(win, ZIP_ITEMS)
      zip_pack_end(win)
      ret
    end
    as_set(win, ZIP_PTR, i + 1)
    zip_i_set(i, 5, zip_len())
    n = zip_path(i)
    zip_put(0x04034b50, 4)
    zip_facts(i, n, 0)
    op = zip_p(ZIP_P_OP)
    for k 0 n
      o[op + k] = nm[k]
    end
    zip_p_set(ZIP_P_OP, op + n)
    if zip_i(i, 1) > 0
      as_set(win, ZIP_NOW, zip_i(i, 9))
      zip_z_set(ZIP_Z_OUT, 0)
      zip_z_set(ZIP_Z_CRC, 0)
      zip_i_set(i, 2, zip_len())
    end
    zip_out_flush(65536)
    ret
  end
  i -= 1
  w = static ZIP_W
  off = zip_z(ZIP_Z_OUT)
  size = zip_i(i, 1)
  n = imin(size - off, 65536)
  s = slice w 32768 n
  ok = 1
  if afs_size(f) != size
    ok = 0
  end
  if ok != 0
    if afs_read(f, off, s, n) != n
      ok = 0
    end
  end
  if ok == 0
    zip_stop(win, 7)
    ret
  end
  zip_z_set(ZIP_Z_CRC, zip_crc(zip_z(ZIP_Z_CRC), w, 32768, n))
  last = 0
  if off + n == size
    last = 1
  end
  zip_block(n, last)
  zip_z_set(ZIP_Z_OUT, off + n)
  as_set(win, ZIP_DID, as_get(win, ZIP_DID) + n)
  if last != 0
    zip_block_end()
    zip_i_set(i, 2, zip_len() - zip_i(i, 2))
    zip_i_set(i, 3, zip_z(ZIP_Z_CRC))
    zip_put(0x08074b50, 4)
    zip_put(zip_i(i, 3), 4)
    zip_put(zip_i(i, 2), 4)
    zip_put(size, 4)
    as_set(win, ZIP_NOW, 0)
  end
  zip_out_flush(65536)
endfn

; the list of what is in it, and the end
fn zip_pack_end win:i64
  nm = static ZIP_NM
  o = static ZIP_O
  n = as_get(win, ZIP_ITEMS)
  from = zip_len()
  for i 0 n
    m = zip_path(i)
    zip_put(0x02014b50, 4)
    zip_put(20, 2)
    zip_facts(i, m, 1)
    zip_put(0, 6)
    attr = 0
    if zip_i(i, 0) == 2
      attr = 16
    end
    zip_put(attr, 4)
    zip_put(zip_i(i, 5), 4)
    op = zip_p(ZIP_P_OP)
    for k 0 m
      o[op + k] = nm[k]
    end
    zip_p_set(ZIP_P_OP, op + m)
    zip_out_flush(65536)
  end
  len = zip_len() - from
  zip_put(0x06054b50, 4)
  zip_put(0, 4)
  zip_put(n, 2)
  zip_put(n, 2)
  zip_put(len, 4)
  zip_put(from, 4)
  zip_put(0, 2)
  zip_out_flush(1)
  if zip_p(ZIP_P_FULL) != 0
    zip_stop(win, 3)
    ret
  end
  tot = as_get(win, ZIP_TOTAL)
  files = as_get(win, ZIP_NFILES)
  as_set(win, ZIP_NOTE, 4)
  zip_load(win, as_get(win, ZIP_FILE))
  as_set(win, ZIP_OK, files)
  as_set(win, ZIP_TOTAL, tot)
  as_set(win, ZIP_PSIZE, zip_p(ZIP_P_AT))
endfn

; ---------------------------------------------------------------- time
; a program is called once for each 30th of a second that has passed, all of them in a row: the first one does the work
fn zip_tick win:i64
  ph = as_get(win, ZIP_PHASE)
  if ph < 2
    ret
  end
  if ph > 3
    ret
  end
  t = static ZIP_LAST
  c = stick_clock()
  if c != 0
    if c - t.u64[0] < 3
      ret
    end
  end
  for k 0 2000
    ph = as_get(win, ZIP_PHASE)
    if ph == 2
      zip_unpack_step(win)
    else
      if ph == 3
        zip_pack_step(win)
      else
        break
      end
    end
    if stick_clock() - c > 25
      break
    end
    ; without a clock (the simulator) a few steps are a tick's work
    if c == 0
      if k >= 8
        break
      end
    end
  end
  t.u64[0] = stick_clock()
endfn

fn zip_may_close win:i64 -> i64
  ph = as_get(win, ZIP_PHASE)
  if ph == 2
    zip_stop(win, 2)
  end
  if ph == 3
    zip_stop(win, 2)
  end
  ret 1
endfn

; ---------------------------------------------------------------- the window
fn zip_say x:i64 y:i64 v:i64 k:i64 col:i64 -> i64
  w = dnum(F_SMALL, x, y, v, col)
  if v == 1
    k += 1
  end
  ret w + dk(F_SMALL, x + w, y, k, col)
endfn
fn zip_size x:i64 y:i64 v:i64 col:i64 -> i64
  b = static ZIP_NB
  n = fsize(v, b)
  s = slice b 0 n
  ret dt(F_SMALL, x, y, s, col)
endfn

fn zip_empty x:i64 y:i64 w:i64 h:i64 k:i64
  cy = y + h / 2 - 70
  app_tile(A_ZIP, x + w / 2 - 36, cy - 16, 72)
  dkc(F_H2, x, w, cy + 72, AT_ZIP_E0 + k * 2, th_ink())
  dkc(F_SMALL, x, w, cy + 116, AT_ZIP_E0 + k * 2 + 1, th_muted())
endfn

fn zip_box x:i64 y:i64 on:i64
  if on != 0
    rrect(x, y, 20, 20, pk(5, th_acc(), 256))
    ic_at(x, y, 20, 0xffffff)
    ic_l(6, 12, 10, 17)
    ic_l(10, 17, 18, 7)
  else
    edged(x, y, 20, 20, 5)
  end
endfn

; what the last job came to, in a line
fn zip_draw_note win:i64 x:i64 y:i64
  why = as_get(win, ZIP_NOTE)
  col = th_ink()
  if why == 4
    q = x + dk(F_SMALL, x, y, AT_ZIP_N4, col) + 5
    q += zip_say(q, y, as_get(win, ZIP_OK), AT_ZIP_COUNT, col) + 5
    q += zip_size(q, y, as_get(win, ZIP_TOTAL), col) + 5
    q += dk(F_SMALL, q, y, AT_ZIP_PACKEDTO, col) + 5
    q += zip_size(q, y, as_get(win, ZIP_PSIZE), col)
    ret
  end
  q = x + dk(F_SMALL, x, y, AT_ZIP_N1 + why - 1, col) + 5
  if why != 1
    ret
  end
  q += zip_say(q, y, as_get(win, ZIP_OK), AT_ZIP_DONE, col) + 5
  if as_get(win, ZIP_BAD) > 0
    q += dnum(F_SMALL, q, y, as_get(win, ZIP_BAD), col)
    q += dk(F_SMALL, q, y, AT_ZIP_BADM, col) + 5
  end
  if as_get(win, ZIP_LOCK) > 0
    q += dnum(F_SMALL, q, y, as_get(win, ZIP_LOCK), col)
    q += dk(F_SMALL, q, y, AT_ZIP_LOCKM, col) + 5
  end
endfn

fn zip_draw_job win:i64 x:i64 y:i64 w:i64 h:i64
  ink = th_ink()
  mut = th_muted()
  cx = x + 40
  cw2 = w - 80
  cy = y + h / 2 - 90
  k = AT_ZIP_UNPACKING
  if as_get(win, ZIP_PHASE) == 3
    k = AT_ZIP_PACKING
  end
  tw = dk(F_H2, cx, cy, k, ink)
  p = as_get(win, ZIP_PTR)
  if p > 0
    b = static ZIP_NM
    n = 0
    if as_get(win, ZIP_PHASE) == 3
      n = zip_path(p - 1)
    else
      n = zip_name(p - 1)
    end
    s = slice b 0 n
    dtf(F_BODY, cx, cy + 40, s, fit(cw2, ink))
  end
  tot = as_get(win, ZIP_TOTAL)
  dn = as_get(win, ZIP_DID)
  pct = 100
  if tot > 0
    pct = dn * 100 / tot
  end
  bar(cx, cy + 76, cw2, pct, th_far())
  q = cx + zip_size(cx, cy + 94, dn, mut) + 5
  q += dk(F_SMALL, q, cy + 94, AT_ZIP_OF, mut) + 5
  q += zip_size(q, cy + 94, tot, mut)
  btn(3, cx + cw2 - 110, cy + 120, 110, AT_ZIP_CANCEL)
endfn

; the name of item i as it stands in the archive, plain letters only, into ZIP_NM
fn zip_name i:i64 -> i64
  b = static ZIP_NM
  c = static ZIP_CD
  a = zip_i(i, 6)
  n = zip_i(i, 7)
  m = 0
  for k 0 n
    v = c[a + k]
    if (v & 0xc0) != 0x80
      if v >= 127
        v = 95
      end
      if v < 32
        v = 95
      end
      if m < 200
        b[m] = v
        m += 1
      end
    end
  end
  ret m
endfn

; where everything is (apps/frame.p): 1 the archive's name, 2 what is in it, 3 what there is to say, and the tools below
fn zip_lay win:i64
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 0, 0, 3)
  i = el_open(EK_COL, 6)
  el_pad(i, 6, 3, 0)
  el(i, EC_GROW, 1)
  i = fm_part(1, 180, 500, 24)
  el(i, EC_GROW, 1)
  el_close()
  i = fm_part(2, 180, 500, 100)
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  i = el_open(EK_COL, 7)
  el_pad(i, 6, 4, 3)
  el(i, EC_GROW, 1)
  i = fm_part(3, 180, 500, 22)
  el(i, EC_GROW, 1)
  note = as_get(win, ZIP_NOTE)
  i = fm_tools()
  if note != 0
    i = fm_tool(4, 150, AT_ZIP_FILES)
  end
  i = fm_part(4, 0, 0, 36)
  el(i, EC_GROW, 1)
  el_flag(i, EF_LOCK)
  if as_get(win, ZIP_ITEMS) > 0
    k = AT_ZIP_ALL
    if as_get(win, ZIP_NSEL) > 0
      k = AT_ZIP_SOME
    end
    if note == 0
      hot_set(1)
    end
    i = fm_tool(2, 150, k)
  end
  el_close()
  el_close()
  el_close()
endfn
fn zip_draw win:i64 x:i64 y:i64 w:i64 h:i64
  appcard(x, y, w, h)
  ink = th_ink()
  mut = th_muted()
  ph = as_get(win, ZIP_PHASE)
  y0 = y + TITLEH
  if ph == 2
    zip_draw_job(win, x, y0, w, h - TITLEH)
    ret
  end
  if ph == 3
    zip_draw_job(win, x, y0, w, h - TITLEH)
    ret
  end
  if ph != 1
    zip_empty(x, y0, w, h - TITLEH, ph / 4)
    if as_get(win, ZIP_NOTE) != 0
      zip_draw_note(win, x + 24, y + h - 40)
    end
    ret
  end
  zip_lay(win)
  fm_solve(A_ZIP, x, y + TITLEH, w, h - TITLEH)
  fm_draw(A_ZIP, win)
  i = fm_at(1)
  mx = fm_x(i)
  mw = imax(fm_w(i), 160)
  y0 = fm_y(i) - 12
  ; the archive's name and what is in it
  d = static FTMP
  n = vfs_name(as_get(win, ZIP_FILE), d)
  s = slice d 0 n
  tw = dtf(F_ROWT, mx, y0 + 12, s, fit(mw - 240, ink))
  q = mx + tw + 16
  q += zip_say(q, y0 + 16, as_get(win, ZIP_NFILES), AT_ZIP_COUNT, mut) + 5
  q += zip_size(q, y0 + 16, afs_size(as_get(win, ZIP_FILE)), mut)
  i = fm_at(2)
  if fm_w(i) == 0
    ret
  end
  hy = fm_y(i)
  sep(x + 1, hy, w - 2)
  dk(F_SMALL, mx + 72, hy + 8, AT_FILES_NAME, mut)
  dkr(F_SMALL, mx + mw - 12, hy + 8, AT_FILES_SIZE, mut)
  sep(x + 1, hy + 35, w - 2)
  ly = hy + 36
  fy = fm_y(i) + fm_h(i)
  vis = imax((fy - ly) / 40, 1)
  as_set(win, ZIP_VIS, vis)
  cnt = as_get(win, ZIP_ITEMS)
  sel = as_get(win, ZIP_SEL)
  tp = uw_scroll_to(as_get(win, ZIP_TOP), sel, vis, cnt)
  as_set(win, ZIP_TOP, tp)
  if cnt == 0
    dk(F_BODY, mx + 72, ly + 12, AT_FILES_EMPTY, mut)
  end
  nm = static ZIP_NM
  for i 0 vis
    r = tp + i
    if r < cnt
      ry = ly + i * 40
      if r == sel
        rrect(x + 1, ry, w - 2, 40, pk(0, ink, 30))
      end
      hit(100 + i, mx - 8, ry, mw + 8, 40)
      zip_box(mx, ry + 10, zip_i(r, 8))
      if zip_i(r, 0) == 2
        icon(1, mx + 36, ry + 8, 24, PU_AMBER)
      else
        icon(71, mx + 36, ry + 8, 24, PU_SLATE)
        n = fsize(zip_i(r, 1), d)
        s = slice d 0 n
        dsr(F_SMALL, mx + mw - 12, ry + 10, s, mut)
      end
      n = zip_name(r)
      s = slice nm 0 n
      dtf(F_BODY, mx + 72, ry + 9, s, fit(mw - 200, ink))
    end
  end
  if cnt > vis
    th = vis * 40
    bh = imax(th * vis / cnt, 24)
    by = ly + (th - bh) * tp / (cnt - vis)
    rrect(x + w - 10, by, 5, bh, pk(2, ink, 90))
    hit(6, x + w - 16, ly, 16, imax(by - ly, 1))
    hit(7, x + w - 16, by + bh, 16, imax(ly + th - by - bh, 1))
  end
  sep(x + 1, fy, w - 2)
  note = as_get(win, ZIP_NOTE)
  i = fm_at(3)
  mx = fm_x(i)
  mw = fm_w(i)
  fy = fm_y(i)
  if mw == 0
    ret
  end
  if note != 0
    zip_draw_note(win, mx, fy)
  else
    k = AT_ZIP_HINT
    if as_get(win, ZIP_CUT) != 0
      k = AT_ZIP_MORE
    end
    fm_word(F_SMALL, mx, fy, k, fit(mw, mut))
  end
endfn

fn zip_pick win:i64 i:i64
  v = zip_i(i, 8)
  zip_i_set(i, 8, 1 - v)
  as_set(win, ZIP_NSEL, as_get(win, ZIP_NSEL) + 1 - v * 2)
  as_set(win, ZIP_NOTE, 0)
  ; a folder takes what is in it along
  if zip_i(i, 0) == 2
    c = static ZIP_CD
    a = zip_i(i, 6)
    n = zip_i(i, 7)
    cnt = as_get(win, ZIP_ITEMS)
    for k 0 cnt
      if zip_i(k, 8) == v
        if zip_i(k, 7) > n
          b = zip_i(k, 6)
          same = 1
          for j 0 n
            if c[a + j] != c[b + j]
              same = 0
              break
            end
          end
          if same != 0
            zip_i_set(k, 8, 1 - v)
            as_set(win, ZIP_NSEL, as_get(win, ZIP_NSEL) + 1 - v * 2)
          end
        end
      end
    end
  end
endfn

fn zip_page win:i64 by:i64
  as_set(win, ZIP_SEL, clamp(as_get(win, ZIP_SEL) + by, 0, imax(as_get(win, ZIP_ITEMS) - 1, 0)))
endfn

fn zip_click win:i64 hit:i64 x:i64 y:i64
  if hit == 3
    zip_stop(win, 2)
    ret
  end
  if as_get(win, ZIP_PHASE) != 1
    ret
  end
  if hit == 2
    zip_unpack(win)
  end
  if hit == 4
    t = as_get(win, ZIP_INTO)
    if t == 0
      t = vfs_parent(as_get(win, ZIP_FILE))
    end
    app_open_file(A_FILES, t)
  end
  if hit == 6
    zip_page(win, 0 - as_get(win, ZIP_VIS))
  end
  if hit == 7
    zip_page(win, as_get(win, ZIP_VIS))
  end
  if hit >= 100
    r = as_get(win, ZIP_TOP) + hit - 100
    if r < as_get(win, ZIP_ITEMS)
      as_set(win, ZIP_SEL, r)
      zip_pick(win, r)
    end
  end
endfn

; arrows move, Space chooses, Enter unpacks what is chosen or all, Ctrl+A chooses all, Esc stops the job or takes the choice back
fn zip_key win:i64 c:i64 mods:i64
  ph = as_get(win, ZIP_PHASE)
  if c == 27
    if ph == 1
      cnt = as_get(win, ZIP_ITEMS)
      for i 0 cnt
        zip_i_set(i, 8, 0)
      end
      as_set(win, ZIP_NSEL, 0)
    else
      if ph == 2
        zip_stop(win, 2)
      end
      if ph == 3
        zip_stop(win, 2)
      end
    end
    ret
  end
  if ph != 1
    ret
  end
  cnt = as_get(win, ZIP_ITEMS)
  if mods == 4
    if c == 97
      for i 0 cnt
        zip_i_set(i, 8, 1)
      end
      as_set(win, ZIP_NSEL, cnt)
    end
    ret
  end
  if cnt == 0
    ret
  end
  if c == 13
    zip_unpack(win)
    ret
  end
  if c == 32
    zip_pick(win, as_get(win, ZIP_SEL))
    ret
  end
  as_set(win, ZIP_SEL, uw_list_key(as_get(win, ZIP_SEL), cnt, c))
endfn

; what is there again when it is opened the next time (apps/keep.p): the archive
fn zip_kept win:i64
  if kp_ver(1) == 0
    ret
  end
  f = 0
  if as_get(win, ZIP_PHASE) == 1
    f = as_get(win, ZIP_FILE)
  end
  ino = kp_file(f)
  if kp_back() == 0
    if ino == 0
      kp_none()
    end
    ret
  end
  if ino != 0
    zip_load(win, ino)
  end
endfn
