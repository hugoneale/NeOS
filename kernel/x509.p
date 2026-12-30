; T7: X.509 certificate chains (RFC 5280 subset): DER walking, validity dates against the CMOS clock, subjectAltName host
; names (with one leading wildcard label), basicConstraints cA, key usage, issuer/subject names and each signature (RSA,
; ECDSA on P-256 and P-384, Ed25519: kernel/pk.p) up to something trusted. Trusted are: the root certificates NeOS carries
; (build/rootsgen.p, made from kernel/roots.pem), and keys the caller names: an Ed25519 key (x509_add_anchor) or the SHA-256
; of any SubjectPublicKeyInfo (x509_add_spki).
; Not done: revocation, name constraints (a certificate that marks them critical is refused), path length limits, policies.
static DRS 64
static X5C 2048
static X5A 192
static X5T 64
static X5P 288
static X5H 32
; X5C: 8 certificates of 32 words: 0 address, 1 length, 2 tbs address, 3 tbs length, 4 issuer address, 5 issuer length,
;   6 subject address, 7 subject length, 8 not-before, 9 not-after (YYYYMMDDHHMMSS), 10 Ed25519 key address (0 = none),
;   11 signature address (0 = none), 12 is a CA, 13 SAN names address, 14 SAN names length, 15 signature length,
;   16 how it is signed (kernel/pk.p's numbers, 0 not understood), 17 SubjectPublicKeyInfo address, 18 its length,
;   19 key usage (0 not stated, else 1, + 2 may sign certificates), 20 extended key usage (0 not stated, 1 names servers,
;   2 names only other uses), 21 already part of the path, 22 has a critical extension NeOS does not understand
; X5P: 8 SHA-256 values of trusted SubjectPublicKeyInfos, word 32 their count

fn xg c:i64 i:i64 -> i64
  t = static X5C
  k = shl c 5
  k = add k i
  r = ld64 t k
  ret r
endfn

fn xs c:i64 i:i64 v:i64
  t = static X5C
  k = shl c 5
  k = add k i
  st64 t k v
endfn

; TLV at offset off of the n bytes at a: DRS words 0 tag, 1 content offset, 2 content length, 3 end offset
fn der_tlv a:i64 n:i64 off:i64 -> i64 !hw
  if uge off n
    ret 0
  end
  w = phys a n
  tag = ld8 w off
  o1 = add off 1
  if uge o1 n
    ret 0
  end
  l = ld8 w o1
  hdr = 2
  ln = l
  if uge l 0x80
    if eq l 0x81
      o2 = add off 2
      if uge o2 n
        ret 0
      end
      ln = ld8 w o2
      hdr = 3
    else
      if eq l 0x82
        o2 = add off 2
        o3 = add off 3
        if uge o3 n
          ret 0
        end
        h = ld8 w o2
        lo = ld8 w o3
        h = shl h 8
        ln = or h lo
        hdr = 4
      else
        ret 0
      end
    end
  end
  co = add off hdr
  e = add co ln
  if ugt e n
    ret 0
  end
  d = static DRS
  st64 d 0 tag
  st64 d 1 co
  st64 d 2 ln
  st64 d 3 e
  ret 1
endfn

fn drs i:i64 -> i64
  d = static DRS
  r = ld64 d i
  ret r
endfn

; digits of a UTCTime/GeneralizedTime at a (tag decides the layout) as YYYYMMDDHHMMSS
fn der_time a:i64 off:i64 ln:i64 tag:i64 -> i64 !hw
  w = phys a 1
  p = add a off
  s = phys p ln
  v = 0
  start = 0
  if eq tag 0x17
    yy = 0
    c0 = ld8 s 0
    c1 = ld8 s 1
    c0 = sub c0 48
    c1 = sub c1 48
    yy = mul c0 10
    yy = add yy c1
    v = 2000
    if uge yy 50
      v = 1900
    end
    v = add v yy
    start = 2
  else
    for i 0 4
      c = ld8 s i
      c = sub c 48
      v = mul v 10
      v = add v c
    end
    start = 4
  end
  for i 0 5
    k = shl i 1
    k = add k start
    c0 = ld8 s k
    k1 = add k 1
    c1 = ld8 s k1
    c0 = sub c0 48
    c1 = sub c1 48
    x = mul c0 10
    x = add x c1
    v = mul v 100
    v = add v x
  end
  ret v
endfn

; the current time from the CMOS real-time clock as YYYYMMDDHHMMSS (0 if the clock is not readable)
fn cmos_read r:i64 -> i64 !hw
  f = call irq_save
  outb 0x70 r
  v = inb 0x71
  call irq_restore f
  v = and v 255
  ret v
endfn

fn bcd v:i64 b:i64 -> i64
  if ne b 0
    ret v
  end
  h = shr v 4
  l = and v 15
  r = mul h 10
  r = add r l
  ret r
endfn

fn rtc_now -> i64 !hw
  t0 = call kst_get 2
  loop
    a = call cmos_read 10
    a = and a 0x80
    if eq a 0
      break
    end
    t1 = call kst_get 2
    dt = sub t1 t0
    if ugt dt 10
      ret 0
    end
    pause
  end
  rb = call cmos_read 11
  bin = and rb 4
  sec = call cmos_read 0
  min = call cmos_read 2
  hr = call cmos_read 4
  day = call cmos_read 7
  mon = call cmos_read 8
  yr = call cmos_read 9
  sec = call bcd sec bin
  min = call bcd min bin
  hr2 = hr
  pm = and hr 0x80
  hr2 = and hr 0x7f
  hr2 = call bcd hr2 bin
  h12 = and rb 2
  if eq h12 0
    if ne pm 0
      hr2 = add hr2 12
      if eq hr2 24
        hr2 = 12
      end
    end
  end
  day = call bcd day bin
  mon = call bcd mon bin
  yr = call bcd yr bin
  v = add 2000 yr
  v = mul v 100
  v = add v mon
  v = mul v 100
  v = add v day
  v = mul v 100
  v = add v hr2
  v = mul v 100
  v = add v min
  v = mul v 100
  v = add v sec
  ret v
endfn

; ---- certificate parsing ----
; 1 when the n bytes at a contain the three bytes b0 b1 b2
fn has3 a:i64 n:i64 b0:i64 b1:i64 b2:i64 -> i64 !hw
  if ult n 3
    ret 0
  end
  w = phys a n
  lim = sub n 2
  r = 0
  for i 0 lim
    x = ld8 w i
    if eq x b0
      i1 = add i 1
      y = ld8 w i1
      if eq y b1
        i2 = add i 2
        z = ld8 w i2
        if eq z b2
          r = 1
        end
      end
    end
  end
  ret r
endfn

; the code (build/tlsgen.p) of the object identifier at off, which must lie before lim; 0 when there is none.
; DRS is left on that element.
fn der_oid a:i64 lim:i64 off:i64 -> i64 !hw
  ok = call der_tlv a lim off
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  if ne tg 6
    ret 0
  end
  oo = call drs 1
  ol = call drs 2
  oa = add a oo
  r = call oid_at oa ol
  ret r
endfn

; the extensions of certificate c: the q..qend bytes of a hold Extension after Extension
fn x509_exts c:i64 a:i64 q:i64 qend:i64 -> i64 !hw
  while ult q qend
    ok = call der_tlv a qend q
    if eq ok 0
      ret 0
    end
    eo = call drs 1
    ee = call drs 3
    code = call der_oid a ee eo
    r = call drs 3
    ok = call der_tlv a ee r
    if eq ok 0
      ret 0
    end
    crit = 0
    t3 = call drs 0
    if eq t3 1
      bo = call drs 1
      crit = call pk8 a bo
      r = call drs 3
      ok = call der_tlv a ee r
      if eq ok 0
        ret 0
      end
    end
    t3 = call drs 0
    if ne t3 4
      ret 0
    end
    vo = call drs 1
    vl = call drs 2
    ve = call drs 3
    va = add a vo
    known = 0
    if eq code 12
      ; subjectAltName: SEQUENCE { GeneralName* }
      known = 1
      ok = call der_tlv a ve vo
      if eq ok 0
        ret 0
      end
      no = call drs 1
      nl = call drs 2
      na = add a no
      call xs c 13 na
      call xs c 14 nl
    end
    if eq code 13
      known = 1
      ca = call has3 va vl 1 1 0xff
      call xs c 12 ca
    end
    if eq code 14
      ; keyUsage: BIT STRING, keyCertSign is bit 5
      known = 1
      ok = call der_tlv a ve vo
      if eq ok 0
        ret 0
      end
      bo = call drs 1
      bl = call drs 2
      ku = 1
      if uge bl 2
        b1 = add bo 1
        x = call pk8 a b1
        x = and x 4
        if ne x 0
          ku = 3
        end
      end
      call xs c 19 ku
    end
    if eq code 15
      ; extKeyUsage: SEQUENCE { OID* }
      known = 1
      ok = call der_tlv a ve vo
      if eq ok 0
        ret 0
      end
      uo = call drs 1
      ue = call drs 3
      eku = 2
      while ult uo ue
        u = call der_oid a ue uo
        okd = call drs 3
        if ule okd uo
          ret 0
        end
        uo = okd
        if eq u 16
          eku = 1
        end
        if eq u 17
          eku = 1
        end
      end
      call xs c 20 eku
    end
    if eq known 0
      if ne crit 0
        call xs c 22 1
      end
    end
    q = ee
  end
  ret 1
endfn

fn x509_parse c:i64 a:i64 n:i64 -> i64 !hw
  call xs c 0 a
  call xs c 1 n
  for i 2 32
    call xs c i 0
  end
  ok = call der_tlv a n 0
  if eq ok 0
    ret 0
  end
  t = call drs 0
  if ne t 0x30
    ret 0
  end
  c0 = call drs 1
  cend = call drs 3
  ; tbsCertificate
  ok = call der_tlv a cend c0
  if eq ok 0
    ret 0
  end
  tcont = call drs 1
  tend = call drs 3
  ta = add a c0
  tl = sub tend c0
  call xs c 2 ta
  call xs c 3 tl
  ; signatureAlgorithm
  ok = call der_tlv a cend tend
  if eq ok 0
    ret 0
  end
  stg = call drs 0
  if ne stg 0x30
    ret 0
  end
  sco = call drs 1
  send = call drs 3
  code = call der_oid a send sco
  how = 0
  if eq code 11
    how = 1
  end
  if uge code 2
    if ule code 4
      how = code
    end
  end
  if uge code 8
    if ule code 10
      how = sub code 3
    end
  end
  call xs c 16 how
  ; signatureValue: BIT STRING with no unused bits
  ok = call der_tlv a cend send
  if eq ok 0
    ret 0
  end
  bt = call drs 0
  bo = call drs 1
  bl = call drs 2
  if ne bt 3
    ret 0
  end
  if ult bl 2
    ret 0
  end
  ub = call pk8 a bo
  if ne ub 0
    ret 0
  end
  sg = add a bo
  sg = add sg 1
  bl = sub bl 1
  call xs c 11 sg
  call xs c 15 bl
  ; walk the TBS fields: version (certificates before version 3 have no names for hosts and are not accepted)
  p = tcont
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  if ne tg 0xa0
    ret 0
  end
  ; serial number
  p = call drs 3
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  ; signature algorithm: the signed part must name the same one as the part around it (RFC 5280, 4.1.1.2)
  p = call drs 3
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  ie = call drs 3
  inl = sub ie p
  oul = sub send tend
  if ne inl oul
    ret 0
  end
  ina = add a p
  oua = add a tend
  same = call mem_eq ina oua inl
  if eq same 0
    ret 0
  end
  ; issuer
  p = call drs 3
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  io = add a p
  il = call drs 3
  il = sub il p
  call xs c 4 io
  call xs c 5 il
  ; validity
  p = call drs 3
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  vo = call drs 1
  vend = call drs 3
  ok = call der_tlv a vend vo
  if eq ok 0
    ret 0
  end
  t1 = call drs 0
  o1 = call drs 1
  l1 = call drs 2
  p2 = call drs 3
  okt = call der_time_ok t1 l1
  if eq okt 0
    ret 0
  end
  nb = call der_time a o1 l1 t1
  ok = call der_tlv a vend p2
  if eq ok 0
    ret 0
  end
  t2 = call drs 0
  o2 = call drs 1
  l2 = call drs 2
  okt = call der_time_ok t2 l2
  if eq okt 0
    ret 0
  end
  na = call der_time a o2 l2 t2
  call xs c 8 nb
  call xs c 9 na
  ; subject
  p = vend
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  so = add a p
  sl = call drs 3
  sl = sub sl p
  call xs c 6 so
  call xs c 7 sl
  ; subjectPublicKeyInfo
  p = call drs 3
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  po = add a p
  p = call drs 3
  pl = add a p
  pl = sub pl po
  call xs c 17 po
  call xs c 18 pl
  kind = call pk_set po pl
  if eq kind 1
    kp = call pk_get 1
    call xs c 10 kp
  end
  ; extensions: [3] { SEQUENCE { Extension* } }
  while ult p tend
    ok = call der_tlv a tend p
    if eq ok 0
      ret 0
    end
    tg = call drs 0
    xo = call drs 1
    xe = call drs 3
    if eq tg 0xa3
      ok = call der_tlv a xe xo
      if eq ok 0
        ret 0
      end
      q = call drs 1
      qend = call drs 3
      ok = call x509_exts c a q qend
      if eq ok 0
        ret 0
      end
    end
    p = xe
  end
  ret 1
endfn

; a UTCTime must be 13 bytes and a GeneralizedTime 15, as DER writes them (YYMMDDHHMMSSZ, YYYYMMDDHHMMSSZ)
fn der_time_ok tag:i64 ln:i64 -> i64
  if eq tag 0x17
    if eq ln 13
      ret 1
    end
  end
  if eq tag 0x18
    if eq ln 15
      ret 1
    end
  end
  ret 0
endfn


; ---- what is trusted ----
fn x509_add_anchor a:i64 !hw
  t = static X5A
  ta = addr t
  n = ld64 t 20
  if ult n 4
    o = shl n 5
    d = add ta o
    call mem_copy d a 32
    n = add n 1
    st64 t 20 n
  end
endfn

; trust the key whose SubjectPublicKeyInfo has the SHA-256 at a (32 bytes): any kind of key, wherever it stands in a chain
fn x509_add_spki a:i64 !hw
  t = static X5P
  ta = addr t
  n = ld64 t 32
  if ult n 8
    o = shl n 5
    d = add ta o
    call mem_copy d a 32
    n = add n 1
    st64 t 32 n
  end
endfn

fn x509_clear_anchors
  t = static X5A
  st64 t 20 0
  u = static X5P
  st64 u 32 0
endfn

fn key_is_anchor k:i64 -> i64 !hw
  t = static X5A
  ta = addr t
  n = ld64 t 20
  r = 0
  for i 0 n
    o = shl i 5
    d = add ta o
    e = call mem_eq d k 32
    if ne e 0
      r = 1
    end
  end
  ret r
endfn

; is the key of certificate c one of the named SubjectPublicKeyInfos?
fn spki_is_trusted c:i64 -> i64 !hw
  t = static X5P
  ta = addr t
  n = ld64 t 32
  if eq n 0
    ret 0
  end
  hb = static X5H
  ha = addr hb
  sa = call xg c 17
  sl = call xg c 18
  call hash256 sa sl ha
  r = 0
  for i 0 n
    o = shl i 5
    d = add ta o
    e = call mem_eq d ha 32
    if ne e 0
      r = 1
    end
  end
  ret r
endfn

; does the signature of certificate c verify under the 32-byte Ed25519 key at k?
fn cert_sig_ok c:i64 k:i64 -> i64 !hw
  sg = call xg c 11
  ta = call xg c 2
  tl = call xg c 3
  how = call xg c 16
  sl = call xg c 15
  if ne how 1
    ret 0
  end
  if ne sl 64
    ret 0
  end
  r = call ed25519_verify sg ta tl k
  ret r
endfn

; does the signature of certificate c verify under the SubjectPublicKeyInfo of n bytes at spki?
fn cert_sig_under c:i64 spki:i64 n:i64 -> i64 !hw
  how = call xg c 16
  if eq how 0
    ret 0
  end
  kind = call pk_set spki n
  if eq kind 0
    ret 0
  end
  sg = call xg c 11
  sl = call xg c 15
  ta = call xg c 2
  tl = call xg c 3
  r = call pk_verify how sg sl ta tl
  ret r
endfn

; ---- the root certificates NeOS carries ----
; ROOTS holds entry after entry: a word (length of the entry | length of the name << 16 | length of the key << 32), a word
; not-after, the root's name (its subject, DER), its SubjectPublicKeyInfo, then zero bytes up to a whole word. A zero word ends it.
static ROOTF 32

fn roots_ready !hw
  f = static ROOTF
  v = ld64 f 0
  if eq v 0
    n = call roots_fill
    st64 f 0 1
    st64 f 1 n
  end
endfn

; one more root, from its certificate (n bytes of DER at a): for a network's own authority, and for the tests. 1 when it was taken.
; Nothing about the certificate is checked: whoever calls this decides whom NeOS trusts.
fn x509_add_root a:i64 n:i64 -> i64 !hw
  call roots_ready
  ok = call x509_parse 7 a n
  if eq ok 0
    ret 0
  end
  f = static ROOTF
  r = static ROOTS
  ra = addr r
  o = ld64 f 2
  if eq o 0
    o = ROOTS_OWN
  end
  sa = call xg 7 6
  sl = call xg 7 7
  ka = call xg 7 17
  kl = call xg 7 18
  until = call xg 7 9
  el = add sl kl
  el = add el 23
  el = and el 0xfff8
  e = add o el
  e8 = add e 8
  if ugt e8 ROOTS_SIZE
    ret 0
  end
  h = shl kl 32
  x = shl sl 16
  h = or h x
  h = or h el
  wi = shr o 3
  st64 r wi h
  w1 = add wi 1
  st64 r w1 until
  d = add ra o
  d = add d 16
  call mem_copy d sa sl
  d = add d sl
  call mem_copy d ka kl
  we = shr e 3
  st64 r we 0
  st64 f 2 e
  n2 = ld64 f 1
  n2 = add n2 1
  st64 f 1 n2
  ret 1
endfn

; forget the roots added while running
fn x509_own_roots !hw
  call roots_ready
  f = static ROOTF
  r = static ROOTS
  o = ld64 f 2
  if ne o 0
    wi = ROOTS_OWN
    wi = shr wi 3
    st64 r wi 0
    st64 f 2 0
  end
endfn

fn roots_count -> i64 !hw
  call roots_ready
  f = static ROOTF
  n = ld64 f 1
  ret n
endfn

; is certificate c signed by a root NeOS carries that is still valid at the time now?
fn roots_check c:i64 now:i64 -> i64 !hw
  call roots_ready
  r = static ROOTS
  ra = addr r
  ia = call xg c 4
  il = call xg c 5
  o = 0
  loop
    wi = shr o 3
    h = ld64 r wi
    if eq h 0
      break
    end
    el = and h 0xffff
    nl = shr h 16
    nl = and nl 0xffff
    kl = shr h 32
    kl = and kl 0xffff
    if eq nl il
      w1 = add wi 1
      until = ld64 r w1
      if ule now until
        nm = add ra o
        nm = add nm 16
        same = call mem_eq nm ia il
        if ne same 0
          key = add nm nl
          ok = call cert_sig_under c key kl
          if ne ok 0
            ret 1
          end
        end
      end
    end
    o = add o el
  end
  ret 0
endfn

fn lower c:i64 -> i64
  r = c
  if uge c 65
    if ule c 90
      r = add c 32
    end
  end
  ret r
endfn

; case-insensitive compare of n bytes
fn name_eq a:i64 b:i64 n:i64 -> i64 !hw
  wa = phys a n
  wb = phys b n
  r = 1
  for i 0 n
    x = ld8 wa i
    y = ld8 wb i
    x = call lower x
    y = call lower y
    if ne x y
      r = 0
    end
  end
  ret r
endfn

; 1 when certificate c is valid for host (hn bytes): a dNSName in its subjectAltName equal to the host, or
; "*.rest" matching a host with exactly one more leading label
fn host_ok c:i64 host:i64 hn:i64 -> i64 !hw
  na = call xg c 13
  nl = call xg c 14
  if eq nl 0
    ret 0
  end
  p = 0
  r = 0
  while ult p nl
    ok = call der_tlv na nl p
    if eq ok 0
      ret 0
    end
    tg = call drs 0
    co = call drs 1
    cl = call drs 2
    e = call drs 3
    if eq tg 0x82
      nm = add na co
      if eq cl hn
        q = call name_eq nm host hn
        if ne q 0
          r = 1
        end
      end
      c0 = 0
      if ugt cl 2
        c0 = call pk8 nm 0
      end
      if ugt cl 2
        nw = phys nm cl
        if eq c0 0x2a
          c1 = ld8 nw 1
          if eq c1 0x2e
            ; the host's first label ends at its first dot
            hw = phys host hn
            dot = 0
            for i 0 hn
              ch = ld8 hw i
              if eq ch 0x2e
                if eq dot 0
                  dot = i
                end
              end
            end
            if ne dot 0
              rest = sub hn dot
              pl = sub cl 1
              if eq rest pl
                nm1 = add nm 1
                hd = add host dot
                q = call name_eq nm1 hd rest
                if ne q 0
                  r = 1
                end
              end
            end
          end
        end
      end
    end
    p = e
  end
  ret r
endfn

; The certificate_list at list (ll bytes: entries of a 3-byte length, the DER and a 2-byte extension block) into X5C.
; Returns how many certificates there are, 0 when the list is not well formed or holds more than eight.
fn x509_load list:i64 ll:i64 -> i64 !hw
  m = 0
  p = 0
  ; TLS 1.2 has no block of extensions after each certificate
  xt = 2
  v12 = call tg6 19
  if ne v12 0
    xt = 0
  end
  while ult p ll
    if uge m 8
      ret 0
    end
    p5 = add p 3
    p5 = add p5 xt
    if ugt p5 ll
      ret 0
    end
    b0 = call pk8 list p
    p1 = add p 1
    b1 = call pk8 list p1
    p2 = add p 2
    b2 = call pk8 list p2
    dl = shl b0 16
    x = shl b1 8
    dl = or dl x
    dl = or dl b2
    ds = add p 3
    de = add ds dl
    pe = add de xt
    if ugt pe ll
      ret 0
    end
    da = add list ds
    ok = call x509_parse m da dl
    if eq ok 0
      ret 0
    end
    m = add m 1
    el = 0
    if ne xt 0
      e0 = call pk8 list de
      de1 = add de 1
      e1 = call pk8 list de1
      el = shl e0 8
      el = or el e1
    end
    p = add pe el
    if ugt p ll
      ret 0
    end
  end
  ret m
endfn

; From the first of the m certificates in X5C, is there a path of valid certificates, each signed by the next, that ends
; at something trusted? The server may send them in any order and may send ones that are not needed.
fn x509_path m:i64 now:i64 -> i64 !hw
  if eq now 0
    ret 0
  end
  cur = 0
  for depth 0 8
    nb = call xg cur 8
    na = call xg cur 9
    if ult now nb
      ret 0
    end
    if ugt now na
      ret 0
    end
    odd = call xg cur 22
    if ne odd 0
      ret 0
    end
    if ne depth 0
      ca = call xg cur 12
      if eq ca 0
        ret 0
      end
      ku = call xg cur 19
      if eq ku 1
        ret 0
      end
    end
    call xs cur 21 1
    ; a key the caller named
    key = call xg cur 10
    if ne key 0
      anc = call key_is_anchor key
      if ne anc 0
        ret 1
      end
    end
    anc = call spki_is_trusted cur
    if ne anc 0
      ret 1
    end
    t = static X5A
    ta = addr t
    n = ld64 t 20
    for q 0 n
      o = shl q 5
      d = add ta o
      sv = call cert_sig_ok cur d
      if ne sv 0
        ret 1
      end
    end
    ; a root NeOS carries
    sv = call roots_check cur now
    if ne sv 0
      ret 1
    end
    ; else the certificate that signed this one must be in the list
    nxt = 8
    ia = call xg cur 4
    il = call xg cur 5
    for j 0 m
      used = call xg j 21
      if eq used 0
        if eq nxt 8
          sl = call xg j 7
          if eq il sl
            sa = call xg j 6
            same = call mem_eq ia sa il
            if ne same 0
              ka = call xg j 17
              kl = call xg j 18
              sv = call cert_sig_under cur ka kl
              if ne sv 0
                nxt = j
              end
            end
          end
        end
      end
    end
    if eq nxt 8
      ret 0
    end
    cur = nxt
  end
  ret 0
endfn

; Returns 1 when the chain is valid for the host recorded for the connection and ends at something trusted.
fn x509_chain list:i64 ll:i64 -> i64 !hw
  m = call x509_load list ll
  if eq m 0
    ret 0
  end
  host = call tg6 13
  hn = call tg6 14
  if eq hn 0
    ret 0
  end
  hk = call host_ok 0 host hn
  if eq hk 0
    ret 0
  end
  eku = call xg 0 20
  if eq eku 2
    ret 0
  end
  now = call rtc_now
  r = call x509_path m now
  ret r
endfn
