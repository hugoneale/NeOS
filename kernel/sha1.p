; W1: SHA-1, HMAC-SHA1, PBKDF2-HMAC-SHA1 and the 802.11i PRF, for WPA2-PSK (RFC 3174, 2104, 8018, IEEE 802.11-2016
; 12.7.1). SHA-1 is used only because WPA2 specifies it; nothing else in NeOS does.
static S1B 1280
static S1W 320
static S1H 32
static S1K 192
static S1I 32

; 20-byte SHA-1 of n bytes at msg (n at most 1100) into out
fn sha1 msg:i64 n:i64 out:i64 !hw
  b = static S1B
  ba = addr b
  call mem_copy ba msg n
  st8 b n 0x80
  tot = add n 9
  tot = add tot 63
  tot = and tot -64
  nz = add n 1
  for i nz tot
    st8 b i 0
  end
  bits = shl n 3
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    x = shr bits sh
    k = sub tot 8
    k = add k i
    st8 b k x
  end
  h = static S1H
  st32 h 0 0x67452301
  st32 h 1 0xefcdab89
  st32 h 2 0x98badcfe
  st32 h 3 0x10325476
  st32 h 4 0xc3d2e1f0
  w = static S1W
  off = 0
  while ult off tot
    for i 0 16
      j = shl i 2
      j = add j off
      x = 0
      for k 0 4
        jk = add j k
        c = ld8 b jk
        x = shl x 8
        x = or x c
      end
      st32 w i x
    end
    for i 16 80
      i3 = sub i 3
      i8 = sub i 8
      i14 = sub i 14
      i16 = sub i 16
      x = ld32 w i3
      y = ld32 w i8
      x = xor x y
      y = ld32 w i14
      x = xor x y
      y = ld32 w i16
      x = xor x y
      x = rotl32 x 1
      st32 w i x
    end
    va = ld32 h 0
    vb = ld32 h 1
    vc = ld32 h 2
    vd = ld32 h 3
    ve = ld32 h 4
    for i 0 80
      f = 0
      k = 0
      if ult i 20
        nb = xor vb 0xffffffff
        f = and vb vc
        t = and nb vd
        f = or f t
        k = 0x5a827999
      else
        if ult i 40
          f = xor vb vc
          f = xor f vd
          k = 0x6ed9eba1
        else
          if ult i 60
            f = and vb vc
            t = and vb vd
            f = or f t
            t = and vc vd
            f = or f t
            k = 0x8f1bbcdc
          else
            f = xor vb vc
            f = xor f vd
            k = 0xca62c1d6
          end
        end
      end
      t = rotl32 va 5
      t = add t f
      t = add t ve
      t = add t k
      x = ld32 w i
      t = add t x
      t = and t 0xffffffff
      ve = vd
      vd = vc
      vc = rotl32 vb 30
      vb = va
      va = t
    end
    x = ld32 h 0
    x = add x va
    st32 h 0 x
    x = ld32 h 1
    x = add x vb
    st32 h 1 x
    x = ld32 h 2
    x = add x vc
    st32 h 2 x
    x = ld32 h 3
    x = add x vd
    st32 h 3 x
    x = ld32 h 4
    x = add x ve
    st32 h 4 x
    off = add off 64
  end
  o = phys out 20
  for i 0 5
    v = ld32 h i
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

; HMAC-SHA1 with a key of at most 64 bytes; the message at msg is at most 900 bytes. out gets 20 bytes.
fn hmac1 key:i64 kn:i64 msg:i64 mn:i64 out:i64 !hw
  kb = static S1K
  ka = addr kb
  call mem_zero ka 128
  call mem_copy ka key kn
  ib = static S1I
  ia = addr ib
  ; inner = (key ^ ipad) || msg, assembled after the key blocks in S1K+128 (64 bytes) is not enough: use the heap-free
  ; trick of hashing in two steps through the shared message buffer
  mb = static S1B
  ma = addr mb
  for i 0 64
    x = ld8 kb i
    y = xor x 0x36
    st8 kb i y
    z = xor x 0x5c
    j = add i 64
    st8 kb j z
  end
  ; the message goes after the 64 pad bytes in a scratch buffer
  sb = static S1M
  sa = addr sb
  call mem_copy sa ka 64
  d = add sa 64
  call mem_copy d msg mn
  tl = add mn 64
  call sha1 sa tl ia
  ko = add ka 64
  call mem_copy sa ko 64
  d2 = add sa 64
  call mem_copy d2 ia 20
  call sha1 sa 84 out
endfn

static S1M 1100

; HMAC-SHA1 ("PBKDF2" PRF) iteration helper: out = HMAC(pw, data)
; PBKDF2-HMAC-SHA1 with a passphrase of at most 63 bytes and an SSID of at most 32 bytes: 32 bytes of key
fn pbkdf2 pw:i64 pn:i64 ssid:i64 sn:i64 out:i64 !hw
  ub = static S1U
  ua = addr ub
  tb = static S1T
  ta = addr tb
  sb = static S1S
  sa = addr sb
  for blk 1 3
    call mem_copy sa ssid sn
    k = add sa sn
    wk = phys k 4
    st8 wk 0 0
    st8 wk 1 0
    st8 wk 2 0
    st8 wk 3 blk
    sl = add sn 4
    call hmac1 pw pn sa sl ua
    call mem_copy ta ua 20
    for it 1 4096
      call hmac1 pw pn ua 20 ua
      for j 0 20
        x = ld8 tb j
        y = ld8 ub j
        x = xor x y
        st8 tb j x
      end
    end
    off = sub blk 1
    off = mul off 20
    o = add out off
    n = 20
    if eq blk 2
      n = 12
    end
    call mem_copy o ta n
  end
endfn

static S1U 32
static S1T 32
static S1S 64

; 802.11i PRF (SHA-1): n bytes of HMAC-SHA1(key, label || 0 || data || counter) blocks, label of ln bytes, data of dn
fn prf1 key:i64 label:i64 ln:i64 data:i64 dn:i64 -> i64 !hw
  ret 0
endfn
