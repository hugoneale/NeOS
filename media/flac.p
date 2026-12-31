; media/flac.p: FLAC for media/snd.p. Every kind of block the format has (constant, verbatim, the five fixed predictors, linear prediction
; up to order 32, Rice codes of both widths with their escape), 4 to 32 bits a sample, one to eight channels, the three ways two channels
; are stored as a sum and a difference. The checksum of every block is checked: a damaged block is heard as silence, and after one the
; decoder looks for the next block that begins properly.
static FLS 512
; the checksum tables: 16 bits for a block, 8 for its heading
static FLT 512
static FLT8 256
; the weights of a predictor
static FLKS 256
; what the file says about itself
const FL_MINBS 0
const FL_MAXBS 1
const FL_BPS 2
const FL_CH 3
; reading bits: those waiting, how many, the next byte's place, the checksum so far
const FL_BB 4
const FL_BN 5
const FLK_P 6
const FL_CRC 7
; the block whose heading was read: its samples, the number of its first, how its channels are stored, its bits
const FL_BS 8
const FL_NUM 9
const FL_ASG 10
const FL_FBPS 11

fn fl_get i:i64 -> i64
  s = static FLS
  ret s.u64[i]
endfn

fn fl_tables
  t = static FLT
  u = static FLT8
  for i 0 256
    c = i << 8
    d = i
    for k 0 8
      c = c << 1
      if c & 0x10000 != 0
        c = c ^ 0x18005
      end
      d = d << 1
      if d & 0x100 != 0
        d = d ^ 0x107
      end
    end
    t.u16[i] = c & 0xffff
    u[i] = d & 0xff
  end
endfn

fn fl_byte -> i64
  s = static FLS
  t = static FLT
  p = s.u64[FLK_P]
  s.u64[FLK_P] = p + 1
  b = sn_u8(p)
  c = s.u64[FL_CRC]
  s.u64[FL_CRC] = ((c << 8) & 0xffff) ^ t.u16[(c >> 8) ^ b]
  ret b
endfn

; the next n bits, n up to 32, the first one highest
fn fl_bits n:i64 -> i64
  s = static FLS
  bb = s.u64[FL_BB]
  bn = s.u64[FL_BN]
  while bn < n
    bb = (bb << 8) | fl_byte()
    bn += 8
  end
  bn -= n
  s.u64[FL_BB] = bb
  s.u64[FL_BN] = bn
  ret (bb >> bn) & ((1 << n) - 1)
endfn

; n bits as a number with a sign, n up to 33
fn fl_sbits n:i64 -> i64
  if n == 0
    ret 0
  end
  v = 0
  if n > 32
    v = fl_bits(n - 32) << 32
    v = v | fl_bits(32)
  else
    v = fl_bits(n)
  end
  m = 1 << (n - 1)
  ret (v ^ m) - m
endfn

; how many 0 bits stand before the next 1 bit
fn fl_unary -> i64
  s = static FLS
  q = 0
  loop
    bn = s.u64[FL_BN]
    if bn == 0
      s.u64[FL_BB] = fl_byte()
      s.u64[FL_BN] = 8
      if sn_get(SN_OVR) != 0
        ret q
      end
      bn = 8
    end
    bb = s.u64[FL_BB] & ((1 << bn) - 1)
    if bb == 0
      q += bn
      s.u64[FL_BN] = 0
    else
      loop
        bn -= 1
        if (bb >> bn) & 1 != 0
          break
        end
        q += 1
      end
      s.u64[FL_BN] = bn
      ret q
    end
  end
  ret q
endfn

; what is left after prediction, for samples order .. bs of channel ch. 0: read
fn fl_resid ch:i64 order:i64 bs:i64 -> i64
  w = static SNW
  m = fl_bits(2)
  if m > 1
    ret 1
  end
  pb = 4 + m
  po = fl_bits(4)
  each = bs >> po
  if each << po != bs
    ret 1
  end
  if each < order
    ret 1
  end
  i = ch * 65536 + order
  np = 1 << po
  for part 0 np
    cnt = each
    if part == 0
      cnt -= order
    end
    k = fl_bits(pb)
    if k == (1 << pb) - 1
      nb = fl_bits(5)
      for j 0 cnt
        w.u64[i] = fl_sbits(nb)
        i += 1
      end
    else
      for j 0 cnt
        q = fl_unary()
        u = (q << k) | fl_bits(k)
        w.u64[i] = (u >> 1) ^ (0 - (u & 1))
        i += 1
      end
    end
    if sn_get(SN_OVR) != 0
      ret 1
    end
  end
  ret 0
