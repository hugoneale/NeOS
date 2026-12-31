; media/vorbis.p: Ogg Vorbis for media/snd.p. Whole numbers only: what the file's code books hold is kept with 16 bits behind the point,
; a line of the spectrum and a sample with 24. Everything Vorbis I has but the floor curves of the first encoders of 2000 (floor type 0),
; which are refused: code books of all three kinds, floor 1, residues 0, 1 and 2, channels stored as a size and an angle, blocks of 64 to
; 8192, one to eight channels. The sines of the transform and of the windows are worked out here at the first file, by their series.
; A packet is at most 256 KiB (a longer one, such as a huge comment, is cut). Pages of other streams in the same file are passed over.
static VS 1024
static OSEG 256
static VPK 262160
; code books: 16 words each; the lengths of the one being read; the trees every book's codes are found in (two branches a node);
; what the first 8 bits of a code lead to; the values of the vectors
static VCBH 32768
static VLEN 1048576
static VAV 272
static VTR 4194304
static VFT 524288
static VMU 4194304
static VFL 786432
static VRS 270336
static VMP 307200
static VMD 1024
; what a floor read for each channel, and which of its points are used
static VY 16384
static VST 16384
static VCHL 64
static VDND 64
static VNOR 128
static VCLS 65792
; the second half of the last block of each channel
static VPREV 262144
static VWIN 65536
; a quarter of a sine wave in 16384 steps, 24 bits behind the point
static VTRG 131080
static VRE 16384
static VIM 16384
const O_NEXT 0
const O_SEG 1
const O_NSEG 2
const O_DPOS 3
const O_GRAN 4
const O_FLAGS 5
const O_SERIAL 6
const O_PAGE 7
const V_PLEN 9
const V_BIT 10
const V_EOP 11
; the packet was the last to end on its page: then the page says which frame the sound has reached
const V_PGEND 12
const V_PGRAN 13
const V_CH 16
const V_BS0 17
const V_BS1 18
const V_NBOOK 19
const V_NFLOOR 20
const V_NRES 21
const V_NMAP 22
const V_NMODE 23
const V_PREVLEN 24
const V_TRN 25
const V_MUN 26
const V_BOS 27
const V_READY 28
const V_PEND 29
const V_AUDIO 30
const B_DIMS 0
const B_ENT 1
const B_LOOK 2
const B_SEQ 3
const B_LV 4
const B_ROOT 5
const B_MU 6
const F_PARTS 0
const F_MULT 1
const F_RANGEB 2
const F_VALUES 3
const F_CLASS 8
const F_CDIM 40
const F_CSUB 56
const F_CMASTER 72
const F_SUBBOOK 88
const F_X 216
const VF_SORT 472
const F_LO 728
const F_HI 984
const F_SIZE 1536
const R_TYPE 0
const R_BEGIN 1
const R_END 2
const R_PSIZE 3
const R_CLASSES 4
const R_CBOOK 5
const R_BOOKS 8
const R_SIZE 528
const MP_SUBMAPS 0
const MP_STEPS 1
const MP_MAG 2
const MP_ANG 258
const MP_MUX 514
const MP_SFLOOR 522
const MP_SRES 538
const MP_SIZE 600

fn v_ilog n:i64 -> i64
  r = 0
  while n > 0
    r += 1
    n = n >> 1
  end
  ret r
endfn

; ---- sines ----
; the sine of x, 0 to a quarter turn, both with 30 bits behind the point
fn vt_series x:i64 -> i64
  x2 = (x * x) >> 30
  r = 0x40000000 - x2 / 210
  r = 0x40000000 - ((x2 * r) >> 30) / 156
  r = 0x40000000 - ((x2 * r) >> 30) / 110
  r = 0x40000000 - ((x2 * r) >> 30) / 72
  r = 0x40000000 - ((x2 * r) >> 30) / 42
  r = 0x40000000 - ((x2 * r) >> 30) / 20
  r = 0x40000000 - ((x2 * r) >> 30) / 6
  ret (x * r) >> 30
endfn

; the sine of a of 65536 parts of a turn, 24 bits behind the point
fn vt_sin a:i64 -> i64
  t = static VTRG
  a = a & 65535
  r = a & 16383
  q = a >> 14
  if q == 0
    ret t.u64[r]
  end
  if q == 1
    ret t.u64[16384 - r]
  end
  if q == 2
    ret 0 - t.u64[r]
  end
  ret 0 - t.u64[16384 - r]
endfn

fn vt_cos a:i64 -> i64
  ret vt_sin(a + 16384)
endfn

fn vt_init
  t = static VTRG
  ; pi with 30 bits behind the point
  for j 0 16385
    x = (3373259426 * j) >> 15
    t.u64[j] = (vt_series(x) + 32) >> 6
  end
endfn

; the window of a block of n samples: its rising half, n/2 values at o in VWIN
fn vt_window n:i64 o:i64
  w = static VWIN
  h = n / 2
  for i 0 h
    a = vt_sin((2 * i + 1) * 16384 / n)
    ; a quarter turn times the square of that
    x = (((a * a) >> 18) * 1686629713) >> 30
    w.u64[o + i] = (vt_series(x) + 32) >> 6
  end
endfn

; ---- Ogg: pages and the packets they carry ----
fn og_sync p:i64 e:i64 -> i64
  while p + 27 <= e
    if sn_u8(p) == 0x4f
      if sn_be(p, 4) == 0x4f676753
        ret p
      end
    end
    p += 1
  end
  ret -1
endfn

