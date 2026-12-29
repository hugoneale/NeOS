; T9: checking the signatures public websites use: RSA (PKCS #1 v1.5 for certificates, PSS for the TLS handshake) with keys of
; 2048 to 4096 bits, and ECDSA on the curves P-256 and P-384; with SHA-256, SHA-384 and SHA-512. Only checking: NeOS makes none
; of these signatures, so no secret passes through this file. The numbers are kernel/bn.p's.

; ---- SHA-384, and one name for the three hashes: 1 SHA-256, 2 SHA-384, 3 SHA-512 ----
static SH38 224
static SH3O 64

fn hash384 d:i64 n:i64 out:i64 !hw
  c = static SH38
  ob = static SH3O
  ca = addr c
  oa = addr ob
  call sha5_init ca
  call sha384_h0 c
  call sha5_update ca d n
  call sha5_final ca oa
  call mem_copy out oa 48
endfn

fn hash_len h:i64 -> i64
  if eq h 1
    ret 32
  end
  if eq h 2
    ret 48
  end
  ret 64
endfn

fn hash_any h:i64 d:i64 n:i64 out:i64 !hw
  if eq h 1
    call hash256 d n out
  end
  if eq h 2
    call hash384 d n out
  end
  if eq h 3
    call hash512 d n out
  end
endfn

; ---- RSA ----
static RSN 1056
static RSS 1056
static RSE 32
static RSM 520
static RSD 768
static RSH 208

; sig ^ e mod n as ml bytes in RSM. The modulus (ml bytes at md, no leading zero) must have 2048 to 4096 bits, the
; signature exactly as many bytes, the exponent (el bytes at ex) at most 8. Returns 1 when RSM holds the result.
fn rsa_public sig:i64 sl:i64 md:i64 ml:i64 ex:i64 el:i64 -> i64 !hw
  if ne sl ml
    ret 0
  end
  if ult ml 256
    ret 0
  end
  if ugt ml 512
    ret 0
  end
  if eq el 0
    ret 0
  end
  if ugt el 8
    ret 0
  end
  nb = static RSN
  sb = static RSS
  eb = static RSE
  mb = static RSM
  na = addr nb
  sa = addr sb
  ea = addr eb
  ma = addr mb
  s = add ml 3
  s = shr s 2
  call bn_load na md ml s
  ok = call mont_setup 0 na s
  if eq ok 0
    ret 0
  end
  call bn_load sa sig sl s
  g = call bn_cmp sa na s
  if ne g 2
    ret 0
  end
  call bn_load ea ex el 2
  e0 = ld64 eb 0
  e1 = ld64 eb 1
  ; an exponent of 1 would make the signature its own message
  if eq e1 0
    if ult e0 3
      ret 0
    end
  end
  call mont_to 0 sa sa
  call mont_exp 0 sa sa ea 2
  call mont_from 0 sa sa
  call bn_store sa s ma ml
  ret 1
endfn

; PKCS #1 v1.5: the result must be 00 01 FF .. FF 00, the name of the hash, the hash; nothing else and nothing after
fn rsa_pkcs1_ok ml:i64 h:i64 hash:i64 -> i64 !hw
  mb = static RSM
  db = static RSD
  hl = call hash_len h
  tl = add hl 19
  need = add tl 11
  if ult ml need
    ret 0
  end
  ps = sub ml tl
  st8 db 0 0
  st8 db 1 1
  for i 2 ps
    st8 db i 0xff
  end
  z = sub ps 1
  st8 db z 0
  ; DigestInfo: 30 L 30 0d 06 09 60 86 48 01 65 03 04 02 H 05 00 04 N
  da = addr db
  p = add da ps
  b1 = add hl 17
  call pt8 p 0 0x30
  call pt8 p 1 b1
  call pt8 p 2 0x30
  call pt8 p 3 0x0d
  call pt8 p 4 0x06
  call pt8 p 5 0x09
  call pt8 p 6 0x60
  call pt8 p 7 0x86
  call pt8 p 8 0x48
  call pt8 p 9 0x01
  call pt8 p 10 0x65
  call pt8 p 11 0x03
  call pt8 p 12 0x04
  call pt8 p 13 0x02
  call pt8 p 14 h
  call pt8 p 15 0x05
  call pt8 p 16 0x00
  call pt8 p 17 0x04
  call pt8 p 18 hl
  q = add p 19
  call mem_copy q hash hl
  ma = addr mb
  r = call mem_eq ma da ml
  ret r
endfn

; PSS (RFC 8017, 9.1.2) with MGF1 on the same hash and a salt as long as the hash, as TLS 1.3 asks. bits = bits of the modulus
fn rsa_pss_ok ml:i64 bits:i64 h:i64 hash:i64 -> i64 !hw
  mb = static RSM
  db = static RSD
  hb = static RSH
  ma = addr mb
  da = addr db
  ha = addr hb
  hl = call hash_len h
  embits = sub bits 1
  eml = add embits 7
  eml = shr eml 3
  em = ma
  if ult eml ml
    ; the modulus has 8k + 1 bits: the first byte must be zero and is not part of the message
    f = ld8 mb 0
    if ne f 0
      ret 0
    end
    em = add ma 1
  end
  need = shl hl 1
  need = add need 2
  if ult eml need
    ret 0
  end
  ew = phys em eml
  last = sub eml 1
  bc = ld8 ew last
  if ne bc 0xbc
    ret 0
  end
  dbl = sub eml hl
  dbl = sub dbl 1
  hh = add em dbl
  ; bits above the message's length must be clear
  topbits = shl eml 3
  topbits = sub topbits embits
  f = ld8 ew 0
  sh = sub 8 topbits
  hi = shr f sh
  if ne hi 0
    ret 0
  end
  ; unmask: DB = maskedDB xor MGF1(H)
  call mem_copy ha hh hl
  ctr = 0
  done = 0
  while ult done dbl
    cpos = add ha hl
    call pt8 cpos 0 0
    call pt8 cpos 1 0
    c1 = shr ctr 8
    call pt8 cpos 2 c1
    call pt8 cpos 3 ctr
    out = add ha 128
    n = add hl 4
    call hash_any h ha n out
    for i 0 hl
      k = add done i
      if ult k dbl
        o2 = add 128 i
        x = ld8 hb o2
        y = ld8 ew k
        y = xor y x
        st8 db k y
      end
    end
    done = add done hl
    ctr = add ctr 1
  end
  f = ld8 db 0
  mask = shr 0xff topbits
  f = and f mask
  st8 db 0 f
  ; DB = zeros, 01, salt
  sp = sub dbl hl
  one = sub sp 1
  for i 0 one
    x = ld8 db i
    if ne x 0
      ret 0
    end
  end
  x = ld8 db one
  if ne x 1
    ret 0
  end
  ; H' = hash(8 zero bytes, the message's hash, the salt), built behind DB
  m2 = add da dbl
  call mem_zero m2 8
  m3 = add m2 8
  call mem_copy m3 hash hl
  m4 = add m3 hl
  salt = add da sp
  call mem_copy m4 salt hl
  n = shl hl 1
  n = add n 8
  out = add ha 128
  call hash_any h m2 n out
  r = call mem_eq out hh hl
  ret r
