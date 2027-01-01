; pkg/zip/a_unpack.p: deflate read back (RFC 1951), and the check sum. Nothing here trusts what it reads: a length, a distance or a code that
; cannot be is an error, and no more is written than the file said it would be.
static ZIP_IB 131072        ; bytes of the archive that wait
static ZIP_OB 163840        ; the last 32 KiB that were written, then new ones up to 128 KiB
static ZIP_CT 1024          ; the check sum's table
static ZIP_L 640            ; code lengths
static ZIP_H 8192           ; two tables of 1536 halves: 0 to 15 how many codes of each length, 16 to 335 the symbols in order, 512 to 1535 what
                            ; the next ten bits mean (symbol | length << 12), 0 for a longer code
static ZIP_NX 128
static ZIP_Z 256
const ZIP_LIT 0
const ZIP_DST 1536
; ZIP_Z: words
const ZIP_Z_MODE 0             ; 1 a block begins, 2 bytes as they are, 3 codes, 4 the end, 5 it is damaged
const ZIP_Z_BB 1               ; bits that wait, the next one lowest
const ZIP_Z_BN 2
const ZIP_Z_LAST 3
const ZIP_Z_RAW 4              ; bytes left of a block that is not packed
const ZIP_Z_AT 5               ; the place in the archive the next bytes come from
const ZIP_Z_LEFT 6             ; packed bytes that have not been fetched
const ZIP_Z_IP 7
const ZIP_Z_IN 8
const ZIP_Z_FILE 9             ; the archive
const ZIP_Z_OP 10              ; the place in ZIP_OB the next byte goes to
const ZIP_Z_OUT 11             ; bytes written so far
const ZIP_Z_CRC 12
const ZIP_Z_TO 13              ; the file they go to
const ZIP_Z_MAX 14             ; bytes there are to be
const ZIP_Z_PAD 15             ; bytes asked for after the end
const ZIP_Z_FULL 16            ; the drive took no more

fn zip_z k:i64 -> i64
  z = static ZIP_Z
  ret z.u64[k]
endfn
fn zip_z_set k:i64 v:i64
  z = static ZIP_Z
  z.u64[k] = v
endfn

; n bytes of b from o on as a number, the lowest first
fn zip_num b:buf o:i64 n:i64 -> i64
  v = 0
  for i 0 n
    v = v | (b[o + i] << (i * 8))
  end
  ret v
endfn

; where the list of its contents ends: the record that says so, in ZIP_OB (r bytes of the end of the file), or -1
fn zip_end r:i64 -> i64
  b = static ZIP_OB
  i = r - 22
  while i >= 0
    if b[i] == 80
      if zip_num(b, i, 4) == 0x06054b50
        ret i
      end
    end
    i -= 1
  end
  ret 0 - 1
endfn

fn zip_crc_init
  t = static ZIP_CT
  if t.u32[1] != 0
    ret
  end
  for i 0 256
    c = i
    for k 0 8
      if c & 1 != 0
        c = (c >> 1) ^ 0xedb88320
      else
        c = c >> 1
      end
    end
    t.u32[i] = c
  end
endfn

; the check sum of n bytes of b from o on, after c
fn zip_crc c:i64 b:buf o:i64 n:i64 -> i64
  t = static ZIP_CT
  c = c ^ 0xffffffff
  e = o + n
  for i o e
    c = t.u32[(c ^ b[i]) & 255] ^ (c >> 8)
  end
  ret c ^ 0xffffffff
endfn

; the packed bytes of a file begin at `at` of the archive and are n; max bytes are to come out, into file `to`. With 0 for `to` they are
; written nowhere: after each step they stand in ZIP_OB from 32768 up to ZIP_Z_OP, and zip_slide makes room again (apps/seek.p)
fn zip_in_open f:i64 at:i64 n:i64 max:i64 to:i64
  for k 0 17
    zip_z_set(k, 0)
  end
  zip_z_set(ZIP_Z_FILE, f)
  zip_z_set(ZIP_Z_AT, at)
  zip_z_set(ZIP_Z_LEFT, n)
  zip_z_set(ZIP_Z_MAX, max)
  zip_z_set(ZIP_Z_TO, to)
  zip_z_set(ZIP_Z_OP, 32768)
  zip_z_set(ZIP_Z_MODE, 1)
endfn