; the next page of this stream. 0: there is none
fn og_page -> i64
  s = static VS
  sg = static OSEG
  e = sn_get(SN_SIZE)
  for turn 0 1000000
    p = s.u64[O_NEXT]
    if p + 27 > e
      ret 0
    end
    if sn_be(p, 4) != 0x4f676753
      p = og_sync(p + 1, e)
      if p < 0
        s.u64[O_NEXT] = e
        ret 0
      end
    end
    nseg = sn_u8(p + 26)
    body = 0
    for i 0 nseg
      body += sn_u8(p + 27 + i)
    end
    s.u64[O_NEXT] = p + 27 + nseg + body
    if sn_le(p + 14, 4) == s.u64[O_SERIAL]
      for i 0 nseg
        sg[i] = sn_u8(p + 27 + i)
      end
      s.u64[O_PAGE] = p
      s.u64[O_SEG] = 0
      s.u64[O_NSEG] = nseg
      s.u64[O_DPOS] = p + 27 + nseg
      s.u64[O_GRAN] = sn_le(p + 6, 8)
      s.u64[O_FLAGS] = sn_u8(p + 5)
      ret 1
    end
  end
  ret 0
endfn

; the next packet into VPK. The answer is its length, -1 at the end of the stream
fn og_packet -> i64
  s = static VS
  sg = static OSEG
  pk = static VPK
  n = 0
  started = 0
  for turn 0 100000
    if s.u64[O_SEG] >= s.u64[O_NSEG]
      if og_page() == 0
        ret -1
      end
      cont = s.u64[O_FLAGS] & 1
      if started == 0
        if cont == 1
          ; the end of a packet whose start was not read: pass over it
          i = 0
          k = s.u64[O_NSEG]
          d = s.u64[O_DPOS]
          while i < k
            v = sg[i]
            d += v
            i += 1
            if v < 255
              break
            end
          end
          s.u64[O_SEG] = i
          s.u64[O_DPOS] = d
        end
      end
    else
      i = s.u64[O_SEG]
      v = sg[i]
      d = s.u64[O_DPOS]
      if n + v <= 262144
        for j 0 v
          pk[n + j] = sn_u8(d + j)
        end
        n += v
      end
      s.u64[O_SEG] = i + 1
      s.u64[O_DPOS] = d + v
      started = 1
      if v < 255
        last = 1
        k = s.u64[O_NSEG]
        j = i + 1
        while j < k
          if sg[j] < 255
            last = 0
          end
          j += 1
        end
        s.u64[V_PGEND] = last
        s.u64[V_PGRAN] = s.u64[O_GRAN]
        for j 0 8
          pk[n + j] = 0
        end
        s.u64[V_PLEN] = n
        s.u64[V_BIT] = 0
        s.u64[V_EOP] = 0
        ret n
      end
    end
  end
  ret -1
endfn

; the next n bits of the packet, the first one lowest; n up to 32. Past its end: 0, and V_EOP says so
fn vb n:i64 -> i64
  s = static VS
  pk = static VPK
  bit = s.u64[V_BIT]
  s.u64[V_BIT] = bit + n
  if bit + n > s.u64[V_PLEN] * 8
    s.u64[V_EOP] = 1
    ret 0
  end
  p = bit >> 3
  a = pk[p] | (pk[p + 1] << 8) | (pk[p + 2] << 16) | (pk[p + 3] << 24) | (pk[p + 4] << 32)
  ret (a >> (bit & 7)) & ((1 << n) - 1)
endfn

; ---- code books ----
; a number as Vorbis packs it (21 bits and a power of two), with 16 bits behind the point
fn v_float x:i64 -> i64
  m = x & 0x1fffff
  sh = ((x >> 21) & 1023) - 788 + 16
  v = 0
  if sh >= 0
    if sh > 20
      sh = 20
    end
    v = m << sh
  else
    if sh > -40
      v = m >> (0 - sh)
    end
  end
  if x >> 31 != 0
    v = 0 - v
  end
  ret v
endfn

fn vt_node -> i64
  s = static VS
  n = s.u64[V_TRN]
  if n >= 524287
    ret -1
  end
  s.u64[V_TRN] = n + 1
  t = static VTR
  t.u32[2 * n] = 0
  t.u32[2 * n + 1] = 0
  ret n
endfn

; put the code of z bits (the top bits of res) for entry sym into the tree at root. 0: done
fn vt_ins root:i64 res:i64 z:i64 sym:i64 -> i64
  t = static VTR
  cur = root
  for i 0 z
    k = 2 * cur + ((res >> (31 - i)) & 1)
    c = t.u32[k]
    if i == z - 1
      if c != 0
        ret 1
      end
      t.u32[k] = 0x80000000 | sym
    else
      if c == 0
        c = vt_node()
        if c < 0
          ret 1
        end
        t.u32[k] = c
      end
      if c & 0x80000000 != 0
        ret 1
      end
      cur = c
    end
  end
  ret 0
endfn

; the tree for the ent code lengths in VLEN: each entry takes the lowest code of its length that is still free. -1: they do not fit
fn vt_build ent:i64 -> i64
  ln = static VLEN
  av = static VAV
  for i 0 34
    av.u64[i] = 0
  end
  root = vt_node()
  if root < 0
    ret -1
  end
  first = 1
  for i 0 ent
    z = ln[i]
    if z != 0
      res = 0
      if first == 1
        first = 0
        for y 1 z+1
          av.u64[y] = 1 << (32 - y)
        end
      else
        z2 = z
        while z2 > 0
          if av.u64[z2] != 0
            break
          end
          z2 -= 1
        end
        if z2 == 0
          ret -1
        end
        res = av.u64[z2]
        av.u64[z2] = 0
        y = z
        while y > z2
          av.u64[y] = res + (1 << (32 - y))
          y -= 1
        end
      end
      if vt_ins(root, res, z, i) != 0
        ret -1
      end
    end
  end
  ret root
endfn

; where each run of 8 bits leads in book b's tree: an entry and its length (1 << 40), a node further down (2 << 40), or nowhere (0)
fn vt_fast b:i64 root:i64
  t = static VTR
  f = static VFT
  for pat 0 256
    cur = root
    e = 2 << 40
    for i 0 8
      c = t.u32[2 * cur + ((pat >> i) & 1)]
      if c == 0
        e = 0
        break
      end
      if c & 0x80000000 != 0
        e = (c & 0x7fffffff) | ((i + 1) << 32) | (1 << 40)
        break
      end
      cur = c
    end
    if e == 2 << 40
      e = e | cur
    end
    f.u64[b * 256 + pat] = e
  end