endfn

; ---- ECDSA on P-256 and P-384 ----
; ECK: the curve's constants (build/tlsgen.p). ECS: 24 numbers of 16 words: 0 1 2 the running point (Jacobian X Y Z),
; 3 4 the point being added (x y), 5 to 11 work, 13 14 the first product, 15 16 the key, 17 18 the base point, 19 b, 20 to 23 work.
; All numbers of the curve's field are kept in Montgomery form (modulus 1 = p, modulus 2 = n, the order).
static ECK 656
static ECS 3072
static ECD 64
static ECR 1024

fn es i:i64 -> i64 !hw
  b = static ECS
  a = addr b
  o = shl i 7
  a = add a o
  ret a
endfn

fn ef_mul o:i64 a:i64 b:i64 !hw
  oa = call es o
  aa = call es a
  ba = call es b
  call mont_mul 1 oa aa ba
endfn

fn ef_add o:i64 a:i64 b:i64 !hw
  oa = call es o
  aa = call es a
  ba = call es b
  p = call bn_ctx 1
  s = call bn_limbs 1
  c = call bn_add oa aa ba s
  g = call bn_cmp oa p s
  if ne c 0
    g = 1
  end
  if ne g 2
    c = call bn_sub oa oa p s
  end
endfn

fn ef_sub o:i64 a:i64 b:i64 !hw
  oa = call es o
  aa = call es a
  ba = call es b
  p = call bn_ctx 1
  s = call bn_limbs 1
  c = call bn_sub oa aa ba s
  if ne c 0
    c = call bn_add oa oa p s
  end