; more bytes of the archive into ZIP_IB; 0 when there are none
fn zip_fetch -> i64
  n = imin(zip_z(ZIP_Z_LEFT), 131072)
  zip_z_set(ZIP_Z_IP, 0)
  zip_z_set(ZIP_Z_IN, 0)
  if n <= 0
    ret 0
  end
  b = static ZIP_IB
  r = afs_read(zip_z(ZIP_Z_FILE), zip_z(ZIP_Z_AT), b, n)
  if r <= 0
    zip_z_set(ZIP_Z_LEFT, 0)
    ret 0
  end
  zip_z_set(ZIP_Z_IN, r)
  zip_z_set(ZIP_Z_AT, zip_z(ZIP_Z_AT) + r)
  zip_z_set(ZIP_Z_LEFT, zip_z(ZIP_Z_LEFT) - r)
  ret r
endfn

; at least 40 bits wait, with zeros after the end (more than a few of those: the file is cut off)
fn zip_fill
  z = static ZIP_Z
  b = static ZIP_IB
  bb = z.u64[ZIP_Z_BB]
  bn = z.u64[ZIP_Z_BN]
  while bn < 40
    if z.u64[ZIP_Z_IP] >= z.u64[ZIP_Z_IN]
      if zip_fetch() == 0
        z.u64[ZIP_Z_PAD] = z.u64[ZIP_Z_PAD] + 1
        if z.u64[ZIP_Z_PAD] > 16
          z.u64[ZIP_Z_MODE] = 5
        end
        bn += 8
      end
    end
    if z.u64[ZIP_Z_IP] < z.u64[ZIP_Z_IN]
      ip = z.u64[ZIP_Z_IP]
      bb = bb | (b[ip] << bn)
      z.u64[ZIP_Z_IP] = ip + 1
      bn += 8
    end
  end
  z.u64[ZIP_Z_BB] = bb
  z.u64[ZIP_Z_BN] = bn
endfn

fn zip_bits n:i64 -> i64
  if zip_z(ZIP_Z_BN) < n
    zip_fill()
  end
  v = zip_z(ZIP_Z_BB) & ((1 << n) - 1)
  zip_z_set(ZIP_Z_BB, zip_z(ZIP_Z_BB) >> n)
  zip_z_set(ZIP_Z_BN, zip_z(ZIP_Z_BN) - n)
  ret v
endfn

; the table at t from n code lengths of ZIP_L from o on; 0 when no code has such lengths
fn zip_table t:i64 o:i64 n:i64 -> i64
  h = static ZIP_H
  l = static ZIP_L
  x = static ZIP_NX
  for i 0 16
    h.u16[t + i] = 0
  end
  for i 0 1024
    h.u16[t + 512 + i] = 0
  end
  for i 0 n
    k = t + l[o + i]
    h.u16[k] = h.u16[k] + 1
  end
  h.u16[t] = 0
  left = 1
  for i 1 16
    left = left * 2 - h.u16[t + i]
    if left < 0
      ret 0
    end
  end
  ; x: 0 to 15 where the symbols of a length begin, 16 to 31 their first code
  at = 0
  code = 0
  for i 1 16
    x.u16[i] = at
    x.u16[16 + i] = code
    at += h.u16[t + i]
    code = (code + h.u16[t + i]) << 1
  end
  for i 0 n
    k = l[o + i]
    if k != 0
      j = x.u16[k]
      x.u16[k] = j + 1
      h.u16[t + 16 + j] = i
      c = x.u16[16 + k]
      x.u16[16 + k] = c + 1
      if k <= 10
        ; the code as it arrives: its first bit lowest
        r = 0
        for q 0 k
          r = (r << 1) | (c & 1)
          c = c >> 1
        end
        while r < 1024
          h.u16[t + 512 + r] = i | (k << 12)
          r += 1 << k
        end
      end
    end
  end
  ret 1
endfn

; the next symbol of table t, or -1
fn zip_sym t:i64 -> i64
  h = static ZIP_H
  z = static ZIP_Z
  if z.u64[ZIP_Z_BN] < 15
    zip_fill()
  end
  bb = z.u64[ZIP_Z_BB]
  v = h.u16[t + 512 + (bb & 1023)]
  if v != 0
    k = v >> 12
    z.u64[ZIP_Z_BB] = bb >> k
    z.u64[ZIP_Z_BN] = z.u64[ZIP_Z_BN] - k
    ret v & 4095
  end
  code = 0
  first = 0
  at = 0
  for l 1 16
    code = code | ((bb >> (l - 1)) & 1)
    c = h.u16[t + l]
    if code - c < first
      z.u64[ZIP_Z_BB] = bb >> l
      z.u64[ZIP_Z_BN] = z.u64[ZIP_Z_BN] - l
      ret h.u16[t + 16 + at + code - first]
    end
    at += c
    first = (first + c) << 1
    code = code << 1
  end
  ret 0 - 1
endfn

