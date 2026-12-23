; T2: arithmetic modulo 2^255 - 19 with 16 limbs of 16 bits (the TweetNaCl layout), X25519 (RFC 7748) and Ed25519
; verification (RFC 8032). A field element is 16 signed 64-bit words at an address; all work is plain integer
; arithmetic, so there is no secret-dependent branch or memory index in the field or ladder code.
static FT 256
static FEQ 16384
static F_BASE 64
; slots of FEQ: 128 bytes each

fn fslot i:i64 -> i64 !hw
  b = static FEQ
  a = addr b
  o = shl i 7
  o = add a o
  ret o
endfn

fn fe_set o:i64 a:i64 !hw
  wo = phys o 128
  wa = phys a 128
  for i 0 16
    x = ld64 wa i
    st64 wo i x
  end
endfn

fn fe_zero o:i64 !hw
  wo = phys o 128
  for i 0 16
    st64 wo i 0
  end
endfn

fn fe_one o:i64 !hw
  wo = phys o 128
  for i 0 16
    st64 wo i 0
  end
  st64 wo 0 1
endfn

fn fe_add o:i64 a:i64 b:i64 !hw
  wo = phys o 128
  wa = phys a 128
  wb = phys b 128
  for i 0 16
    x = ld64 wa i
    y = ld64 wb i
    x = add x y
    st64 wo i x
  end
endfn

fn fe_sub o:i64 a:i64 b:i64 !hw
  wo = phys o 128
  wa = phys a 128
  wb = phys b 128
  for i 0 16
    x = ld64 wa i
    y = ld64 wb i
    x = sub x y
    st64 wo i x
  end
endfn

fn fe_car o:i64 !hw
  wo = phys o 128
  for i 0 16
    x = ld64 wo i
    x = add x 65536
    c = sar x 16
    j = add i 1
    if eq i 15
      j = 0
    end
    y = ld64 wo j
    d = sub c 1
    y = add y d
    if eq i 15
      e = mul d 37
      y = add y e
    end
    st64 wo j y
    s = shl c 16
    x = sub x s
    st64 wo i x
  end
endfn

fn fe_mul o:i64 a:i64 b:i64 !hw
  wa = phys a 128
  wb = phys b 128
  t = static FT
  for i 0 31
    st64 t i 0
  end
  for i 0 16
    x = ld64 wa i
    for j 0 16
      y = ld64 wb j
      k = add i j
      z = ld64 t k
      p = mul x y
      z = add z p
      st64 t k z
    end
  end
  for i 0 15
    k = add i 16
    x = ld64 t k
    x = mul x 38
    y = ld64 t i
    y = add y x
    st64 t i y
  end
  wo = phys o 128
  for i 0 16
    x = ld64 t i
    st64 wo i x
  end
  call fe_car o
  call fe_car o
endfn

fn fe_sq o:i64 a:i64 !hw
  call fe_mul o a a
endfn

; conditional swap of p and q when bit is 1, with no branch
fn fe_sel p:i64 q:i64 bit:i64 !hw
  wp = phys p 128
  wq = phys q 128
  c = sub bit 1
  c = xor c -1
  for i 0 16
    x = ld64 wp i
    y = ld64 wq i
    t = xor x y
    t = and t c
    x = xor x t
    y = xor y t
    st64 wp i x
    st64 wq i y
  end
endfn

; o = i^(p-2)
fn fe_inv o:i64 i:i64 !hw
  c = call fslot 60
  call fe_set c i
  for k 0 254
    a = sub 253 k
    call fe_sq c c
    if ne a 2
      if ne a 4
        call fe_mul c c i
      end
    end
  end
  call fe_set o c
endfn

; 32 little-endian bytes of the fully reduced value
fn fe_pack out:i64 n:i64 !hw
  t = call fslot 61
  m = call fslot 62
  call fe_set t n
  call fe_car t
  call fe_car t
  call fe_car t
  wt = phys t 128
  wm = phys m 128
  for j 0 2
    x = ld64 wt 0
    x = sub x 0xffed
    st64 wm 0 x
    for i 1 15
      im = sub i 1
      p = ld64 wm im
      b = shr p 16
      b = and b 1
      y = ld64 wt i
      y = sub y 0xffff
      y = sub y b
      st64 wm i y
      p = and p 0xffff
      st64 wm im p
    end
    p = ld64 wm 14
    b = shr p 16
    b = and b 1
    y = ld64 wt 15
    y = sub y 0x7fff
    y = sub y b
    st64 wm 15 y
    bb = shr y 16
    bb = and bb 1
    p = and p 0xffff
    st64 wm 14 p
    nb = sub 1 bb
    call fe_sel t m nb
  end
  wo = phys out 32
  for i 0 16
    x = ld64 wt i
    lo = and x 255
    hi = shr x 8
    hi = and hi 255
    j = shl i 1
    st8 wo j lo
    j = add j 1
    st8 wo j hi
  end
endfn

fn fe_unpack o:i64 inp:i64 !hw
  wi = phys inp 32
  wo = phys o 128
  for i 0 16
    j = shl i 1
    a = ld8 wi j
    j = add j 1
    b = ld8 wi j
    b = shl b 8
    a = add a b
    st64 wo i a
  end
  x = ld64 wo 15
  x = and x 0x7fff
  st64 wo 15 x
endfn

; q = X25519(n, p): 32-byte scalar and u-coordinate at n and p, result at q
fn x25519 q:i64 n:i64 p:i64 !hw
  zb = static F_BASE
  za = addr zb
  call mem_copy za n 32
  b31 = ld8 zb 31
  b31 = and b31 127
  b31 = or b31 64
  st8 zb 31 b31
  b0 = ld8 zb 0
  b0 = and b0 248
  st8 zb 0 b0
  x = call fslot 0
  a = call fslot 1
  b = call fslot 2
  c = call fslot 3
  d = call fslot 4
  e = call fslot 5
  f = call fslot 6
  k = call fslot 7
  call fe_unpack x p
  call fe_set b x
  call fe_zero a
  call fe_zero c
  call fe_one d
  call fe_one a
  call fe_zero k
  wk = phys k 128
  st64 wk 0 0xdb41
  st64 wk 1 1
  for ii 0 255
    i = sub 254 ii
    by = shr i 3
    bt = ld8 zb by
    sh = and i 7
    r = shr bt sh
    r = and r 1
    call fe_sel a b r
    call fe_sel c d r
    call fe_add e a c
    call fe_sub a a c
    call fe_add c b d
    call fe_sub b b d
    call fe_sq d e
    call fe_sq f a
    call fe_mul a c a
    call fe_mul c b e
    call fe_add e a c
    call fe_sub a a c
    call fe_sq b a
    call fe_sub c d f
    call fe_mul a c k
    call fe_add a a d
    call fe_mul c c a
    call fe_mul a d f
    call fe_mul d b x
    call fe_sq b e
    call fe_sel a b r
    call fe_sel c d r
  end
  call fe_inv c c
  call fe_mul a a c
  call fe_pack q a
endfn