endfn

fn ef_set o:i64 a:i64 !hw
  oa = call es o
  aa = call es a
  call bn_copy oa aa 16
endfn

fn ef_isz a:i64 -> i64 !hw
  aa = call es a
  s = call bn_limbs 1
  r = call bn_is_zero aa s
  ret r
endfn

; the running point doubled (a = -3)
fn ec_dbl !hw
  z = call ef_isz 2
  if ne z 0
    ret
  end
  call ef_mul 5 2 2
  call ef_mul 6 1 1
  call ef_mul 7 0 6
  call ef_sub 8 0 5
  call ef_add 9 0 5
  call ef_mul 8 8 9
  call ef_add 9 8 8
  call ef_add 8 9 8
  call ef_add 9 1 2
  call ef_mul 9 9 9
  call ef_sub 9 9 6
  call ef_sub 2 9 5
  call ef_mul 5 8 8
  call ef_add 9 7 7
  call ef_add 9 9 9
  call ef_add 10 9 9
  call ef_sub 0 5 10
  call ef_sub 9 9 0
  call ef_mul 9 8 9
  call ef_mul 6 6 6
  call ef_add 6 6 6
  call ef_add 6 6 6
  call ef_add 6 6 6
  call ef_sub 1 9 6
endfn

; the point (3, 4) added to the running point
fn ec_madd !hw
  z = call ef_isz 2
  if ne z 0
    call ef_set 0 3
    call ef_set 1 4
    c = call bn_ctx 1
    one = add c 2112
    za = call es 2
    s = call bn_limbs 1
    call bn_copy za one s
    ret
  end
  call ef_mul 5 2 2
  call ef_mul 6 3 5
  call ef_mul 7 2 5
  call ef_mul 7 4 7
  call ef_sub 6 6 0
  call ef_sub 7 7 1
  h0 = call ef_isz 6
  if ne h0 0
    r0 = call ef_isz 7
    if ne r0 0
      call ec_dbl
    else
      za = call es 2
      call bn_zero za 16
    end
    ret
  end
  call ef_mul 8 6 6
  call ef_mul 9 6 8
  call ef_mul 10 0 8
  call ef_mul 2 2 6
  call ef_mul 11 7 7
  call ef_sub 11 11 9
  call ef_sub 11 11 10
  call ef_sub 0 11 10
  call ef_sub 10 10 0
  call ef_mul 10 7 10
  call ef_mul 9 1 9
  call ef_sub 1 10 9
endfn

; running point = k times the point (3, 4); k is s limbs at ka
fn ec_smul ka:i64 s:i64 !hw
  sb = shl s 3
  w = phys ka sb
  za = call es 2
  call bn_zero za 16
  i = shl s 5
  while ne i 0
    i = sub i 1
    call ec_dbl
    l = shr i 5
    v = ld64 w l
    sh = and i 31
    v = shr v sh
    v = and v 1
    if ne v 0
      call ec_madd
    end
  end
endfn

; the running point as plain x, y in slots 20, 21 (Montgomery form). 0 when it is the point at infinity
fn ec_affine -> i64 !hw
  z = call ef_isz 2
  if ne z 0
    ret 0
  end
  ; 1/Z = Z ^ (p - 2)
  s = call bn_limbs 1
  p = call bn_ctx 1
  ea = call es 22
  two = call es 23
  call bn_zero two 16
  w = phys two 8
  st64 w 0 2
  c = call bn_sub ea p two s
  zi = call es 20
  za = call es 2
  call mont_exp 1 zi za ea s
  call ef_mul 22 20 20
  call ef_mul 21 22 20
  call ef_mul 21 1 21
  call ef_mul 20 0 22
  ret 1