endfn

; the largest r with r to the power dims not above ent
fn v_lookup1 ent:i64 dims:i64 -> i64
  r = 0
  loop
    p = 1
    over = 0
    for i 0 dims
      p = p * (r + 1)
      if p > ent
        over = 1
        break
      end
    end
    if over == 1
      break
    end
    r += 1
    if r > ent
      break
    end
  end
  ret r
endfn

fn vs_book b:i64 -> i64
  s = static VS
  hd = static VCBH
  ln = static VLEN
  o = b * 16
  if vb(24) != 0x564342
    ret 1
  end
  dims = vb(16)
  ent = vb(24)
  if ent > 1048576
    ret 1
  end
  if vb(1) == 1
    cur = 0
    cl = vb(5) + 1
    while cur < ent
      n = vb(v_ilog(ent - cur))
      if cl >= 32
        ret 1
      end
      if cur + n > ent
        ret 1
      end
      for i 0 n
        ln[cur + i] = cl
      end
      cur += n
      cl += 1
    end
  else
    sparse = vb(1)
    for j 0 ent
      present = 1
      if sparse == 1
        present = vb(1)
      end
      v = 0
      if present == 1
        v = vb(5) + 1
        if v == 32
          ret 1
        end
      end
      ln[j] = v
    end
  end
  if s.u64[V_EOP] != 0
    ret 1
  end
  root = vt_build(ent)
  if root < 0
    ret 1
  end
  vt_fast(b, root)
  hd.u64[o + B_DIMS] = dims
  hd.u64[o + B_ENT] = ent
  hd.u64[o + B_ROOT] = root
  look = vb(4)
  if look > 2
    ret 1
  end
  hd.u64[o + B_LOOK] = look
  if look > 0
    mn = v_float(vb(32))
    dl = v_float(vb(32))
    bits = vb(4) + 1
    hd.u64[o + B_SEQ] = vb(1)
    lv = ent * dims
    if look == 1
      lv = v_lookup1(ent, dims)
    end
    if lv == 0
      ret 1
    end
    mo = s.u64[V_MUN]
    if mo + lv > 524288
      ret 1
    end
    s.u64[V_MUN] = mo + lv
    hd.u64[o + B_LV] = lv
    hd.u64[o + B_MU] = mo
    mu = static VMU
    for j 0 lv
      mu.u64[mo + j] = clamp(vb(bits) * dl + mn, -0x80000000, 0x80000000)
    end
  end
  ret s.u64[V_EOP]
endfn

; the next entry of book b in the packet; -1 when the packet has run out or the bits are no code
fn vc_scalar b:i64 -> i64
  s = static VS
  pk = static VPK
  f = static VFT
  bit = s.u64[V_BIT]
  lim = s.u64[V_PLEN] * 8
  p = bit >> 3
  a = ((pk[p] | (pk[p + 1] << 8)) >> (bit & 7)) & 255
  e = f.u64[b * 256 + a]
  k = e >> 40
  if k == 1
    bit += (e >> 32) & 255
    s.u64[V_BIT] = bit
    if bit > lim
      s.u64[V_EOP] = 1
      ret -1
    end
    ret e & 0xffffffff
  end
  if k == 2
    t = static VTR
    cur = e & 0xffffffff
    bit += 8
    for i 0 32
      if bit >= lim
        break
      end
      c = t.u32[2 * cur + ((pk[bit >> 3] >> (bit & 7)) & 1)]
      bit += 1
      if c == 0
        break
      end
      if c & 0x80000000 != 0
        s.u64[V_BIT] = bit
        ret c & 0x7fffffff
      end
      cur = c
    end
  end
  s.u64[V_BIT] = lim
  s.u64[V_EOP] = 1
  ret -1
endfn

; one vector of book b added to SNW: its first cnt values to at, at + step, ... 1: the packet has run out
fn vc_vec b:i64 at:i64 step:i64 cnt:i64 -> i64
  hd = static VCBH
  mu = static VMU
  w = static SNW
  o = b * 16
  e = vc_scalar(b)
  if e < 0
    ret 1
  end
  look = hd.u64[o + B_LOOK]
  if look == 0
    ret 1
  end
  mo = hd.u64[o + B_MU]
  seq = hd.u64[o + B_SEQ]
  last = 0
  if look == 1
    lv = hd.u64[o + B_LV]
    for j 0 cnt
      v = mu.u64[mo + e % lv] + last
      e = e / lv
      w.u64[at + j * step] = w.u64[at + j * step] + v
      if seq == 1
        last = v
      end
    end
  else
    mo += e * hd.u64[o + B_DIMS]
    for j 0 cnt
      v = mu.u64[mo + j] + last
      w.u64[at + j * step] = w.u64[at + j * step] + v
      if seq == 1
        last = v
      end
    end
  end
  ret 0
endfn

; the same for channels woven together: value pos goes to channel pos % nch of the list in VCHL
fn vc_vec2 b:i64 pos:i64 cnt:i64 nch:i64 -> i64
  hd = static VCBH
  mu = static VMU
  w = static SNW
  cl = static VCHL
  o = b * 16
  e = vc_scalar(b)
  if e < 0
    ret 1
  end
  look = hd.u64[o + B_LOOK]
  if look == 0
    ret 1
  end
  mo = hd.u64[o + B_MU]
  seq = hd.u64[o + B_SEQ]
  lv = hd.u64[o + B_LV]
  if look == 2
    mo += e * hd.u64[o + B_DIMS]
  end
  c = pos % nch
  i = pos / nch
  last = 0
  for j 0 cnt
    v = 0
    if look == 1
      v = mu.u64[mo + e % lv] + last
      e = e / lv
    else
      v = mu.u64[mo + j] + last
    end
    if seq == 1
      last = v
    end
    k = cl.u64[c] * 65536 + i
    w.u64[k] = w.u64[k] + v
    c += 1
    if c == nch
      c = 0
      i += 1
    end
  end
  ret 0
endfn

