; ---------------------------------------------------------------- NeSecure crypto, all P-Type, integer only
; Post-quantum posture: nothing here relies on factoring or discrete logs. Keys are 256-bit and every primitive is
; symmetric or hash based (SHA-256, ChaCha20), which Grover's algorithm only weakens to a 128-bit search.
; Layout of the on-disk header (sector 0, little-endian u64 words):
;   0 magic "NESECV01"  1 kdf rounds  2 data sectors  3 sectors encrypted so far
;   4-5 salt(16)  6-9 verifier(32)  10-13 master key wrapped by the password key (32)
;   16-19 what follows wrong passwords (boot/main.p nes_limit)
;   20-21 salt  22-25 verifier  26-29 the same master key wrapped by the recovery key  30 "NERECV01" when there is one  31 its kdf cost
; 32-63: the drive tied to this PC's TPM and to an unchanged start (kernel/tpm.p, boot/main.p nes_tpm_*):
;   32 "NETPM001" when it is  33 bytes used from word 40  34-35 what the owner asked for, sealed with the master key
;   36-39 and 40-63 what the TPM needs to give its secret back; 36-37 are different each time, and the seal in 34-35 covers them
const RKMARK 0x313056434552454e
const NSEC 4096
; What a password check costs, kept in word 1 of the header. Below 2^32 it counts SHA-256 rounds (drives sealed before Argon2id
; still open); otherwise it is Argon2id: passes in the high half, KiB of memory in the low half. New drives: 3 passes over 64 MiB,
; the memory and passes of the second choice RFC 9106 recommends, on one lane instead of four.
const KDF_ROUNDS 0x300010000
const KDF_MAXMEM 65536
; also the scratch memory of the JPEG decoder (apps/pic.p)
static AMEM 67111936
static APAR 128
static SHC 544
static SHM 64
static DIG 32
static PW 64
static PWN 32
static KEK 32
static HFIN 32
static VFY 32
static MASTER 32
static CCS 64
static CCW 64
static CCK 64
static SEC 512
static HDR 512

; ctx words: [0..8) hash state, [8..72) message schedule, [72..136) round constants (from sha256 in P-Language/examples/bench3.p)
fn sha256 ctx:buf data:buf
  nb = len data
  nb = shr nb 6
  for blk 0 nb
    wb = shl blk 4
    for t 0 16
      ix = add wb t
      x = ld32 data ix
      x = bswap32 x
      j = add t 8
      st32 ctx j x
    end
    for t 16 64
      j = add t 8
      u = sub j 15
      x = ld32 ctx u
      s0 = rotr32 x 7
      y = rotr32 x 18
      s0 = xor s0 y
      y = shr x 3
      s0 = xor s0 y
      u = sub j 2
      x = ld32 ctx u
      s1 = rotr32 x 17
      y = rotr32 x 19
      s1 = xor s1 y
      y = shr x 10
      s1 = xor s1 y
      u = sub j 16
      x = ld32 ctx u
      s0 = add s0 x
      u = sub j 7
      x = ld32 ctx u
      s0 = add s0 x
      s0 = add s0 s1
      st32 ctx j s0
    end
    a = ld32 ctx 0
    b = ld32 ctx 1
    c = ld32 ctx 2
    d = ld32 ctx 3
    e = ld32 ctx 4
    f = ld32 ctx 5
    g = ld32 ctx 6
    h = ld32 ctx 7
    for t 0 64
      x = rotr32 e 6
      y = rotr32 e 11
      x = xor x y
      y = rotr32 e 25
      x = xor x y
      y = and e f
      z = xor e 0xffffffff
      z = and z g
      y = xor y z
      x = add x y
      x = add x h
      z = add t 72
      y = ld32 ctx z
      x = add x y
      z = add t 8
      y = ld32 ctx z
      x = add x y
      y = rotr32 a 2
      z = rotr32 a 13
      y = xor y z
      z = rotr32 a 22
      y = xor y z
      z = and a b
      k = and a c
      z = xor z k
      k = and b c
      z = xor z k
      y = add y z
      h = g
      g = f
      f = e
      e = add d x
      e = and e 0xffffffff
      d = c
      c = b
      b = a
      a = add x y
      a = and a 0xffffffff
    end
    x = ld32 ctx 0
    x = add x a
    st32 ctx 0 x
    x = ld32 ctx 1
    x = add x b
    st32 ctx 1 x
    x = ld32 ctx 2
    x = add x c
    st32 ctx 2 x
    x = ld32 ctx 3
    x = add x d
    st32 ctx 3 x
    x = ld32 ctx 4
    x = add x e
    st32 ctx 4 x
    x = ld32 ctx 5
    x = add x f
    st32 ctx 5 x
    x = ld32 ctx 6
    x = add x g
    st32 ctx 6 x
    x = ld32 ctx 7
    x = add x h
    st32 ctx 7 x
  end
