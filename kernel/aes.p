; W2: AES-128 (FIPS 197) encrypt and decrypt, RFC 3394 key unwrap, and AES-CCM as used by WPA2's CCMP (802.11i:
; M = 8, L = 2). Table-free beyond the S-boxes (generated into build/tlsgen.p); not constant-time against cache
; attacks, which does not matter for a station that has no co-resident attacker process yet.
static AEST 32
static AESB 32

fn xt x:i64 -> i64
  r = shl x 1
  if uge x 128
    r = xor r 0x1b
  end
  r = and r 255
  ret r
endfn

; 176 bytes of round keys for the 16-byte key at key, written at rk
fn aes_expand rk:i64 key:i64 !hw
  call aes_init
  s = static AESS
  call mem_copy rk key 16
  w = phys rk 176
  rcon = 1
  for i 4 44
    i1 = sub i 1
    i4 = sub i 4
    b0 = shl i1 2
    t0 = ld8 w b0
    b1 = add b0 1
    t1 = ld8 w b1
    b2 = add b0 2
    t2 = ld8 w b2
    b3 = add b0 3
    t3 = ld8 w b3
    m = and i 3
    if eq m 0
      x0 = ld8 s t1
      x1 = ld8 s t2
      x2 = ld8 s t3
      x3 = ld8 s t0
      t0 = xor x0 rcon
      t1 = x1
      t2 = x2
      t3 = x3
      rcon = call xt rcon
    end
    p0 = shl i4 2
    q0 = ld8 w p0
    p1 = add p0 1
    q1 = ld8 w p1
    p2 = add p0 2
    q2 = ld8 w p2
    p3 = add p0 3
    q3 = ld8 w p3
    o0 = shl i 2
    t0 = xor t0 q0
    st8 w o0 t0
    o1 = add o0 1
    t1 = xor t1 q1
    st8 w o1 t1
    o2 = add o0 2
    t2 = xor t2 q2
    st8 w o2 t2
    o3 = add o0 3
    t3 = xor t3 q3
    st8 w o3 t3
  end
endfn

fn aes_addkey st:buf w:buf r:i64
  for i 0 16
    o = shl r 4
    o = add o i
    k = ld8 w o
    x = ld8 st i
    x = xor x k
    st8 st i x
  end
endfn

; encrypt the 16 bytes at inp with round keys rk; result at out (may be the same address)
fn aes_enc rk:i64 inp:i64 out:i64 !hw
  call aes_init
  s = static AESS
  st = static AEST
  tm = static AESB
  w = phys rk 176
  wi = phys inp 16
  for i 0 16
    x = ld8 wi i
    st8 st i x
  end
  call aes_addkey st w 0
  for r 1 11
    for i 0 16
      x = ld8 st i
      y = ld8 s x
      st8 st i y
    end
    ; ShiftRows: row r of column c moves left by r
    for c 0 4
      for rw 0 4
        src = add c rw
        src = and src 3
        src = shl src 2
        src = add src rw
        dst = shl c 2
        dst = add dst rw
        x = ld8 st src
        st8 tm dst x
      end
    end
    for i 0 16
      x = ld8 tm i
      st8 st i x
    end
    if ne r 10
      for c 0 4
        c4 = shl c 2
        a0 = ld8 st c4
        c1 = add c4 1
        a1 = ld8 st c1
        c2 = add c4 2
        a2 = ld8 st c2
        c3 = add c4 3
        a3 = ld8 st c3
        x0 = call xt a0
        x1 = call xt a1
        x2 = call xt a2
        x3 = call xt a3
        r0 = xor x0 x1
        r0 = xor r0 a1
        r0 = xor r0 a2
        r0 = xor r0 a3
        r1 = xor a0 x1
        r1 = xor r1 x2
        r1 = xor r1 a2
        r1 = xor r1 a3
        r2 = xor a0 a1
        r2 = xor r2 x2
        r2 = xor r2 x3
        r2 = xor r2 a3
        r3 = xor x0 a0
        r3 = xor r3 a1
        r3 = xor r3 a2
        r3 = xor r3 x3
        st8 st c4 r0
        st8 st c1 r1
        st8 st c2 r2
        st8 st c3 r3
      end
    end
    call aes_addkey st w r
  end
  wo = phys out 16
  for i 0 16
    x = ld8 st i
    st8 wo i x
  end
endfn