; ---- what the stream is made of ----
fn vs_floor i:i64 -> i64
  s = static VS
  fl = static VFL
  o = i * F_SIZE
  nb = s.u64[V_NBOOK]
  if vb(16) != 1
    ret 1
  end
  parts = vb(5)
  fl.u64[o + F_PARTS] = parts
  top = -1
  for j 0 parts
    c = vb(4)
    fl.u64[o + F_CLASS + j] = c
    top = imax(top, c)
  end
  for j 0 top+1
    fl.u64[o + F_CDIM + j] = vb(3) + 1
    sub = vb(2)
    fl.u64[o + F_CSUB + j] = sub
    if sub != 0
      m = vb(8)
      if m >= nb
        ret 1
      end
      fl.u64[o + F_CMASTER + j] = m
    end
    n = 1 << sub
    for k 0 n
      m = vb(8)
      if m > nb
        ret 1
      end
      fl.u64[o + F_SUBBOOK + j * 8 + k] = m
    end
  end
  fl.u64[o + F_MULT] = vb(2) + 1
  rb = vb(4)
  fl.u64[o + F_RANGEB] = rb
  fl.u64[o + F_X] = 0
  fl.u64[o + F_X + 1] = 1 << rb
  vals = 2
  for j 0 parts
    c = fl.u64[o + F_CLASS + j]
    n = fl.u64[o + F_CDIM + c]
    for k 0 n
      fl.u64[o + F_X + vals] = vb(rb)
      vals += 1
    end
  end
  fl.u64[o + F_VALUES] = vals
  if s.u64[V_EOP] != 0
    ret 1
  end
  ; the points in the order of their places, and for each the nearest earlier point below and above it
  for j 0 vals
    fl.u64[o + VF_SORT + j] = j
  end
  for j 1 vals
    k = j
    while k > 0
      a = fl.u64[o + VF_SORT + k - 1]
      b = fl.u64[o + VF_SORT + k]
      if fl.u64[o + F_X + a] <= fl.u64[o + F_X + b]
        break
      end
      fl.u64[o + VF_SORT + k - 1] = b
      fl.u64[o + VF_SORT + k] = a
      k -= 1
    end
  end
  for j 1 vals
    a = fl.u64[o + VF_SORT + j - 1]
    b = fl.u64[o + VF_SORT + j]
    if fl.u64[o + F_X + a] == fl.u64[o + F_X + b]
      ret 1
    end
  end
  for j 2 vals
    x = fl.u64[o + F_X + j]
    lo = 0
    hi = 1
    lx = -1
    hx = 0x10000
    for k 0 j
      v = fl.u64[o + F_X + k]
      if v < x
        if v > lx
          lx = v
          lo = k
        end
      else
        if v < hx
          hx = v
          hi = k
        end
      end
    end
    fl.u64[o + F_LO + j] = lo
    fl.u64[o + F_HI + j] = hi
  end
  ret 0
endfn

fn vs_residue i:i64 -> i64
  s = static VS
  rs = static VRS
  hd = static VCBH
  o = i * R_SIZE
  nb = s.u64[V_NBOOK]
  t = vb(16)
  if t > 2
    ret 1
  end
  rs.u64[o + R_TYPE] = t
  a = vb(24)
  b = vb(24)
  if b < a
    ret 1
  end
  rs.u64[o + R_BEGIN] = a
  rs.u64[o + R_END] = b
  rs.u64[o + R_PSIZE] = vb(24) + 1
  n = vb(6) + 1
  rs.u64[o + R_CLASSES] = n
  cb = vb(8)
  if cb >= nb
    ret 1
  end
  if hd.u64[cb * 16 + B_DIMS] == 0
    ret 1
  end
  rs.u64[o + R_CBOOK] = cb
  cas = static VDND
  for j 0 n
    lo = vb(3)
    hi = 0
    if vb(1) == 1
      hi = vb(5)
    end
    cas[j] = hi * 8 + lo
  end
  for j 0 n
    for k 0 8
      v = 0
      if cas[j] & (1 << k) != 0
        v = vb(8)
        if v >= nb
          ret 1
        end
        if hd.u64[v * 16 + B_DIMS] == 0
          ret 1
        end
        v += 1
      end
      rs.u64[o + R_BOOKS + j * 8 + k] = v
    end
  end
  ret s.u64[V_EOP]
endfn

fn vs_mapping i:i64 -> i64
  s = static VS
  mp = static VMP
  o = i * MP_SIZE
  ch = s.u64[V_CH]
  if vb(16) != 0
    ret 1
  end
  sub = 1
  if vb(1) == 1
    sub = vb(4) + 1
  end
  mp.u64[o + MP_SUBMAPS] = sub
  steps = 0
  if vb(1) == 1
    steps = vb(8) + 1
    bits = v_ilog(ch - 1)
    for k 0 steps
      a = vb(bits)
      b = vb(bits)
      if a >= ch
        ret 1
      end
      if b >= ch
        ret 1
      end
      if a == b
        ret 1
      end
      mp.u64[o + MP_MAG + k] = a
      mp.u64[o + MP_ANG + k] = b
    end
  end
  mp.u64[o + MP_STEPS] = steps
  if vb(2) != 0
    ret 1
  end
  for j 0 ch
    v = 0
    if sub > 1
      v = vb(4)
      if v >= sub
        ret 1
      end
    end
    mp.u64[o + MP_MUX + j] = v
  end
  for j 0 sub
    v = vb(8)
    a = vb(8)
    b = vb(8)
    if a >= s.u64[V_NFLOOR]
      ret 1
    end
    if b >= s.u64[V_NRES]
      ret 1
    end
    mp.u64[o + MP_SFLOOR + j] = a
    mp.u64[o + MP_SRES + j] = b
  end
  ret s.u64[V_EOP]
endfn