endfn

; a DER INTEGER at off inside the n bytes at a, as s limbs at dst. 0 when it is not one, is negative or does not fit.
; Returns the offset after it.
fn ec_der_int a:i64 n:i64 off:i64 dst:i64 s:i64 -> i64 !hw
  ok = call der_tlv a n off
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  co = call drs 1
  cl = call drs 2
  e = call drs 3
  if ne tg 2
    ret 0
  end
  if eq cl 0
    ret 0
  end
  w = phys a n
  f = ld8 w co
  if uge f 0x80
    ret 0
  end
  if eq f 0
    if ugt cl 1
      co = add co 1
      cl = sub cl 1
    end
  end
  mx = shl s 2
  if ugt cl mx
    ret 0
  end
  src = add a co
  call bn_load dst src cl s
  ret e
endfn

; ECD words: 0 the curve (0 P-256, 1 P-384), 1 the key's X and Y (2L bytes), 2 the hash, 3 its length,
; 4 the signature (DER: SEQUENCE of two INTEGERs), 5 its length. Returns 1 when the signature is right.
fn ecdsa_verify -> i64 !hw
  d = static ECD
  kb = static ECK
  rb = static ECR
  cv = ld64 d 0
  call ec_consts cv kb
  ka = addr kb
  ra = addr rb
  s = ld64 kb 80
  bl = shl s 2
  na = add ka 128
  ok = call mont_setup 1 ka s
  if eq ok 0
    ret 0
  end
  ok = call mont_setup 2 na s
  if eq ok 0
    ret 0
  end
  ; ECR numbers of 16 words: 0 r, 1 s, 2 e, 3 1/s, 4 u1, 5 u2, 6 work
  rr = ra
  ss = add ra 128
  ee = add ra 256
  wi = add ra 384
  sg = ld64 d 4
  sn = ld64 d 5
  ok = call der_tlv sg sn 0
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  co = call drs 1
  e = call drs 3
  if ne tg 0x30
    ret 0
  end
  if ne e sn
    ret 0
  end
  o2 = call ec_der_int sg e co rr s
  if eq o2 0
    ret 0
  end
  o3 = call ec_der_int sg e o2 ss s
  if ne o3 e
    ret 0
  end
  ; r and s between 1 and n - 1
  z = call bn_is_zero rr s
  if ne z 0
    ret 0
  end
  z = call bn_is_zero ss s
  if ne z 0
    ret 0
  end
  g = call bn_cmp rr na s
  if ne g 2
    ret 0
  end
  g = call bn_cmp ss na s
  if ne g 2
    ret 0
  end
  r = call ecdsa_verify2
  ret r
endfn

fn ecdsa_verify2 -> i64 !hw
  d = static ECD
  kb = static ECK
  rb = static ECR
  ka = addr kb
  ra = addr rb
  two = add ra 640
  w = phys two 8
  s = ld64 kb 80
  bl = shl s 2
  na = add ka 128
  rr = ra
  ss = add ra 128
  ee = add ra 256
  wi = add ra 384
  ; the key: on the curve, coordinates below p
  key = ld64 d 1
  qx = call es 15
  qy = call es 16
  call bn_load qx key bl s
  ky = add key bl
  call bn_load qy ky bl s
  g = call bn_cmp qx ka s
  if ne g 2
    ret 0
  end
  g = call bn_cmp qy ka s
  if ne g 2
    ret 0
  end
  call mont_to 1 qx qx
  call mont_to 1 qy qy
  ba = call es 19
  cb = add ka 256
  call mont_to 1 ba cb
  ; y^2 = x^3 - 3x + b
  call ef_mul 5 16 16
  call ef_mul 6 15 15
  call ef_mul 6 6 15
  call ef_sub 6 6 15
  call ef_sub 6 6 15
  call ef_sub 6 6 15
  call ef_add 6 6 19
  call ef_sub 5 5 6
  z = call ef_isz 5
  if eq z 0
    ret 0
  end
  ; e = the hash's leftmost bytes, as many as the order has, modulo the order
  hp = ld64 d 2
  hn = ld64 d 3
  if ugt hn bl
    hn = bl
  end
  call bn_load ee hp hn s
  g = call bn_cmp ee na s
  if ne g 2
    c = call bn_sub ee ee na s
  end
  ; 1/s = s ^ (n - 2) mod n, kept in Montgomery form; u1 = e/s, u2 = r/s
  call bn_zero two 8
  st64 w 0 2
  ex = call es 23
  c = call bn_sub ex na two s
  call mont_to 2 wi ss
  call mont_exp 2 wi wi ex s
  u1 = call es 12
  u2 = add ra 512
  call mont_mul 2 u1 ee wi
  call mont_mul 2 u2 rr wi
  ; u1 * G
  gx = call es 3
  gy = call es 4
  gxc = add ka 384
  gyc = add ka 512
  call mont_to 1 gx gxc
  call mont_to 1 gy gyc
  call ec_smul u1 s
  first = call ec_affine
  call ef_set 13 20
  call ef_set 14 21
  ; u2 * Q, then the two added
  call ef_set 3 15
  call ef_set 4 16
  call ec_smul u2 s
  if ne first 0
    call ef_set 3 13
    call ef_set 4 14
    call ec_madd
  end
  ok = call ec_affine
  if eq ok 0
    ret 0
  end
  ; x of the result, modulo the order, must be r
  xa = call es 20
  call mont_from 1 xa xa
  g = call bn_cmp xa na s
  if ne g 2
    c = call bn_sub xa xa na s
  end
  g = call bn_cmp xa rr s
  if eq g 0
    ret 1
  end
  ret 0
