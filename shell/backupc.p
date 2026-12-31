; shell/backupc.p: the sums and the sealing Backup uses (shell/backup.p): SHA-256, ChaCha20, HChaCha20 and Poly1305, as RFC 6234
; and RFC 8439 describe them. Compact P-Type (lowered by `p op`), and nothing here touches hardware.
; The kernel has all of these (kernel/sha.p, kernel/aead.p), written for one caller at a time on memory addresses. Backup seals
; gigabytes in a thread of its own while the desktop saves to the sealed system drive and the network thread talks TLS, so it
; has its own, with its own working memory, and the same source runs in the simulator and in the tests' Linux program.
; tests/backup_ref.py opens what this seals with the `cryptography` library, and tests/test_backup.py with known answers.
table BKC_K 0x428a2f98 0x71374491 0xb5c0fbcf 0xe9b5dba5 0x3956c25b 0x59f111f1 0x923f82a4 0xab1c5ed5 0xd807aa98 0x12835b01 0x243185be 0x550c7dc3 0x72be5d74 0x80deb1fe 0x9bdc06a7 0xc19bf174 0xe49b69c1 0xefbe4786 0x0fc19dc6 0x240ca1cc 0x2de92c6f 0x4a7484aa 0x5cb0a9dc 0x76f988da 0x983e5152 0xa831c66d 0xb00327c8 0xbf597fc7 0xc6e00bf3 0xd5a79147 0x06ca6351 0x14292967 0x27b70a85 0x2e1b2138 0x4d2c6dfc 0x53380d13 0x650a7354 0x766a0abb 0x81c2c92e 0x92722c85 0xa2bfe8a1 0xa81a664b 0xc24b8b70 0xc76c51a3 0xd192e819 0xd6990624 0xf40e3585 0x106aa070 0x19a4c116 0x1e376c08 0x2748774c 0x34b0bcb5 0x391c0cb3 0x4ed8aa4a 0x5b9cca4f 0x682e6ff3 0x748f82ee 0x78a5636f 0x84c87814 0x8cc70208 0x90befffa 0xa4506ceb 0xbef9a3f7 0xc67178f2
; BKC_SK the 64 constants, then word 64: they are there. BKC_SW the 64 words of a block
static BKC_SK 520
static BKC_SW 512
; ChaCha20: BKC_S what a block starts from (16 words of 32 bits), BKC_W the same while it is turned, BKC_O the block that comes out
static BKC_S 64
static BKC_W 64
static BKC_O 64
; Poly1305: words 0-4 r in pieces of 26 bits, 5-8 r1 to r4 times 5, 9-13 the sum, 14 and 15 what is added at the end
static BKC_P 128
; where the next sealing or opening reads and writes: 0 the byte of its input, 1 the byte of its output, 2 how many bytes; from
; byte 32 a block of 16 bytes being filled up, from byte 48 a tag
static BKC_T 64

; ---------------------------------------------------------------- SHA-256
; the block in bytes 64 to 127 of the sum c
fn bkc_sha_block c:buf
  k = static BKC_SK
  w = static BKC_SW
  if k.u64[64] == 0
    for i 0 64
      k.u64[i] = BKC_K(i)
    end
    k.u64[64] = 1
  end
  for i 0 16
    j = 64 + i * 4
    w.u64[i] = (c[j] << 24) | (c[j + 1] << 16) | (c[j + 2] << 8) | c[j + 3]
  end
  for i 16 64
    x = w.u64[i - 15]
    y = w.u64[i - 2]
    s0 = rotr32(x, 7) ^ rotr32(x, 18) ^ (x >> 3)
    s1 = rotr32(y, 17) ^ rotr32(y, 19) ^ (y >> 10)
    w.u64[i] = (w.u64[i - 16] + s0 + w.u64[i - 7] + s1) & 0xffffffff
  end
  a = c.u64[0]
  b = c.u64[1]
  cc = c.u64[2]
  d = c.u64[3]
  e = c.u64[4]
  f = c.u64[5]
  g = c.u64[6]
  h = c.u64[7]
  for i 0 64
    s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
    ch = (e & f) ^ ((e ^ 0xffffffff) & g)
    t1 = (h + s1 + ch + k.u64[i] + w.u64[i]) & 0xffffffff
    s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
    mj = (a & b) ^ (a & cc) ^ (b & cc)
    t2 = (s0 + mj) & 0xffffffff
    h = g
    g = f
    f = e
    e = (d + t1) & 0xffffffff
    d = cc
    cc = b
    b = a
    a = (t1 + t2) & 0xffffffff
  end
  c.u64[0] = (c.u64[0] + a) & 0xffffffff
  c.u64[1] = (c.u64[1] + b) & 0xffffffff
  c.u64[2] = (c.u64[2] + cc) & 0xffffffff
  c.u64[3] = (c.u64[3] + d) & 0xffffffff
  c.u64[4] = (c.u64[4] + e) & 0xffffffff
  c.u64[5] = (c.u64[5] + f) & 0xffffffff
  c.u64[6] = (c.u64[6] + g) & 0xffffffff
  c.u64[7] = (c.u64[7] + h) & 0xffffffff
