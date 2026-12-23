; T3: ChaCha20 (RFC 8439), Poly1305 and the ChaCha20-Poly1305 AEAD used by TLS 1.3 records.
static AECX 64
static AECK 64
static CCM 17664
static CCD 64

fn ccqr x:buf a:i64 b:i64 c:i64 d:i64
  va = ld32 x a
  vb = ld32 x b
  vc = ld32 x c
  vd = ld32 x d
  va = add va vb
  va = and va 0xffffffff
  vd = xor vd va
  vd = rotl32 vd 16
  vc = add vc vd
  vc = and vc 0xffffffff
  vb = xor vb vc
  vb = rotl32 vb 12
  va = add va vb
  va = and va 0xffffffff
  vd = xor vd va
  vd = rotl32 vd 8
  vc = add vc vd
  vc = and vc 0xffffffff
  vb = xor vb vc
  vb = rotl32 vb 7
  st32 x a va
  st32 x b vb
  st32 x c vc
  st32 x d vd
endfn

fn le32 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 4
  v = ld32 w 0
  ret v
endfn

; one 64-byte keystream block for key (32 bytes), nonce (12 bytes) and a block counter, written to out
fn cc_block key:i64 nonce:i64 ctr:i64 out:i64 !hw
  s = static AECK
  x = static AECX
  st32 s 0 0x61707865
  st32 s 1 0x3320646e
  st32 s 2 0x79622d32
  st32 s 3 0x6b206574
  for i 0 8
    o = shl i 2
    v = call le32 key o
    j = add i 4
    st32 s j v
  end
  st32 s 12 ctr
  for i 0 3
    o = shl i 2
    v = call le32 nonce o
    j = add i 13
    st32 s j v
  end
  for i 0 16
    v = ld32 s i
    st32 x i v
  end
  for r 0 10
    call ccqr x 0 4 8 12
    call ccqr x 1 5 9 13
    call ccqr x 2 6 10 14
    call ccqr x 3 7 11 15
    call ccqr x 0 5 10 15
    call ccqr x 1 6 11 12
    call ccqr x 2 7 8 13
    call ccqr x 3 4 9 14
  end
  wo = phys out 64
  for i 0 16
    a = ld32 x i
    b = ld32 s i
    a = add a b
    a = and a 0xffffffff
    st32 wo i a
  end
endfn

; xor n bytes at src with the keystream starting at block counter ctr, to dst
fn cc_xor key:i64 nonce:i64 ctr:i64 src:i64 dst:i64 n:i64 !hw
  d = static CCD
  da = addr d
  ws = phys src n
  wd = phys dst n
  pos = 0
  c = ctr
  while ult pos n
    call cc_block key nonce c da
    left = sub n pos
    if ugt left 64
      left = 64
    end
    for i 0 left
      k = add pos i
      a = ld8 ws k
      b = ld8 d i
      a = xor a b
      st8 wd k a
    end
    pos = add pos 64
    c = add c 1
  end
endfn

; ---- Poly1305 (26-bit limbs) ----
static PSTA 128
; PSTA words: 0-4 r, 5-8 5*r1..5*r4, 10-14 accumulator h

