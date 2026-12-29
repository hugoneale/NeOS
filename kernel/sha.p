; T1: SHA-256 and SHA-512, HMAC-SHA256, HKDF-SHA256 and the TLS 1.3 key schedule helpers. A hash context is a plain
; block of memory addressed by an integer, so it can be copied to snapshot a running transcript hash.
; SHA-256 context (160 bytes): words 0-7 state, bytes 64-127 buffer, word 16 total bytes, word 17 bytes buffered.
; SHA-512 context (208 bytes): words 0-7 state, bytes 64-191 buffer, word 24 total bytes, word 25 bytes buffered.
static SHW 512
static SHB 64

fn sha_init a:i64 !hw
  call sha_kinit
  w = phys a 160
  st64 w 0 0x6a09e667
  st64 w 1 0xbb67ae85
  st64 w 2 0x3c6ef372
  st64 w 3 0xa54ff53a
  st64 w 4 0x510e527f
  st64 w 5 0x9b05688c
  st64 w 6 0x1f83d9ab
  st64 w 7 0x5be0cd19
  st64 w 16 0
  st64 w 17 0
endfn

; process the 64-byte block at address b
fn sha_block a:i64 b:i64 !hw
  w = phys a 160
  blk = phys b 64
  sk = static SHK256
  ws = static SHW
  for i 0 16
    j = shl i 2
    x = 0
    for k 0 4
      jk = add j k
      c = ld8 blk jk
      x = shl x 8
      x = or x c
    end
    st32 ws i x
  end
  for i 16 64
    i2 = sub i 2
    x = ld32 ws i2
    s1 = rotr32 x 17
    t = rotr32 x 19
    s1 = xor s1 t
    t = shr x 10
    s1 = xor s1 t
    i15 = sub i 15
    x = ld32 ws i15
    s0 = rotr32 x 7
    t = rotr32 x 18
    s0 = xor s0 t
    t = shr x 3
    s0 = xor s0 t
    i7 = sub i 7
    i16 = sub i 16
    x = ld32 ws i7
    y = ld32 ws i16
    x = add x y
    x = add x s0
    x = add x s1
    x = and x 0xffffffff
    st32 ws i x
  end
  va = ld64 w 0
  vb = ld64 w 1
  vc = ld64 w 2
  vd = ld64 w 3
  ve = ld64 w 4
  vf = ld64 w 5
  vg = ld64 w 6
  vh = ld64 w 7
  for i 0 64
    s1 = rotr32 ve 6
    t = rotr32 ve 11
    s1 = xor s1 t
    t = rotr32 ve 25
    s1 = xor s1 t
    ch = and ve vf
    ne = xor ve 0xffffffff
    t = and ne vg
    ch = xor ch t
    k = ld32 sk i
    x = ld32 ws i
    t1 = add vh s1
    t1 = add t1 ch
    t1 = add t1 k
    t1 = add t1 x
    s0 = rotr32 va 2
    t = rotr32 va 13
    s0 = xor s0 t
    t = rotr32 va 22
    s0 = xor s0 t
    mj = and va vb
    t = and va vc
    mj = xor mj t
    t = and vb vc
    mj = xor mj t
    t2 = add s0 mj
    vh = vg
    vg = vf
    vf = ve
    ve = add vd t1
    ve = and ve 0xffffffff
    vd = vc
    vc = vb
    vb = va
    va = add t1 t2
    va = and va 0xffffffff
  end
  x = ld64 w 0
  x = add x va
  x = and x 0xffffffff
  st64 w 0 x
  x = ld64 w 1
  x = add x vb
  x = and x 0xffffffff
  st64 w 1 x
  x = ld64 w 2
  x = add x vc
  x = and x 0xffffffff
  st64 w 2 x
  x = ld64 w 3
  x = add x vd
  x = and x 0xffffffff
  st64 w 3 x
  x = ld64 w 4
  x = add x ve
  x = and x 0xffffffff
  st64 w 4 x
  x = ld64 w 5
  x = add x vf
  x = and x 0xffffffff
  st64 w 5 x
  x = ld64 w 6
  x = add x vg
  x = and x 0xffffffff
  st64 w 6 x
  x = ld64 w 7
  x = add x vh
  x = and x 0xffffffff
  st64 w 7 x
endfn