endfn

; a sum c of 160 bytes: words 0-7 where it stands, bytes 64-127 the block being filled, word 16 bytes so far, 17 bytes in the block
fn bkc_sha_init c:buf
  c.u64[0] = 0x6a09e667
  c.u64[1] = 0xbb67ae85
  c.u64[2] = 0x3c6ef372
  c.u64[3] = 0xa54ff53a
  c.u64[4] = 0x510e527f
  c.u64[5] = 0x9b05688c
  c.u64[6] = 0x1f83d9ab
  c.u64[7] = 0x5be0cd19
  c.u64[16] = 0
  c.u64[17] = 0
endfn

; n bytes of src, from byte so on, into the sum
fn bkc_sha_add c:buf src:buf so:i64 n:i64
  fill = c.u64[17]
  c.u64[16] = c.u64[16] + n
  for i 0 n
    c[64 + fill] = src[so + i]
    fill += 1
    if fill == 64
      bkc_sha_block(c)
      fill = 0
    end
  end
  c.u64[17] = fill
endfn

; the 32 bytes of the sum to byte o of out. The sum is spent
fn bkc_sha_end c:buf out:buf o:i64
  fill = c.u64[17]
  bits = c.u64[16] * 8
  c[64 + fill] = 0x80
  fill += 1
  if fill > 56
    for i fill 64
      c[64 + i] = 0
    end
    bkc_sha_block(c)
    fill = 0
  end
  for i fill 56
    c[64 + i] = 0
  end
  for i 0 8
    c[120 + i] = (bits >> ((7 - i) * 8)) & 255
  end
  bkc_sha_block(c)
  for i 0 8
    v = c.u64[i]
    out[o + i * 4] = (v >> 24) & 255
    out[o + i * 4 + 1] = (v >> 16) & 255
    out[o + i * 4 + 2] = (v >> 8) & 255
    out[o + i * 4 + 3] = v & 255
  end
endfn

; ---------------------------------------------------------------- ChaCha20
fn bkc_qr a:i64 b:i64 c:i64 d:i64
  w = static BKC_W
  x = (w.u32[a] + w.u32[b]) & 0xffffffff
  z = rotr32(w.u32[d] ^ x, 16)
  y = (w.u32[c] + z) & 0xffffffff
  v = rotr32(w.u32[b] ^ y, 20)
  x = (x + v) & 0xffffffff
  z = rotr32(z ^ x, 24)
  y = (y + z) & 0xffffffff
  v = rotr32(v ^ y, 25)
  w.u32[a] = x
  w.u32[b] = v
  w.u32[c] = y
  w.u32[d] = z
endfn

fn bkc_rounds
  for r 0 10
    bkc_qr(0, 4, 8, 12)
    bkc_qr(1, 5, 9, 13)
    bkc_qr(2, 6, 10, 14)
    bkc_qr(3, 7, 11, 15)
    bkc_qr(0, 5, 10, 15)
    bkc_qr(1, 6, 11, 12)
    bkc_qr(2, 7, 8, 13)
    bkc_qr(3, 4, 9, 14)
  end
endfn

; the key is the 32 bytes at byte ko of k, the nonce the 12 bytes of nn
fn bkc_setup k:buf ko:i64 nn:buf
  s = static BKC_S
  s.u32[0] = 0x61707865
  s.u32[1] = 0x3320646e
  s.u32[2] = 0x79622d32
  s.u32[3] = 0x6b206574
  for i 0 8
    s.u32[4 + i] = k.u32[ko / 4 + i]
  end
  s.u32[12] = 0
  for i 0 3
    s.u32[13 + i] = nn.u32[i]
  end
endfn

; block number ctr of the stream into BKC_O
fn bkc_block ctr:i64
  s = static BKC_S
  w = static BKC_W
  o = static BKC_O
  s.u32[12] = ctr
  for i 0 8
    w.u64[i] = s.u64[i]
  end
  bkc_rounds()
  for i 0 16
    o.u32[i] = w.u32[i] + s.u32[i]
  end
