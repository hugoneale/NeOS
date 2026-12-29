; T11: AES-128-GCM (NIST SP 800-38D) for TLS 1.3's TLS_AES_128_GCM_SHA256, the suite every TLS 1.3 server must offer.
; AES is kernel/aes.p's. The multiplication for the tag goes bit by bit: slow and simple, with no table to index by secret data.
; (AES itself still looks its S-box up by secret bytes, see kernel/aes.p.) The description is aead_seal's: words 0 key
; (16 bytes), 1 nonce (12 bytes), 2 additional data, 3 its length, 4 input, 5 its length, 6 output; the 16-byte tag follows
; the ciphertext.
static GCK 208
static GCH 64
static GCB 64

fn gc_be64 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 8
  v = 0
  for i 0 8
    x = ld8 w i
    v = shl v 8
    v = or v x
  end
  ret v
endfn

; Z = Z * H in GF(2^128)
fn gcm_mul
  g = static GCH
  zh = ld64 g 2
  zl = ld64 g 3
  vh = ld64 g 0
  vl = ld64 g 1
  rh = 0
  rl = 0
  for i 0 128
    bit = 0
    if ult i 64
      sh = sub 63 i
      bit = shr zh sh
    else
      sh = sub 127 i
      bit = shr zl sh
    end
    bit = and bit 1
    if ne bit 0
      rh = xor rh vh
      rl = xor rl vl
    end
    lsb = and vl 1
    vl = shr vl 1
    c = shl vh 63
    vl = or vl c
    vh = shr vh 1
    if ne lsb 0
      vh = xor vh 0xe100000000000000
    end
  end
  st64 g 2 rh
  st64 g 3 rl
endfn

; the n bytes at a into the tag, block after block, the last one filled with zeros
fn gcm_absorb a:i64 n:i64 !hw
  g = static GCH
  b = static GCB
  ba = addr b
  blk = add ba 32
  off = 0
  while ult off n
    left = sub n off
    if ugt left 16
      left = 16
    end
    call mem_zero blk 16
    src = add a off
    call mem_copy blk src left
    xh = call gc_be64 blk 0
    xl = call gc_be64 blk 8
    zh = ld64 g 2
    zl = ld64 g 3
    zh = xor zh xh
    zl = xor zl xl
    st64 g 2 zh
    st64 g 3 zl
    call gcm_mul
    off = add off 16
  end
endfn

fn gcm_setup key:i64 nonce:i64 !hw
  k = static GCK
  g = static GCH
  b = static GCB
  ka = addr k
  ba = addr b
  call aes_expand ka key
  ks = add ba 16
  call mem_zero ba 16
  call aes_enc ka ba ks
  h = call gc_be64 ks 0
  l = call gc_be64 ks 8
  st64 g 0 h
  st64 g 1 l
  st64 g 2 0
  st64 g 3 0
  ; the counter block: the nonce and 1; its encryption masks the tag
  call mem_copy ba nonce 12
  st8 b 12 0
  st8 b 13 0
  st8 b 14 0
  st8 b 15 1
  ej = add ba 48
  call aes_enc ka ba ej
endfn

fn gcm_ctr src:i64 dst:i64 n:i64 !hw
  k = static GCK
  b = static GCB
  ka = addr k
  ba = addr b
  ks = add ba 16
  if eq n 0
    ret
  end
  ws = phys src n
  wd = phys dst n
  off = 0
  while ult off n
    ; the last four bytes of the counter block count up
    i = 15
    loop
      x = ld8 b i
      x = add x 1
      x = and x 255
      st8 b i x
      if ne x 0
        break
      end
      if eq i 12
        break
      end
      i = sub i 1
    end
    call aes_enc ka ba ks
    for j 0 16
      p = add off j
      if ult p n
        x = ld8 ws p
        kj = add 16 j
        y = ld8 b kj
        x = xor x y
        st8 wd p x
      end
    end
    off = add off 16
  end
endfn

; the tag, after the additional data (an bytes) and the ciphertext (cn bytes) were absorbed, to out
fn gcm_tag an:i64 cn:i64 out:i64 !hw
  g = static GCH
  b = static GCB
  zh = ld64 g 2
  zl = ld64 g 3
  ab = shl an 3
  cb = shl cn 3
  zh = xor zh ab
  zl = xor zl cb
  st64 g 2 zh
  st64 g 3 zl
  call gcm_mul
  zh = ld64 g 2
  zl = ld64 g 3
  w = phys out 16
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    x = shr zh sh
    k = add 48 i
    m = ld8 b k
    x = xor x m
    st8 w i x
    x = shr zl sh
    k = add 56 i
    m = ld8 b k
    x = xor x m
    k = add 8 i
    st8 w k x
  end
endfn

fn gcm_seal desc:i64 !hw
  d = phys desc 64
  key = ld64 d 0
  nonce = ld64 d 1
  aad = ld64 d 2
  an = ld64 d 3
  inp = ld64 d 4
  n = ld64 d 5
  out = ld64 d 6
  call gcm_setup key nonce
  call gcm_ctr inp out n
  call gcm_absorb aad an
  call gcm_absorb out n
  tg = add out n
  call gcm_tag an n tg
endfn

fn gcm_open desc:i64 -> i64 !hw
  d = phys desc 64
  key = ld64 d 0
  nonce = ld64 d 1
  aad = ld64 d 2
  an = ld64 d 3
  inp = ld64 d 4
  n = ld64 d 5
  out = ld64 d 6
  t = static GCB
  ta = addr t
  call gcm_setup key nonce
  call gcm_absorb aad an
  call gcm_absorb inp n
  call gcm_tag an n ta
  ; the counter block's place holds the tag now; put the counter back before decrypting
  tg = add inp n
  wb = phys tg 16
  diff = 0
  for i 0 16
    x = ld8 t i
    y = ld8 wb i
    z = xor x y
    diff = or diff z
  end
  if ne diff 0
    ret 0
  end
  call mem_copy ta nonce 12
  st8 t 12 0
  st8 t 13 0
  st8 t 14 0
  st8 t 15 1
  call gcm_ctr inp out n
  ret 1
endfn
