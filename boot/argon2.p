; Argon2id (RFC 9106) with one lane and version 0x13, over BLAKE2b: the memory-hard password hash behind NeSecure.
;   argon2id mem par out
;     mem  (m + 3) blocks of 1024 bytes: m blocks of work memory and three scratch blocks
;     par  word 0 m in KiB (8 or more), 1 passes, 2 password length; the salt is 16 bytes at byte 24, the password at byte 40
;     out  32 bytes
; tests/test_argon2.py checks it against the reference library.
static B2H 64
static B2V 128
static B2M 128
static B2ST 24
static B2S 192
; B2ST words: 0 bytes in B2M, 1 bytes hashed before them, 2 output length
static A2H0 72
static A2V 64
static A2R 1024
static A2Q 1024

fn b2_sigma
  s = static B2S
  st64 s 0 0x0706050403020100
  st64 s 1 0x0f0e0d0c0b0a0908
  st64 s 2 0x060d0f0908040a0e
  st64 s 3 0x0305070b02000c01
  st64 s 4 0x0d0f0205000c080b
  st64 s 5 0x0409010706030e0a
  st64 s 6 0x0e0b0c0d01030907
  st64 s 7 0x080f00040a050602
  st64 s 8 0x0f0a040207050009
  st64 s 9 0x0d0308060c0b010e
  st64 s 10 0x03080b000a060c02
  st64 s 11 0x09010e0f05070d04
  st64 s 12 0x0a040d0e0f01050c
  st64 s 13 0x0b08020903060700
  st64 s 14 0x0903010c0e070b0d
  st64 s 15 0x0a020608040f0005
  st64 s 16 0x0800030b090e0f06
  st64 s 17 0x050a0401070d020c
  st64 s 18 0x050106070408020a
  st64 s 19 0x000d0c030e090b0f
endfn

fn b2_iv h:buf at:i64
  st64 h at 0x6a09e667f3bcc908
  i = add at 1
  st64 h i 0xbb67ae8584caa73b
  i = add at 2
  st64 h i 0x3c6ef372fe94f82b
  i = add at 3
  st64 h i 0xa54ff53a5f1d36f1
  i = add at 4
  st64 h i 0x510e527fade682d1
  i = add at 5
  st64 h i 0x9b05688c2b3e6c1f
  i = add at 6
  st64 h i 0x1f83d9abfb41bd6b
  i = add at 7
  st64 h i 0x5be0cd19137e2179
endfn

fn b2_g a:i64 b:i64 c:i64 d:i64 x:i64 y:i64
  v = static B2V
  va = ld64 v a
  vb = ld64 v b
  vc = ld64 v c
  vd = ld64 v d
  va = add va vb
  va = add va x
  vd = xor vd va
  vd = rotr vd 32
  vc = add vc vd
  vb = xor vb vc
  vb = rotr vb 24
  va = add va vb
  va = add va y
  vd = xor vd va
  vd = rotr vd 16
  vc = add vc vd
  vb = xor vb vc
  vb = rotr vb 63
  st64 v a va
  st64 v b vb
  st64 v c vc
  st64 v d vd
endfn

; compress B2M; last is 1 for the final block
fn b2_block last:i64
  h = static B2H
  v = static B2V
  m = static B2M
  s = static B2S
  q = static B2ST
  for i 0 8
    x = ld64 h i
    st64 v i x
  end
  call b2_iv v 8
  t = ld64 q 1
  x = ld64 v 12
  x = xor x t
  st64 v 12 x
  if ne last 0
    x = ld64 v 14
    x = xor x -1
    st64 v 14 x
  end
  for r 0 12
    k = urem r 10
    k = shl k 4
    for i 0 8
      a = shl i 1
      a = add a k
      e = ld8 s a
      x = ld64 m e
      a = add a 1
      e = ld8 s a
      y = ld64 m e
      if lt i 4
        b = add i 4
        c = add i 8
        d = add i 12
        call b2_g i b c d x y
      else
        a = sub i 4
        b = add i 1
        b = and b 3
        b = add b 4
        c = add i 2
        c = and c 3
        c = add c 8
        d = add i 3
        d = and d 3
        d = add d 12
        call b2_g a b c d x y
      end
    end
  end
  for i 0 8
    x = ld64 v i
    j = add i 8
    y = ld64 v j
    x = xor x y
    y = ld64 h i
    x = xor x y
    st64 h i x
  end