fn zip_head_fixed -> i64
  l = static ZIP_L
  for i 0 288
    v = 8
    if i > 143
      v = 9
    end
    if i > 255
      v = 7
    end
    if i > 279
      v = 8
    end
    l[i] = v
  end
  for i 288 318
    l[i] = 5
  end
  if zip_table(ZIP_LIT, 0, 288) == 0
    ret 0
  end
  ret zip_table(ZIP_DST, 288, 30)
endfn

; the order the lengths of the length codes come in, five bits each
fn zip_order i:i64 -> i64
  if i < 3
    ret 16 + i
  end
  if i == 3
    ret 0
  end
  k = (i - 4) / 2
  if i & 1 == 0
    ret 8 + k
  end
  ret 7 - k
endfn

fn zip_head_own -> i64
  l = static ZIP_L
  nl = zip_bits(5) + 257
  nd = zip_bits(5) + 1
  nc = zip_bits(4) + 4
  if nl > 286
    ret 0
  end
  if nd > 30
    ret 0
  end
  for i 0 19
    l[i] = 0
  end
  for i 0 nc
    v = zip_bits(3)
    l[zip_order(i)] = v
  end
  if zip_table(ZIP_LIT, 0, 19) == 0
    ret 0
  end
  n = nl + nd
  i = 0
  prev = 0
  while i < n
    s = zip_sym(ZIP_LIT)
    if s < 0
      ret 0
    end
    if s < 16
      l[i] = s
      prev = s
      i += 1
    else
      rep = 0
      v = 0
      if s == 16
        if i == 0
          ret 0
        end
        v = prev
        rep = zip_bits(2) + 3
      end
      if s == 17
        rep = zip_bits(3) + 3
      end
      if s == 18
        rep = zip_bits(7) + 11
      end
      if i + rep > n
        ret 0
      end
      for k 0 rep
        l[i + k] = v
      end
      prev = v
      i += rep
    end
  end
  if l[256] == 0
    ret 0
  end
  ; the distances first: the table of the lengths takes the place their lengths were read with
  if zip_table(ZIP_DST, nl, nd) == 0
    ret 0
  end
  ret zip_table(ZIP_LIT, 0, nl)
endfn

; what has come out goes to its file
fn zip_flush
  b = static ZIP_OB
  op = zip_z(ZIP_Z_OP)
  n = op - 32768
  if n <= 0
    ret
  end
  zip_z_set(ZIP_Z_CRC, zip_crc(zip_z(ZIP_Z_CRC), b, 32768, n))
  s = slice b 32768 n
  off = zip_z(ZIP_Z_OUT) - n
  if afs_write(zip_z(ZIP_Z_TO), off, s, n) != n
    zip_z_set(ZIP_Z_FULL, 1)
    zip_z_set(ZIP_Z_MODE, 5)
  end
  zip_slide()
endfn

; room for the next piece; the last 32 KiB stay, the packed bytes refer to them
fn zip_slide
  b = static ZIP_OB
  n = zip_z(ZIP_Z_OP) - 32768
  if n <= 0
    ret
  end
  for i 0 32768
    b[i] = b[n + i]
  end
  zip_z_set(ZIP_Z_OP, 32768)
endfn

; codes until the block ends, the piece is full or something is wrong
fn zip_codes
  z = static ZIP_Z
  b = static ZIP_OB
  op = z.u64[ZIP_Z_OP]
  from = op
  room = z.u64[ZIP_Z_MAX] - z.u64[ZIP_Z_OUT]
  bad = 0
  while op < 163582
    v = zip_sym(ZIP_LIT)
    if v < 0
      bad = 1
      break
    end
    if v == 256
      z.u64[ZIP_Z_MODE] = 1
      if z.u64[ZIP_Z_LAST] != 0
        z.u64[ZIP_Z_MODE] = 4
      end
      break
    end
    if v < 256
      if op - from >= room
        bad = 1
        break
      end
      b[op] = v
      op += 1
    else
      k = v - 257
      if k > 28
        bad = 1
        break
      end
      n = 258
      if k < 8
        n = k + 3
      else
        if k < 28
          e = (k >> 2) - 1
          n = ((4 + (k & 3)) << e) + 3
          n += zip_bits(e)
        end
      end
      k = zip_sym(ZIP_DST)
      if k < 0
        bad = 1
        break
      end
      if k > 29
        bad = 1
        break
      end
      d = k + 1
      if k > 3
        e = (k >> 1) - 1
        d = ((2 + (k & 1)) << e) + 1
        d += zip_bits(e)
      end
      if d > z.u64[ZIP_Z_OUT] + op - from
        bad = 1
        break
      end
      if op - from + n > room
        bad = 1
        break
      end
      e2 = op + n
      for i op e2
        b[i] = b[i - d]
      end
      op = e2
    end
    if z.u64[ZIP_Z_MODE] == 5
      bad = 1
      break
    end
  end
  z.u64[ZIP_Z_OUT] = z.u64[ZIP_Z_OUT] + op - from
  z.u64[ZIP_Z_OP] = op
  if bad != 0
    z.u64[ZIP_Z_MODE] = 5
  end