endfn

; add the prediction back: each sample is what was left plus the weighted sum of the order samples before it, shifted
fn fl_predict ch:i64 order:i64 bs:i64 shift:i64
  w = static SNW
  c = static FLKS
  base = ch * 65536
  for i order bs
    a = 0
    k = base + i - 1
    for j 0 order
      a += c.u64[j] * w.u64[k - j]
    end
    w.u64[base + i] = w.u64[base + i] + sar(a, shift)
  end
endfn

; one channel of a block, bps bits a sample. 0: read
fn fl_sub ch:i64 bps:i64 bs:i64 -> i64
  w = static SNW
  c = static FLKS
  if fl_bits(1) != 0
    ret 1
  end
  t = fl_bits(6)
  wasted = 0
  if fl_bits(1) != 0
    wasted = fl_unary() + 1
    if wasted >= bps
      ret 1
    end
    bps -= wasted
  end
  base = ch * 65536
  rc = 1
  if t == 0
    v = fl_sbits(bps)
    for i 0 bs
      w.u64[base + i] = v
    end
    rc = 0
  end
  if t == 1
    for i 0 bs
      w.u64[base + i] = fl_sbits(bps)
    end
    rc = 0
  end
  if t >= 8
    if t <= 12
      order = t - 8
      if order > bs
        ret 1
      end
      for i 0 order
        w.u64[base + i] = fl_sbits(bps)
      end
      rc = fl_resid(ch, order, bs)
      if rc == 0
        c.u64[0] = order
        c.u64[1] = 0 - (order * (order - 1)) / 2
        c.u64[2] = 0
        c.u64[3] = 0
        if order == 3
          c.u64[2] = 1
        end
        if order == 4
          c.u64[2] = 4
          c.u64[3] = -1
        end
        fl_predict(ch, order, bs, 0)
      end
    end
  end
  if t >= 32
    order = t - 31
    if order > bs
      ret 1
    end
    for i 0 order
      w.u64[base + i] = fl_sbits(bps)
    end
    prec = fl_bits(4) + 1
    if prec == 16
      ret 1
    end
    shift = fl_sbits(5)
    if shift < 0
      ret 1
    end
    for i 0 order
      c.u64[i] = fl_sbits(prec)
    end
    rc = fl_resid(ch, order, bs)
    if rc == 0
      fl_predict(ch, order, bs, shift)
    end
  end
  if rc == 0
    if wasted > 0
      for i 0 bs
        w.u64[base + i] = w.u64[base + i] << wasted
      end
    end
  end
  ret rc
endfn