endfn

; ---- a public key as certificates carry it (SubjectPublicKeyInfo), and one call for every signature ----
; PKK words: 0 kind (0 not understood, 1 Ed25519, 2 RSA, 3 P-256, 4 P-384), 1 address and 2 length of the key
; (Ed25519: 32 bytes; RSA: the modulus without leading zero; curves: X and Y), 3 address and 4 length of the RSA exponent,
; 5 bits of the RSA modulus
static PKK 64
static PKH 64

fn pk_get i:i64 -> i64
  k = static PKK
  r = ld64 k i
  ret r
endfn

; the first sixteen bytes of an object identifier as two words, then its code (build/tlsgen.p)
fn oid_at a:i64 n:i64 -> i64 !hw
  if eq n 0
    ret 0
  end
  if ugt n 16
    ret 0
  end
  w = phys a n
  lo = 0
  hi = 0
  for i 0 n
    x = ld8 w i
    if ult i 8
      sh = shl i 3
      x = shl x sh
      lo = or lo x
    else
      sh = sub i 8
      sh = shl sh 3
      x = shl x sh
      hi = or hi x
    end
  end
  r = call oid_code n lo hi
  ret r
endfn

; read the n bytes of a SubjectPublicKeyInfo at a into PKK. Returns the kind, 0 when it is not understood.
fn pk_set a:i64 n:i64 -> i64 !hw
  k = static PKK
  w = phys a n
  st64 k 0 0
  ok = call der_tlv a n 0
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  co = call drs 1
  e = call drs 3
  if ne tg 0x30
    ret 0
  end
  ; AlgorithmIdentifier
  ok = call der_tlv a e co
  if eq ok 0
    ret 0
  end
  ao = call drs 1
  ae = call drs 3
  ok = call der_tlv a ae ao
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  oo = call drs 1
  ol = call drs 2
  oe = call drs 3
  if ne tg 6
    ret 0
  end
  oa = add a oo
  alg = call oid_at oa ol
  cv = 0
  if eq alg 5
    ok = call der_tlv a ae oe
    if eq ok 0
      ret 0
    end
    tg = call drs 0
    oo = call drs 1
    ol = call drs 2
    if ne tg 6
      ret 0
    end
    oa = add a oo
    cv = call oid_at oa ol
  end
  ; the key itself: BIT STRING with no unused bits
  ok = call der_tlv a e ae
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  bo = call drs 1
  bl = call drs 2
  be = call drs 3
  if ne tg 3
    ret 0
  end
  if ult bl 2
    ret 0
  end
  u = ld8 w bo
  if ne u 0
    ret 0
  end
  bo = add bo 1
  bl = sub bl 1
  if eq alg 11
    if ne bl 32
      ret 0
    end
    ka = add a bo
    st64 k 1 ka
    st64 k 2 32
    st64 k 0 1
    ret 1
  end
  if eq alg 5
    want = 0
    kind = 0
    if eq cv 6
      want = 65
      kind = 3
    end
    if eq cv 7
      want = 97
      kind = 4
    end
    if eq kind 0
      ret 0
    end
    if ne bl want
      ret 0
    end
    f = ld8 w bo
    if ne f 4
      ret 0
    end
    ka = add a bo
    ka = add ka 1
    kl = sub bl 1
    st64 k 1 ka
    st64 k 2 kl
    st64 k 0 kind
    ret kind
  end
  if eq alg 1
    r = call pk_set_rsa a be bo
    ret r
  end
  ret 0
