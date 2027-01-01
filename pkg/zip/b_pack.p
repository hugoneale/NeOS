; pkg/zip/b_pack.p: deflate written (RFC 1951). 64 KiB at a time become one block: what was there before is looked for through chains
; of places with the same three bytes, then the block gets the codes that suit it best, or stays as it is when that is shorter.
static ZIP_W 98304          ; the 32 KiB before the piece, then the piece
static ZIP_HD 131072        ; by hash: the last place + 1
static ZIP_PV 393216        ; by place: the place before it + 1
static ZIP_TK 262144        ; what the piece is made of: a byte, or length << 16 | distance with bit 31
static ZIP_FQ 2560          ; how often each symbol comes: 286, then 30 distances, then 19 lengths
static ZIP_CL 384           ; the code lengths, in the same places
static ZIP_CO 768           ; the codes
static ZIP_SR 2304          ; for the tree
static ZIP_WT 4608
static ZIP_RL 1280          ; how the code lengths are told
static ZIP_PA 2304
static ZIP_BL 512
static ZIP_LG 256           ; the highest bit of a byte
static ZIP_O 200704         ; bytes of the archive that wait to be written
static ZIP_P 64
const ZIP_P_OP 0               ; how many wait
const ZIP_P_BB 1
const ZIP_P_BN 2
const ZIP_P_HIST 3             ; bytes of the file before the piece that are in ZIP_W
const ZIP_P_AT 4               ; the length of the archive so far
const ZIP_P_FILE 5
const ZIP_P_FULL 6

fn zip_p k:i64 -> i64
  z = static ZIP_P
  ret z.u64[k]
endfn
fn zip_p_set k:i64 v:i64
  z = static ZIP_P
  z.u64[k] = v
endfn

fn zip_lg_init
  g = static ZIP_LG
  for i 1 256
    k = 0
    while (2 << k) <= i
      k += 1
    end
    g[i] = k
  end
endfn
fn zip_lg v:i64 -> i64
  g = static ZIP_LG
  if v < 256
    ret g[v]
  end
  ret g[v >> 8] + 8
endfn

; ---------------------------------------------------------------- what waits to be written
fn zip_out_open f:i64
  for k 0 8
    zip_p_set(k, 0)
  end
  zip_p_set(ZIP_P_FILE, f)
endfn
fn zip_put v:i64 n:i64
  o = static ZIP_O
  z = static ZIP_P
  op = z.u64[ZIP_P_OP]
  for i 0 n
    o[op + i] = v & 255
    v = v >> 8
  end
  z.u64[ZIP_P_OP] = op + n
endfn
; the length of the archive with what waits
fn zip_len -> i64
  ret zip_p(ZIP_P_AT) + zip_p(ZIP_P_OP)
endfn
; written when there is a good piece of it, or all when min is 1
fn zip_out_flush min:i64
  n = zip_p(ZIP_P_OP)
  if n < min
    ret
  end
  if zip_p(ZIP_P_FULL) != 0
    zip_p_set(ZIP_P_OP, 0)
    ret
  end
  o = static ZIP_O
  if afs_write(zip_p(ZIP_P_FILE), zip_p(ZIP_P_AT), o, n) != n
    zip_p_set(ZIP_P_FULL, 1)
  end
  zip_p_set(ZIP_P_AT, zip_p(ZIP_P_AT) + n)
  zip_p_set(ZIP_P_OP, 0)
endfn
fn zip_putbits v:i64 n:i64
  z = static ZIP_P
  o = static ZIP_O
  bb = z.u64[ZIP_P_BB] | (v << z.u64[ZIP_P_BN])
  bn = z.u64[ZIP_P_BN] + n
  op = z.u64[ZIP_P_OP]
  while bn >= 8
    o[op] = bb & 255
    op += 1
    bb = bb >> 8
    bn -= 8
  end
  z.u64[ZIP_P_OP] = op
  z.u64[ZIP_P_BB] = bb
  z.u64[ZIP_P_BN] = bn
