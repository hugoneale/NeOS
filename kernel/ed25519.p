; T4: Ed25519 signature verification (RFC 8032) on the field code of curve25519.p, after TweetNaCl. A point is four
; consecutive field-element slots (x, y, z, t). Verification only: the kernel never signs.
static EDX 512
static EDB 128
static EDM 4608
static EDH 128
static EDO 8

fn pslot base:i64 i:i64 -> i64 !hw
  k = add base i
  r = call fslot k
  ret r
endfn

fn pt_add p:i64 q:i64 !hw
  a = call fslot 80
  b = call fslot 81
  c = call fslot 82
  d = call fslot 83
  t = call fslot 84
  e = call fslot 85
  f = call fslot 86
  g = call fslot 87
  h = call fslot 88
  d2 = call fslot 65
  p0 = p
  p1 = add p 128
  p2 = add p 256
  p3 = add p 384
  q0 = q
  q1 = add q 128
  q2 = add q 256
  q3 = add q 384
  call fe_sub a p1 p0
  call fe_sub t q1 q0
  call fe_mul a a t
  call fe_add b p0 p1
  call fe_add t q0 q1
  call fe_mul b b t
  call fe_mul c p3 q3
  call fe_mul c c d2
  call fe_mul d p2 q2
  call fe_add d d d
  call fe_sub e b a
  call fe_sub f d c
  call fe_add g d c
  call fe_add h b a
  call fe_mul p0 e f
  call fe_mul p1 h g
  call fe_mul p2 g f
  call fe_mul p3 e h
endfn

fn pt_cswap p:i64 q:i64 bit:i64 !hw
  for i 0 4
    o = shl i 7
    a = add p o
    b = add q o
    call fe_sel a b bit
  end
endfn

fn fe_par a:i64 -> i64 !hw
  d = static EDB
  da = addr d
  call fe_pack da a
  x = ld8 d 0
  x = and x 1
  ret x
endfn

fn fe_neq a:i64 b:i64 -> i64 !hw
  d = static EDB
  da = addr d
  db = add da 32
  call fe_pack da a
  call fe_pack db b
  r = 0
  for i 0 32
    x = ld8 d i
    j = add i 32
    y = ld8 d j
    if ne x y
      r = 1
    end
  end
  ret r
endfn

fn fe_pow2523 o:i64 i:i64 !hw
  c = call fslot 105
  call fe_set c i
  for k 0 251
    a = sub 250 k
    call fe_sq c c
    if ne a 1
      call fe_mul c c i
    end
  end
  call fe_set o c
endfn

; p = s * q for a 32-byte little-endian scalar at s (q is clobbered)
fn pt_scalarmult p:i64 q:i64 s:i64 !hw
  p0 = p
  p1 = add p 128
  p2 = add p 256
  p3 = add p 384
  call fe_zero p0
  call fe_one p1
  call fe_one p2
  call fe_zero p3
  ws = phys s 32
  for ii 0 256
    i = sub 255 ii
    by = shr i 3
    bt = ld8 ws by
    sh = and i 7
    b = shr bt sh
    b = and b 1
    call pt_cswap p q b
    call pt_add q p
    call pt_add p p
    call pt_cswap p q b
  end
endfn

fn pt_scalarbase p:i64 s:i64 !hw
  q = call fslot 90
  x = call fslot 66
  y = call fslot 67
  q1 = add q 128
  q2 = add q 256
  q3 = add q 384
  call fe_set q x
  call fe_set q1 y
  call fe_one q2
  call fe_mul q3 x y
  call pt_scalarmult p q s
endfn

fn ed_pack r:i64 p:i64 !hw
  tx = call fslot 102
  ty = call fslot 103
  zi = call fslot 104
  p0 = p
  p1 = add p 128
  p2 = add p 256
  call fe_inv zi p2
  call fe_mul tx p0 zi
  call fe_mul ty p1 zi
  call fe_pack r ty
  pr = call fe_par tx
  w = phys r 32
  b = ld8 w 31
  pr = shl pr 7
  b = xor b pr
  st8 w 31 b
endfn