endfn

fn b2_init n:i64
  h = static B2H
  q = static B2ST
  m = static B2M
  call b2_sigma
  call b2_iv h 0
  x = ld64 h 0
  x = xor x 0x01010000
  x = xor x n
  st64 h 0 x
  st64 q 0 0
  st64 q 1 0
  st64 q 2 n
  for i 0 16
    st64 m i 0
  end
endfn

fn b2_byte b:i64
  q = static B2ST
  m = static B2M
  n = ld64 q 0
  if eq n 128
    t = ld64 q 1
    t = add t 128
    st64 q 1 t
    call b2_block 0
    n = 0
  end
  st8 m n b
  n = add n 1
  st64 q 0 n
endfn

fn b2_put b:buf n:i64
  for i 0 n
    x = ld8 b i
    call b2_byte x
  end
endfn

fn b2_u32 v:i64
  for i 0 4
    k = shl i 3
    x = shr v k
    x = and x 255
    call b2_byte x
  end
endfn

fn b2_final out:buf at:i64
  q = static B2ST
  m = static B2M
  h = static B2H
  n = ld64 q 0
  t = ld64 q 1
  t = add t n
  st64 q 1 t
  for i n 128
    st8 m i 0
  end
  call b2_block 1
  l = ld64 q 2
  for i 0 l
    x = ld8 h i
    j = add at i
    st8 out j x
  end
endfn

; one BlaMka quarter round on four words of A2R
fn a2_g a:i64 b:i64 c:i64 d:i64
  v = static A2R
  va = ld64 v a
  vb = ld64 v b
  vc = ld64 v c
  vd = ld64 v d
  x = and va 0xffffffff
  y = and vb 0xffffffff
  x = mul x y
  x = shl x 1
  va = add va vb
  va = add va x
  vd = xor vd va
  vd = rotr vd 32
  x = and vc 0xffffffff
  y = and vd 0xffffffff
  x = mul x y
  x = shl x 1
  vc = add vc vd
  vc = add vc x
  vb = xor vb vc
  vb = rotr vb 24
  x = and va 0xffffffff
  y = and vb 0xffffffff
  x = mul x y
  x = shl x 1
  va = add va vb
  va = add va x
  vd = xor vd va
  vd = rotr vd 16
  x = and vc 0xffffffff
  y = and vd 0xffffffff
  x = mul x y
  x = shl x 1
  vc = add vc vd
  vc = add vc x
  vb = xor vb vc
  vb = rotr vb 63
  st64 v a va
  st64 v b vb
  st64 v c vc
  st64 v d vd
endfn

; permute the 16 words made of 8 pairs: pair p starts at word b + p * s
fn a2_p b:i64 s:i64
  w0 = b
  w1 = add w0 1
  w2 = add w0 s
  w3 = add w2 1
  w4 = add w2 s
  w5 = add w4 1
  w6 = add w4 s
  w7 = add w6 1
  w8 = add w6 s
  w9 = add w8 1
  wa = add w8 s
  wb = add wa 1
  wc = add wa s
  wd = add wc 1
  we = add wc s
  wf = add we 1
  call a2_g w0 w4 w8 wc
  call a2_g w1 w5 w9 wd
  call a2_g w2 w6 wa we
  call a2_g w3 w7 wb wf
  call a2_g w0 w5 wa wf
  call a2_g w1 w6 wb wc
  call a2_g w2 w7 w8 wd
  call a2_g w3 w4 w9 we
endfn