; the third packet of a stream: its code books, floors, residues, mappings and modes. 0: read
fn vs_setup -> i64
  s = static VS
  s.u64[V_TRN] = 1
  s.u64[V_MUN] = 0
  s.u64[V_BIT] = 56
  n = vb(8) + 1
  s.u64[V_NBOOK] = n
  for i 0 n
    if vs_book(i) != 0
      ret 1
    end
  end
  n = vb(6) + 1
  for i 0 n
    if vb(16) != 0
      ret 1
    end
  end
  n = vb(6) + 1
  s.u64[V_NFLOOR] = n
  for i 0 n
    if vs_floor(i) != 0
      ret 1
    end
  end
  n = vb(6) + 1
  s.u64[V_NRES] = n
  for i 0 n
    if vs_residue(i) != 0
      ret 1
    end
  end
  n = vb(6) + 1
  s.u64[V_NMAP] = n
  for i 0 n
    if vs_mapping(i) != 0
      ret 1
    end
  end
  n = vb(6) + 1
  s.u64[V_NMODE] = n
  md = static VMD
  for i 0 n
    md.u64[i * 2] = vb(1)
    a = vb(16)
    b = vb(16)
    m = vb(8)
    if a | b != 0
      ret 1
    end
    if m >= s.u64[V_NMAP]
      ret 1
    end
    md.u64[i * 2 + 1] = m
  end
  if vb(1) != 1
    ret 1
  end
  ret s.u64[V_EOP]
endfn

; ---- a block of sound ----
; what floor f says for channel c: 1 when the channel sounds in this block
fn vf_read f:i64 c:i64 -> i64
  s = static VS
  fl = static VFL
  yy = static VY
  st = static VST
  o = f * F_SIZE
  if vb(1) == 0
    ret 0
  end
  mult = fl.u64[o + F_MULT]
  range = 256
  if mult == 2
    range = 128
  end
  if mult == 3
    range = 86
  end
  if mult == 4
    range = 64
  end
  bits = v_ilog(range - 1)
  q = c * 256
  yy.u64[q] = vb(bits)
  yy.u64[q + 1] = vb(bits)
  k = 2
  parts = fl.u64[o + F_PARTS]
  for i 0 parts
    cls = fl.u64[o + F_CLASS + i]
    cdim = fl.u64[o + F_CDIM + cls]
    cbits = fl.u64[o + F_CSUB + cls]
    cval = 0
    if cbits > 0
      cval = vc_scalar(fl.u64[o + F_CMASTER + cls])
    end
    for j 0 cdim
      v = 0
      if cval >= 0
        b = fl.u64[o + F_SUBBOOK + cls * 8 + (cval & ((1 << cbits) - 1))]
        cval = cval >> cbits
        if b > 0
          v = vc_scalar(b - 1)
        end
      end
      if v < 0
        v = 0
      end
      yy.u64[q + k] = v
      k += 1
    end
  end
  if s.u64[V_EOP] != 0
    ret 0
  end
  ; each point is read as its distance from the line between its two neighbours
  st.u64[q] = 1
  st.u64[q + 1] = 1
  vals = fl.u64[o + F_VALUES]
  for i 2 vals
    lo = fl.u64[o + F_LO + i]
    hi = fl.u64[o + F_HI + i]
    x0 = fl.u64[o + F_X + lo]
    y0 = yy.u64[q + lo]
    dy = yy.u64[q + hi] - y0
    adx = fl.u64[o + F_X + hi] - x0
    off = imax(dy, 0 - dy) * (fl.u64[o + F_X + i] - x0) / adx
    pred = y0 + off
    if dy < 0
      pred = y0 - off
    end
    v = yy.u64[q + i]
    hroom = range - pred
    lroom = pred
    room = imin(hroom, lroom) * 2
    if v != 0
      st.u64[q + lo] = 1
      st.u64[q + hi] = 1
      st.u64[q + i] = 1
      if v >= room
        if hroom > lroom
          v = v - lroom + pred
        else
          v = pred - v + hroom - 1
        end
      else
        if v & 1 == 1
          v = pred - (v + 1) / 2
        else
          v = pred + v / 2
        end
      end
    else
      st.u64[q + i] = 0
      v = pred
    end
    yy.u64[q + i] = clamp(v, 0, range - 1)
  end
  ret 1
endfn

; lines x0 .. x1 of channel base: each times the loudness of a straight line from y0 to y1
fn vf_line base:i64 x0:i64 y0:i64 x1:i64 y1:i64 n:i64
  w = static SNW
  db = static VDB
  dy = y1 - y0
  adx = x1 - x0
  if adx <= 0
    ret
  end
  ady = imax(dy, 0 - dy)
  b = dy / adx
  sy = b + 1
  if dy < 0
    sy = b - 1
  end
  ady -= imax(b, 0 - b) * adx
  if x1 > n
    x1 = n
  end
  y = y0
  err = 0
  for x x0 x1
    if x > x0
      err += ady
      if err >= adx
        err -= adx
        y += sy
      else
        y += b
      end
    end
    w.u64[base + x] = sar(clamp(w.u64[base + x], -0x100000000, 0x100000000) * db.u64[clamp(y, 0, 255)], 22)
  end
endfn

; the spectrum of channel c: what the residue left, times the floor's curve
fn vf_curve f:i64 c:i64 n:i64
  fl = static VFL
  yy = static VY
  st = static VST
  o = f * F_SIZE
  q = c * 256
  mult = fl.u64[o + F_MULT]
  vals = fl.u64[o + F_VALUES]
  j = fl.u64[o + VF_SORT]
  lx = 0
  ly = yy.u64[q + j] * mult
  for i 1 vals
    j = fl.u64[o + VF_SORT + i]
    if st.u64[q + j] != 0
      hx = fl.u64[o + F_X + j]
      hy = yy.u64[q + j] * mult
      vf_line(c * 65536, lx, ly, hx, hy, n)
      lx = hx
      ly = hy
    end
  end
  if lx < n
    vf_line(c * 65536, lx, ly, n, ly, n)
  end
endfn

