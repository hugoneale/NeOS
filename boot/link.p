; boot/link.p: the network side of paired devices (apps/link.p has the panel's side and the tables). Runs in the network thread, which
; alone touches the network. UDP and TCP port 5870, and both are closed while this device is neither visible nor paired.
;
; Finding: a searching device broadcasts LOOK, a visible one answers HERE and its name. Paired devices find each other with WHO: a
; random number and, for each paired device, 8 bytes of HMAC(shared key, "who" and the number), so only that device knows it is meant.
;
; Pairing over TCP, I the one that asks, R the visible one. pX static key, eX a key for this pairing, nX random:
;   I to R  commitment = SHA-256(pI eI nI nameI)
;   R to I  pR eR nR nameR
;   I to R  pI eI nI nameI          (R checks the commitment)
; Both show six digits of SHA-256(everything sent). Somebody in the middle has to commit before seeing the other's random number, so
; the digits differ except in one try of a million. When a user says they are the same, his device sends HMAC(k, side) with
; k = HMAC(everything sent, X(eI,eR) X(eI,pR) X(pI,eR)); both keep the other's static key only after both have said yes.
;
; Talking: every 3 seconds the device with the smaller public key connects. A new key for each connection:
;   I to R  nonce(16) HMAC(kp, "s1" nonce)(16) eI     R to I  eR
;   k = HMAC(kp, SHA-256(all of that) X(eI,eR) X(eI,pR) X(pI,eR)), one key for each direction, then ChaCha20-Poly1305 frames.
; kp = HMAC("neos-device-link", X(pI,pR)). Neither side uses anything before the first frame has opened, which proves the other's key.
const LN_PORT 5870
const LN_UDP 0x314b4c4e
; LKW words: 0 udp socket + 1, 1 listening socket + 1, 2 tick of the last LOOK or WHO, 3 tick when the state ends, 4 tick of the last round,
; 5 sending counter, 6 receiving counter, 7 length of the last frame, 8 paired row the state ended with, 9 tick of the last DHCP try
static LKW 128
; key material and messages, by byte offset
static LKM 1024
const M_T 0
const M_P1 32
const M_P2 64
const M_P3 192
const M_DH 320
const M_K 416
const M_KS 448
const M_KR 480
const M_E 512
const M_EP 544
const M_BASE 576
const M_H 608
const M_OUT 672
const M_IN 720
const M_NON 768
const M_DESC 784
const M_UB 864
static LKB 1664
static LKC 1664

fn lkw i:i64 -> i64
  w = static LKW
  r = ld64 w i
  ret r
endfn

fn lkws i:i64 v:i64
  w = static LKW
  st64 w i v
endfn

fn lns i:i64 -> i64
  s = static DVS
  r = ld64 s i
  ret r
endfn

fn lnss i:i64 v:i64
  s = static DVS
  st64 s i v
endfn

fn lkm off:i64 -> i64 !hw
  m = static LKM
  a = addr m
  a = add a off
  ret a
endfn

; paired row r: byte offset off as an address, word i read and written
fn lkp r:i64 off:i64 -> i64 !hw
  p = static LKPE
  a = addr p
  o = shl r 8
  a = add a o
  a = add a off
  ret a
endfn

fn lkpg r:i64 i:i64 -> i64
  p = static LKPE
  o = shl r 5
  o = add o i
  v = ld64 p o
  ret v
endfn

fn lkps r:i64 i:i64 v:i64
  p = static LKPE
  o = shl r 5
  o = add o i
  st64 p o v
endfn

fn lkid off:i64 -> i64 !hw
  d = static LKID
  a = addr d
  a = add a off
  ret a
endfn

; 1 when the n bytes at a and b are the same; looks at all of them
fn ln_same a:i64 b:i64 n:i64 -> i64 !hw
  x = phys a n
  y = phys b n
  d = 0
  for i 0 n
    p = ld8 x i
    q = ld8 y i
    p = xor p q
    d = or d p
  end
  r = 0
  if eq d 0
    r = 1
  end
  ret r
endfn

fn ln_state st:i64 secs:i64 !hw
  call lnss 2 st
  now = call nc_now
  t = mul secs 100
  t = add t now
  call lkws 3 t
  call dv_bump
  ; debug console, for the tests: 'd', the state, and the digits to compare
  outb 0xe9 100
  c = add st 48
  outb 0xe9 c
  if eq st DV_COMPARE
    v = call lns 3
    d = 100000
    while ne d 0
      c = udiv v d
      c = urem c 10
      c = add c 48
      outb 0xe9 c
      d = udiv d 10
    end
    outb 0xe9 10
  end
endfn

fn ln_fail why:i64 !hw
  call lnss 8 why
  call ln_state DV_FAILED 0
endfn

; a name from the network at a: 32 bytes, printable letters, ended by a zero
fn ln_clean a:i64 !hw
  b = phys a 32
  stop = 0
  for i 0 32
    c = ld8 b i
    if lt c 32
      stop = 1
    end
    if gt c 126
      c = 63
    end
    if eq i 31
      stop = 1
    end
    if ne stop 0
      c = 0
    end
    st8 b i c
  end
  c = ld8 b 0
  if eq c 0
    st8 b 0 63
  end
endfn

; the point 9
fn ln_base -> i64 !hw
  a = call lkm M_BASE
  call mem_zero a 32
  b = phys a 32
  st8 b 0 9
  ret a
endfn

; out = X25519(secret, public); 0 when the result is zero, which only a hostile key gives
fn ln_dh out:i64 sec:i64 pub:i64 -> i64 !hw
  call x25519 out sec pub
  b = phys out 32
  x = 0
  for i 0 4
    v = ld64 b i
    x = or x v
  end
  r = 0
  if ne x 0
    r = 1
  end
  ret r
endfn

; a new key pair: secret at M_E, public at M_EP
fn ln_eph !hw
  e = call lkm M_E
  p = call lkm M_EP
  call rng_bytes e 32
  b = call ln_base
  call x25519 p e b
endfn

; this device's own key, made at the first start on this drive, and its name from it
fn ln_identity !hw
  d = static LKID
  h = ld64 d 12
  if eq h 0
    s = call lkid 0
    p = call lkid 32
    call rng_bytes s 32
    b = call ln_base
    call x25519 p s b
    n = call lkid 64
    call mem_zero n 32
    st32 d 16 0x534f654e
    st8 d 68 45
    for i 0 4
      j = shr i 1
      j = add j 32
      c = ld8 d j
      x = and i 1
      x = xor x 1
      x = mul x 4
      c = shr c x
      c = and c 15
      if ugt c 9
        c = add c 39
      end
      c = add c 48
      j = add i 69
      st8 d j c
    end
    st64 d 12 1
    call lnss 7 1
  end
endfn

; the shared key of row r from its public key
fn ln_pairkey r:i64 !hw
  o = call lkm M_DH
  s = call lkid 0
  p = call lkp r 128
  x = call ln_dh o s p
  k = call lkp r 160
  t = call lkm M_T
  call mem_zero t 32
  tb = phys t 32
  st64 tb 0 0x7665642d736f656e
  st64 tb 1 0x6b6e696c2d656369
  call hmac256 t 32 o 32 k
endfn

; HMAC(key, tag (8 bytes) and the 16 bytes at non) to M_H
fn ln_tag key:i64 tag:i64 non:i64 !hw
  o = call lkm M_OUT
  b = phys o 8
  st64 b 0 tag
  x = add o 8
  call mem_copy x non 16
  h = call lkm M_H
  call hmac256 key 32 o 24 h
endfn

; ---------------------------------------------------------------- UDP: finding each other
fn ln_udp dst:i64 port:i64 n:i64 !hw
  a = call lkm M_UB
  r = call nc_udp_send dst LN_PORT port a n
endfn

; message in M_UB: magic, kind (4 bytes each), then the body
fn ln_head kind:i64 -> i64 !hw
  a = call lkm M_UB
  b = phys a 8
  st32 b 0 LN_UDP
  st32 b 1 kind
  a = add a 8
  ret a
endfn

fn ln_who !hw
  a = call ln_head 3
  call rng_bytes a 16
  t = call lkm M_NON
  call mem_copy t a 16
  t = add a 16
  n = 24
  for r 0 8
    u = call lkpg r 0
    if ne u 0
      ip = call lkpg r 1
      if eq ip 0
        k = call lkp r 160
        call ln_tag k 0x6f6877 a
        h = call lkm M_H
        call mem_copy t h 8
        t = add t 8
        n = add n 8
      end
    end
  end
  if ugt n 24
    call ln_udp 0xffffffff LN_PORT n
  end
endfn

fn ln_udp_in n:i64 ip:i64 port:i64 !hw
  b = static LKB
  a = addr b
  if ult n 8
    ret
  end
  m = ld32 b 0
  if ne m LN_UDP
    ret
  end
  kind = ld32 b 1
  a = add a 8
  st = call lns 2
  if eq kind 1
    if eq st DV_SHOWN
      o = call ln_head 2
      s = call lkid 64
      call mem_copy o s 32
      call ln_udp ip port 40
    end
  end
  if eq kind 2
    if eq st DV_LOOKING
      if uge n 40
        call ln_clean a
        call ln_seen ip a
      end
    end
  end
  if eq kind 3
    c = sub n 24
    c = sar c 3
    for r 0 8
      u = call lkpg r 0
      if ne u 0
        k = call lkp r 160
        call ln_tag k 0x6f6877 a
        h = call lkm M_H
        t = add a 16
        for i 0 c
          if ult i 8
            q = call ln_same t h 8
            if ne q 0
              call lkps r 1 ip
              o = call ln_head 4
              call mem_copy o a 16
              call ln_tag k 0x6d61 a
              h = call lkm M_H
              x = add o 16
              call mem_copy x h 16
              call ln_udp ip port 40
              break
            end
            t = add t 8
          end
        end
      end
    end
  end
  if eq kind 4
    ; the random number has to be the last one this device sent
    if uge n 40
      o = call lkm M_NON
      q = call ln_same o a 16
      if ne q 0
        for r 0 8
          u = call lkpg r 0
          if ne u 0
            k = call lkp r 160
            call ln_tag k 0x6d61 a
            h = call lkm M_H
            t = add a 16
            q = call ln_same t h 16
            if ne q 0
              call lkps r 1 ip
            end
          end
        end
      end
    end
  end
endfn

; a visible device answered
fn ln_seen ip:i64 name:i64 !hw
  f = static LKFO
  n = call lns 4
  row = n
  for i 0 n
    j = shl i 3
    j = add j 1
    x = ld64 f j
    if eq x ip
      row = i
    end
  end
  if uge row 8
    ret
  end
  a = addr f
  j = shl row 6
  a = add a j
  a = add a 16
  call mem_copy a name 32
  j = shl row 3
  st64 f j 1
  j = add j 1
  st64 f j ip
  if eq row n
    n = add n 1
    call lnss 4 n
    call dv_bump
    ; debug console: 'f' and how many devices are found
    outb 0xe9 102
    n = add n 48
    outb 0xe9 n
  end
endfn

; ---------------------------------------------------------------- TCP helpers
; exactly n bytes to dst within secs seconds; 1 when they came
fn ln_rx s:i64 dst:i64 n:i64 secs:i64 -> i64 !hw
  t0 = call nc_now
  lim = mul secs 100
  got = 0
  while ult got n
    now = call nc_now
    dt = sub now t0
    if uge dt lim
      ret 0
    end
    left = sub lim dt
    a = add dst got
    w = sub n got
    r = call nc_tcp_recv s a w left
    if le r 0
      ret 0
    end
    got = add got r
  end
  ret 1
endfn

fn ln_tx s:i64 a:i64 n:i64 -> i64 !hw
  x = call nc_tcp_send s a n
  r = 0
  if eq x n
    r = 1
  end
  ret r
endfn

; ---------------------------------------------------------------- pairing
; own message (public key, key for this pairing, random, name) at offset off; 112 bytes
fn ln_hello off:i64 !hw
  a = call lkm off
  p = call lkid 32
  call mem_copy a p 32
  x = add a 32
  p = call lkm M_EP
  call mem_copy x p 32
  x = add a 64
  call rng_bytes x 16
  x = add a 80
  p = call lkid 64
  call mem_copy x p 32
endfn

; after the three messages: digits to compare, and k. side 0 asked, 1 was visible; 1 when the keys are sound
fn ln_agree side:i64 -> i64 !hw
  t = call lkm M_T
  m = call lkm M_P1
  ; P1 (32) and P2 (112, of its 128), P3 (112 of 128) lie one after the other with the gaps zero
  call hash256 m 288 t
  x = call lkm M_H
  call mem_copy x t 32
  xb = phys x 40
  st64 xb 4 0x7374696769642020
  o = call lkm M_IN
  call hash256 x 40 o
  ob = phys o 32
  v = ld64 ob 0
  v = urem v 1000000
  call lnss 3 v
  p2 = call lkm M_P2
  p3 = call lkm M_P3
  e = call lkm M_E
  me = call lkid 0
  d = call lkm M_DH
  d1 = add d 32
  d2 = add d 64
  a = 0
  b = 0
  c = 0
  if eq side 0
    q = add p2 32
    a = call ln_dh d e q
    b = call ln_dh d1 e p2
    c = call ln_dh d2 me q
  else
    q = add p3 32
    a = call ln_dh d e q
    b = call ln_dh d1 me q
    c = call ln_dh d2 e p3
  end
  k = call lkm M_K
  call hmac256 t 32 d 96 k
  r = and a b
  r = and r c
  ret r
endfn

; both users compare. The connection s is open; peer is the other's message (112 bytes)
fn ln_compare s:i64 side:i64 peer:i64 !hw
  k = call lkm M_K
  o = call lkm M_OUT
  ob = phys o 40
  call lnss 5 0
  call ln_state DV_COMPARE 120
  mine = 0
  theirs = 0
  loop
    now = call nc_now
    until_ = call lkw 3
    if ge now until_
      call ln_fail 5
      break
    end
    left = sub until_ now
    left = udiv left 100
    call lnss 9 left
    q = call lns 0
    if eq q LQ_STOP
      call lnss 0 0
      call lnss 5 2
    end
    a = call lns 5
    if eq a 2
      st8 ob 0 78
      x = call ln_tx s o 1
      call ln_state DV_IDLE 0
      break
    end
    if eq a 1
      if eq mine 0
        mine = 1
        st64 ob 0 side
        h = call lkm M_H
        call hmac256 k 32 o 8 h
        st8 ob 0 89
        x = add o 1
        call mem_copy x h 32
        x = call ln_tx s o 33
        call lnss 2 DV_WAITING
        call dv_bump
      end
    end
    if eq theirs 0
      ; the state first, then the bytes. The other side closes the moment it has said yes, and the network service may take in its
      ; answer and its close between the two questions: asked the other way round, that was "no bytes" and then "closed", and this
      ; side gave up a pairing the other side had already stored
      cs = call nc_tcp_state s
      av = call nc_tcp_avail s
      if ne av 0
        i = call lkm M_IN
        x = call ln_rx s i 1 3
        ib = phys i 32
        c = ld8 ib 0
        if ne c 89
          call ln_fail 2
          break
        end
        x = call ln_rx s i 32 3
        y = xor side 1
        st64 ob 0 y
        h = call lkm M_H
        call hmac256 k 32 o 8 h
        c = call ln_same i h 32
        c = and c x
        if eq c 0
          call ln_fail 3
          break
        end
        theirs = 1
      else
        if ne cs TS_EST
          call ln_fail 2
          break
        end
      end
    end
    both = and mine theirs
    if ne both 0
      r = call ln_keep peer
      if lt r 0
        call ln_fail 4
      else
        ip = call nc_tcp_peer s
        call lkps r 1 ip
        call lkws 8 r
        ; for the desktop: which row the user has just said yes to (shell/hive.p)
        r1 = add r 1
        call lnss 11 r1
        call ln_state DV_PAIRED 0
      end
      break
    end
    call sched_sleep 5
  end
endfn

; keep the device whose message is at peer; its row or -1
fn ln_keep peer:i64 -> i64 !hw
  row = -1
  for r 0 8
    j = sub 7 r
    u = call lkpg j 0
    if eq u 0
      row = j
    end
  end
  for r 0 8
    u = call lkpg r 0
    if ne u 0
      a = call lkp r 128
      q = call ln_same a peer 32
      if ne q 0
        row = r
      end
    end
  end
  if lt row 0
    ret -1
  end
  a = call lkp row 0
  call mem_zero a 256
  a = call lkp row 128
  call mem_copy a peer 32
  a = call lkp row 96
  n = add peer 80
  call mem_copy a n 32
  call ln_clean a
  call ln_pairkey row
  call lkps row 0 1
  call lnss 7 1
  ret row
endfn

fn ln_wipe !hw
  a = call lkm 0
  call mem_zero a 672
endfn

; this device asks the found device at ip
fn ln_pair_ask ip:i64 !hw
  call ln_wipe
  s = call nc_tcp_connect ip LN_PORT
  if lt s 0
    call ln_fail 1
    ret
  end
  call ln_eph
  call ln_hello M_P3
  p1 = call lkm M_P1
  p2 = call lkm M_P2
  p3 = call lkm M_P3
  call hash256 p3 112 p1
  o = call lkm M_OUT
  ob = phys o 40
  st8 ob 0 80
  x = add o 1
  call mem_copy x p1 32
  ok = call ln_tx s o 33
  if ne ok 0
    ok = call ln_rx s p2 112 15
  end
  if ne ok 0
    ok = call ln_tx s p3 112
  end
  if eq ok 0
    call ln_fail 1
  else
    ok = call ln_agree 0
    if eq ok 0
      call ln_fail 3
    else
      call ln_compare s 0 p2
    end
  end
  call nc_tcp_close s
  call ln_wipe
endfn

; this device is visible and somebody connected; the first byte was 80
fn ln_pair_serve s:i64 !hw
  call ln_wipe
  p1 = call lkm M_P1
  p2 = call lkm M_P2
  p3 = call lkm M_P3
  ok = call ln_rx s p1 32 15
  if ne ok 0
    call ln_eph
    call ln_hello M_P2
    ok = call ln_tx s p2 112
  end
  if ne ok 0
    ok = call ln_rx s p3 112 15
  end
  if eq ok 0
    ; still visible: somebody only knocked
    call ln_wipe
    ret
  end
  h = call lkm M_H
  call hash256 p3 112 h
  ok = call ln_same h p1 32
  if ne ok 0
    ok = call ln_agree 1
  end
  if eq ok 0
    call ln_fail 3
  else
    call ln_compare s 1 p3
  end
  call ln_wipe
endfn

; ---------------------------------------------------------------- talking
; keys of a connection. t1 (64 bytes) at M_P1 and eR (32) after it at M_P1 + 64; other: the other's key for this connection
fn ln_keys side:i64 r:i64 other:i64 -> i64 !hw
  t = call lkm M_P1
  h = call lkm M_K
  call hash256 t 96 h
  e = call lkm M_E
  me = call lkid 0
  pub = call lkp r 128
  d = call lkm M_DH
  d1 = add d 32
  d2 = add d 64
  a = call ln_dh d e other
  b = 0
  c = 0
  if eq side 0
    b = call ln_dh d1 e pub
    c = call ln_dh d2 me other
  else
    b = call ln_dh d1 me other
    c = call ln_dh d2 e pub
  end
  ; hash and shared secrets are one message: M_K moves in front of M_DH
  o = call lkm M_P3
  call mem_copy o h 32
  x = add o 32
  call mem_copy x d 96
  kp = call lkp r 160
  call hmac256 kp 32 o 128 h
  ob = phys o 8
  st64 ob 0 1
  x = call lkm M_KS
  y = call lkm M_KR
  if ne side 0
    z = x
    x = y
    y = z
  end
  call hmac256 h 32 o 8 x
  st64 ob 0 2
  call hmac256 h 32 o 8 y
  call lkws 5 0
  call lkws 6 0
  q = and a b
  q = and q c
  ret q
endfn

fn ln_desc key:i64 ctr:i64 inp:i64 n:i64 out:i64 -> i64 !hw
  d = call lkm M_DESC
  b = phys d 80
  non = add d 64
  st64 b 0 key
  st64 b 1 non
  st64 b 2 0
  st64 b 3 0
  st64 b 4 inp
  st64 b 5 n
  st64 b 6 out
  st64 b 8 ctr
  st64 b 9 0
  ret d
endfn

; send the n bytes at LKC + 32 as one frame: length (2 bytes), ciphertext and tag
fn ln_frame s:i64 n:i64 -> i64 !hw
  c = static LKC
  ca = addr c
  ca = add ca 32
  b = static LKB
  ba = addr b
  st16 b 0 n
  out = add ba 2
  k = call lkm M_KS
  ctr = call lkw 5
  d = call ln_desc k ctr ca n out
  call aead_seal d
  ctr = add ctr 1
  call lkws 5 ctr
  m = add n 18
  r = call ln_tx s ba m
  ret r
endfn

; the next frame, opened, to LKC + 32; its length, or -1
fn ln_unframe s:i64 -> i64 !hw
  c = static LKC
  ca = addr c
  ca = add ca 32
  b = static LKB
  ba = addr b
  x = call ln_rx s ba 2 3
  if eq x 0
    ret -1
  end
  n = ld16 b 0
  if ugt n 1100
    ret -1
  end
  m = add n 16
  x = call ln_rx s ba m 3
  if eq x 0
    ret -1
  end
  k = call lkm M_KR
  ctr = call lkw 6
  d = call ln_desc k ctr ba n ca
  x = call aead_open d
  if eq x 0
    ret -1
  end
  ctr = add ctr 1
  call lkws 6 ctr
  ret n
endfn

; how this device is, then the messages for row r, then the end mark. 1 when all went out
fn ln_say_all s:i64 r:i64 !hw -> i64
  c = static LKC
  st64 c 4 1
  v = call sys_get SYS_LOAD
  st64 c 5 v
  v = call sys_get SYS_RAM
  st64 c 6 v
  v = call sys_get SYS_RAMUSED
  st64 c 7 v
  v = call sys_get SYS_UP
  st64 c 8 v
  u = static AGU
  v = ld64 u 5
  n = 0
  for i 0 16
    x = shr v i
    x = and x 1
    n = add n x
  end
  v = n
  st64 c 9 v
  ; whether more shared records wait here than fit in one batch: the calling side then comes back sooner
  hq = static SHRQ
  j = add r 16
  v = ld64 hq j
  st64 c 10 v
  x = call ln_frame s 56
  if eq x 0
    ret 0
  end
  o = static LKOUT
  oa = addr o
  ca = addr c
  for i 0 8
    w = mul i 136
    u1 = ld64 o w
    j = add w 1
    to = ld64 o j
    if eq u1 1
      if eq to r
        j = add w 2
        v = ld64 o j
        st64 c 4 v
        j = add w 3
        n = ld64 o j
        if ugt n 1024
          n = 1024
        end
        j = mul w 8
        j = add j oa
        j = add j 32
        t = add ca 40
        call mem_copy t j n
        n = add n 8
        x = call ln_frame s n
        if eq x 0
          ret 0
        end
        st64 o w 2
      end
    end
  end
  x = call ln_shr_out s r
  if eq x 0
    ret 0
  end
  st64 c 4 9
  x = call ln_frame s 8
  ret x
endfn

; the batch of shared records for row r (apps/link.p, SHRO), one frame of kind 4 each. Only to a device this one shares with
fn ln_shr_out s:i64 r:i64 !hw -> i64
  h = static SHRO
  st = ld64 h 0
  hr = ld64 h 1
  sh = call lkpg r 10
  if ne st 1
    ret 1
  end
  if ne hr r
    ret 1
  end
  if eq sh 0
    ret 1
  end
  st64 h 0 2
  c = static LKC
  ca = addr c
  ha = addr h
  tot = ld64 h 2
  if ugt tot 65536
    ret 1
  end
  pos = 0
  while ult pos tot
    w = add pos 64
    w = shr w 3
    n = ld64 h w
    if ugt n 1080
      break
    end
    src = add ha pos
    src = add src 72
    t = add ca 40
    call mem_copy t src n
    st64 c 4 4
    m = add n 8
    x = call ln_frame s m
    if eq x 0
      ret 0
    end
    n = add n 7
    n = and n -8
    pos = add pos n
    pos = add pos 8
  end
  ret 1
endfn

; a shared record came from row r: into SHRI when the desktop has taken the last batch, else it is dropped and comes again
fn ln_shr_in r:i64 n:i64 !hw
  sh = call lkpg r 10
  if eq sh 0
    ret
  end
  h = static SHRI
  st = ld64 h 0
  if eq st 0
    st64 h 1 r
    st64 h 2 0
    st64 h 0 3
    st = 3
  end
  if ne st 3
    ret
  end
  hr = ld64 h 1
  if ne hr r
    ret
  end
  n = sub n 8
  if ugt n 1080
    ret
  end
  tot = ld64 h 2
  m = add n 7
  m = and m -8
  need = add tot m
  need = add need 72
  if ugt need 65600
    ret
  end
  w = add tot 64
  w = shr w 3
  st64 h w n
  c = static LKC
  ca = addr c
  src = add ca 40
  dst = addr h
  dst = add dst tot
  dst = add dst 72
  call mem_copy dst src n
  tot = add tot m
  tot = add tot 8
  st64 h 2 tot
endfn

; the connection is over: what came is the desktop's now
fn ln_shr_done
  h = static SHRI
  st = ld64 h 0
  if eq st 3
    st64 h 0 1
  end
endfn

; the messages for row r that went out are done (ok 1) or wait for the next time
fn ln_sent r:i64 ok:i64
  o = static LKOUT
  for i 0 8
    w = mul i 136
    u = ld64 o w
    j = add w 1
    to = ld64 o j
    if eq u 2
      if eq to r
        v = xor ok 1
        st64 o w v
      end
    end
  end
  h = static SHRO
  u = ld64 h 0
  to = ld64 h 1
  if eq u 2
    if eq to r
      v = xor ok 1
      st64 h 0 v
    end
  end
endfn

; frames until the end mark; 1 when it came
fn ln_hear s:i64 r:i64 -> i64 !hw
  c = static LKC
  ca = addr c
  b = static LKIN
  ba = addr b
  loop
    n = call ln_unframe s
    if lt n 8
      ret 0
    end
    k = ld64 c 4
    if eq k 9
      ret 1
    end
    if eq k 1
      if uge n 48
        for i 0 5
          j = add i 5
          v = ld64 c j
          j = add i 3
          call lkps r j v
        end
      end
      if uge n 56
        hq = static SHRQ
        v = ld64 c 10
        j = add r 24
        st64 hq j v
      end
    end
    if eq k 4
      call ln_shr_in r n
    end
    if eq k 2
      call ln_in r k n
    end
    if eq k 3
      call ln_in r k n
    end
  end
  ret 0
endfn

; a message for the shell, in the first free place; it is lost when there is none, and the other side is not told
fn ln_in r:i64 k:i64 n:i64 !hw
  c = static LKC
  ca = addr c
  b = static LKIN
  ba = addr b
  n = sub n 8
  for i 0 8
    w = mul i 136
    u = ld64 b w
    if eq u 0
      j = mul w 8
      j = add j ba
      j = add j 32
      t = add ca 40
      call mem_copy j t n
      j = add w 1
      st64 b j r
      j = add w 2
      st64 b j k
      j = add w 3
      st64 b j n
      st64 b w 1
      ret
    end
  end
endfn

fn ln_alive r:i64 !hw
  t = call sys_get SYS_UP
  call lkps r 2 t
  o = call lkpg r 9
  call lkps r 9 1
  if eq o 0
    ; debug console: 't1', a paired device is there
    outb 0xe9 116
    outb 0xe9 49
  end
  call dv_bump
endfn

; this device connects to row r and both say what they have
fn ln_talk r:i64 !hw
  ip = call lkpg r 1
  s = call nc_tcp_connect ip LN_PORT
  ok = 0
  if ge s 0
    call ln_eph
    t = call lkm M_P1
    call rng_bytes t 16
    kp = call lkp r 160
    call ln_tag kp 0x3173 t
    h = call lkm M_H
    x = add t 16
    call mem_copy x h 16
    x = add t 32
    p = call lkm M_EP
    call mem_copy x p 32
    o = call lkm M_OUT
    ob = phys o 1
    st8 ob 0 83
    ok = call ln_tx s o 1
    if ne ok 0
      ok = call ln_tx s t 64
    end
    x = add t 64
    if ne ok 0
      ok = call ln_rx s x 32 10
    end
    if ne ok 0
      ok = call ln_keys 0 r x
    end
    if ne ok 0
      ok = call ln_say_all s r
    end
    if ne ok 0
      ok = call ln_hear s r
    end
    call ln_shr_done
    call ln_sent r ok
    call nc_tcp_close s
    call ln_wipe
  end
  if ne ok 0
    call ln_alive r
  else
    ; its address may have changed: look for it again
    call lkps r 1 0
    call lkps r 9 0
    call dv_bump
  end
endfn

; somebody connected and sent 83
fn ln_serve s:i64 !hw
  t = call lkm M_P1
  ok = call ln_rx s t 64 3
  if eq ok 0
    ret
  end
  row = -1
  x = add t 16
  for r 0 8
    u = call lkpg r 0
    if ne u 0
      kp = call lkp r 160
      call ln_tag kp 0x3173 t
      h = call lkm M_H
      q = call ln_same h x 16
      if ne q 0
        row = r
      end
    end
  end
  if lt row 0
    ret
  end
  call ln_eph
  p = call lkm M_EP
  x = add t 64
  call mem_copy x p 32
  ok = call ln_tx s x 32
  if ne ok 0
    x = add t 32
    ok = call ln_keys 1 row x
  end
  if ne ok 0
    ok = call ln_hear s row
  end
  call ln_shr_done
  if ne ok 0
    call ln_alive row
    ip = call nc_tcp_peer s
    call lkps row 1 ip
    ok = call ln_say_all s row
    call ln_sent row ok
  end
  call ln_wipe
endfn

; ---------------------------------------------------------------- the round
fn ln_request !hw
  q = call lns 0
  if eq q 0
    ret
  end
  a = call lns 1
  call lnss 0 0
  if eq q LQ_SHOW
    call ln_state DV_SHOWN 120
  end
  if eq q LQ_LOOK
    call lnss 4 0
    call lkws 2 0
    call ln_state DV_LOOKING 60
  end
  if eq q LQ_STOP
    call ln_state DV_IDLE 0
  end
  if eq q LQ_PAIR
    f = static LKFO
    j = shl a 3
    j = add j 1
    ip = ld64 f j
    call ln_pair_ask ip
  end
  if eq q LQ_FORGET
    p = call lkp a 0
    call mem_zero p 256
    o = static LKOUT
    for i 0 8
      w = mul i 136
      j = add w 1
      x = ld64 o j
      if eq x a
        st64 o w 0
      end
    end
    h = static SHRO
    x = ld64 h 1
    u = ld64 h 0
    if eq x a
      if eq u 1
        st64 h 0 0
      end
    end
    call lnss 7 1
    call dv_bump
  end
endfn

; the network service was started again: the sockets this side remembers went with the old one
fn ln_lost !hw
  call lkws 0 0
  call lkws 1 0
endfn

fn ln_sockets on:i64 !hw
  u = call lkw 0
  l = call lkw 1
  if ne on 0
    if eq u 0
      x = call nc_udp_open LN_PORT
      x = add x 1
      call lkws 0 x
    end
    if eq l 0
      x = call nc_tcp_listen LN_PORT
      x = add x 1
      call lkws 1 x
    end
  else
    if ne u 0
      u = sub u 1
      call nc_udp_close u
      call lkws 0 0
    end
    if ne l 0
      l = sub l 1
      call nc_tcp_close l
      call lkws 1 0
    end
  end
endfn

; one round; 1 while the network thread should come back soon
fn ln_round !hw -> i64
  up = call lns 6
  my = call nc_cached 1
  if eq up 0
    ret 0
  end
  if eq my 0
    ret 0
  end
  call ln_identity
  call ln_request
  st = call lns 2
  now = call nc_now
  until_ = call lkw 3
  timed = 0
  if eq st DV_SHOWN
    timed = 1
  end
  if eq st DV_LOOKING
    timed = 1
  end
  if ne timed 0
    left = sub until_ now
    if le left 0
      call ln_state DV_IDLE 0
      st = DV_IDLE
      timed = 0
      left = 0
    end
    left = udiv left 100
    call lnss 9 left
  end
  peers = 0
  for r 0 8
    u = call lkpg r 0
    peers = add peers u
  end
  on = or peers timed
  call ln_sockets on
  if eq on 0
    ret 0
  end
  ; what came by UDP
  us = call lkw 0
  us = sub us 1
  b = static LKB
  ba = addr b
  if ge us 0
    for i 0 8
      n = call nc_udp_recv us ba 512 0
      if lt n 0
        break
      end
      ip = call nc_udp_peer us 0
      port = call nc_udp_peer us 1
      call ln_udp_in n ip port
    end
  end
  ; a connection
  l = call lkw 1
  l = sub l 1
  if ge l 0
    cs = call nc_tcp_state l
    if ne cs TS_LISTEN
      if ne cs TS_SYNRCVD
        i = call lkm M_IN
        ib = phys i 1
        x = call ln_rx l i 1 2
        if ne x 0
          c = ld8 ib 0
          if eq c 80
            if eq st DV_SHOWN
              call ln_pair_serve l
            end
          end
          if eq c 83
            call ln_serve l
          end
        end
        call nc_tcp_close l
        call lkws 1 0
        ret 1
      end
    end
  end
  last = call lkw 2
  dt = sub now last
  if eq st DV_LOOKING
    if ugt dt 100
      call lkws 2 now
      a = call ln_head 1
      call ln_udp 0xffffffff LN_PORT 8
    end
  else
    if ne peers 0
      if ugt dt 500
        call lkws 2 now
        call ln_who
      end
    end
  end
  ; talk to the paired devices this one calls
  last = call lkw 4
  dt = sub now last
  up = call sys_get SYS_UP
  if ugt dt 50
    for r 0 8
      u = call lkpg r 0
      ip = call lkpg r 1
      if ne u 0
        seen = call lkpg r 2
        ago = sub up seen
        if gt ago 15
          x = call lkpg r 9
          if ne x 0
            call lkps r 9 0
            call dv_bump
          end
        end
        if ne ip 0
          mine = call ln_first r
          if ne mine 0
            q = call ln_waiting r
            if ugt dt 300
              q = 1
            end
            if ne q 0
              call lkws 4 now
              call ln_talk r
            end
          end
        end
      end
    end
  end
  ret 1
endfn

; 1 when this device's public key is the smaller one: it makes the connections to row r
fn ln_first r:i64 -> i64 !hw
  a = call lkid 32
  b = call lkp r 128
  x = phys a 32
  y = phys b 32
  v = 0
  for i 0 32
    p = ld8 x i
    q = ld8 y i
    if ne p q
      if ult p q
        v = 1
      end
      break
    end
  end
  ret v
endfn

fn ln_waiting r:i64 -> i64
  o = static LKOUT
  v = 0
  for i 0 8
    w = mul i 136
    u = ld64 o w
    j = add w 1
    to = ld64 o j
    if eq u 1
      if eq to r
        v = 1
      end
    end
  end
  h = static SHRO
  u = ld64 h 0
  to = ld64 h 1
  if eq u 1
    if eq to r
      v = 1
    end
  end
  ; the other side said it has more: go and get it, once
  hq = static SHRQ
  j = add r 24
  u = ld64 hq j
  if ne u 0
    st64 hq j 0
    v = 1
  end
  ret v
endfn