endfn

; hash SHM[0..n) (n <= 55) and leave the 32-byte big-endian digest in DIG
fn sha_msg n:i64
  c = static SHC
  m = static SHM
  call sha_k c
  call sha_h c
  st8 m n 0x80
  j = add n 1
  for i j 56
    st8 m i 0
  end
  bits = shl n 3
  st8 m 56 0
  st8 m 57 0
  st8 m 58 0
  st8 m 59 0
  st8 m 60 0
  st8 m 61 0
  t = shr bits 8
  st8 m 62 t
  st8 m 63 bits
  call sha256 c m
  d = static DIG
  for i 0 8
    x = ld32 c i
    x = bswap32 x
    st32 d i x
  end
endfn

fn copy_in dst:buf off:i64 src:buf n:i64
  for i 0 n
    b = ld8 src i
    j = add off i
    st8 dst j b
  end
endfn

; password -> KEK and verifier. The 16-byte salt is word 4 of HDR. Iterated SHA-256 stretching:
;   h = SHA256(salt || password || 01); repeat rounds: h = SHA256(h || salt)
;   KEK = SHA256(h || "KEK"), VFY = SHA256(h || "VFY")
; Argon2id of the password and the header's salt into HFIN. A damaged header must not be able to ask for more memory than there is
; or for hours of work: such a cost is cut down, and the password check then fails like any wrong password
fn kdf_mem cost:i64
  t = shr cost 32
  m = and cost 0xffffffff
  if ugt t 16
    t = 16
  end
  if ugt m KDF_MAXMEM
    m = KDF_MAXMEM
  end
  if ult m 8
    m = 8
  end
  a = static APAR
  h = static HDR
  p = static PW
  pn = static PWN
  n = ld64 pn 0
  st64 a 0 m
  st64 a 1 t
  st64 a 2 n
  salt = slice h 32 16
  call copy_in a 24 salt 16
  pw = slice p 0 n
  call copy_in a 40 pw n
  mem = static AMEM
  hf = static HFIN
  call argon2id mem a hf
  for i 0 16
    st64 a i 0
  end
endfn

fn kdf_sha rounds:i64
  m = static SHM
  h = static HDR
  d = static DIG
  p = static PW
  pn = static PWN
  n = ld64 pn 0
  salt = slice h 32 16
  call copy_in m 0 salt 16
  pw = slice p 0 n
  call copy_in m 16 pw n
  k = add n 16
  st8 m k 1
  k = add k 1
  call sha_msg k
  for r 0 rounds
    call copy_in m 0 d 32
    call copy_in m 32 salt 16
    call sha_msg 48
  end
  hf = static HFIN
  call copy_in hf 0 d 32
endfn