fn gm9 x:i64 -> i64
  a = call xt x
  b = call xt a
  c = call xt b
  r = xor c x
  ret r
endfn

fn gmb x:i64 -> i64
  a = call xt x
  b = call xt a
  c = call xt b
  r = xor c a
  r = xor r x
  ret r
endfn

fn gmd x:i64 -> i64
  a = call xt x
  b = call xt a
  c = call xt b
  r = xor c b
  r = xor r x
  ret r
endfn

fn gme x:i64 -> i64
  a = call xt x
  b = call xt a
  c = call xt b
  r = xor c b
  r = xor r a
  ret r
endfn

fn aes_dec rk:i64 inp:i64 out:i64 !hw
  call aes_init
  s = static AESS
  st = static AEST
  tm = static AESB
  w = phys rk 176
  wi = phys inp 16
  for i 0 16
    x = ld8 wi i
    st8 st i x
  end
  call aes_addkey st w 10
  for rr 1 11
    r = sub 10 rr
    ; InvShiftRows then InvSubBytes
    for c 0 4
      for rw 0 4
        src = sub c rw
        src = and src 3
        src = shl src 2
        src = add src rw
        dst = shl c 2
        dst = add dst rw
        x = ld8 st src
        st8 tm dst x
      end
    end
    for i 0 16
      x = ld8 tm i
      y = add x 256
      z = ld8 s y
      st8 st i z
    end
    call aes_addkey st w r
    if ne r 0
      for c 0 4
        c4 = shl c 2
        a0 = ld8 st c4
        c1 = add c4 1
        a1 = ld8 st c1
        c2 = add c4 2
        a2 = ld8 st c2
        c3 = add c4 3
        a3 = ld8 st c3
        e0 = call gme a0
        b1 = call gmb a1
        d2 = call gmd a2
        n3 = call gm9 a3
        r0 = xor e0 b1
        r0 = xor r0 d2
        r0 = xor r0 n3
        n0 = call gm9 a0
        e1 = call gme a1
        b2 = call gmb a2
        d3 = call gmd a3
        r1 = xor n0 e1
        r1 = xor r1 b2
        r1 = xor r1 d3
        d0 = call gmd a0
        n1 = call gm9 a1
        e2 = call gme a2
        b3 = call gmb a3
        r2 = xor d0 n1
        r2 = xor r2 e2
        r2 = xor r2 b3
        b0 = call gmb a0
        d1 = call gmd a1
        n2 = call gm9 a2
        e3 = call gme a3
        r3 = xor b0 d1
        r3 = xor r3 n2
        r3 = xor r3 e3
        st8 st c4 r0
        st8 st c1 r1
        st8 st c2 r2
        st8 st c3 r3
      end
    end
  end
  wo = phys out 16
  for i 0 16
    x = ld8 st i
    st8 wo i x
  end
endfn

static AESK 192
static AESU 160

; RFC 3394 unwrap with the 16-byte key kek: n bytes (a multiple of 8, 24 to 104) at inp become n - 8 bytes at out.
; Returns 1 when the integrity check value is intact.
fn aes_unwrap kek:i64 inp:i64 n:i64 out:i64 -> i64 !hw
  rkb = static AESK
  rk = addr rkb
  call aes_expand rk kek
  ub = static AESU
  ua = addr ub
  blocks = shr n 3
  nn = sub blocks 1
  if ugt nn 12
    ret 0
  end
  call mem_copy ua inp 8
  for i 0 nn
    o = shl i 3
    s = add inp 8
    s = add s o
    d = add ua 16
    d = add d o
    call mem_copy d s 8
  end
  for jj 0 6
    j = sub 5 jj
    for ii 0 nn
      i = sub nn 1
      i = sub i ii
      t = mul nn j
      t = add t i
      t = add t 1
      a7 = ld8 ub 7
      x = xor a7 t
      st8 ub 7 x
      o = shl i 3
      d = add ua 16
      d = add d o
      u8 = add ua 8
      call mem_copy u8 d 8
      call aes_dec rk ua ua
      call mem_copy d u8 8
    end
  end
  r = 1
  for k 0 8
    a = ld8 ub k
    if ne a 0xa6
      r = 0
    end
  end
  if ne r 0
    src = add ua 16
    nb = shl nn 3
    call mem_copy out src nb
  end
  ret r
endfn