; block d = G(block x, block y), all in mem, xored over what was there when mix is 1
fn a2_fill mem:buf x:i64 y:i64 d:i64 mix:i64
  xw = shl x 7
  yw = shl y 7
  dw = shl d 7
  r = static A2R
  q = static A2Q
  for i 0 128
    j = add xw i
    a = ld64 mem j
    j = add yw i
    b = ld64 mem j
    a = xor a b
    st64 r i a
    st64 q i a
  end
  for i 0 8
    b = shl i 4
    call a2_p b 2
  end
  for i 0 8
    b = shl i 1
    call a2_p b 16
  end
  for i 0 128
    a = ld64 r i
    b = ld64 q i
    a = xor a b
    j = add dw i
    if ne mix 0
      b = ld64 mem j
      a = xor a b
    end
    st64 mem j a
  end
endfn

; the variable-length hash H' for a 1024-byte block: H0, two numbers -> block k of mem
fn a2_first mem:buf k:i64
  h = static A2H0
  v = static A2V
  call b2_init 64
  call b2_u32 1024
  call b2_put h 64
  call b2_u32 k
  call b2_u32 0
  call b2_final v 0
  base = shl k 7
  for i 0 30
    for j 0 4
      x = ld64 v j
      o = shl i 2
      o = add o j
      o = add o base
      st64 mem o x
    end
    call b2_init 64
    call b2_put v 64
    call b2_final v 0
  end
  for j 0 8
    x = ld64 v j
    o = add base 120
    o = add o j
    st64 mem o x
  end
endfn

fn argon2id mem:buf par:buf out:buf
  m = ld64 par 0
  t = ld64 par 1
  n = ld64 par 2
  salt = slice par 24 16
  pw = slice par 40 n
  h = static A2H0
  call b2_init 64
  call b2_u32 1
  call b2_u32 32
  call b2_u32 m
  call b2_u32 t
  call b2_u32 0x13
  call b2_u32 2
  call b2_u32 n
  call b2_put pw n
  call b2_u32 16
  call b2_put salt 16
  call b2_u32 0
  call b2_u32 0
  call b2_final h 0
  call a2_first mem 0
  call a2_first mem 1
  q = and m -4
  sl = shr q 2
  ; scratch blocks: q the input of the address generator, q + 1 its output, q + 2 zeros
  zi = shl q 7
  ab = add q 1
  ai = shl ab 7
  zr = add q 2
  zo = shl zr 7
  for r 0 t
    mix = 0
    if ne r 0
      mix = 1
    end
    for s 0 4
      ind = 0
      if eq r 0
        if lt s 2
          ind = 1
          for i 0 128
            j = add zi i
            st64 mem j 0
            j = add zo i
            st64 mem j 0
          end
          st64 mem zi r
          j = add zi 2
          st64 mem j s
          j = add zi 3
          st64 mem j q
          j = add zi 4
          st64 mem j t
          j = add zi 5
          st64 mem j 2
        end
      end
      base = mul s sl
      for i 0 sl
        if ne ind 0
          k = and i 127
          if eq k 0
            j = add zi 6
            c = ld64 mem j
            c = add c 1
            st64 mem j c
            call a2_fill mem zr q ab 0
            call a2_fill mem zr ab ab 0
          end
        end
        cur = add base i
        skip = 0
        if eq r 0
          if lt cur 2
            skip = 1
          end
        end
        if eq skip 0
          prev = sub cur 1
          if eq cur 0
            prev = sub q 1
          end
          pw7 = shl prev 7
          j1 = 0
          if ne ind 0
            k = and i 127
            k = add k ai
            j1 = ld64 mem k
          else
            j1 = ld64 mem pw7
          end
          j1 = and j1 0xffffffff
          area = sub cur 1
          start = 0
          if ne r 0
            area = sub q sl
            area = add area i
            area = sub area 1
            start = add s 1
            start = and start 3
            start = mul start sl
          end
          x = mul j1 j1
          x = shr x 32
          x = mul area x
          x = shr x 32
          ref = sub area 1
          ref = sub ref x
          ref = add ref start
          ref = urem ref q
          call a2_fill mem prev ref cur mix
        end
      end
    end
  end
  last = sub q 1
  last = shl last 10
  call b2_init 32
  call b2_u32 32
  for i 0 1024
    j = add last i
    x = ld8 mem j
    call b2_byte x
  end
  call b2_final out 0
  ; leave nothing of the password behind
  for i 0 8
    st64 h i 0
  end
endfn