; the heading of a block at p. 1: it is one (its own checksum agrees), and the bits after it are next to be read
fn fl_head p:i64 -> i64
  s = static FLS
  s.u64[FLK_P] = p
  s.u64[FL_BB] = 0
  s.u64[FL_BN] = 0
  s.u64[FL_CRC] = 0
  if fl_bits(15) != 0x7ffc
    ret 0
  end
  fixed = 1 - fl_bits(1)
  bc = fl_bits(4)
  rc = fl_bits(4)
  asg = fl_bits(4)
  sc = fl_bits(3)
  if fl_bits(1) != 0
    ret 0
  end
  if bc == 0
    ret 0
  end
  if rc == 15
    ret 0
  end
  if asg > 10
    ret 0
  end
  if sc == 3
    ret 0
  end
  ; the number of the block, or of its first sample: written like a UTF-8 character of up to seven bytes
  b = fl_bits(8)
  num = b
  more = 0
  if b >= 0x80
    if b < 0xc0
      ret 0
    end
    if b == 0xff
      ret 0
    end
    m = 0x40
    while b & m != 0
      more += 1
      m = m >> 1
    end
    num = b & (m - 1)
    for i 0 more
      b = fl_bits(8)
      if b & 0xc0 != 0x80
        ret 0
      end
      num = (num << 6) | (b & 63)
    end
  end
  bs = 0
  if bc == 1
    bs = 192
  end
  if bc >= 2
    if bc <= 5
      bs = 576 << (bc - 2)
    end
  end
  if bc == 6
    bs = fl_bits(8) + 1
  end
  if bc == 7
    bs = fl_bits(16) + 1
  end
  if bc >= 8
    bs = 256 << (bc - 8)
  end
  if rc == 12
    b = fl_bits(8)
  end
  if rc >= 13
    b = fl_bits(16)
  end
  bps = s.u64[FL_BPS]
  if sc == 1
    bps = 8
  end
  if sc == 2
    bps = 12
  end
  if sc >= 4
    bps = 16 + (sc - 4) * 4
    if sc == 7
      bps = 32
    end
  end
  ch = asg + 1
  if asg >= 8
    ch = 2
  end
  if ch != s.u64[FL_CH]
    ret 0
  end
  if bps != s.u64[FL_BPS]
    ret 0
  end
  if bs > 65535
    ret 0
  end
  ; the checksum of the heading
  u = static FLT8
  e = s.u64[FLK_P]
  c = 0
  q = p
  while q < e
    c = u[c ^ sn_u8(q)]
    q += 1
  end
  if fl_bits(8) != c
    ret 0
  end
  if sn_get(SN_OVR) != 0
    ret 0
  end
  if fixed == 1
    num = num * s.u64[FL_MINBS]
  end
  s.u64[FL_BS] = bs
  s.u64[FL_NUM] = num
  s.u64[FL_ASG] = asg
  s.u64[FL_FBPS] = bps
  ret 1
endfn

; the first block that begins at p or after it and before e: its place, or -1
fn fl_find p:i64 e:i64 -> i64
  while p + 6 <= e
    if sn_u8(p) == 0xff
      if sn_u8(p + 1) & 0xfe == 0xf8
        if fl_head(p) == 1
          ret p
        end
        sn_set(SN_OVR, 0)
      end
    end
    p += 1
  end
  ret -1
endfn

; the samples of the block whose heading was just read. 0: sound, 1: damaged (and silence stands in SNW)
fn fl_body -> i64
  s = static FLS
  w = static SNW
  bs = s.u64[FL_BS]
  asg = s.u64[FL_ASG]
  bps = s.u64[FL_FBPS]
  ch = s.u64[FL_CH]
  bad = 0
  for c 0 ch
    b = bps
    if asg == 8
      b += c
    end
    if asg == 9
      b += 1 - c
    end
    if asg == 10
      b += c
    end
    if bad == 0
      bad = fl_sub(c, b, bs)
    end
  end
  if bad == 0
    s.u64[FL_BN] = 0
    c = s.u64[FL_CRC]
    if fl_bits(16) != c
      bad = 1
    end
    if sn_get(SN_OVR) != 0
      bad = 1
    end
  end
  if bad != 0
    for c 0 ch
      for i 0 bs
        w.u64[c * 65536 + i] = 0
      end
    end
    ret 1
  end
  if asg == 8
    for i 0 bs
      w.u64[65536 + i] = w.u64[i] - w.u64[65536 + i]
    end
  end
  if asg == 9
    for i 0 bs
      w.u64[i] = w.u64[i] + w.u64[65536 + i]
    end
  end
  if asg == 10
    for i 0 bs
      d = w.u64[65536 + i]
      m = (w.u64[i] << 1) | (d & 1)
      w.u64[i] = sar(m + d, 1)
      w.u64[65536 + i] = sar(m - d, 1)
    end
  end
  ret 0
endfn

