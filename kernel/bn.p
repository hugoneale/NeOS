; T8: whole numbers of up to 4096 bits, for the signatures public websites use (RSA, ECDSA on P-256 and P-384).
; A number is limbs of 32 bits, lowest first, each in a 64-bit word at an address. Multiplication modulo an odd number is
; Montgomery's (CIOS). Everything here works on public values only (a signature is checked, never made), so nothing has to
; run in constant time.
; BNX: three moduli of 416 words each: 0 the modulus (132 words), 132 R*R mod n, 264 R mod n (the number one in Montgomery form),
;   396 the number of limbs, 397 minus the inverse of the lowest limb modulo 2^32.
static BNX 9984
static BNT 1120
static BNU 2240

fn bn_ctx c:i64 -> i64 !hw
  b = static BNX
  a = addr b
  o = mul c 3328
  a = add a o
  ret a
endfn

fn bn_limbs c:i64 -> i64 !hw
  ca = call bn_ctx c
  w = phys ca 3328
  s = ld64 w 396
  ret s
endfn

; nb bytes at src, highest first, into s limbs at dst
fn bn_load dst:i64 src:i64 nb:i64 s:i64 !hw
  sb = shl s 3
  d = phys dst sb
  w = phys src nb
  for i 0 s
    v = 0
    for k 0 4
      j = shl i 2
      j = add j k
      if ult j nb
        x = sub nb 1
        x = sub x j
        y = ld8 w x
        sh = shl k 3
        y = shl y sh
        v = or v y
      end
    end
    st64 d i v
  end
endfn

; s limbs at src as nb bytes at dst, highest first
fn bn_store src:i64 s:i64 dst:i64 nb:i64 !hw
  sb = shl s 3
  w = phys src sb
  d = phys dst nb
  for j 0 nb
    l = shr j 2
    v = 0
    if ult l s
      v = ld64 w l
      sh = and j 3
      sh = shl sh 3
      v = shr v sh
      v = and v 255
    end
    x = sub nb 1
    x = sub x j
    st8 d x v
  end
endfn

fn bn_copy dst:i64 src:i64 s:i64 !hw
  sb = shl s 3
  d = phys dst sb
  w = phys src sb
  for i 0 s
    v = ld64 w i
    st64 d i v
  end
endfn

fn bn_zero dst:i64 s:i64 !hw
  sb = shl s 3
  d = phys dst sb
  for i 0 s
    st64 d i 0
  end
endfn

fn bn_is_zero a:i64 s:i64 -> i64 !hw
  sb = shl s 3
  w = phys a sb
  r = 1
  for i 0 s
    v = ld64 w i
    if ne v 0
      r = 0
    end
  end
  ret r
endfn

; 0 when a = b, 1 when a > b, 2 when a < b
fn bn_cmp a:i64 b:i64 s:i64 -> i64 !hw
  sb = shl s 3
  wa = phys a sb
  wb = phys b sb
  i = s
  while ne i 0
    i = sub i 1
    x = ld64 wa i
    y = ld64 wb i
    if ugt x y
      ret 1
    end
    if ult x y
      ret 2
    end
  end
  ret 0
endfn

; o = a + b, returns the carry
fn bn_add o:i64 a:i64 b:i64 s:i64 -> i64 !hw
  sb = shl s 3
  wo = phys o sb
  wa = phys a sb
  wb = phys b sb
  c = 0
  for i 0 s
    x = ld64 wa i
    y = ld64 wb i
    x = add x y
    x = add x c
    c = shr x 32
    x = and x 0xffffffff
    st64 wo i x
  end
  ret c
endfn

; o = a - b, returns the borrow
fn bn_sub o:i64 a:i64 b:i64 s:i64 -> i64 !hw
  sb = shl s 3
  wo = phys o sb
  wa = phys a sb
  wb = phys b sb
  c = 0
  for i 0 s
    x = ld64 wa i
    y = ld64 wb i
    x = sub x y
    x = sub x c
    c = shr x 63
    x = and x 0xffffffff
    st64 wo i x
  end
  ret c
endfn

; x = 2x mod n, for x below n
fn bn_dbl_mod x:i64 n:i64 s:i64 !hw
  c = call bn_add x x x s
  g = call bn_cmp x n s
  if ne c 0
    g = 1
  end
  if ne g 2
    c = call bn_sub x x n s
  end
endfn