endfn

; ---------------------------------------------------------------- codes
; the lengths of the best code for the n symbols whose counts are in ZIP_FQ from f on, none longer than mx, into ZIP_CL; and the codes,
; first bit lowest, into ZIP_CO
fn zip_tree f:i64 n:i64 mx:i64
  q = static ZIP_FQ
  l = static ZIP_CL
  c = static ZIP_CO
  s = static ZIP_SR
  w = static ZIP_WT
  p = static ZIP_PA
  b = static ZIP_BL
  m = 0
  for i 0 n
    l[f + i] = 0
    if q.u32[f + i] != 0
      s.u32[m] = i
      m += 1
    end
  end
  ; a code has two symbols at least
  i = 0
  while m < 2
    if q.u32[f + i] == 0
      q.u32[f + i] = 1
      s.u32[m] = i
      m += 1
    end
    i += 1
  end
  ; rarest first
  gap = 1
  while gap < m / 3
    gap = gap * 3 + 1
  end
  while gap > 0
    for i2 gap m
      v = s.u32[i2]
      j = i2
      while j >= gap
        if q.u32[f + s.u32[j - gap]] <= q.u32[f + v]
          break
        end
        s.u32[j] = s.u32[j - gap]
        j -= gap
      end
      s.u32[j] = v
    end
    gap = gap / 3
  end
  for i3 0 m
    w.u64[i3] = q.u32[f + s.u32[i3]]
  end
  ; the two lightest are joined until one is left: leaves from a on, joined ones from t on
  a = 0
  t = m
  e = m
  lastn = 2 * m - 1
  while e < lastn
    sum = 0
    for two 0 2
      k = t
      leaf = 0
      if a < m
        if t >= e
          leaf = 1
        else
          if w.u64[a] <= w.u64[t]
            leaf = 1
          end
        end
      end
      if leaf != 0
        k = a
        a += 1
      else
        t += 1
      end
      sum += w.u64[k]
      p.u32[k] = e
    end
    w.u64[e] = sum
    e += 1
  end
  for i4 0 64
    b.u64[i4] = 0
  end
  ; how deep each is, from the top down (in w now)
  w.u64[lastn - 1] = 0
  i = lastn - 2
  while i >= 0
    d = w.u64[p.u32[i]] + 1
    w.u64[i] = d
    if i < m
      d = imin(d, mx)
      b.u64[d] = b.u64[d] + 1
    end
    i -= 1
  end
  ; codes that were too long were cut to mx: others get longer until all of them fit
  kr = 0
  for i5 1 mx
    kr += b.u64[i5] << (mx - i5)
  end
  kr += b.u64[mx]
  while kr > 1 << mx
    d = mx - 1
    while b.u64[d] == 0
      d -= 1
    end
    b.u64[d] = b.u64[d] - 1
    b.u64[d + 1] = b.u64[d + 1] + 2
    b.u64[mx] = b.u64[mx] - 1
    kr -= 1
  end
  ; the rarest get the longest
  i = 0
  d = mx
  while d > 0
    k = b.u64[d]
    for i6 0 k
      l[f + s.u32[i + i6]] = d
    end
    i += k
    d -= 1
  end
  code = 0
  for d2 1 16
    if d2 <= mx
      code = (code + b.u64[32 + d2 - 1]) << 1
      b.u64[16 + d2] = code
      b.u64[32 + d2] = b.u64[d2]
    end
  end
  for i7 0 n
    k = l[f + i7]
    if k != 0
      v = b.u64[16 + k]
      b.u64[16 + k] = v + 1
      r = 0
      for i8 0 k
        r = (r << 1) | (v & 1)
        v = v >> 1
      end
      c.u16[f + i7] = r
    end
  end
endfn