; one stretch of a residue: psz values from off, for the j-th channel of the list (kinds 0 and 1) or woven over all nch (kind 2)
fn vr_part b:i64 kind:i64 j:i64 off:i64 psz:i64 nch:i64 -> i64
  hd = static VCBH
  cl = static VCHL
  dims = hd.u64[b * 16 + B_DIMS]
  if kind == 0
    base = cl.u64[j] * 65536 + off
    step = psz / dims
    for k 0 step
      if vc_vec(b, base + k, step, dims) != 0
        ret 1
      end
    end
    ret 0
  end
  k = 0
  while k < psz
    n = imin(dims, psz - k)
    if kind == 1
      if vc_vec(b, cl.u64[j] * 65536 + off + k, 1, n) != 0
        ret 1
      end
    else
      if vc_vec2(b, off + k, n, nch) != 0
        ret 1
      end
    end
    k += dims
  end
  ret 0
endfn

; residue r for the nch channels listed in VCHL (VDND: 1 for a channel that stays silent), n lines each
fn vr_decode r:i64 nch:i64 n:i64
  s = static VS
  rs = static VRS
  hd = static VCBH
  cls = static VCLS
  dnd = static VDND
  o = r * R_SIZE
  kind = rs.u64[o + R_TYPE]
  rows = nch
  size = n
  cap = 8192
  if kind == 2
    ; one woven row; nothing to do when every channel is silent
    quiet = 1
    for j 0 nch
      if dnd.u64[j] == 0
        quiet = 0
      end
    end
    if quiet == 1
      ret
    end
    rows = 1
    size = n * nch
    cap = 65536
  end
  a = imin(rs.u64[o + R_BEGIN], size)
  b = imin(rs.u64[o + R_END], size)
  psz = rs.u64[o + R_PSIZE]
  parts = (b - a) / psz
  cb = rs.u64[o + R_CBOOK]
  cw = hd.u64[cb * 16 + B_DIMS]
  ncl = rs.u64[o + R_CLASSES]
  for pass 0 8
    pc = 0
    while pc < parts
      if pass == 0
        for j 0 rows
          live = 1
          if kind != 2
            live = 1 - dnd.u64[j]
          end
          if live == 1
            t = vc_scalar(cb)
            if t < 0
              ret
            end
            i = cw
            while i > 0
              i -= 1
              if pc + i < cap
                cls[j * 8192 + pc + i] = t % ncl
              end
              t = t / ncl
            end
          end
        end
      end
      i = 0
      while i < cw
        if pc >= parts
          break
        end
        for j 0 rows
          live = 1
          if kind != 2
            live = 1 - dnd.u64[j]
          end
          if live == 1
            v = rs.u64[o + R_BOOKS + cls[j * 8192 + imin(pc, cap - 1)] * 8 + pass]
            if v != 0
              if vr_part(v - 1, kind, j, a + pc * psz, psz, nch) != 0
                ret
              end
            end
          end
        end
        pc += 1
        i += 1
      end
    end
  end
endfn

; n/2 lines of channel c (SNW at c * 65536) to n samples (SNW at c * 65536 + 16384), by a transform of n/4 points
fn v_imdct c:i64 n:i64
  w = static SNW
  re = static VRE
  im = static VIM
  n2 = n / 2
  n4 = n / 4
  n8 = n / 8
  base = c * 65536
  sc = 8192 / n
  lg = v_ilog(n4) - 1
  for k 0 n4
    a = w.u64[base + 2 * k]
    b = w.u64[base + n2 - 1 - 2 * k]
    co = vt_cos((8 * k + 1) * sc)
    si = vt_sin((8 * k + 1) * sc)
    r = 0
    t = k
    for i 0 lg
      r = (r << 1) | (t & 1)
      t = t >> 1
    end
    re.u64[r] = sar(a * co + b * si, 24)
    im.u64[r] = sar(b * co - a * si, 24)
  end
  half = 1
  while half < n4
    step = 32768 / half
    for k 0 half
      wr = vt_cos(k * step)
      wi = 0 - vt_sin(k * step)
      i = k
      while i < n4
        j = i + half
        tr = sar(re.u64[j] * wr - im.u64[j] * wi, 24)
        ti = sar(re.u64[j] * wi + im.u64[j] * wr, 24)
        re.u64[j] = re.u64[i] - tr
        im.u64[j] = im.u64[i] - ti
        re.u64[i] = re.u64[i] + tr
        im.u64[i] = im.u64[i] + ti
        i += half * 2
      end
    end
    half = half * 2
  end
  for k 0 n4
    co = vt_cos((8 * k + 1) * sc)
    si = vt_sin((8 * k + 1) * sc)
    a = re.u64[k]
    b = im.u64[k]
    re.u64[k] = sar(a * co + b * si, 24)
    im.u64[k] = sar(b * co - a * si, 24)
  end
  y = base + 16384
  for m 0 n8
    a = re.u64[n8 + m]
    b = im.u64[n8 - 1 - m]
    w.u64[y + 2 * m] = a
    w.u64[y + 2 * m + 1] = 0 - b
    w.u64[y + n2 - 1 - 2 * m] = 0 - a
    w.u64[y + n2 - 2 - 2 * m] = b
    a = im.u64[n8 + m]
    b = re.u64[n8 - 1 - m]
    w.u64[y + n2 + 2 * m] = a
    w.u64[y + n2 + 2 * m + 1] = 0 - b
    w.u64[y + n - 1 - 2 * m] = a
    w.u64[y + n - 2 - 2 * m] = 0 - b
  end
endfn

; channels stored as a size and an angle back to two channels
fn v_uncouple m:i64 a:i64 n:i64
  w = static SNW
  m = m * 65536
  a = a * 65536
  for k 0 n
    x = w.u64[m + k]
    y = w.u64[a + k]
    if x > 0
      if y > 0
        w.u64[a + k] = x - y
      else
        w.u64[a + k] = x
        w.u64[m + k] = x + y
      end
    else
      if y > 0
        w.u64[a + k] = x + y
      else
        w.u64[a + k] = x
        w.u64[m + k] = x - y
      end
    end
  end
endfn