endfn

; HChaCha20: the 32 bytes at byte ko of k and the 16 bytes at byte io of k give 32 bytes at byte oo of k
fn bkc_hchacha k:buf ko:i64 io:i64 oo:i64
  w = static BKC_W
  w.u32[0] = 0x61707865
  w.u32[1] = 0x3320646e
  w.u32[2] = 0x79622d32
  w.u32[3] = 0x6b206574
  for i 0 8
    w.u32[4 + i] = k.u32[ko / 4 + i]
  end
  for i 0 4
    w.u32[12 + i] = k.u32[io / 4 + i]
  end
  bkc_rounds()
  for i 0 4
    k.u32[oo / 4 + i] = w.u32[i]
    k.u32[oo / 4 + 4 + i] = w.u32[12 + i]
  end
  for i 0 8
    w.u64[i] = 0
  end
endfn

; where the next bkc_seal or bkc_open reads, where it writes, how many bytes
fn bkc_at so:i64 do:i64 n:i64
  t = static BKC_T
  t.u64[0] = so
  t.u64[1] = do
  t.u64[2] = n
endfn

; the stream from block 1 on over the bytes of src into dst
fn bkc_xor src:buf dst:buf
  t = static BKC_T
  o = static BKC_O
  so = t.u64[0]
  do = t.u64[1]
  n = t.u64[2]
  pos = 0
  ctr = 1
  while pos < n
    bkc_block(ctr)
    m = n - pos
    if m > 64
      m = 64
    end
    for i 0 m
      dst[do + pos + i] = src[so + pos + i] ^ o[i]
    end
    pos += 64
    ctr += 1
  end
endfn

; ---------------------------------------------------------------- Poly1305
; the key of the tag is block 0 of the stream
fn bkc_poly_key
  o = static BKC_O
  p = static BKC_P
  bkc_block(0)
  t0 = o.u32[0]
  t1 = o.u32[1]
  t2 = o.u32[2]
  t3 = o.u32[3]
  p.u64[0] = t0 & 0x3ffffff
  p.u64[1] = ((t0 >> 26) | (t1 << 6)) & 0x3ffff03
  p.u64[2] = ((t1 >> 20) | (t2 << 12)) & 0x3ffc0ff
  p.u64[3] = ((t2 >> 14) | (t3 << 18)) & 0x3f03fff
  p.u64[4] = (t3 >> 8) & 0x00fffff
  for i 1 5
    p.u64[4 + i] = p.u64[i] * 5
  end
  for i 9 14
    p.u64[i] = 0
  end
  p.u64[14] = o.u64[2]
  p.u64[15] = o.u64[3]
endfn

; 16 bytes, as two numbers with the low byte first, into the tag
fn bkc_poly_blk m0:i64 m1:i64
  p = static BKC_P
  h0 = p.u64[9] + (m0 & 0x3ffffff)
  h1 = p.u64[10] + ((m0 >> 26) & 0x3ffffff)
  h2 = p.u64[11] + (((m0 >> 52) | (m1 << 12)) & 0x3ffffff)
  h3 = p.u64[12] + ((m1 >> 14) & 0x3ffffff)
  h4 = p.u64[13] + ((m1 >> 40) | 0x1000000)
  d0 = h0 * p.u64[0] + h1 * p.u64[8] + h2 * p.u64[7] + h3 * p.u64[6] + h4 * p.u64[5]
  d1 = h0 * p.u64[1] + h1 * p.u64[0] + h2 * p.u64[8] + h3 * p.u64[7] + h4 * p.u64[6]
  d2 = h0 * p.u64[2] + h1 * p.u64[1] + h2 * p.u64[0] + h3 * p.u64[8] + h4 * p.u64[7]
  d3 = h0 * p.u64[3] + h1 * p.u64[2] + h2 * p.u64[1] + h3 * p.u64[0] + h4 * p.u64[8]
  d4 = h0 * p.u64[4] + h1 * p.u64[3] + h2 * p.u64[2] + h3 * p.u64[1] + h4 * p.u64[0]
  d1 += d0 >> 26
  d2 += d1 >> 26
  d3 += d2 >> 26
  d4 += d3 >> 26
  h0 = (d0 & 0x3ffffff) + (d4 >> 26) * 5
  h1 = (d1 & 0x3ffffff) + (h0 >> 26)
  p.u64[9] = h0 & 0x3ffffff
  p.u64[10] = h1
  p.u64[11] = d2 & 0x3ffffff
  p.u64[12] = d3 & 0x3ffffff
  p.u64[13] = d4 & 0x3ffffff