; make modulus c from the s limbs at n. 0 when it cannot be one: even, empty or more than 128 limbs
fn mont_setup c:i64 n:i64 s:i64 -> i64 !hw
  if eq s 0
    ret 0
  end
  if ugt s 128
    ret 0
  end
  ca = call bn_ctx c
  w = phys ca 3328
  call bn_copy ca n s
  st64 w 396 s
  x = ld64 w 0
  odd = and x 1
  if eq odd 0
    ret 0
  end
  ; Newton's steps: each doubles the number of right bits of the inverse
  inv = x
  for i 0 5
    t = mul x inv
    t = sub 2 t
    inv = mul inv t
    inv = and inv 0xffffffff
  end
  inv = sub 0 inv
  inv = and inv 0xffffffff
  st64 w 397 inv
  one = add ca 2112
  r2 = add ca 1056
  call bn_zero one s
  st64 w 264 1
  g = call bn_cmp one ca s
  if ne g 2
    ret 0
  end
  bits = shl s 5
  for i 0 bits
    call bn_dbl_mod one ca s
  end
  call bn_copy r2 one s
  for i 0 bits
    call bn_dbl_mod r2 ca s
  end
  ret 1
endfn

fn mont_mul2 ca:i64 o:i64 a:i64 b:i64 sb:i64 n0:i64 !hw
  t = static BNT
  cw = phys ca 3328
  wa = phys a sb
  wb = phys b sb
  s = shr sb 3
  s1 = add s 1
  sm = sub s 1
  lim = add s 2
  for i 0 lim
    st64 t i 0
  end
  for i 0 s
    bi = ld64 wb i
    cy = 0
    for j 0 s
      x = ld64 wa j
      x = mul x bi
      y = ld64 t j
      x = add x y
      x = add x cy
      cy = shr x 32
      x = and x 0xffffffff
      st64 t j x
    end
    y = ld64 t s
    y = add y cy
    cy = shr y 32
    y = and y 0xffffffff
    st64 t s y
    st64 t s1 cy
    t0 = ld64 t 0
    m = mul t0 n0
    m = and m 0xffffffff
    x = ld64 cw 0
    x = mul x m
    x = add x t0
    cy = shr x 32
    for j 1 s
      x = ld64 cw j
      x = mul x m
      y = ld64 t j
      x = add x y
      x = add x cy
      cy = shr x 32
      x = and x 0xffffffff
      j1 = sub j 1
      st64 t j1 x
    end
    y = ld64 t s
    y = add y cy
    cy = shr y 32
    y = and y 0xffffffff
    st64 t sm y
    y = ld64 t s1
    y = add y cy
    st64 t s y
  end
  ta = addr t
  top = ld64 t s
  g = call bn_cmp ta ca s
  if ne top 0
    g = 1
  end
  if ne g 2
    z = call bn_sub o ta ca s
  else
    call bn_copy o ta s
  end
endfn

; o = a * b / R modulo modulus c; o may be a or b
fn mont_mul c:i64 o:i64 a:i64 b:i64 !hw
  ca = call bn_ctx c
  w = phys ca 3328
  s = ld64 w 396
  n0 = ld64 w 397
  sb = shl s 3
  call mont_mul2 ca o a b sb n0
endfn

; into Montgomery form and back
fn mont_to c:i64 o:i64 a:i64 !hw
  ca = call bn_ctx c
  r2 = add ca 1056
  call mont_mul c o a r2
endfn

fn mont_from c:i64 o:i64 a:i64 !hw
  ub = static BNU
  ua = addr ub
  u1 = add ua 1120
  s = call bn_limbs c
  call bn_zero u1 s
  w = phys u1 8
  st64 w 0 1
  call mont_mul c o a u1
endfn

; o = a ^ e modulo modulus c, a and o in Montgomery form, e of es limbs; o may be a
fn mont_exp c:i64 o:i64 a:i64 e:i64 es:i64 !hw
  ub = static BNU
  eb = shl es 3
  we = phys e eb
  acc = addr ub
  ca = call bn_ctx c
  s = call bn_limbs c
  one = add ca 2112
  call bn_copy acc one s
  i = shl es 5
  started = 0
  while ne i 0
    i = sub i 1
    l = shr i 5
    v = ld64 we l
    sh = and i 31
    v = shr v sh
    v = and v 1
    if ne started 0
      call mont_mul c acc acc acc
    end
    if ne v 0
      call mont_mul c acc acc a
      started = 1
    end
  end
  call bn_copy o acc s
endfn