fn zip_len_code n:i64 -> i64
  x = n - 3
  if n == 258
    ret 28
  end
  if x < 8
    ret x
  end
  k = zip_lg(x)
  ret 4 * (k - 1) + ((x >> (k - 2)) & 3)
endfn
fn zip_dst_code d:i64 -> i64
  x = d - 1
  if x < 4
    ret x
  end
  k = zip_lg(x)
  ret 2 * k + ((x >> (k - 1)) & 1)
endfn

fn zip_hash w:buf i:i64 -> i64
  ret (((w[i] << 16) | (w[i + 1] << 8) | w[i + 2]) * 0x9e3779b1 >> 15) & 32767
endfn

; the next n bytes of the file are in ZIP_W from byte 32768 on: they become a block; last 1: the file ends with it
fn zip_block n:i64 last:i64
  w = static ZIP_W
  hd = static ZIP_HD
  pv = static ZIP_PV
  tk = static ZIP_TK
  q = static ZIP_FQ
  for i 0 335
    q.u32[i] = 0
  end
  for i 0 32768
    hd.u32[i] = 0
  end
  e = 32768 + n
  i = 32768 - zip_p(ZIP_P_HIST)
  while i < 32768
    if i + 2 < e
      h = zip_hash(w, i)
      pv.u32[i] = hd.u32[h]
      hd.u32[h] = i + 1
    end
    i += 1
  end
  t = 0
  while i < e
    best = 0
    far = 0
    if i + 2 < e
      h = zip_hash(w, i)
      c = hd.u32[h]
      pv.u32[i] = c
      hd.u32[h] = i + 1
      mx = imin(e - i, 258)
      tries = 48
      while c != 0
        c -= 1
        if i - c > 32768
          break
        end
        if w[c + best] == w[i + best]
          k = 0
          while k < mx
            if w[c + k] != w[i + k]
              break
            end
            k += 1
          end
          if k > best
            best = k
            far = i - c
            if best == mx
              break
            end
          end
        end
        tries -= 1
        if tries == 0
          break
        end
        c = pv.u32[c]
      end
      ; three bytes from far away cost more than they save
      if best == 3
        if far > 4096
          best = 0
        end
      end
    end
    if best < 3
      v = w[i]
      tk.u32[t] = v
      q.u32[v] = q.u32[v] + 1
      i += 1
    else
      tk.u32[t] = 0x80000000 | (best << 16) | (far - 1)
      k = 257 + zip_len_code(best)
      q.u32[k] = q.u32[k] + 1
      k = 286 + zip_dst_code(far)
      q.u32[k] = q.u32[k] + 1
      stop = i + best
      i += 1
      while i < stop
        if i + 2 < e
          h = zip_hash(w, i)
          pv.u32[i] = hd.u32[h]
          hd.u32[h] = i + 1
        end
        i += 1
      end
    end
    t += 1
  end
  zip_block_out(t, n, last)
  ; the last 32 KiB are what the next piece can refer to
  hs = imin(zip_p(ZIP_P_HIST) + n, 32768)
  a = 32768 - hs
  for k2 a 32768
    w[k2] = w[n + k2]
  end
  zip_p_set(ZIP_P_HIST, hs)
endfn

