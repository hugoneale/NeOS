; apps/seek.p: the search inside files, for the search field of Files. Names are matched at once by files_search; this goes through what the
; files hold, a little at a time (seek_work), small files first, and keeps the line in which the words were found first.
; Read are text files (UTF-8, Windows' UTF-16, the old one-byte letters) and the documents that are a .zip of XML: Word, Excel, PowerPoint,
; OpenDocument, e-books. Anything else with a zero byte near its start is taken for no text and left after 4 KiB.
; Everything becomes plain letters first (an accent goes, a curly quote becomes a straight one), so "cafe" finds "café", and spaces and line
; ends count as one space. Needs the unpacking of pkg/zip/a_unpack.p.
; What is in a file was written by a stranger: no length in it is believed, and all of this runs in the process of Files.
static SK 512
static SKQ 32           ; the words looked for, small letters
static SKB 131072       ; a piece of the file, or the list of a .zip
static SKT 131584       ; the piece as plain letters, behind what is left of the one before
static SKS 160          ; the line found: its length, where the words begin in it, how many bytes they are, then the line
static SKN 104          ; the tag or the &name; being read
static SKH 2048         ; the files found, a word each
static SKL 40960        ; their lines, 160 bytes each
const SEEK_MAX 256
; SK: words
const SK_WIN 0
const SK_DIR 1
const SK_QN 2
const SK_BUSY 3
const SK_PTR 4          ; the next file
const SK_PASS 5         ; 0 files up to 1 MiB, 1 the larger ones
const SK_NH 6
const SK_BIN 7          ; the Recycle bin when it is not to be looked through
const SK_ST 8           ; 0 no file open, 1 text, 2 between two parts of a .zip, 3 in one
const SK_F 9
const SK_AT 10
const SK_SIZE 11
const SK_M 12           ; bytes in SKT
const SK_I 13           ; where the search goes on
const SK_ODD 14         ; a letter is not simply a letter now
const SK_WIDE 15        ; two bytes a letter
const SK_LOW 16         ; the first of them + 1
const SK_XML 17         ; 1 XML, 2 a sheet
const SK_XST 18         ; 1 in a tag, 2 in an &name;
const SK_TN 19
const SK_UN 20          ; bytes of a UTF-8 letter that are to come
const SK_U 21
const SK_U1 22          ; its first byte
const SK_MUTE 23
const SK_SHARED 24      ; the cell holds the number of a text, not a number
const SK_BASE 25
const SK_DO 26          ; the place in the list of a .zip
const SK_DN 27
const SK_FED 28

fn sk k:i64 -> i64
  w = static SK
  ret w.u64[k]
endfn
fn sk_set k:i64 v:i64
  w = static SK
  w.u64[k] = v
endfn

; ---------------------------------------------------------------- letters
; one letter by its number, as plain text
fn seek_out v:i64
  w = static SK
  t = static SKT
  if w.u64[SK_MUTE] != 0
    ret
  end
  if v < 32
    if v == 13
      v = 10
    end
    if v != 10
      v = 32
    end
  end
  if v == 127
    v = 32
  end
  if v > 127
    c = 63
    if v == 0xa0
      c = 32
    end
    if v >= 0xc0
      if v <= 0xff
        b = static ATB
        n = atext(AT_SEEK_PLAIN)
        c = b[v - 0xc0]
      end
    end
    if v >= 0x2010
      if v <= 0x2015
        c = 45
      end
    end
    if v >= 0x2018
      if v <= 0x201b
        c = 39
      end
    end
    if v >= 0x201c
      if v <= 0x201f
        c = 34
      end
    end
    if v == 0x2026
      c = 46
    end
    if v == 0x202f
      c = 32
    end
    if v == 0x2028
      c = 10
    end
    ; these are not seen
    if v == 0xad
      ret
    end
    if v == 0x200b
      ret
    end
    if v == 0xfeff
      ret
    end
    v = c
  end
  m = w.u64[SK_M]
  if m > 0
    p = t[m - 1]
    if v == 32
      if p == 32
        ret
      end
      if p == 10
        ret
      end
    end
    if v == 10
      if p == 10
        ret
      end
      if p == 32
        t[m - 1] = 10
        ret
      end
    end
  end
  t[m] = v
  w.u64[SK_M] = m + 1
endfn

; the tag in SKN is complete: what ends a paragraph ends a line, what stands between cells is a space
fn seek_tag
  w = static SK
  b = static SKN
  n = w.u64[SK_TN]
  shut = 0
  i = 0
  if n > 0
    if b[0] == 47
      shut = 1
      i = 1
    end
  end
  ; its name without what stands before the colon, as a number
  v = 0
  k = 0
  while i < n
    c = b[i]
    if c <= 32
      break
    end
    if c == 47
      break
    end
    if c == 58
      v = 0
      k = 0
    else
      if k < 8
        v = v | (c << (k * 8))
      end
      k += 1
    end
    i += 1
  end
  line = 0
  gap = 0
  if v == 0x70
    line = shut
  end
  if v & 0xff == 0x68
    if k <= 2
      line = shut
    end
  end
  if v == 0x6973
    line = shut
  end
  if v == 0x776f72
    line = shut
  end
  if v == 0x7274
    line = shut
  end
  if v == 0x696c
    line = shut
  end
  if v == 0x656c746974
    line = shut
  end
  if v == 0x7262
    line = 1
  end
  if v == 0x626174
    gap = 1
  end
  if v == 0x6474
    gap = shut
  end
  if v == 0x65632d656c626174
    gap = shut
  end
  if w.u64[SK_XML] == 2
    if v == 0x63
      gap = shut
      if shut == 0
        ; t="s": a text of the shared list is meant
        s = 0
        while i + 5 < n
          if zip_num(b, i, 6) == 0x2273223d7420
            s = 1
          end
          i += 1
        end
        w.u64[SK_SHARED] = s
      end
    end
    if v == 0x76
      w.u64[SK_MUTE] = 0
      if shut == 0
        w.u64[SK_MUTE] = w.u64[SK_SHARED]
      end
    end
    ; how a number is worked out is not looked through
    if v == 0x66
      w.u64[SK_MUTE] = 1 - shut
      if b[n - 1] == 47
        w.u64[SK_MUTE] = 0
      end
    end
  end
  if gap != 0
    seek_out(32)
  end
  if line != 0
    seek_out(10)
  end
endfn

; &amp; &lt; &gt; &quot; &apos; &#228; &#xe4;
fn seek_entity
  b = static SKN
  n = sk(SK_TN)
  v = 0
  if n > 0
    v = zip_num(b, 0, imin(n, 8))
  end
  if v & 0xff == 35
    r = 0
    hex = 0
    for i 1 n
      c = files_lower(b[i])
      if c == 120
        hex = 1
      else
        d = c - 48
        if hex != 0
          if c >= 97
            d = c - 87
          end
          r = r * 16 + (d & 15)
        else
          r = r * 10 + d
        end
      end
    end
    seek_out(r & 0x1fffff)
    ret
  end
  c = 63
  if v == 0x706d61
    c = 38
  end
  if v == 0x746c
    c = 60
  end
  if v == 0x7467
    c = 62
  end
  if v == 0x746f7571
    c = 34
  end
  if v == 0x736f7061
    c = 39
  end
  if v == 0x7073626e
    c = 32
  end
  seek_out(c)
endfn

; one byte that needs more thought than a plain letter
fn seek_byte c:i64
  w = static SK
  b = static SKN
  if w.u64[SK_WIDE] != 0
    l = w.u64[SK_LOW]
    if l == 0
      w.u64[SK_LOW] = c + 1
    else
      w.u64[SK_LOW] = 0
      seek_out((l - 1) | (c << 8))
    end
    ret
  end
  st = w.u64[SK_XST]
  if st == 1
    if c == 62
      seek_tag()
      w.u64[SK_XST] = 0
      w.u64[SK_ODD] = w.u64[SK_MUTE]
      ret
    end
    n = w.u64[SK_TN]
    if n < 100
      b[n] = c
      w.u64[SK_TN] = n + 1
    end
    ret
  end
  if st == 2
    n = w.u64[SK_TN]
    if c == 59
      seek_entity()
      n = 99
    end
    if n < 10
      b[n] = c
      w.u64[SK_TN] = n + 1
    else
      w.u64[SK_XST] = 0
      w.u64[SK_ODD] = w.u64[SK_MUTE]
    end
    ret
  end
  if w.u64[SK_XML] != 0
    st = 0
    if c == 60
      st = 1
    end
    if c == 38
      st = 2
    end
    if st != 0
      w.u64[SK_XST] = st
      w.u64[SK_TN] = 0
      w.u64[SK_UN] = 0
      w.u64[SK_ODD] = 1
      ret
    end
  end
  un = w.u64[SK_UN]
  if un > 0
    if c & 0xc0 == 0x80
      w.u64[SK_U] = (w.u64[SK_U] << 6) | (c & 63)
      w.u64[SK_UN] = un - 1
      if un == 1
        seek_out(w.u64[SK_U])
        w.u64[SK_ODD] = w.u64[SK_MUTE]
      end
      ret
    end
    ; it was no UTF-8: a letter of the old one-byte kind
    w.u64[SK_UN] = 0
    w.u64[SK_ODD] = w.u64[SK_MUTE]
    seek_out(w.u64[SK_U1])
  end
  if c >= 0xc2
    if c <= 0xf4
      un = 1
      u = c & 31
      if c >= 0xe0
        un = 2
        u = c & 15
      end
      if c >= 0xf0
        un = 3
        u = c & 7
      end
      w.u64[SK_UN] = un
      w.u64[SK_U] = u
      w.u64[SK_U1] = c
      w.u64[SK_ODD] = 1
      ret
    end
  end
  seek_out(c)
endfn

; n bytes of b from o on (131072 at most), behind the plain letters that are there
fn seek_feed b:buf o:i64 n:i64
  w = static SK
  t = static SKT
  xml = w.u64[SK_XML]
  e = o + n
  m = w.u64[SK_M]
  for i o e
    c = b[i]
    plain = 0
    if c > 32
      if c < 127
        if w.u64[SK_ODD] == 0
          plain = 1
          if xml != 0
            if c == 60
              plain = 0
            end
            if c == 38
              plain = 0
            end
          end
        end
      end
    end
    if plain != 0
      t[m] = c
      m += 1
    else
      w.u64[SK_M] = m
      seek_byte(c)
      m = w.u64[SK_M]
    end
  end
  w.u64[SK_M] = m
endfn

; ---------------------------------------------------------------- looking
fn seek_low c:i64 -> i64
  if c == 10
    ret 32
  end
  ret files_lower(c)
endfn

; the line around the words at i of SKT, into SKS
fn seek_snip i:i64
  t = static SKT
  s = static SKS
  qn = sk(SK_QN)
  m = sk(SK_M)
  a = i
  while a > 0
    if t[a - 1] == 10
      break
    end
    if i - a >= 36
      break
    end
    a -= 1
  end
  ; not from the middle of a word
  if i - a >= 36
    k = a
    while k < i
      if t[k] == 32
        a = k + 1
        break
      end
      k += 1
    end
  end
  n = 0
  while n < 144
    if a + n >= m
      break
    end
    c = t[a + n]
    if c == 10
      if a + n >= i + qn
        break
      end
      c = 32
    end
    s[3 + n] = c
    n += 1
  end
  s[0] = n
  s[1] = i - a
  s[2] = qn
endfn

; the words in what is in SKT: 1 when they are there. Unless it is the last of the file, only as far as the line around them is there too
fn seek_scan last:i64 -> i64
  w = static SK
  t = static SKT
  q = static SKQ
  qn = w.u64[SK_QN]
  m = w.u64[SK_M]
  i = w.u64[SK_I]
  lim = m - qn
  if last == 0
    lim -= 112
  end
  a = q[0]
  a2 = a
  if a >= 97
    if a <= 122
      a2 = a - 32
    end
  end
  if a == 32
    a2 = 10
  end
  while i <= lim
    c = t[i]
    hit = 0
    if c == a
      hit = 1
    end
    if c == a2
      hit = 1
    end
    if hit != 0
      k = 1
      while k < qn
        if seek_low(t[i + k]) != q[k]
          break
        end
        k += 1
      end
      if k >= qn
        seek_snip(i)
        ret 1
      end
    end
    i += 1
  end
  ; what is left goes to the front, with a little of what was before it
  d = i - 48
  if d > 0
    n = m - d
    for k 0 n
      t[k] = t[k + d]
    end
    w.u64[SK_M] = n
    i = 48
  end
  w.u64[SK_I] = i
  ret 0
endfn

; ---------------------------------------------------------------- one file
fn seek_plain xml:i64
  sk_set(SK_XML, xml)
  sk_set(SK_XST, 0)
  sk_set(SK_UN, 0)
  sk_set(SK_WIDE, 0)
  sk_set(SK_LOW, 0)
  sk_set(SK_MUTE, 0)
  sk_set(SK_SHARED, 0)
  sk_set(SK_ODD, 0)
endfn

; the first look at file f: 0 there is more to read, 1 nothing in it, 2 found
fn seek_open f:i64 -> i64
  b = static SKB
  size = afs_size(f)
  sk_set(SK_F, f)
  sk_set(SK_SIZE, size)
  sk_set(SK_M, 0)
  sk_set(SK_I, 0)
  sk_set(SK_FED, 0)
  sk_set(SK_ST, 1)
  seek_plain(0)
  n = afs_read(f, 0, b, imin(size, 4032))
  if n <= 0
    ret 1
  end
  sk_set(SK_AT, n)
  o = 0
  if n >= 4
    v = zip_num(b, 0, 4)
    if v == 0x04034b50
      ret seek_zip(f, size)
    end
    ; a PDF: its letters are drawn, not written
    if v == 0x46445025
      ret 1
    end
    if v & 0xffff == 0xfeff
      sk_set(SK_WIDE, 1)
      sk_set(SK_ODD, 1)
      o = 2
    end
  end
  if o == 0
    for i 0 n
      if b[i] == 0
        ret 1
      end
    end
  end
  seek_feed(b, o, n - o)
  ret seek_more(n)
endfn

fn seek_more at:i64 -> i64
  last = 0
  if at >= sk(SK_SIZE)
    last = 1
    ; the last byte began a letter that did not come: it was one of the old kind
    if sk(SK_UN) > 0
      seek_out(sk(SK_U1))
    end
  end
  if seek_scan(last) != 0
    ret 2
  end
  ret last
endfn

; the list of what is in a .zip
fn seek_zip f:i64 size:i64 -> i64
  b = static ZIP_OB
  r = imin(size, 65557)
  if afs_read(f, size - r, b, r) != r
    ret 1
  end
  e = zip_end(r)
  if e < 0
    ret 1
  end
  len = zip_num(b, e + 12, 4)
  at = zip_num(b, e + 16, 4)
  base = size - r + e - len - at
  if base < 0
    ret 1
  end
  len = imin(len, 131072)
  d = static SKB
  if afs_read(f, base + at, d, len) != len
    ret 1
  end
  sk_set(SK_BASE, base)
  sk_set(SK_DO, 0)
  sk_set(SK_DN, len)
  sk_set(SK_ST, 2)
  ret 0
endfn

; is the part of a .zip whose name is n bytes of b at o one with the words of a document: 0 no, 1 yes, 2 a sheet
fn seek_part b:buf o:i64 n:i64 -> i64
  if n < 9
    ret 0
  end
  e = zip_num(b, o + n - 4, 4)
  if e == 0x6c6d7468
    ret 1
  end
  if e != 0x6c6d782e
    ret 0
  end
  v = zip_num(b, o, 8)
  if v & 0xffffffffff == 0x2f64726f77
    ret 1
  end
  if v == 0x65726168732f6c78
    ret 1
  end
  if v == 0x736b726f772f6c78
    ret 2
  end
  if v == 0x64696c732f747070
    ret 1
  end
  if v == 0x65746f6e2f747070
    ret 1
  end
  if v == 0x2e746e65746e6f63
    if n == 11
      ret 1
    end
  end
  ret 0
endfn

; the next part of the document is begun, or passed over: 0, or 1 when there are no more
fn seek_next_part -> i64
  b = static SKB
  o = sk(SK_DO)
  len = sk(SK_DN)
  if o + 46 > len
    ret 1
  end
  if zip_num(b, o, 4) != 0x02014b50
    ret 1
  end
  nl = zip_num(b, o + 28, 2)
  if o + 46 + nl > len
    ret 1
  end
  sk_set(SK_DO, o + 46 + nl + zip_num(b, o + 30, 2) + zip_num(b, o + 32, 2))
  kind = seek_part(b, o + 46, nl)
  if kind == 0
    ret 0
  end
  if b[o + 8] & 1 != 0
    ret 0
  end
  how = zip_num(b, o + 10, 2)
  if how != 0
    if how != 8
      ret 0
    end
  end
  size = sk(SK_SIZE)
  ps = zip_num(b, o + 20, 4)
  us = zip_num(b, o + 24, 4)
  if ps > size
    ret 0
  end
  if us > 0x40000000
    ret 0
  end
  at = sk(SK_BASE) + zip_num(b, o + 42, 4)
  q = static SKN
  f = sk(SK_F)
  if afs_read(f, at, q, 30) != 30
    ret 0
  end
  if zip_num(q, 0, 4) != 0x04034b50
    ret 0
  end
  at += 30 + zip_num(q, 26, 2) + zip_num(q, 28, 2)
  zip_in_open(f, at, ps, us, 0)
  if how == 0
    zip_z_set(ZIP_Z_MODE, 2)
    zip_z_set(ZIP_Z_LAST, 1)
    zip_z_set(ZIP_Z_RAW, us)
  end
  seek_plain(kind)
  seek_out(10)
  sk_set(SK_ST, 3)
  ret 0
endfn

; a piece more of the open file: 0 there is more, 1 it is done, 2 found
fn seek_piece -> i64
  st = sk(SK_ST)
  b = static SKB
  if st == 1
    at = sk(SK_AT)
    n = afs_read(sk(SK_F), at, b, imin(sk(SK_SIZE) - at, 131072))
    if n <= 0
      ret 1 + seek_scan(1)
    end
    seek_feed(b, 0, n)
    sk_set(SK_AT, at + n)
    ret seek_more(at + n)
  end
  if st == 2
    if seek_next_part() != 0
      ret 1 + seek_scan(1)
    end
    ret 0
  end
  z = static ZIP_OB
  m = zip_in_step()
  n = zip_z(ZIP_Z_OP) - 32768
  if n > 0
    ; a piece can be longer than the letters have room for
    h = imin(n, 65536)
    seek_feed(z, 32768, h)
    if seek_scan(0) != 0
      ret 2
    end
    seek_feed(z, 32768 + h, n - h)
    if seek_scan(0) != 0
      ret 2
    end
    zip_slide()
  end
  ; a small .zip can unpack to a mountain
  sk_set(SK_FED, sk(SK_FED) + n)
  if sk(SK_FED) > 0x8000000
    ret 1
  end
  if m >= 4
    sk_set(SK_ST, 2)
  end
  ret 0
endfn

; ---------------------------------------------------------------- all files of a folder
fn seek_start win:i64 dir:i64 q:buf n:i64
  w = static SKQ
  sk_set(SK_WIN, win)
  sk_set(SK_DIR, dir)
  sk_set(SK_NH, 0)
  sk_set(SK_ST, 0)
  sk_set(SK_PTR, 2)
  sk_set(SK_PASS, 0)
  n = imin(n, 24)
  while n > 0
    if q[n - 1] != 32
      break
    end
    n -= 1
  end
  for i 0 n
    w[i] = files_lower(q[i])
  end
  sk_set(SK_QN, n)
  bin = files_path(AT_P_BIN)
  if bin != 0
    if vfs_is_under(dir, bin) != 0
      bin = 0
    end
  end
  sk_set(SK_BIN, bin)
  busy = 1
  if n < 2
    busy = 0
  end
  sk_set(SK_BUSY, busy)
endfn

fn seek_stop win:i64
  if sk(SK_WIN) == win
    sk_set(SK_BUSY, 0)
    sk_set(SK_NH, 0)
    sk_set(SK_ST, 0)
  end
endfn

; is this a file the search is about
fn seek_in i:i64 -> i64
  if vfs_kind(i) != VKIND_FILE
    ret 0
  end
  if vfs_is_under(i, sk(SK_DIR)) == 0
    ret 0
  end
  if sk(SK_BIN) != 0
    if vfs_is_under(i, sk(SK_BIN)) != 0
      ret 0
    end
  end
  ret 1
endfn

fn seek_step
  r = 0
  if sk(SK_ST) == 0
    i = sk(SK_PTR)
    f = 0
    while i < VMAXINO
      if seek_in(i) != 0
        big = 0
        if afs_size(i) > 1048576
          big = 1
        end
        if big == sk(SK_PASS)
          f = i
          break
        end
      end
      i += 1
    end
    sk_set(SK_PTR, i + 1)
    if f == 0
      if sk(SK_PASS) == 0
        sk_set(SK_PASS, 1)
        sk_set(SK_PTR, 2)
      else
        sk_set(SK_BUSY, 0)
      end
      ret
    end
    r = seek_open(f)
  else
    r = seek_piece()
  end
  if r == 0
    ret
  end
  sk_set(SK_ST, 0)
  if r == 2
    h = static SKH
    l = static SKL
    s = static SKS
    n = sk(SK_NH)
    h.u64[n] = sk(SK_F)
    for k 0 160
      l[n * 160 + k] = s[k]
    end
    sk_set(SK_NH, n + 1)
    if n + 1 >= SEEK_MAX
      sk_set(SK_BUSY, 0)
    end
  end
endfn

; a slice of the search: 1 while there is more of it
fn seek_work -> i64
  if sk(SK_BUSY) == 0
    ret 0
  end
  c = stick_clock()
  k = 0
  loop
    seek_step()
    k += 1
    if sk(SK_BUSY) == 0
      break
    end
    if c == 0
      ; without a clock (the simulator)
      if k >= 40
        break
      end
    else
      if stick_clock() - c > 60
        break
      end
    end
  end
  ret sk(SK_BUSY)
endfn

; the simulator has no clock and calls no program between two events: it looks inside files here
fn seek_tick
  if stick_clock() == 0
    more = seek_work()
  end
endfn

fn seek_busy win:i64 -> i64
  if sk(SK_WIN) != win
    ret 0
  end
  ret sk(SK_BUSY)
endfn

; ---------------------------------------------------------------- in the list of Files
; the files found by what is in them, behind the n that are listed by their names
fn seek_add win:i64 n:i64 -> i64
  if sk(SK_WIN) != win
    ret n
  end
  l = static FLIST
  h = static SKH
  e = sk(SK_NH)
  for k 0 e
    i = h.u64[k]
    if seek_in(i) != 0
      if files_match(win, i) == 0
        if n < VMAXINO
          l.u64[win * VMAXINO + n] = i
          n += 1
        end
      end
    end
  end
  ret n
endfn

; which of the lines found belongs to file ino, + 1
fn seek_line win:i64 ino:i64 -> i64
  if sk(SK_WIN) != win
    ret 0
  end
  h = static SKH
  e = sk(SK_NH)
  for k 0 e
    if h.u64[k] == ino
      ret k + 1
    end
  end
  ret 0
endfn

; line k at x, y, w wide, the words in the accent colour
fn seek_show k:i64 x:i64 y:i64 w:i64
  l = static SKL
  o = k * 160
  n = l[o]
  a = l[o + 1]
  q = l[o + 2]
  o += 3
  from = 0
  pw = 0
  while from < a
    o2 = o + from
    m = a - from
    s = slice l o2 m
    pw = dtw(F_SMALL, s)
    if pw <= w / 3
      break
    end
    pw = 0
    from += 1
  end
  ; not from the middle of a word
  while from > 0
    if from >= a
      break
    end
    if l[o + from - 1] == 32
      break
    end
    from += 1
  end
  pw = 0
  if from < a
    o2 = o + from
    m = a - from
    s = slice l o2 m
    pw = dtf(F_SMALL, x, y, s, fit(w, th_muted()))
  end
  o2 = o + a
  s = slice l o2 q
  pw += dtf(F_SMALL, x + pw, y, s, fit(w - pw, th_acc_text()))
  m = n - a - q
  if m > 0
    if w - pw > 12
      o2 = o + a + q
      s = slice l o2 m
      pw += dtf(F_SMALL, x + pw, y, s, fit(w - pw, th_muted()))
    end
  end
endfn