fn poly_block st:buf blk:i64 hib:i64 !hw
  t0 = call le32 blk 0
  t1 = call le32 blk 3
  t2 = call le32 blk 6
  t3 = call le32 blk 9
  t4 = call le32 blk 12
  h0 = ld64 st 10
  h1 = ld64 st 11
  h2 = ld64 st 12
  h3 = ld64 st 13
  h4 = ld64 st 14
  t0 = and t0 0x3ffffff
  h0 = add h0 t0
  t1 = shr t1 2
  t1 = and t1 0x3ffffff
  h1 = add h1 t1
  t2 = shr t2 4
  t2 = and t2 0x3ffffff
  h2 = add h2 t2
  t3 = shr t3 6
  t3 = and t3 0x3ffffff
  h3 = add h3 t3
  t4 = shr t4 8
  t4 = or t4 hib
  h4 = add h4 t4
  r0 = ld64 st 0
  r1 = ld64 st 1
  r2 = ld64 st 2
  r3 = ld64 st 3
  r4 = ld64 st 4
  s1 = ld64 st 6
  s2 = ld64 st 7
  s3 = ld64 st 8
  s4 = ld64 st 9
  d0 = mul h0 r0
  x = mul h1 s4
  d0 = add d0 x
  x = mul h2 s3
  d0 = add d0 x
  x = mul h3 s2
  d0 = add d0 x
  x = mul h4 s1
  d0 = add d0 x
  d1 = mul h0 r1
  x = mul h1 r0
  d1 = add d1 x
  x = mul h2 s4
  d1 = add d1 x
  x = mul h3 s3
  d1 = add d1 x
  x = mul h4 s2
  d1 = add d1 x
  d2 = mul h0 r2
  x = mul h1 r1
  d2 = add d2 x
  x = mul h2 r0
  d2 = add d2 x
  x = mul h3 s4
  d2 = add d2 x
  x = mul h4 s3
  d2 = add d2 x
  d3 = mul h0 r3
  x = mul h1 r2
  d3 = add d3 x
  x = mul h2 r1
  d3 = add d3 x
  x = mul h3 r0
  d3 = add d3 x
  x = mul h4 s4
  d3 = add d3 x
  d4 = mul h0 r4
  x = mul h1 r3
  d4 = add d4 x
  x = mul h2 r2
  d4 = add d4 x
  x = mul h3 r1
  d4 = add d4 x
  x = mul h4 r0
  d4 = add d4 x
  c = shr d0 26
  h0 = and d0 0x3ffffff
  d1 = add d1 c
  c = shr d1 26
  h1 = and d1 0x3ffffff
  d2 = add d2 c
  c = shr d2 26
  h2 = and d2 0x3ffffff
  d3 = add d3 c
  c = shr d3 26
  h3 = and d3 0x3ffffff
  d4 = add d4 c
  c = shr d4 26
  h4 = and d4 0x3ffffff
  c5 = mul c 5
  h0 = add h0 c5
  c = shr h0 26
  h0 = and h0 0x3ffffff
  h1 = add h1 c
  st64 st 10 h0
  st64 st 11 h1
  st64 st 12 h2
  st64 st 13 h3
  st64 st 14 h4
endfn

; tag (16 bytes at out) of n bytes at msg under a 32-byte one-time key
fn poly1305 key:i64 msg:i64 n:i64 out:i64 !hw
  st = static PSTA
  for i 0 16
    st64 st i 0
  end
  r0 = call le32 key 0
  r0 = and r0 0x3ffffff
  r1 = call le32 key 3
  r1 = shr r1 2
  r1 = and r1 0x3ffff03
  r2 = call le32 key 6
  r2 = shr r2 4
  r2 = and r2 0x3ffc0ff
  r3 = call le32 key 9
  r3 = shr r3 6
  r3 = and r3 0x3f03fff
  r4 = call le32 key 12
  r4 = shr r4 8
  r4 = and r4 0x00fffff
  st64 st 0 r0
  st64 st 1 r1
  st64 st 2 r2
  st64 st 3 r3
  st64 st 4 r4
  x = mul r1 5
  st64 st 6 x
  x = mul r2 5
  st64 st 7 x
  x = mul r3 5
  st64 st 8 x
  x = mul r4 5
  st64 st 9 x
  pos = 0
  b = static CCD
  ba = addr b
  while ult pos n
    left = sub n pos
    src = add msg pos
    if uge left 16
      call poly_block st src 0x1000000
    else
      for i 0 16
        st8 b i 0
      end
      call mem_copy ba src left
      st8 b left 1
      call poly_block st ba 0
    end
    pos = add pos 16
  end
  h0 = ld64 st 10
  h1 = ld64 st 11
  h2 = ld64 st 12
  h3 = ld64 st 13
  h4 = ld64 st 14
  c = shr h1 26
  h1 = and h1 0x3ffffff
  h2 = add h2 c
  c = shr h2 26
  h2 = and h2 0x3ffffff
  h3 = add h3 c
  c = shr h3 26
  h3 = and h3 0x3ffffff
  h4 = add h4 c
  c = shr h4 26
  h4 = and h4 0x3ffffff
  c5 = mul c 5
  h0 = add h0 c5
  c = shr h0 26
  h0 = and h0 0x3ffffff
  h1 = add h1 c
  g0 = add h0 5
  c = shr g0 26
  g0 = and g0 0x3ffffff
  g1 = add h1 c
  c = shr g1 26
  g1 = and g1 0x3ffffff
  g2 = add h2 c
  c = shr g2 26
  g2 = and g2 0x3ffffff
  g3 = add h3 c
  c = shr g3 26
  g3 = and g3 0x3ffffff
  g4 = add h4 c
  g4 = sub g4 0x4000000
  mk = sar g4 63
  nm = xor mk -1
  h0 = and h0 mk
  g0 = and g0 nm
  h0 = or h0 g0
  h1 = and h1 mk
  g1 = and g1 nm
  h1 = or h1 g1
  h2 = and h2 mk
  g2 = and g2 nm
  h2 = or h2 g2
  h3 = and h3 mk
  g3 = and g3 nm
  h3 = or h3 g3
  h4 = and h4 mk
  g4 = and g4 nm
  h4 = or h4 g4
  ; mk is all ones when g was negative (h < p), so h stays; otherwise h = g. (see the select above)
  st64 st 10 h0
  st64 st 11 h1
  st64 st 12 h2
  st64 st 13 h3
  st64 st 14 h4
  call poly_out st key out