fn zip_block_out t:i64 n:i64 last:i64
  w = static ZIP_W
  tk = static ZIP_TK
  q = static ZIP_FQ
  l = static ZIP_CL
  c = static ZIP_CO
  q.u32[256] = 1
  zip_tree(0, 286, 15)
  zip_tree(286, 30, 15)
  nl = 286
  while l[nl - 1] == 0
    nl -= 1
  end
  nd = 30
  while l[286 + nd - 1] == 0
    nd -= 1
  end
  ; how the code lengths themselves are told: 0 to 15, 17 three to ten zeros, 18 eleven to 138. ZIP_RL: symbol | extra << 8
  s = static ZIP_RL
  m = 0
  i = 0
  al = nl + nd
  while i < al
    v = l[i]
    if i >= nl
      v = l[286 + i - nl]
    end
    z = 0
    if v == 0
      while i + z < al
        x = l[i + z]
        if i + z >= nl
          x = l[286 + i + z - nl]
        end
        if x != 0
          break
        end
        z += 1
        if z == 138
          break
        end
      end
    end
    if z >= 11
      s.u32[m] = 18 | ((z - 11) << 8)
      i += z
    else
      if z >= 3
        s.u32[m] = 17 | ((z - 3) << 8)
        i += z
      else
        s.u32[m] = v
        i += 1
      end
    end
    k = 316 + (s.u32[m] & 255)
    q.u32[k] = q.u32[k] + 1
    m += 1
  end
  zip_tree(316, 19, 7)
  nc = 19
  while l[316 + zip_order(nc - 1)] == 0
    nc -= 1
  end
  ; the length of it all, in bits
  sz = 17 + nc * 3
  for i3 0 286
    x = 0
    if i3 > 264
      if i3 < 285
        x = ((i3 - 257) >> 2) - 1
      end
    end
    sz += (l[i3] + x) * q.u32[i3]
  end
  for i4 0 30
    x = 0
    if i4 > 3
      x = (i4 >> 1) - 1
    end
    sz += (l[286 + i4] + x) * q.u32[286 + i4]
  end
  for i5 0 19
    x = 0
    if i5 == 17
      x = 3
    end
    if i5 == 18
      x = 7
    end
    sz += (l[316 + i5] + x) * q.u32[316 + i5]
  end
  if sz / 8 >= n + 4
    zip_block_raw(n, last)
    ret
  end
  zip_putbits(last | (2 << 1), 3)
  zip_putbits((nl - 257) | ((nd - 1) << 5) | ((nc - 4) << 10), 14)
  for i6 0 nc
    zip_putbits(l[316 + zip_order(i6)], 3)
  end
  for i7 0 m
    v = s.u32[i7]
    k = v & 255
    zip_putbits(c.u16[316 + k], l[316 + k])
    if k == 17
      zip_putbits(v >> 8, 3)
    end
    if k == 18
      zip_putbits(v >> 8, 7)
    end
  end
  for i8 0 t
    v = tk.u32[i8]
    if v & 0x80000000 == 0
      zip_putbits(c.u16[v], l[v])
    else
      ln = (v >> 16) & 0x1ff
      k = zip_len_code(ln)
      zip_putbits(c.u16[257 + k], l[257 + k])
      if k > 7
        if k < 28
          x = (k >> 2) - 1
          zip_putbits((ln - 3) & ((1 << x) - 1), x)
        end
      end
      d = (v & 0x7fff) + 1
      k = zip_dst_code(d)
      zip_putbits(c.u16[286 + k], l[286 + k])
      if k > 3
        x = (k >> 1) - 1
        zip_putbits((d - 1) & ((1 << x) - 1), x)
      end
    end
  end
  zip_putbits(c.u16[256], l[256])
endfn

; the piece as it is
fn zip_block_raw n:i64 last:i64
  w = static ZIP_W
  o = static ZIP_O
  at = 32768
  loop
    m = imin(n, 65535)
    z = 0
    if m == n
      z = last
    end
    zip_putbits(z, 3)
    bn = zip_p(ZIP_P_BN)
    if bn != 0
      zip_putbits(0, 8 - bn)
    end
    zip_put(m | ((m ^ 0xffff) << 16), 4)
    op = zip_p(ZIP_P_OP)
    for i 0 m
      o[op + i] = w[at + i]
    end
    zip_p_set(ZIP_P_OP, op + m)
    at += m
    n -= m
    if n == 0
      break
    end
  end
endfn

; the file's packed bytes end at a whole byte
fn zip_block_end
  bn = zip_p(ZIP_P_BN)
  if bn != 0
    zip_putbits(0, 8 - bn)
  end
  zip_p_set(ZIP_P_HIST, 0)
endfn