fn fl_next -> i64
  s = static FLS
  e = sn_get(SN_END)
  sn_set(SN_OVR, 0)
  p = fl_find(sn_get(SN_POS), e)
  if p < 0
    sn_set(SN_POS, e)
    ret 0
  end
  bs = s.u64[FL_BS]
  bad = fl_body()
  if bad == 0
    sn_set(SN_POS, s.u64[FLK_P])
  else
    ; what follows a damaged block is found by looking, a little further on
    sn_set(SN_POS, p + 2)
  end
  at = s.u64[FL_NUM]
  n = bs
  t = sn_get(SN_TOTAL)
  if t > 0
    if at + n > t
      n = t - at
      if n <= 0
        sn_set(SN_POS, e)
        ret 0
      end
    end
  end
  sn_out(n, s.u64[FL_CH], s.u64[FL_FBPS])
  sn_set(SN_AT, at + n)
  ret n
endfn

; the block that holds frame f: halve the file until what is left is small, then walk
fn fl_seek f:i64 -> i64
  s = static FLS
  lo = sn_get(SN_DATA)
  hi = sn_get(SN_END)
  at = 0
  for turn 0 40
    if hi - lo < 65536
      break
    end
    mid = lo + (hi - lo) / 2
    sn_set(SN_OVR, 0)
    p = fl_find(mid, hi)
    if p < 0
      hi = mid
    else
      if s.u64[FL_NUM] <= f
        lo = p
        at = s.u64[FL_NUM]
      else
        hi = mid
      end
    end
  end
  for turn 0 4096
    sn_set(SN_OVR, 0)
    p = fl_find(lo, hi + 65536)
    if p < 0
      break
    end
    lo = p
    at = s.u64[FL_NUM]
    if at + s.u64[FL_BS] > f
      break
    end
    if fl_body() != 0
      break
    end
    lo = s.u64[FLK_P]
  end
  sn_set(SN_OVR, 0)
  sn_set(SN_POS, lo)
  sn_set(SN_AT, at)
  ret at
endfn

fn fl_open base:i64 -> i64
  s = static FLS
  for i 0 64
    s.u64[i] = 0
  end
  fl_tables()
  size = sn_get(SN_SIZE)
  p = base + 4
  have = 0
  for turn 0 1024
    if p + 4 > size
      ret 0
    end
    h = sn_u8(p)
    n = sn_be(p + 1, 3)
    p += 4
    t = h & 127
    if t == 0
      if n < 34
        ret 0
      end
      s.u64[FL_MINBS] = sn_be(p, 2)
      s.u64[FL_MAXBS] = sn_be(p + 2, 2)
      v = sn_be(p + 10, 8)
      sn_set(SN_RATE, v >> 44)
      s.u64[FL_CH] = ((v >> 41) & 7) + 1
      s.u64[FL_BPS] = ((v >> 36) & 31) + 1
      sn_set(SN_TOTAL, v & 0xfffffffff)
      have = 1
    end
    if t == 4
      q = p + 4 + sn_le(p, 4)
      e = p + n
      if q + 4 <= e
        cnt = sn_le(q, 4)
        q += 4
        for i 0 cnt
          if q + 4 > e
            break
          end
          k = sn_le(q, 4)
          q += 4
          if q + k > e
            break
          end
          sn_comment(q, k)
          q += k
        end
      end
    end
    if t == 6
      if sn_get(SN_ARTN) == 0
        q = p + 4
        q += 4 + sn_be(q, 4)
        q += 4 + sn_be(q, 4)
        q += 16
        k = sn_be(q, 4)
        if q + 4 + k <= p + n
          sn_set(SN_ART, q + 4)
          sn_set(SN_ARTN, k)
        end
      end
    end
    p += n
    if h & 0x80 != 0
      break
    end
  end
  if have == 0
    ret 0
  end
  if sn_get(SN_RATE) < 1000
    ret 0
  end
  if s.u64[FL_BPS] < 4
    ret 0
  end
  if p >= size
    ret 0
  end
  sn_layout(s.u64[FL_CH], 0)
  sn_set(SN_BITS, s.u64[FL_BPS])
  sn_set(SN_DATA, p)
  sn_set(SN_END, size)
  sn_set(SN_POS, p)
  ret SK_FLAC
endfn