; password (PW, PWN) and salt (HDR) -> KEK, which wraps the master key, and VFY, which tells a right password from a wrong one
fn kdf cost:i64
  t = shr cost 32
  if ne t 0
    call kdf_mem cost
  else
    if ugt cost 1000000
      cost = 1000000
    end
    call kdf_sha cost
  end
  m = static SHM
  d = static DIG
  hf = static HFIN
  call copy_in m 0 hf 32
  st8 m 32 0x4b
  st8 m 33 0x45
  st8 m 34 0x4b
  call sha_msg 35
  kk = static KEK
  call copy_in kk 0 d 32
  call copy_in m 0 hf 32
  st8 m 32 0x56
  st8 m 33 0x46
  st8 m 34 0x59
  call sha_msg 35
  vv = static VFY
  call copy_in vv 0 d 32
endfn

fn bufeq a:buf b:buf n:i64 -> i64
  r = 0
  for i 0 n
    x = ld8 a i
    y = ld8 b i
    z = xor x y
    r = or r z
  end
  if eq r 0
    ret 1
  end
  ret 0
endfn

; ---------------------------------------------------------------- ChaCha20 (RFC 8439 block function)
fn qr w:buf a:i64 b:i64 c:i64 d:i64
  x = ld32 w a
  y = ld32 w b
  z = ld32 w c
  q = ld32 w d
  x = add x y
  q = xor q x
  q = rotl32 q 16
  z = add z q
  y = xor y z
  y = rotl32 y 12
  x = add x y
  q = xor q x
  q = rotl32 q 8
  z = add z q
  y = xor y z
  y = rotl32 y 7
  st32 w a x
  st32 w b y
  st32 w c z
  st32 w d q
endfn

; keystream block (key = MASTER, nonce words n0 n1, block counter ctr) into CCW[0..16)
fn chacha_block n0:i64 n1:i64 ctr:i64
  s = static CCS
  w = static CCW
  k = static MASTER
  st32 s 0 0x61707865
  st32 s 1 0x3320646e
  st32 s 2 0x79622d32
  st32 s 3 0x6b206574
  for i 0 8
    x = ld32 k i
    j = add i 4
    st32 s j x
  end
  st32 s 12 ctr
  st32 s 13 0
  st32 s 14 n0
  st32 s 15 n1
  for i 0 16
    x = ld32 s i
    st32 w i x
  end
  for r 0 10
    call qr w 0 4 8 12
    call qr w 1 5 9 13
    call qr w 2 6 10 14
    call qr w 3 7 11 15
    call qr w 0 5 10 15
    call qr w 1 6 11 12
    call qr w 2 7 8 13
    call qr w 3 4 9 14
  end
  for i 0 16
    x = ld32 w i
    y = ld32 s i
    x = add x y
    st32 w i x
  end
endfn

; XOR the keystream for sector number sec into SEC (encrypts and decrypts alike). nonce = (sector, 0)
fn crypt_sector sec:i64
  b = static SEC
  w = static CCW
  for blk 0 8
    call chacha_block sec 0 blk
    base = shl blk 4
    for i 0 16
      j = add base i
      x = ld32 b j
      y = ld32 w i
      x = xor x y
      st32 b j x
    end
  end
endfn

; ---------------------------------------------------------------- the recovery key
; Thirty letters in six groups: 25 random ones of 5 bits each and 5 that check them, so that a slip in copying is told from a wrong key.
; The alphabet is Crockford's base 32, which has no I, L, O or U; reading one back, O is 0 and I and L are 1, and small letters will do.
static RKT 32
fn rk_sym v:i64 -> i64
  if lt v 10
    r = add v 48
    ret r
  end
  r = add v 55
  if ge v 18
    r = add r 1
  end
  if ge v 20
    r = add r 1
  end
  if ge v 22
    r = add r 1
  end
  if ge v 27
    r = add r 1
  end
  ret r
endfn

; the letter that c stands for, 0 when none
fn rk_let c:i64 -> i64
  if ge c 97
    c = sub c 32
  end
  if eq c 79
    c = 48
  end
  if eq c 73
    c = 49
  end
  if eq c 76
    c = 49
  end
  for v 0 32
    s = call rk_sym v
    if eq s c
      ret c
    end
  end
  ret 0
