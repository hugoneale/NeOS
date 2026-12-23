; T7: X.509 certificate chain checking for Ed25519 PKI (RFC 5280 subset): DER walking, validity dates against the
; CMOS clock, subjectAltName host names (with one leading wildcard label), basicConstraints cA, issuer/subject names
; and Ed25519 signatures up to a trust anchor. Trust anchors are Ed25519 public keys (x509_add_anchor).
; Not done: RSA and ECDSA certificates (what most public sites use), name constraints, key usage, revocation.
static DRS 64
static X5C 1024
static X5A 192
static X5T 64
; X5C: 4 certificates of 32 words: 0 address, 1 length, 2 tbs address, 3 tbs length, 4 issuer address, 5 issuer length,
;   6 subject address, 7 subject length, 8 not-before, 9 not-after (YYYYMMDDHHMMSS), 10 key address (0 = none),
;   11 signature address (0 = none), 12 is a CA, 13 SAN names address, 14 SAN names length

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

fn x509_parse c:i64 a:i64 n:i64 -> i64 !hw
  call xs c 0 a
  call xs c 1 n
  for i 2 15
    call xs c i 0
  end
  ok = call der_tlv a n 0
  if eq ok 0
    ret 0
  end
  if ne ok 0
    t = call drs 0
    if ne t 0x30
      ret 0
    end
  end
  c0 = call drs 1
  cl = call drs 2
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
  ; signatureAlgorithm must be Ed25519 (OID 1.3.101.112)
  ok = call der_tlv a cend tend
  if eq ok 0
    ret 0
  end
  sco = call drs 1
  scl = call drs 2
  send = call drs 3
  sp = add a sco
  e = call has3 sp scl 0x2b 0x65 0x70
  if eq e 0
    ret 0
  end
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
  if ne bl 65
    ret 0
  end
  sg = add a bo
  sg = add sg 1
  call xs c 11 sg
  ; walk the TBS fields
  p = tcont
  ok = call der_tlv a tend p
  if eq ok 0
    ret 0
  end
  tg = call drs 0
  if ne tg 0xa0
    ret 0
  end
  p = call drs 3
  ok = call der_tlv a tend p
  ; signature algorithm
  p = call drs 3
  ok = call der_tlv a tend p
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
  nb = call der_time a o1 l1 t1
  p2 = call drs 3
  ok = call der_tlv a vend p2
  if eq ok 0
    ret 0
  end
  t2 = call drs 0
  o2 = call drs 1
  l2 = call drs 2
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
  pl = call drs 3
  pl = sub pl p
  ko = call der_find_ed25519 po pl
  if ge ko 0
    kp = add po ko
    call xs c 10 kp
  end
  ; extensions: [3] { SEQUENCE { Extension* } }
  p = call drs 3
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
      while ult q qend
        ok = call der_tlv a qend q
        if eq ok 0
          ret 0
        end
        eo = call drs 1
        ee = call drs 3
        ; OID
        ok = call der_tlv a ee eo
        if eq ok 0
          ret 0
        end
        oo = call drs 1
        ol = call drs 2
        r = call drs 3
        ; skip an optional critical BOOLEAN
        ok = call der_tlv a ee r
        if eq ok 0
          ret 0
        end
        t3 = call drs 0
        if eq t3 1
          r = call drs 3
          ok = call der_tlv a ee r
          if eq ok 0
            ret 0
          end
        end
        vo2 = call drs 1
        vl2 = call drs 2
        va = add a vo2
        oa = add a oo
        isx = call has3 oa ol 0x55 0x1d 0x11
        if ne isx 0
          ; SAN: OCTET STRING { SEQUENCE { GeneralName* } }
          ok = call der_tlv a ee vo2
          if ne ok 0
            no = call drs 1
            nl = call drs 2
            na2 = add a no
            call xs c 13 na2
            call xs c 14 nl
          end
        end
        isb = call has3 oa ol 0x55 0x1d 0x13
        if ne isb 0
          ca = call has3 va vl2 1 1 0xff
          call xs c 12 ca
        end
        q = ee
      end
    end
    p = xe
  end
  ret 1
endfn


; ---- trust anchors and the chain ----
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

fn x509_clear_anchors
  t = static X5A
  st64 t 20 0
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

; does the signature of certificate c verify under the 32-byte key at k?
fn cert_sig_ok c:i64 k:i64 -> i64 !hw
  sg = call xg c 11
  ta = call xg c 2
  tl = call xg c 3
  if eq sg 0
    ret 0
  end
  r = call ed25519_verify sg ta tl k
  ret r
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
      nw = phys nm cl
      c0 = ld8 nw 0
      if ugt cl 2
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

; The certificate_list at list (ll bytes: entries of a 3-byte length, the DER and a 2-byte extension block).
; Returns 1 when the chain is valid for the host recorded for the connection and ends at a trust anchor.
fn x509_chain list:i64 ll:i64 -> i64 !hw
  m = 0
  p = 0
  while ult p ll
    if uge m 4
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
    if ugt de ll
      ret 0
    end
    da = add list ds
    ok = call x509_parse m da dl
    if eq ok 0
      ret 0
    end
    m = add m 1
    pe = add de 2
    e0 = call pk8 list de
    de1 = add de 1
    e1 = call pk8 list de1
    el = shl e0 8
    el = or el e1
    p = add pe el
  end
  if eq m 0
    ret 0
  end
  host = call tg6 13
  hn = call tg6 14
  hk = call host_ok 0 host hn
  if eq hk 0
    ret 0
  end
  now = call rtc_now
  if eq now 0
    ret 0
  end
  for i 0 m
    nb = call xg i 8
    na = call xg i 9
    if ult now nb
      ret 0
    end
    if ugt now na
      ret 0
    end
    key = call xg i 10
    if eq key 0
      ret 0
    end
    if ne i 0
      ca = call xg i 12
      if eq ca 0
        ret 0
      end
    end
    anc = call key_is_anchor key
    if ne anc 0
      ; a certificate we trust directly: its own signature is not needed, the ones below it were checked
      ret 1
    end
    j = add i 1
    if ult j m
      ; signed by the next certificate: issuer must equal that one's subject
      ia = call xg i 4
      il = call xg i 5
      sa = call xg j 6
      sl = call xg j 7
      if ne il sl
        ret 0
      end
      same = call mem_eq ia sa il
      if eq same 0
        ret 0
      end
      k2 = call xg j 10
      if eq k2 0
        ret 0
      end
      sv = call cert_sig_ok i k2
      if eq sv 0
        ret 0
      end
    else
      ; the top of the chain must be signed by one of the anchors
      t = static X5A
      ta = addr t
      n = ld64 t 20
      found = 0
      for q 0 n
        o = shl q 5
        d = add ta o
        sv = call cert_sig_ok i d
        if ne sv 0
          found = 1
        end
      end
      ret found
    end
  end
  ret 0
endfn