; the spectrum of every channel of a block of n samples, by mapping m
fn v_spectrum m:i64 n:i64
  s = static VS
  mp = static VMP
  w = static SNW
  cl = static VCHL
  dnd = static VDND
  nor = static VNOR
  o = m * MP_SIZE
  ch = s.u64[V_CH]
  n2 = n / 2
  for c 0 ch
    f = mp.u64[o + MP_SFLOOR + mp.u64[o + MP_MUX + c]]
    nor.u64[c] = 1 - vf_read(f, c)
    for i 0 n2
      w.u64[c * 65536 + i] = 0
    end
  end
  ; a pair of channels sounds when either does; which have a floor of their own is kept in the upper half of VNOR
  for c 0 ch
    nor.u64[8 + c] = nor.u64[c]
  end
  steps = mp.u64[o + MP_STEPS]
  for k 0 steps
    a = mp.u64[o + MP_MAG + k]
    b = mp.u64[o + MP_ANG + k]
    if nor.u64[a] * nor.u64[b] == 0
      nor.u64[a] = 0
      nor.u64[b] = 0
    end
  end
  subs = mp.u64[o + MP_SUBMAPS]
  for j 0 subs
    k = 0
    for c 0 ch
      if mp.u64[o + MP_MUX + c] == j
        cl.u64[k] = c
        dnd.u64[k] = nor.u64[c]
        k += 1
      end
    end
    if k > 0
      vr_decode(mp.u64[o + MP_SRES + j], k, n2)
    end
  end
  k = steps
  while k > 0
    k -= 1
    v_uncouple(mp.u64[o + MP_MAG + k], mp.u64[o + MP_ANG + k], n2)
  end
  for c 0 ch
    if nor.u64[8 + c] == 0
      vf_curve(mp.u64[o + MP_SFLOOR + mp.u64[o + MP_MUX + c]], c, n2)
    else
      for i 0 n2
        w.u64[c * 65536 + i] = 0
      end
    end
  end
endfn

; the next packet as sound: frames at the start of each channel's part of SNW, as numbers of 16 bits. -1: the stream has ended
fn ogv_block -> i64
  s = static VS
  w = static SNW
  md = static VMD
  pv = static VPREV
  win = static VWIN
  if og_packet() < 0
    ret -1
  end
  if vb(1) != 0
    ret 0
  end
  mode = vb(v_ilog(s.u64[V_NMODE] - 1))
  if mode >= s.u64[V_NMODE]
    ret 0
  end
  bs0 = s.u64[V_BS0]
  n = bs0
  ls = 0
  le = n / 2
  rs = n / 2
  rend = n
  if md.u64[mode * 2] == 1
    n = s.u64[V_BS1]
    le = n / 2
    rs = n / 2
    rend = n
    if vb(1) == 0
      ls = (n - bs0) / 4
      le = (n + bs0) / 4
    end
    if vb(1) == 0
      rs = (n * 3 - bs0) / 4
      rend = (n * 3 + bs0) / 4
    end
  end
  if s.u64[V_EOP] != 0
    ret 0
  end
  v_spectrum(md.u64[mode * 2 + 1], n)
  ch = s.u64[V_CH]
  prev = s.u64[V_PREVLEN]
  wo = 4096
  if prev * 2 == bs0
    wo = 0
  end
  for c 0 ch
    v_imdct(c, n)
    y = c * 65536 + 16384
    q = c * 4096
    for j 0 prev
      w.u64[y + ls + j] = sar(w.u64[y + ls + j] * win.u64[wo + j] + pv.u64[q + j] * win.u64[wo + prev - 1 - j], 24)
    end
    k = rend - rs
    for j 0 k
      pv.u64[q + j] = w.u64[y + rs + j]
    end
    if prev != 0
      k = rs - ls
      for j 0 k
        w.u64[c * 65536 + j] = clamp(sar(w.u64[y + ls + j] + 256, 9), -32768, 32767)
      end
    end
  end
  s.u64[V_PREVLEN] = rend - rs
  if prev == 0
    ret 0
  end
  ret rs - ls
endfn

; back to the first packet of sound
fn ogv_rewind
  s = static VS
  s.u64[O_NEXT] = s.u64[V_BOS]
  s.u64[O_SEG] = 0
  s.u64[O_NSEG] = 0
  s.u64[V_PREVLEN] = 0
  s.u64[V_PEND] = 0
  for i 0 3
    n = og_packet()
  end
  sn_set(SN_AT, 0)
endfn

fn ogv_next -> i64
  s = static VS
  n = s.u64[V_PEND]
  s.u64[V_PEND] = 0
  for turn 0 1000000
    if n > 0
      break
    end
    n = ogv_block()
    if n < 0
      ret 0
    end
  end
  at = sn_get(SN_AT)
  t = sn_get(SN_TOTAL)
  if t > 0
    if at + n > t
      n = t - at
    end
  end
  if n <= 0
    ret 0
  end
  sn_out(n, s.u64[V_CH], 16)
  sn_set(SN_AT, at + n)
  ret n
endfn

; the first page of this stream at p or after it that says which frame the sound has reached: its place, or -1; the frame in O_GRAN
fn og_find p:i64 e:i64 -> i64
  s = static VS
  for turn 0 100000
    p = og_sync(p, e)
    if p < 0
      ret -1
    end
    if sn_u8(p + 4) == 0
      if sn_le(p + 14, 4) == s.u64[O_SERIAL]
        g = sn_le(p + 6, 8)
        if g >= 0
          s.u64[O_GRAN] = g
          ret p
        end
      end
    end
    p += 1
  end
  ret -1
endfn