fn sha_update a:i64 d:i64 n:i64 !hw
  w = phys a 160
  tot = ld64 w 16
  tot = add tot n
  st64 w 16 tot
  fill = ld64 w 17
  if eq n 0
    ret
  end
  src = phys d n
  buf = add a 64
  bw = phys buf 64
  for i 0 n
    c = ld8 src i
    st8 bw fill c
    fill = add fill 1
    if eq fill 64
      call sha_block a buf
      fill = 0
    end
  end
  st64 w 17 fill
endfn

; finish: pad, write the 32-byte digest to out. The context is spent; use sha_peek to read a running digest.
fn sha_final a:i64 out:i64 !hw
  w = phys a 160
  tot = ld64 w 16
  fill = ld64 w 17
  buf = add a 64
  bw = phys buf 64
  st8 bw fill 0x80
  fill = add fill 1
  if ugt fill 56
    for i fill 64
      st8 bw i 0
    end
    call sha_block a buf
    fill = 0
  end
  for i fill 56
    st8 bw i 0
  end
  bits = shl tot 3
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    x = shr bits sh
    k = add 56 i
    st8 bw k x
  end
  call sha_block a buf
  o = phys out 32
  for i 0 8
    v = ld64 w i
    for k 0 4
      sh = sub 3 k
      sh = shl sh 3
      x = shr v sh
      j = shl i 2
      j = add j k
      st8 o j x
    end
  end
endfn

static SHCT 160

; digest of everything hashed so far, without disturbing the running context
fn sha_peek a:i64 out:i64 !hw
  c = static SHCT
  ca = addr c
  call mem_copy ca a 160
  call sha_final ca out
endfn

; one-shot SHA-256 of n bytes at d
fn hash256 d:i64 n:i64 out:i64 !hw
  c = static SHCT
  ca = addr c
  call sha_init ca
  call sha_update ca d n
  call sha_final ca out
endfn

; ---- SHA-512 ----
static SHW5 640

fn sha5_init a:i64 !hw
  call sha_kinit
  w = phys a 208
  call sha512_h0 w
  st64 w 24 0
  st64 w 25 0
endfn

fn sha5_block a:i64 b:i64 !hw
  w = phys a 208
  blk = phys b 128
  sk = static SHK512
  ws = static SHW5
  for i 0 16
    j = shl i 3
    x = 0
    for k 0 8
      jk = add j k
      c = ld8 blk jk
      x = shl x 8
      x = or x c
    end
    st64 ws i x
  end
  for i 16 80
    i2 = sub i 2
    x = ld64 ws i2
    s1 = rotr x 19
    t = rotr x 61
    s1 = xor s1 t
    t = shr x 6
    s1 = xor s1 t
    i15 = sub i 15
    x = ld64 ws i15
    s0 = rotr x 1
    t = rotr x 8
    s0 = xor s0 t
    t = shr x 7
    s0 = xor s0 t
    i7 = sub i 7
    i16 = sub i 16
    x = ld64 ws i7
    y = ld64 ws i16
    x = add x y
    x = add x s0
    x = add x s1
    st64 ws i x
  end
  va = ld64 w 0
  vb = ld64 w 1
  vc = ld64 w 2
  vd = ld64 w 3
  ve = ld64 w 4
  vf = ld64 w 5
  vg = ld64 w 6
  vh = ld64 w 7
  for i 0 80
    s1 = rotr ve 14
    t = rotr ve 18
    s1 = xor s1 t
    t = rotr ve 41
    s1 = xor s1 t
    ch = and ve vf
    ne = xor ve -1
    t = and ne vg
    ch = xor ch t
    k = ld64 sk i
    x = ld64 ws i
    t1 = add vh s1
    t1 = add t1 ch
    t1 = add t1 k
    t1 = add t1 x
    s0 = rotr va 28
    t = rotr va 34
    s0 = xor s0 t
    t = rotr va 39
    s0 = xor s0 t
    mj = and va vb
    t = and va vc
    mj = xor mj t
    t = and vb vc
    mj = xor mj t
    t2 = add s0 mj
    vh = vg
    vg = vf
    vf = ve
    ve = add vd t1
    vd = vc
    vc = vb
    vb = va
    va = add t1 t2
  end
  x = ld64 w 0
  x = add x va
  st64 w 0 x
  x = ld64 w 1
  x = add x vb
  st64 w 1 x
  x = ld64 w 2
  x = add x vc
  st64 w 2 x
  x = ld64 w 3
  x = add x vd
  st64 w 3 x
  x = ld64 w 4
  x = add x ve
  st64 w 4 x
  x = ld64 w 5
  x = add x vf
  st64 w 5 x
  x = ld64 w 6
  x = add x vg
  st64 w 6 x
  x = ld64 w 7
  x = add x vh
  st64 w 7 x