endfn

; n bytes as they are, straight from the archive
fn zip_plain n:i64
  z = static ZIP_Z
  b = static ZIP_OB
  i = static ZIP_IB
  while n > 0
    op = z.u64[ZIP_Z_OP]
    if op >= 163840
      ret
    end
    if z.u64[ZIP_Z_IP] >= z.u64[ZIP_Z_IN]
      if zip_fetch() == 0
        z.u64[ZIP_Z_MODE] = 5
        ret
      end
    end
    ip = z.u64[ZIP_Z_IP]
    m = imin(imin(n, z.u64[ZIP_Z_IN] - ip), 163840 - op)
    if z.u64[ZIP_Z_OUT] + m > z.u64[ZIP_Z_MAX]
      z.u64[ZIP_Z_MODE] = 5
      ret
    end
    for k 0 m
      b[op + k] = i[ip + k]
    end
    z.u64[ZIP_Z_IP] = ip + m
    z.u64[ZIP_Z_OP] = op + m
    z.u64[ZIP_Z_OUT] = z.u64[ZIP_Z_OUT] + m
    z.u64[ZIP_Z_RAW] = z.u64[ZIP_Z_RAW] - m
    n -= m
  end
endfn

; one piece more: at most 128 KiB come out. The mode it is in: 4 all of it is written, 5 it is damaged (or ZIP_Z_FULL)
fn zip_in_step -> i64
  z = static ZIP_Z
  for turn 0 64
    m = z.u64[ZIP_Z_MODE]
    if m == 1
      z.u64[ZIP_Z_LAST] = zip_bits(1)
      k = zip_bits(2)
      ok = 0
      if k == 0
        ; to the next whole byte; whole bytes that wait go back to where they came from
        drop = z.u64[ZIP_Z_BN] & 7
        r = zip_bits(drop)
        n = zip_bits(16)
        inv = zip_bits(16)
        if n + inv == 0xffff
          if n & inv == 0
            ok = 1
          end
        end
        back = z.u64[ZIP_Z_BN] / 8 - z.u64[ZIP_Z_PAD]
        if back < 0
          ok = 0
        else
          if back > z.u64[ZIP_Z_IP]
            ; they came with the piece before this one: fetched again
            z.u64[ZIP_Z_AT] = z.u64[ZIP_Z_AT] - z.u64[ZIP_Z_IN] + z.u64[ZIP_Z_IP] - back
            z.u64[ZIP_Z_LEFT] = z.u64[ZIP_Z_LEFT] + z.u64[ZIP_Z_IN] - z.u64[ZIP_Z_IP] + back
            z.u64[ZIP_Z_IP] = 0
            z.u64[ZIP_Z_IN] = 0
          else
            z.u64[ZIP_Z_IP] = z.u64[ZIP_Z_IP] - back
          end
        end
        z.u64[ZIP_Z_BB] = 0
        z.u64[ZIP_Z_BN] = 0
        z.u64[ZIP_Z_RAW] = n
        z.u64[ZIP_Z_MODE] = 2
      end
      if k == 1
        ok = zip_head_fixed()
        z.u64[ZIP_Z_MODE] = 3
      end
      if k == 2
        ok = zip_head_own()
        z.u64[ZIP_Z_MODE] = 3
      end
      if ok == 0
        z.u64[ZIP_Z_MODE] = 5
      end
    end
    if m == 2
      zip_plain(z.u64[ZIP_Z_RAW])
      if z.u64[ZIP_Z_MODE] == 2
        if z.u64[ZIP_Z_RAW] == 0
          z.u64[ZIP_Z_MODE] = 1
          if z.u64[ZIP_Z_LAST] != 0
            z.u64[ZIP_Z_MODE] = 4
          end
        end
      end
    end
    if m == 3
      zip_codes()
    end
    if m >= 4
      break
    end
    if z.u64[ZIP_Z_OP] >= 163582
      break
    end
  end
  if z.u64[ZIP_Z_MODE] != 5
    if z.u64[ZIP_Z_TO] != 0
      zip_flush()
    end
  end
  ret z.u64[ZIP_Z_MODE]
endfn