; go on from the block that holds frame f
fn ogv_seek f:i64 -> i64
  s = static VS
  e = sn_get(SN_SIZE)
  lo = s.u64[V_AUDIO]
  hi = e
  for turn 0 48
    if hi - lo < 200000
      break
    end
    mid = lo + (hi - lo) / 2
    p = og_find(mid, hi)
    if p < 0
      hi = mid
    else
      if s.u64[O_GRAN] <= f
        lo = p
      else
        hi = mid
      end
    end
  end
  ; walk the pages near it: the last that ends at or before f, and the page before that one
  p = imax(s.u64[V_AUDIO], lo - 140000)
  best = -1
  bestg = 0
  before = -1
  last = -1
  for turn 0 100000
    p = og_find(p, e)
    if p < 0
      break
    end
    if s.u64[O_GRAN] > f
      break
    end
    before = last
    last = p
    best = p
    bestg = s.u64[O_GRAN]
    p += 27
  end
  sn_set(SN_OVR, 0)
  if best < 0
    ogv_rewind()
  else
    if before < 0
      before = best
    end
    s.u64[O_NEXT] = before
    s.u64[O_SEG] = 0
    s.u64[O_NSEG] = 0
    s.u64[V_PREVLEN] = 0
    s.u64[V_PEND] = 0
    sn_set(SN_AT, 0)
    for turn 0 100000
      n = ogv_block()
      if n < 0
        break
      end
      if s.u64[V_PGEND] == 1
        if s.u64[V_PGRAN] >= bestg
          sn_set(SN_AT, s.u64[V_PGRAN])
          break
        end
      end
    end
  end
  ; blocks that end before f are passed over; the one that holds it waits for snd_next
  for turn 0 10000000
    n = ogv_block()
    if n < 0
      break
    end
    at = sn_get(SN_AT)
    if at + n > f
      s.u64[V_PEND] = n
      break
    end
    sn_set(SN_AT, at + n)
  end
  ret sn_get(SN_AT)
endfn

; 1 when VPK starts with the kind of header k and the word vorbis
fn ogv_head k:i64 -> i64
  pk = static VPK
  if pk[0] != k
    ret 0
  end
  if pk[1] | (pk[2] << 8) | (pk[3] << 16) | (pk[4] << 24) != 0x62726f76
    ret 0
  end
  if pk[5] | (pk[6] << 8) != 0x7369
    ret 0
  end
  ret 1
endfn

; the names in the second packet: each is lent to the window of the file for sn_comment to read
fn ogv_names n:i64
  s = static VS
  pk = static VPK
  d = static SNIN
  far = 1 << 40
  p = 7
  if p + 4 > n
    ret
  end
  p += 4 + (pk[p] | (pk[p + 1] << 8) | (pk[p + 2] << 16) | (pk[p + 3] << 24))
  if p + 4 > n
    ret
  end
  cnt = pk[p] | (pk[p + 1] << 8) | (pk[p + 2] << 16) | (pk[p + 3] << 24)
  p += 4
  for i 0 cnt
    if p + 4 > n
      break
    end
    k = pk[p] | (pk[p + 1] << 8) | (pk[p + 2] << 16) | (pk[p + 3] << 24)
    p += 4
    if p + k > n
      break
    end
    m = imin(k, 512)
    for j 0 m
      d[j] = pk[p + j]
    end
    sn_set(SN_WOFF, far)
    sn_set(SN_WLEN, m)
    sn_comment(far, m)
    p += k
  end
  sn_set(SN_WLEN, 0)
  sn_set(SN_WOFF, 0)
endfn

fn ogv_open base:i64 -> i64
  s = static VS
  pk = static VPK
  ready = s.u64[V_READY]
  for i 0 64
    s.u64[i] = 0
  end
  if ready == 0
    vt_init()
    vorbis_tables()
  end
  s.u64[V_READY] = 1
  e = sn_get(SN_SIZE)
  ; the stream whose first packet says vorbis, among the streams that start the file
  p = base
  found = 0
  for turn 0 64
    if p + 28 > e
      break
    end
    if sn_be(p, 4) != 0x4f676753
      break
    end
    if sn_u8(p + 5) & 2 == 0
      break
    end
    nseg = sn_u8(p + 26)
    body = 0
    for i 0 nseg
      body += sn_u8(p + 27 + i)
    end
    d = p + 27 + nseg
    if sn_u8(d) == 1
      if sn_be(d + 1, 6) == 0x766f72626973
        found = 1
        break
      end
    end
    p = d + body
  end
  if found == 0
    ret 0
  end
  s.u64[O_SERIAL] = sn_le(p + 14, 4)
  s.u64[O_NEXT] = p
  s.u64[V_BOS] = p
  n = og_packet()
  if n < 30
    ret 0
  end
  if ogv_head(1) == 0
    ret 0
  end
  ch = pk[11]
  rate = pk[12] | (pk[13] << 8) | (pk[14] << 16) | (pk[15] << 24)
  b0 = pk[28] & 15
  b1 = pk[28] >> 4
  if ch < 1
    ret 0
  end
  if ch > 8
    ret 0
  end
  if rate < 1000
    ret 0
  end
  if b0 < 6
    ret 0
  end
  if b1 > 13
    ret 0
  end
  if b0 > b1
    ret 0
  end
  s.u64[V_CH] = ch
  s.u64[V_BS0] = 1 << b0
  s.u64[V_BS1] = 1 << b1
  n = og_packet()
  if n < 7
    ret 0
  end
  if ogv_head(3) == 0
    ret 0
  end
  ogv_names(n)
  n = og_packet()
  if n < 7
    ret 0
  end
  if ogv_head(5) == 0
    ret 0
  end
  if vs_setup() != 0
    ret 0
  end
  s.u64[V_AUDIO] = s.u64[O_NEXT]
  vt_window(1 << b0, 0)
  vt_window(1 << b1, 4096)
  ; the last page says how long the sound is
  total = 0
  p = imax(s.u64[V_AUDIO], e - 140000)
  for turn 0 100000
    p = og_find(p, e)
    if p < 0
      break
    end
    total = s.u64[O_GRAN]
    p += 27
  end
  sn_set(SN_OVR, 0)
  sn_set(SN_RATE, rate)
  sn_set(SN_BITS, 16)
  sn_layout(ch, 1)
  sn_set(SN_TOTAL, total)
  sn_set(SN_DATA, s.u64[V_AUDIO])
  sn_set(SN_END, e)
  ogv_rewind()
  ret SK_OGG
endfn