endfn

fn sha5_update a:i64 d:i64 n:i64 !hw
  w = phys a 208
  tot = ld64 w 24
  tot = add tot n
  st64 w 24 tot
  fill = ld64 w 25
  if eq n 0
    ret
  end
  src = phys d n
  buf = add a 64
  bw = phys buf 128
  for i 0 n
    c = ld8 src i
    st8 bw fill c
    fill = add fill 1
    if eq fill 128
      call sha5_block a buf
      fill = 0
    end
  end
  st64 w 25 fill
endfn

; 64-byte digest to out
fn sha5_final a:i64 out:i64 !hw
  w = phys a 208
  tot = ld64 w 24
  fill = ld64 w 25
  buf = add a 64
  bw = phys buf 128
  st8 bw fill 0x80
  fill = add fill 1
  if ugt fill 112
    for i fill 128
      st8 bw i 0
    end
    call sha5_block a buf
    fill = 0
  end
  for i fill 120
    st8 bw i 0
  end
  bits = shl tot 3
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    x = shr bits sh
    k = add 120 i
    st8 bw k x
  end
  call sha5_block a buf
  o = phys out 64
  for i 0 8
    v = ld64 w i
    for k 0 8
      sh = sub 7 k
      sh = shl sh 3
      x = shr v sh
      j = shl i 3
      j = add j k
      st8 o j x
    end
  end
endfn

static SHC5 224

fn hash512 d:i64 n:i64 out:i64 !hw
  c = static SHC5
  ca = addr c
  call sha5_init ca
  call sha5_update ca d n
  call sha5_final ca out
endfn

; ---- HMAC-SHA256 (key at most 64 bytes) and HKDF ----
static HMK 128
static HMI 64

; out (32 bytes) = HMAC(key, msg)
fn hmac256 key:i64 kn:i64 msg:i64 mn:i64 out:i64 !hw
  kb = static HMK
  ka = addr kb
  call mem_zero ka 128
  if ugt kn 64
    call hash256 key kn ka
  else
    call mem_copy ka key kn
  end
  for i 0 64
    x = ld8 kb i
    y = xor x 0x36
    st8 kb i y
    z = xor x 0x5c
    j = add i 64
    st8 kb j z
  end
  ib = static HMI
  ia = addr ib
  c = static SHCT
  ca = addr c
  ; the two contexts must outlive the inner hash call, so use a second scratch for the inner digest
  call sha_init ca
  call sha_update ca ka 64
  call sha_update ca msg mn
  call sha_final ca ia
  call sha_init ca
  ko = add ka 64
  call sha_update ca ko 64
  call sha_update ca ia 32
  call sha_final ca out
endfn

; HKDF-Extract with SHA-256: out = HMAC(salt, ikm), 32-byte inputs
fn hkdf_extract salt:i64 ikm:i64 out:i64 !hw
  call hmac256 salt 32 ikm 32 out
endfn

static HKI 128
static HKL 8

; the next tls_xl gives n bytes (0: as many as its label usually has)
fn tls_xl_len n:i64
  h = static HKL
  st64 h 0 n
endfn

; HKDF-Expand-Label (RFC 8446, 7.1) for the TLS 1.3 labels in tls_label_*: out = first bytes of
; HMAC(secret, HkdfLabel || 0x01). ctx is the context (a transcript hash or empty, cn bytes).
fn tls_xl secret:i64 id:i64 ctx:i64 cn:i64 out:i64 !hw
  b = static HKI
  ba = addr b
  ol = call tls_label_out id
  hl = static HKL
  ov = ld64 hl 0
  if ne ov 0
    ol = ov
  end
  ll = call tls_label_len id
  w = phys ba 128
  st8 w 0 0
  st8 w 1 ol
  tl = add ll 6
  st8 w 2 tl
  for i 0 6
    c = 0x203331736c74
    s = shl i 3
    c = shr c s
    c = and c 255
    j = add i 3
    st8 w j c
  end
  lp = add ba 9
  call tls_label_put id lp
  o = add ll 9
  st8 w o cn
  o = add o 1
  cp = add ba o
  call mem_copy cp ctx cn
  o = add o cn
  st8 w o 1
  o = add o 1
  t = static SHB
  ta = addr t
  call hmac256 secret 32 ba o ta
  call mem_copy out ta ol
endfn