; ---- AES-CCM (M = 8, L = 2) for CCMP. Descriptor words: 0 round keys, 1 nonce (13 bytes), 2 aad, 3 aad length,
; 4 input, 5 length, 6 output, 7 MIC (8 bytes). seal encrypts and writes the MIC; open decrypts and checks it.
static AESX 64
static CCSA 32
static CCA 32

fn ccm_mac desc:i64 data:i64 -> i64 !hw
  d = phys desc 64
  rk = ld64 d 0
  nonce = ld64 d 1
  aad = ld64 d 2
  an = ld64 d 3
  n = ld64 d 5
  x = static AESX
  xa = addr x
  b0 = add xa 16
  w = phys b0 16
  ; B0: flags (aad present, M=8, L=2), nonce, length
  fl = 0x59
  if eq an 0
    fl = 0x19
  end
  st8 w 0 fl
  wn = phys nonce 13
  for i 0 13
    c = ld8 wn i
    j = add i 1
    st8 w j c
  end
  hi = shr n 8
  st8 w 14 hi
  st8 w 15 n
  call aes_enc rk b0 xa
  ; AAD blocks: 2-byte length then the AAD, zero padded to 16
  if ne an 0
    ab = static CCA
    call mem_zero xa 0
    pos = 0
    total = add an 2
    wa = phys aad an
    while ult pos total
      for i 0 16
        k = add pos i
        c = 0
        if ult k total
          if eq k 0
            c = 0
          else
            if eq k 1
              c = an
            else
              kk = sub k 2
              c = ld8 wa kk
            end
          end
        end
        y = ld8 x i
        y = xor y c
        st8 x i y
      end
      call aes_enc rk xa xa
      pos = add pos 16
    end
  end
  if ne n 0
    wd = phys data n
    pos = 0
    while ult pos n
      for i 0 16
        k = add pos i
        c = 0
        if ult k n
          c = ld8 wd k
        end
        y = ld8 x i
        y = xor y c
        st8 x i y
      end
      call aes_enc rk xa xa
      pos = add pos 16
    end
  end
  ret 0
endfn

; counter-mode keystream xor for the n bytes at src to dst; counter 0 block is returned in CCSA for the MIC
fn ccm_ctr desc:i64 src:i64 dst:i64 !hw
  d = phys desc 64
  rk = ld64 d 0
  nonce = ld64 d 1
  n = ld64 d 5
  cb = static CCSA
  ca = addr cb
  wn = phys nonce 13
  st8 cb 0 1
  for i 0 13
    c = ld8 wn i
    j = add i 1
    st8 cb j c
  end
  st8 cb 14 0
  st8 cb 15 0
  ; S0 for the MIC, kept in CCA
  sb = static CCA
  sa = addr sb
  call aes_enc rk ca sa
  if ne n 0
    ws = phys src n
    wd = phys dst n
    blk = 1
    pos = 0
    while ult pos n
      st8 cb 14 0
      hb = shr blk 8
      st8 cb 14 hb
      st8 cb 15 blk
      call aes_enc rk ca ca
      for i 0 16
        k = add pos i
        if ult k n
          c = ld8 ws k
          y = ld8 cb i
          c = xor c y
          st8 wd k c
        end
      end
      st8 cb 0 1
      for i 0 13
        c = ld8 wn i
        j = add i 1
        st8 cb j c
      end
      blk = add blk 1
      pos = add pos 16
    end
  end
endfn

fn ccm_seal desc:i64 !hw
  d = phys desc 64
  inp = ld64 d 4
  out = ld64 d 6
  mic = ld64 d 7
  call ccm_mac desc inp
  x = static AESX
  sb = static CCA
  call ccm_ctr desc inp out
  wm = phys mic 8
  for i 0 8
    t = ld8 x i
    s = ld8 sb i
    t = xor t s
    st8 wm i t
  end
endfn

fn ccm_open desc:i64 -> i64 !hw
  d = phys desc 64
  inp = ld64 d 4
  out = ld64 d 6
  mic = ld64 d 7
  call ccm_ctr desc inp out
  call ccm_mac desc out
  x = static AESX
  sb = static CCA
  wm = phys mic 8
  diff = 0
  for i 0 8
    t = ld8 x i
    s = ld8 sb i
    t = xor t s
    m = ld8 wm i
    t = xor t m
    diff = or diff t
  end
  r = 0
  if eq diff 0
    r = 1
  end
  ret r
endfn