endfn

; the five check letters of RKT[0..25), 5 bits each in one word
fn rk_sum -> i64
  m = static SHM
  st64 m 0 0x314b522d534f654e
  t = static RKT
  s = slice t 0 25
  call copy_in m 8 s 25
  call sha_msg 33
  d = static DIG
  x = ld64 d 0
  x = and x 0x1ffffff
  ret x
endfn

; is the typed text (PW) a recovery key? 1 yes, its thirty letters are in RKT; 2 it is meant to be one but has a mistake in it; 0 no
fn rk_parse -> i64
  p = static PW
  pn = static PWN
  t = static RKT
  n = ld64 pn 0
  cnt = 0
  dash = 0
  bad = 0
  for i 0 n
    c = ld8 p i
    skip = 0
    if eq c 32
      skip = 1
    end
    if eq c 45
      skip = 1
      dash = add dash 1
    end
    if eq skip 0
      v = call rk_let c
      if eq v 0
        bad = 1
      end
      if lt cnt 30
        st8 t cnt v
      end
      cnt = add cnt 1
    end
  end
  if ne cnt 30
    bad = 1
  end
  if eq bad 0
    x = call rk_sum
    for i 0 5
      sh = mul i 5
      v = shr x sh
      v = and v 31
      v = call rk_sym v
      j = add i 25
      c = ld8 t j
      if ne c v
        bad = 1
      end
    end
  end
  if eq bad 0
    ret 1
  end
  if eq dash 5
    if gt cnt 26
      ret 2
    end
  end
  ret 0
endfn

; the recovery key in RKT -> KEK and VFY, with its own salt and cost
fn rk_kdf
  h = static HDR
  p = static PW
  pn = static PWN
  t = static RKT
  for i 0 64
    st8 p i 0
  end
  s = slice t 0 30
  call copy_in p 0 s 30
  st64 pn 0 30
  a = ld64 h 4
  b = ld64 h 5
  x = ld64 h 20
  st64 h 4 x
  x = ld64 h 21
  st64 h 5 x
  c = ld64 h 31
  call kdf c
  st64 h 4 a
  st64 h 5 b
endfn

; SHA-256 of b[0..n) where n is a multiple of 64 (the asset pack and Bedrock image are sector padded). Digest in DIG.
fn sha_buf b:buf n:i64
  c = static SHC
  m = static SHM
  call sha_k c
  call sha_h c
  s = slice b 0 n
  call sha256 c s
  st8 m 0 0x80
  for i 1 56
    st8 m i 0
  end
  bits = shl n 3
  for i 0 8
    k = sub 7 i
    k = shl k 3
    v = shr bits k
    v = and v 255
    j = add 56 i
    st8 m j v
  end
  call sha256 c m
  d = static DIG
  for i 0 8
    x = ld32 c i
    x = bswap32 x
    st32 d i x
  end
endfn

; does DIG equal the digest compiled in (as four little-endian words)? 1 or 0
fn dig_eq h0:i64 h1:i64 h2:i64 h3:i64 -> i64
  d = static DIG
  x = ld64 d 0
  if ne x h0
    ret 0
  end
  x = ld64 d 1
  if ne x h1
    ret 0
  end
  x = ld64 d 2
  if ne x h2
    ret 0
  end
  x = ld64 d 3
  if ne x h3
    ret 0
  end
  ret 1
endfn

; drive layout: sector 0 NeSecure header, 16.. asset pack (plain, hash-checked), BR_LBA.. Bedrock (read-only, hash-checked),
; VOL_LBA.. the encrypted NeOS volume (volume sector s lives at VOL_LBA + s - 1)
const ASSET_LBA 16
const BR_LBA 32784
const VOL_LBA 32912