endfn

; RSAPublicKey at off: SEQUENCE { modulus INTEGER, publicExponent INTEGER }
fn pk_set_rsa a:i64 n:i64 off:i64 -> i64 !hw
  k = static PKK
  w = phys a n
  ok = call der_tlv a n off
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  co = call drs 1
  e = call drs 3
  if ne tg 0x30
    ret 0
  end
  ok = call der_tlv a e co
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  mo = call drs 1
  ml = call drs 2
  me = call drs 3
  if ne tg 2
    ret 0
  end
  if eq ml 0
    ret 0
  end
  ; leading zero bytes are not part of the number
  loop
    if ult ml 2
      break
    end
    f = ld8 w mo
    if ne f 0
      break
    end
    mo = add mo 1
    ml = sub ml 1
  end
  ok = call der_tlv a e me
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  xo = call drs 1
  xl = call drs 2
  if ne tg 2
    ret 0
  end
  if eq xl 0
    ret 0
  end
  loop
    if ult xl 2
      break
    end
    f = ld8 w xo
    if ne f 0
      break
    end
    xo = add xo 1
    xl = sub xl 1
  end
  f = ld8 w mo
  bits = shl ml 3
  loop
    if eq f 0
      break
    end
    t = and f 0x80
    if ne t 0
      break
    end
    f = shl f 1
    bits = sub bits 1
  end
  ma = add a mo
  xa = add a xo
  st64 k 1 ma
  st64 k 2 ml
  st64 k 3 xa
  st64 k 4 xl
  st64 k 5 bits
  st64 k 0 2
  ret 2
endfn

; Is sig (sl bytes) the signature of msg (ml bytes) under the key in PKK? how: 1 Ed25519, 2 3 4 RSA PKCS #1 v1.5 with
; SHA-256 384 512, 5 6 7 ECDSA with SHA-256 384 512, 8 9 10 RSA-PSS with SHA-256 384 512. The key must be of the kind
; the signature names.
fn pk_verify how:i64 sig:i64 sl:i64 msg:i64 ml:i64 -> i64 !hw
  k = static PKK
  hb = static PKH
  ha = addr hb
  kind = ld64 k 0
  ka = ld64 k 1
  kl = ld64 k 2
  if eq how 1
    if ne kind 1
      ret 0
    end
    if ne sl 64
      ret 0
    end
    r = call ed25519_verify sig msg ml ka
    ret r
  end
  if ult how 2
    ret 0
  end
  if ugt how 10
    ret 0
  end
  h = sub how 2
  h = urem h 3
  h = add h 1
  call hash_any h msg ml ha
  hl = call hash_len h
  if uge how 5
    if ule how 7
      if ult kind 3
        ret 0
      end
      d = static ECD
      cv = sub kind 3
      st64 d 0 cv
      st64 d 1 ka
      st64 d 2 ha
      st64 d 3 hl
      st64 d 4 sig
      st64 d 5 sl
      r = call ecdsa_verify
      ret r
    end
  end
  if ne kind 2
    ret 0
  end
  xa = ld64 k 3
  xl = ld64 k 4
  bits = ld64 k 5
  ok = call rsa_public sig sl ka kl xa xl
  if eq ok 0
    ret 0
  end
  if ule how 4
    r = call rsa_pkcs1_ok kl h ha
    ret r
  end
  r = call rsa_pss_ok kl bits h ha
  ret r
endfn