; r = -A for the compressed public key at pk; returns 0 on success, -1 when pk is not a point
fn ed_unpackneg r:i64 pk:i64 -> i64 !hw
  t = call fslot 95
  chk = call fslot 96
  num = call fslot 97
  den = call fslot 98
  den2 = call fslot 99
  den4 = call fslot 100
  den6 = call fslot 101
  d = call fslot 64
  ii = call fslot 68
  r0 = r
  r1 = add r 128
  r2 = add r 256
  r3 = add r 384
  call fe_one r2
  call fe_unpack r1 pk
  call fe_sq num r1
  call fe_mul den num d
  call fe_sub num num r2
  call fe_add den r2 den
  call fe_sq den2 den
  call fe_sq den4 den2
  call fe_mul den6 den4 den2
  call fe_mul t den6 num
  call fe_mul t t den
  call fe_pow2523 t t
  call fe_mul t t num
  call fe_mul t t den
  call fe_mul t t den
  call fe_mul r0 t den
  call fe_sq chk r0
  call fe_mul chk chk den
  n = call fe_neq chk num
  if ne n 0
    call fe_mul r0 r0 ii
  end
  call fe_sq chk r0
  call fe_mul chk chk den
  n = call fe_neq chk num
  if ne n 0
    ret -1
  end
  pr = call fe_par r0
  w = phys pk 32
  b = ld8 w 31
  b = shr b 7
  if eq pr b
    z = call fslot 106
    call fe_zero z
    call fe_sub r0 z r0
  end
  call fe_mul r3 r0 r1
  ret 0
endfn

; reduce the 64 words at x (bytes of a little-endian number) modulo L; the 32-byte result goes to r
fn ed_modl r:i64 !hw
  x = static EDX
  for ii 0 32
    i = sub 63 ii
    carry = 0
    xi = ld64 x i
    lo = sub i 32
    hi = sub i 12
    j = lo
    while lt j hi
      lj = sub j lo
      lv = call ed_L_get lj
      m = mul xi lv
      m = shl m 4
      v = ld64 x j
      v = add v carry
      v = sub v m
      carry = add v 128
      carry = sar carry 8
      s = shl carry 8
      v = sub v s
      st64 x j v
      j = add j 1
    end
    v = ld64 x j
    v = add v carry
    st64 x j v
    st64 x i 0
  end
  carry = 0
  for j 0 32
    x31 = ld64 x 31
    x31 = sar x31 4
    lv = call ed_L_get j
    m = mul x31 lv
    v = ld64 x j
    v = add v carry
    v = sub v m
    carry = sar v 8
    v = and v 255
    st64 x j v
  end
  for j 0 32
    lv = call ed_L_get j
    m = mul carry lv
    v = ld64 x j
    v = sub v m
    st64 x j v
  end
  w = phys r 32
  for i 0 32
    v = ld64 x i
    c = sar v 8
    i1 = add i 1
    y = ld64 x i1
    y = add y c
    st64 x i1 y
    v = and v 255
    st8 w i v
  end
endfn

; 1 when the 32-byte scalar at s is below L
fn sc_below_l s:i64 -> i64 !hw
  w = phys s 32
  r = 0
  decided = 0
  for k 0 32
    i = sub 31 k
    a = ld8 w i
    b = call ed_L_get i
    if eq decided 0
      if ult a b
        r = 1
        decided = 1
      end
      if ugt a b
        decided = 1
      end
    end
  end
  ret r
endfn

; 1 when sig (64 bytes) is a valid Ed25519 signature of the n-byte message at msg under the key at pk
fn ed25519_verify sig:i64 msg:i64 n:i64 pk:i64 -> i64 !hw
  if ugt n 4000
    ret 0
  end
  call ed_consts
  s2 = add sig 32
  below = call sc_below_l s2
  if eq below 0
    ret 0
  end
  q = call fslot 76
  p = call fslot 72
  u = call ed_unpackneg q pk
  if ne u 0
    ret 0
  end
  m = static EDM
  ma = addr m
  call mem_copy ma sig 32
  m2 = add ma 32
  call mem_copy m2 pk 32
  m3 = add ma 64
  call mem_copy m3 msg n
  hb = static EDH
  ha = addr hb
  tl = add n 64
  call hash512 ma tl ha
  x = static EDX
  for i 0 64
    c = ld8 hb i
    st64 x i c
  end
  hr = add ha 64
  call ed_modl hr
  call pt_scalarmult p q hr
  call pt_scalarbase q s2
  call pt_add p q
  tb = add ha 96
  call ed_pack tb p
  wa = phys tb 32
  wb = phys sig 32
  diff = 0
  for i 0 32
    a = ld8 wa i
    b = ld8 wb i
    y = xor a b
    diff = or diff y
  end
  r = 0
  if eq diff 0
    r = 1
  end
  ret r
endfn