endfn

; n bytes of src from byte so on into the tag, filled up with zeros to whole blocks of 16
fn bkc_poly_add src:buf so:i64 n:i64
  t = static BKC_T
  pos = 0
  while pos < n
    m = n - pos
    if m >= 16
      m0 = 0
      m1 = 0
      for i 0 8
        m0 = m0 | (src[so + pos + i] << (i * 8))
        m1 = m1 | (src[so + pos + 8 + i] << (i * 8))
      end
      bkc_poly_blk(m0, m1)
    else
      t.u64[4] = 0
      t.u64[5] = 0
      for i 0 m
        t[32 + i] = src[so + pos + i]
      end
      bkc_poly_blk(t.u64[4], t.u64[5])
    end
    pos += 16
  end
endfn

; the 16 bytes of the tag to byte 48 of BKC_T
fn bkc_poly_end
  p = static BKC_P
  t = static BKC_T
  h0 = p.u64[9]
  h1 = p.u64[10]
  h2 = p.u64[11]
  h3 = p.u64[12]
  h4 = p.u64[13]
  h2 += h1 >> 26
  h1 = h1 & 0x3ffffff
  h3 += h2 >> 26
  h2 = h2 & 0x3ffffff
  h4 += h3 >> 26
  h3 = h3 & 0x3ffffff
  h0 += (h4 >> 26) * 5
  h4 = h4 & 0x3ffffff
  h1 += h0 >> 26
  h0 = h0 & 0x3ffffff
  ; the sum less 2^130 - 5, when that is not below zero
  g0 = h0 + 5
  g1 = h1 + (g0 >> 26)
  g0 = g0 & 0x3ffffff
  g2 = h2 + (g1 >> 26)
  g1 = g1 & 0x3ffffff
  g3 = h3 + (g2 >> 26)
  g2 = g2 & 0x3ffffff
  g4 = h4 + (g3 >> 26)
  g3 = g3 & 0x3ffffff
  if g4 >= 0x4000000
    h0 = g0
    h1 = g1
    h2 = g2
    h3 = g3
    h4 = g4 & 0x3ffffff
  end
  lo = h0 | (h1 << 26) | (h2 << 52)
  hi = (h2 >> 12) | (h3 << 14) | (h4 << 40)
  l2 = lo + p.u64[14]
  carry = 0
  if l2 u< lo
    carry = 1
  end
  t.u64[6] = l2
  t.u64[7] = hi + p.u64[15] + carry
  for i 0 16
    p.u64[i] = 0
  end
endfn

; the tag over the first an bytes of BKA and the n sealed bytes of ct from byte co on, as RFC 8439 puts them together
fn bkc_tag an:i64 ct:buf co:i64 n:i64
  a = static BKA
  bkc_poly_key()
  bkc_poly_add(a, 0, an)
  bkc_poly_add(ct, co, n)
  bkc_poly_blk(an, n)
  bkc_poly_end()
endfn
; bkc_poly_blk sets the bit above the 16 bytes itself, which every block of this use has

; Seal: the bytes bkc_at named, of src, under the key at byte ko of BKK, the nonce in BKN and the first an bytes of BKA,
; which are only vouched for, into dst, with the tag of 16 bytes behind them
fn bkc_seal ko:i64 an:i64 src:buf dst:buf
  t = static BKC_T
  nn = static BKN
  k = static BKK
  bkc_setup(k, ko, nn)
  bkc_xor(src, dst)
  do = t.u64[1]
  n = t.u64[2]
  bkc_tag(an, dst, do, n)
  for i 0 16
    dst[do + n + i] = t[48 + i]
  end
endfn

; Open: 1 and the clear bytes are in dst, or 0 when the tag behind the sealed bytes is not theirs, and dst is not written
fn bkc_open ko:i64 an:i64 src:buf dst:buf -> i64
  t = static BKC_T
  nn = static BKN
  k = static BKK
  bkc_setup(k, ko, nn)
  so = t.u64[0]
  n = t.u64[2]
  bkc_tag(an, src, so, n)
  diff = 0
  for i 0 16
    diff = diff | (src[so + n + i] ^ t[48 + i])
  end
  if diff != 0
    ret 0
  end
  bkc_xor(src, dst)
  ret 1
endfn