endfn

fn poly_out st:buf key:i64 out:i64 !hw
  h0 = ld64 st 10
  h1 = ld64 st 11
  h2 = ld64 st 12
  h3 = ld64 st 13
  h4 = ld64 st 14
  x = shl h1 26
  f0 = or h0 x
  f0 = and f0 0xffffffff
  x = shr h1 6
  y = shl h2 20
  f1 = or x y
  f1 = and f1 0xffffffff
  x = shr h2 12
  y = shl h3 14
  f2 = or x y
  f2 = and f2 0xffffffff
  x = shr h3 18
  y = shl h4 8
  f3 = or x y
  f3 = and f3 0xffffffff
  k0 = call le32 key 16
  k1 = call le32 key 20
  k2 = call le32 key 24
  k3 = call le32 key 28
  f0 = add f0 k0
  c = shr f0 32
  f1 = add f1 k1
  f1 = add f1 c
  c = shr f1 32
  f2 = add f2 k2
  f2 = add f2 c
  c = shr f2 32
  f3 = add f3 k3
  f3 = add f3 c
  w = phys out 16
  st32 w 0 f0
  st32 w 1 f1
  st32 w 2 f2
  st32 w 3 f3
endfn

; ---- the AEAD: descriptor words 0 key, 1 nonce (12 bytes), 2 aad, 3 aad length, 4 input, 5 length, 6 output ----
; seal writes length bytes of ciphertext followed by the 16-byte tag at output. open checks the tag of the
; input (ciphertext then tag, `length` is the ciphertext length) and decrypts to output; it returns 1 or 0.
fn aead_mac d:buf tagout:i64 ctext:i64 !hw
  key = ld64 d 0
  nonce = ld64 d 1
  aad = ld64 d 2
  an = ld64 d 3
  cn = ld64 d 5
  m = static CCM
  ma = addr m
  okb = static CCO
  oka = addr okb
  call cc_block key nonce 0 oka
  ap = add an 15
  ap = and ap -16
  tp = add ap cn
  tp = add tp 15
  tp = and tp -16
  tl = add tp 16
  if ugt tl 17664
    call mem_zero tagout 16
    ret
  end
  call mem_zero ma tl
  call mem_copy ma aad an
  cp = add ma ap
  call mem_copy cp ctext cn
  lp = add ma tp
  wl = phys lp 16
  st64 wl 0 an
  st64 wl 1 cn
  call poly1305 oka ma tl tagout
endfn

static CCT 32
static CCO 64

fn aead_seal desc:i64 !hw
  d = phys desc 64
  key = ld64 d 0
  nonce = ld64 d 1
  inp = ld64 d 4
  n = ld64 d 5
  out = ld64 d 6
  call cc_xor key nonce 1 inp out n
  tg = add out n
  call aead_mac d tg out
endfn

fn aead_open desc:i64 -> i64 !hw
  d = phys desc 64
  key = ld64 d 0
  nonce = ld64 d 1
  inp = ld64 d 4
  n = ld64 d 5
  out = ld64 d 6
  t = static CCT
  ta = addr t
  call aead_mac d ta inp
  tg = add inp n
  wa = phys ta 16
  wb = phys tg 16
  diff = 0
  for i 0 16
    x = ld8 wa i
    y = ld8 wb i
    z = xor x y
    diff = or diff z
  end
  r = 0
  if eq diff 0
    call cc_xor key nonce 1 inp out n
    r = 1
  end
  ret r
endfn
