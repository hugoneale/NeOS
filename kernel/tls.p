; T6: TLS 1.3 client (RFC 8446): TLS_CHACHA20_POLY1305_SHA256 or TLS_AES_128_GCM_SHA256, X25519 key exchange. The server proves itself with the key
; of its certificate: RSA (PSS), ECDSA on P-256 or P-384, or Ed25519 (kernel/pk.p). It is authenticated either by a pinned
; Ed25519 public key (tls_set_pin) or by its certificate chain, checked up to a root NeOS carries or a key the caller
; named (kernel/x509.p). A server that has no TLS 1.3 is reached with TLS 1.2 (RFC 5246; the end of this file): the same
; two ciphers, X25519 again, so every session still has forward secrecy; never the older key exchanges or ciphers. A server
; that offers only AES-256 or another curve cannot be reached yet (see docs/NETWORK.md). Sockets come through kernel/tlsio.p.
static TLSS 512
static TLSRB 17664
static TLSRP 17664
static TLSHS 32768
static TLSPK 704
static TLSTX 4352
static TLSTO 4416
static TLSK 128
static TLSSEC 256
static TLSH 160
static TLSE 64
static TLSP 64
static TLSD 64
static TLSN 32
static TLSA 32
static TLSV 160
static TLSM 128
static TLSR 64
static TLSF 192
static TLSQ 128
static TLSX 32
; TLSS words: 0 socket, 1 state (0 none, 1 handshake, 2 established, 3 closed, 4 failed), 2 send sequence,
;   3 receive sequence, 4 pending plaintext length, 5 pending offset, 6 failure code, 7 inner type of last record,
;   8 bytes in the handshake buffer, 9 pin mode, 10 length of last record plaintext, 11 tx cursor, 12 chain mode,
;   13 host name address, 14 host name length, 15 leaf certificate offset in the handshake buffer, 16 leaf length,
;   17 length of the server's SubjectPublicKeyInfo kept in TLSPK (chain mode), 18 the suite the server chose,
;   19 the version (0 TLS 1.3, 1 TLS 1.2), 20 TLS 1.2: the server has changed to its keys, 21 the keys are there (from then
;   on nothing in the clear is taken as part of the handshake), 22 TLS 1.2: the extended master secret was agreed
; TLSR: the client's random (32 bytes) and the server's
; failure codes: 1 tcp, 2 server hello, 3 record/decrypt, 4 certificate, 5 signature, 6 finished, 7 timeout, 8 alert

fn tg6 i:i64 -> i64
  s = static TLSS
  r = ld64 s i
  ret r
endfn

fn ts6 i:i64 v:i64
  s = static TLSS
  st64 s i v
endfn

fn tlsa b:i64 -> i64 !hw
  ret b
endfn

; ---- writer into TLSTX ----
fn tw8 v:i64 !hw
  c = call tg6 11
  b = static TLSTX
  st8 b c v
  c = add c 1
  call ts6 11 c
endfn

fn tw16 v:i64 !hw
  h = shr v 8
  call tw8 h
  call tw8 v
endfn

fn twn a:i64 n:i64 !hw
  c = call tg6 11
  b = static TLSTX
  ba = addr b
  d = add ba c
  call mem_copy d a n
  c = add c n
  call ts6 11 c
endfn

; pin the server's Ed25519 public key (32 bytes at a); chain checking is off while a pin is set
fn tls_set_pin a:i64 !hw
  p = static TLSP
  pa = addr p
  call mem_copy pa a 32
  call ts6 9 1
endfn

fn tls_clear_pin
  call ts6 9 0
endfn

; read exactly n bytes from the socket into dst; 1 on success
fn tls_read_exact dst:i64 n:i64 -> i64 !hw
  s = call tg6 0
  got = 0
  t0 = call tl_now
  while ult got n
    d = add dst got
    left = sub n got
    r = call tl_recv s d left 300
    if gt r 0
      got = add got r
      t0 = call tl_now
    else
      if lt r 0
        ret 0
      end
      now = call tl_now
      dt = sub now t0
      if ugt dt 800
        ret 0
      end
    end
  end
  ret 1
endfn

; nonce = iv xor sequence number (big-endian, right-aligned)
fn tls_nonce iv:i64 seq:i64 out:i64 !hw
  call mem_copy out iv 12
  w = phys out 12
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    x = shr seq sh
    x = and x 255
    j = add i 4
    y = ld8 w j
    y = xor y x
    st8 w j y
  end
endfn

; one record off the wire. Returns the content type of its plaintext (22 handshake, 23 data, 21 alert, 20 ignorable)
; with the plaintext in TLSRP and its length in word 10; -1 on any failure.
fn tls_read_record -> i64 !hw
  hb = static TLSA
  ha = addr hb
  ok = call tls_read_exact ha 5
  if eq ok 0
    call ts6 6 7
    ret -1
  end
  ty = ld8 hb 0
  hi = ld8 hb 3
  lo = ld8 hb 4
  n = shl hi 8
  n = or n lo
  if ugt n 17408
    call ts6 6 3
    ret -1
  end
  rb = static TLSRB
  ra = addr rb
  ok = call tls_read_exact ra n
  if eq ok 0
    call ts6 6 7
    ret -1
  end
  rp = static TLSRP
  pa = addr rp
  st = call tg6 1
  v12 = call tg6 19
  if ne v12 0
    r = call tls12_read ty n
    ret r
  end
  if eq ty 22
    kr = call tg6 21
    if ne kr 0
      call ts6 6 3
      ret -1
    end
  end
  if ne ty 23
    if eq ty 22
      call mem_copy pa ra n
      call ts6 10 n
      ret 22
    end
    if eq ty 21
      call ts6 6 8
      ret 21
    end
    ret 20
  end
  if lt n 17
    call ts6 6 3
    ret -1
  end
  kb = static TLSK
  ka = addr kb
  sk = add ka 48
  siv = add ka 80
  nb = static TLSN
  na = addr nb
  seq = call tg6 3
  call tls_nonce siv seq na
  db = static TLSD
  da = addr db
  cn = sub n 16
  st64 db 0 sk
  st64 db 1 na
  st64 db 2 ha
  st64 db 3 5
  st64 db 4 ra
  st64 db 5 cn
  st64 db 6 pa
  r = call tls_open_rec da
  if eq r 0
    call ts6 6 3
    ret -1
  end
  seq = add seq 1
  call ts6 3 seq
  ; strip the padding, the last non-zero byte is the real content type
  i = cn
  ct = 0
  while ne i 0
    i = sub i 1
    c = ld8 rp i
    if ne c 0
      ct = c
      break
    end
  end
  call ts6 10 i
  ret ct
endfn

; send a record of content type ty with n bytes at a: sealed with the client key once handshake keys exist
fn tls_send_record ty:i64 a:i64 n:i64 enc:i64 !hw
  s = call tg6 0
  to = static TLSTO
  oa = addr to
  if eq enc 0
    call pt8 oa 0 ty
    rv = 0x0301
    v12 = call tg6 19
    if ne v12 0
      rv = 0x0303
    end
    call pt16 oa 1 rv
    call pt16 oa 3 n
    d = add oa 5
    call mem_copy d a n
    t = add n 5
    call tl_send s oa t
    ret
  end
  v12 = call tg6 19
  if ne v12 0
    call tls12_send ty a n
    ret
  end
  ; inner plaintext = data || type, sealed into TLSTO + 5
  kb = static TLSK
  ka = addr kb
  siv = add ka 32
  nb = static TLSN
  na = addr nb
  seq = call tg6 2
  call tls_nonce siv seq na
  pl = static TLSM
  hdr = addr pl
  ; plaintext copy lives in TLSRP's far end so TLSTX stays free for the writer
  rp = static TLSRP
  ra = addr rp
  ra = add ra 16384
  call mem_copy ra a n
  call pt8 ra n ty
  m = add n 1
  cl = add m 16
  call pt8 hdr 0 23
  call pt16 hdr 1 0x0303
  call pt16 hdr 3 cl
  db = static TLSD
  da = addr db
  st64 db 0 ka
  st64 db 1 na
  st64 db 2 hdr
  st64 db 3 5
  st64 db 4 ra
  st64 db 5 m
  o5 = add oa 5
  st64 db 6 o5
  sui = call tls_gcm
  if ne sui 0
    call gcm_seal da
  else
    call aead_seal da
  end
  call mem_copy oa hdr 5
  seq = add seq 1
  call ts6 2 seq
  t = add cl 5
  call tl_send s oa t
endfn

; traffic keys from a secret at address sec: client (which = 0) or server (which = 1) key and iv
fn tls_keys sec:i64 which:i64 !hw
  kb = static TLSK
  ka = addr kb
  off = 0
  if ne which 0
    off = 48
  end
  k = add ka off
  iv = add k 32
  ; AES-128 takes a key of 16 bytes, and the length is part of what is derived
  sui = call tg6 18
  if eq sui 0x1301
    call tls_xl_len 16
  end
  call tls_xl sec 6 0 0 k
  call tls_xl_len 0
  call tls_xl sec 7 0 0 iv
endfn

fn tls_gcm -> i64
  s = call tg6 18
  if eq s 0x1301
    ret 1
  end
  if eq s 0xc02f
    ret 1
  end
  ret 0
endfn

fn tls_open_rec da:i64 -> i64 !hw
  sui = call tls_gcm
  if ne sui 0
    r = call gcm_open da
    ret r
  end
  r = call aead_open da
  ret r
endfn

fn tls_fail code:i64 !hw
  call ts6 6 code
  call ts6 1 4
endfn

; make sure a complete handshake message is in TLSHS; returns its type or -1
fn tls_hs_next -> i64 !hw
  hb = static TLSHS
  loop
    have = call tg6 8
    if uge have 4
      b1 = ld8 hb 1
      b2 = ld8 hb 2
      b3 = ld8 hb 3
      n = shl b1 16
      x = shl b2 8
      n = or n x
      n = or n b3
      if ugt n 32000
        ret -1
      end
      tot = add n 4
      if uge have tot
        t = ld8 hb 0
        ret t
      end
    end
    ty = call tls_read_record
    if lt ty 0
      ret -1
    end
    if eq ty 22
      n = call tg6 10
      rp = static TLSRP
      pa = addr rp
      ha = addr hb
      have = call tg6 8
      d = add ha have
      s = add have n
      if ugt s 32768
        ret -1
      end
      call mem_copy d pa n
      call ts6 8 s
    else
      if ne ty 20
        ret -1
      end
    end
  end
  ret -1
endfn

fn tls_hs_len -> i64 !hw
  hb = static TLSHS
  b1 = ld8 hb 1
  b2 = ld8 hb 2
  b3 = ld8 hb 3
  n = shl b1 16
  x = shl b2 8
  n = or n x
  n = or n b3
  ret n
endfn

; add the current message to the transcript and drop it from the buffer
fn tls_hs_pop !hw
  hb = static TLSHS
  ha = addr hb
  tb = static TLSH
  ta = addr tb
  n = call tls_hs_len
  tot = add n 4
  call sha_update ta ha tot
  have = call tg6 8
  rest = sub have tot
  src = add ha tot
  if ne rest 0
    call mem_copy ha src rest
  end
  call ts6 8 rest
endfn

; transcript hash so far into out (32 bytes)
fn tls_th out:i64 !hw
  tb = static TLSH
  ta = addr tb
  call sha_peek ta out
endfn

; build the ClientHello message in TLSTX (cursor word 11), returns its length. Public key at pub.
fn tls_client_hello host:i64 hn:i64 pub:i64 -> i64 !hw
  call ts6 11 0
  call tw8 1
  call tw8 0
  call tw16 0
  call tw16 0x0303
  rr = static TLSR
  rra = addr rr
  call rng_bytes rra 32
  call twn rra 32
  rb = static TLSM
  ra = addr rb
  call tw8 32
  call rng_bytes ra 32
  call twn ra 32
  ; the two of TLS 1.3, then the same two ciphers for TLS 1.2 with a fresh X25519 exchange, signed by an RSA certificate.
  ; Not the two for an ECDSA certificate: a 1.2 server uses one only with a client that names the certificate's curve
  ; among its groups, and NeOS has no key exchange on P-256 or P-384 to name
  call tw16 8
  call tw16 0x1303
  call tw16 0x1301
  call tw16 0xcca8
  call tw16 0xc02f
  call tw8 1
  call tw8 0
  ; extensions: length is patched at the end; remember the position
  ep = call tg6 11
  call tw16 0
  ; server_name
  call tw16 0
  e1 = add hn 5
  call tw16 e1
  e2 = add hn 3
  call tw16 e2
  call tw8 0
  call tw16 hn
  call twn host hn
  ; supported_groups: x25519
  call tw16 10
  call tw16 4
  call tw16 2
  call tw16 0x001d
  ; signature_algorithms: ECDSA on P-256 and P-384, RSA-PSS and Ed25519 for the handshake; RSA PKCS #1 for certificates
  call tw16 13
  call tw16 20
  call tw16 18
  call tw16 0x0403
  call tw16 0x0503
  call tw16 0x0807
  call tw16 0x0804
  call tw16 0x0805
  call tw16 0x0806
  call tw16 0x0401
  call tw16 0x0501
  call tw16 0x0601
  ; supported_versions: TLS 1.3, then TLS 1.2
  call tw16 43
  call tw16 5
  call tw8 4
  call tw16 0x0304
  call tw16 0x0303
  ; for TLS 1.2: points uncompressed, the extended master secret (RFC 7627), no renegotiation (RFC 5746)
  call tw16 11
  call tw16 2
  call tw8 1
  call tw8 0
  call tw16 23
  call tw16 0
  call tw16 0xff01
  call tw16 1
  call tw8 0
  ; key_share
  call tw16 51
  call tw16 38
  call tw16 36
  call tw16 0x001d
  call tw16 32
  call twn pub 32
  total = call tg6 11
  b = static TLSTX
  el = sub total ep
  el = sub el 2
  call pt16 ra 0 el
  hi = shr el 8
  st8 b ep hi
  ep1 = add ep 1
  st8 b ep1 el
  hl = sub total 4
  h2 = shr hl 16
  st8 b 1 h2
  h1 = shr hl 8
  st8 b 2 h1
  st8 b 3 hl
  ret total
endfn

static TLSZ 64

; CertificateVerify in chain mode: the signature (scheme sg, sl bytes at sig) over the 130 bytes at va, under the server's
; key in TLSPK. The scheme must be one that was offered and must fit the kind of key (RFC 8446, 4.2.3). In TLS 1.2 it is
; the signature over the server's key exchange (vl bytes at va): there the key must be RSA, as both suites offered say,
; and it may also sign the older way (PKCS #1).
fn tls_cv_check sg:i64 sig:i64 sl:i64 va:i64 vl:i64 -> i64 !hw
  kb = static TLSPK
  ka = addr kb
  kl = call tg6 17
  if eq kl 0
    ret 0
  end
  kind = call pk_set ka kl
  how = 0
  if eq sg 0x0807
    if eq kind 1
      how = 1
    end
  end
  if eq sg 0x0403
    if eq kind 3
      how = 5
    end
  end
  if eq sg 0x0503
    if eq kind 4
      how = 6
    end
  end
  if eq kind 2
    if eq sg 0x0804
      how = 8
    end
    if eq sg 0x0805
      how = 9
    end
    if eq sg 0x0806
      how = 10
    end
  end
  v12 = call tg6 19
  if ne v12 0
    if ne kind 2
      ret 0
    end
    if eq sg 0x0401
      how = 2
    end
    if eq sg 0x0501
      how = 3
    end
    if eq sg 0x0601
      how = 4
    end
  end
  if eq how 0
    ret 0
  end
  r = call pk_verify how sig sl va vl
  ret r
endfn

; offset of the 32-byte key of the Ed25519 SubjectPublicKeyInfo (OID 1.3.101.112 followed by BIT STRING 03 21 00)
; inside the n DER bytes at a, or -1
fn der_find_ed25519 a:i64 n:i64 -> i64 !hw
  if ult n 44
    ret -1
  end
  w = phys a n
  lim = sub n 39
  r = -1
  for i 0 lim
    if lt r 0
      b0 = ld8 w i
      if eq b0 6
        ok = 1
        for k 1 8
          j = add i k
          c = ld8 w j
          e = 0
          if eq k 1
            e = 3
          end
          if eq k 2
            e = 0x2b
          end
          if eq k 3
            e = 0x65
          end
          if eq k 4
            e = 0x70
          end
          if eq k 5
            e = 3
          end
          if eq k 6
            e = 0x21
          end
          if eq k 7
            e = 0
          end
          if ne c e
            ok = 0
          end
        end
        if ne ok 0
          r = add i 8
        end
      end
    end
  end
  ret r
endfn

fn mem_eq a:i64 b:i64 n:i64 -> i64 !hw
  wa = phys a n
  wb = phys b n
  d = 0
  for i 0 n
    x = ld8 wa i
    y = ld8 wb i
    z = xor x y
    d = or d z
  end
  r = 0
  if eq d 0
    r = 1
  end
  ret r
endfn

; handshake with the server on connected socket s. host is the name for SNI. Returns 1 on success.
fn tls_connect s:i64 host:i64 hn:i64 -> i64 !hw
  call ts6 0 s
  call ts6 13 host
  call ts6 14 hn
  call ts6 1 1
  call ts6 2 0
  call ts6 3 0
  call ts6 4 0
  call ts6 5 0
  call ts6 6 0
  call ts6 8 0
  call ts6 17 0
  call ts6 18 0x1303
  call ts6 19 0
  call ts6 20 0
  call ts6 21 0
  call ts6 22 0
  eb = static TLSE
  ea = addr eb
  pub = add ea 32
  call rng_bytes ea 32
  bp = static TLSM
  bpa = addr bp
  call mem_zero bpa 32
  st8 bp 0 9
  call x25519 pub ea bpa
  tb = static TLSH
  ta = addr tb
  call sha_init ta
  n = call tls_client_hello host hn pub
  xb = static TLSTX
  xa = addr xb
  call sha_update ta xa n
  call tls_send_record 22 xa n 0
  ; ---- ServerHello
  mt = call tls_hs_next
  if ne mt 2
    call tls_fail 2
    ret 0
  end
  rp = static TLSHS
  ra = addr rp
  rl = call tls_hs_len
  rl = add rl 4
  if lt rl 44
    call tls_fail 2
    ret 0
  end
  hrr = call pk32 ra 6
  if eq hrr 0xcf21ad74
    call tls_fail 2
    ret 0
  end
  sidl = ld8 rp 38
  o = add sidl 39
  need = add o 3
  if ugt need rl
    call tls_fail 2
    ret 0
  end
  cs = call pk16 ra o
  o = add o 3
  ee = o
  o2 = add o 2
  if ule o2 rl
    el = call pk16 ra o
    o = o2
    ee = add o el
    if ugt ee rl
      call tls_fail 2
      ret 0
    end
  end
  sb = static TLSSEC
  sa = addr sb
  have = 0
  vers = 0
  ems = 0
  while ult o ee
    et = call pk16 ra o
    o2 = add o 2
    elen = call pk16 ra o2
    o = add o 4
    if eq et 51
      grp = call pk16 ra o
      o3 = add o 2
      kl = call pk16 ra o3
      if eq grp 0x001d
        if eq kl 32
          o4 = add o 4
          src = add ra o4
          dst = add sa 224
          call mem_copy dst src 32
          have = 1
        end
      end
    end
    if eq et 43
      vers = call pk16 ra o
    end
    if eq et 23
      ems = 1
    end
    o = add o elen
  end
  rr = static TLSR
  rra = addr rr
  srd = add rra 32
  srs = add ra 6
  call mem_copy srd srs 32
  if ne vers 0x0304
    ; ---- TLS 1.2: the server has no 1.3. It must say 1.2, pick one of the four suites offered for it, and must not
    ; carry the mark a server leaves when it does have 1.3 and someone in between took it out (RFC 8446, 4.1.3)
    ok12 = 0
    if eq vers 0
      legacy = call pk16 ra 4
      if eq legacy 0x0303
        ok12 = 1
      end
    end
    sok = 0
    if eq cs 0xcca8
      sok = 1
    end
    if eq cs 0xc02f
      sok = 1
    end
    if eq sok 0
      ok12 = 0
    end
    pinned = call tg6 9
    if ne pinned 0
      ok12 = 0
    end
    d1 = call pk32 ra 30
    d2 = call pk32 ra 34
    d3 = shr d2 8
    d4 = and d2 255
    if eq d1 0x444f574e
      if eq d3 0x475244
        if ule d4 1
          ok12 = 0
        end
      end
    end
    if eq ok12 0
      call tls_fail 2
      ret 0
    end
    call ts6 18 cs
    call ts6 19 1
    call ts6 22 ems
    call tls_hs_pop
    r = call tls12_hs
    ret r
  end
  if ne cs 0x1303
    if ne cs 0x1301
      call tls_fail 2
      ret 0
    end
  end
  if eq have 0
    call tls_fail 2
    ret 0
  end
  call ts6 18 cs
  call tls_hs_pop
  left = call tg6 8
  if ne left 0
    call tls_fail 2
    ret 0
  end
  ; ---- key schedule up to the handshake traffic secrets
  zb = static TLSZ
  za = addr zb
  eh = add za 32
  call mem_zero za 32
  call hash256 za 0 eh
  early = add sa 192
  call hkdf_extract za za early
  call tls_xl early 1 eh 32 early
  ; shared secret in SEC+160 (scratch until the application secrets are made)
  shsec = add sa 160
  peer = add sa 224
  call x25519 shsec ea peer
  hs = sa
  call hkdf_extract early shsec hs
  mb = static TLSM
  th = addr mb
  call tls_th th
  chs = add sa 32
  shs = add sa 64
  call tls_xl hs 2 th 32 chs
  call tls_xl hs 3 th 32 shs
  call tls_keys chs 0
  call tls_keys shs 1
  call ts6 2 0
  call ts6 3 0
  call ts6 21 1
  ; ---- the encrypted flight: EncryptedExtensions, Certificate, CertificateVerify, Finished
  stage = 0
  peerkey_ok = 0
  pk = static TLSP
  pka = addr pk
  peerk = add pka 32
  loop
    mt = call tls_hs_next
    if lt mt 0
      call tls_fail 3
      ret 0
    end
    hb = static TLSHS
    ha = addr hb
    ml = call tls_hs_len
    if eq mt 8
      call tls_hs_pop
    end
    if eq mt 11
      ; certificate_request_context (1), list length (3), first entry: length (3) + DER
      cl = ld8 hb 4
      eo = add cl 8
      b0 = ld8 hb eo
      eo1 = add eo 1
      b1 = ld8 hb eo1
      eo2 = add eo 2
      b2 = ld8 hb eo2
      dl = shl b0 16
      x = shl b1 8
      dl = or dl x
      dl = or dl b2
      doff = add eo 3
      dend = add doff dl
      tot = add ml 4
      if ugt dend tot
        call tls_fail 14
        ret 0
      end
      der = add ha doff
      pinned = call tg6 9
      if ne pinned 0
        ko = call der_find_ed25519 der dl
        if lt ko 0
          call tls_fail 24
          ret 0
        end
        kp = add der ko
        call mem_copy peerk kp 32
        same = call mem_eq pka peerk 32
        if eq same 0
          call tls_fail 34
          ret 0
        end
      else
        e3 = sub eo 3
        q0 = ld8 hb e3
        e4 = add e3 1
        q1 = ld8 hb e4
        e5 = add e3 2
        q2 = ld8 hb e5
        ll3 = shl q0 16
        q1 = shl q1 8
        ll3 = or ll3 q1
        ll3 = or ll3 q2
        lst = add ha eo
        le = add eo ll3
        if ugt le tot
          call tls_fail 14
          ret 0
        end
        okc = call x509_chain lst ll3
        if eq okc 0
          call tls_fail 4
          ret 0
        end
        ; the server's key outlives this message: the handshake buffer moves on
        ska = call xg 0 17
        skl = call xg 0 18
        if ugt skl 704
          call tls_fail 4
          ret 0
        end
        kb2 = static TLSPK
        ka2 = addr kb2
        call mem_copy ka2 ska skl
        call ts6 17 skl
      end
      peerkey_ok = 1
      call tls_hs_pop
    end
    if eq mt 15
      if eq peerkey_ok 0
        call tls_fail 4
        ret 0
      end
      if ult ml 4
        call tls_fail 5
        ret 0
      end
      sg = call pk16 ha 4
      sl = call pk16 ha 6
      sl4 = add sl 4
      if ne sl4 ml
        call tls_fail 5
        ret 0
      end
      call tls_th th
      vb = static TLSV
      va = addr vb
      for i 0 64
        st8 vb i 0x20
      end
      ; "TLS 1.3, server CertificateVerify" then a zero byte then the transcript hash
      call tls_cv_label va
      v2 = add va 98
      call mem_copy v2 th 32
      sig = add ha 8
      okv = 0
      pinned = call tg6 9
      if ne pinned 0
        if eq sg 0x0807
          if eq sl 64
            okv = call ed25519_verify sig va 130 peerk
          end
        end
      else
        okv = call tls_cv_check sg sig sl va 130
      end
      if eq okv 0
        call tls_fail 5
        ret 0
      end
      call tls_hs_pop
    end
    if eq mt 20
      call tls_th th
      fk = add sa 192
      call tls_xl shs 8 0 0 fk
      exp = add sa 128
      call hmac256 fk 32 th 32 exp
      got = add ha 4
      same = call mem_eq exp got 32
      if eq same 0
        call tls_fail 6
        ret 0
      end
      call tls_hs_pop
      break
    end
    if ne mt 8
      if ne mt 11
        if ne mt 15
          call tls_fail 3
          ret 0
        end
      end
    end
  end
  ; ---- application secrets and the client Finished
  derived = add sa 192
  call tls_xl hs 1 eh 32 derived
  master = add sa 96
  call hkdf_extract derived za master
  call tls_th th
  cap = add sa 128
  sap = add sa 160
  call tls_xl master 4 th 32 cap
  call tls_xl master 5 th 32 sap
  fk = add sa 192
  call tls_xl chs 8 0 0 fk
  vd = add th 32
  call hmac256 fk 32 th 32 vd
  fm = add th 64
  call pt8 fm 0 20
  call pt8 fm 1 0
  call pt8 fm 2 0
  call pt8 fm 3 32
  fm4 = add fm 4
  call mem_copy fm4 vd 32
  call tls_send_record 22 fm 36 1
  call tls_keys cap 0
  call tls_keys sap 1
  call ts6 2 0
  call ts6 3 0
  call ts6 1 2
  ret 1
endfn

; ---- application data ----
fn tls_send data:i64 n:i64 -> i64 !hw
  st = call tg6 1
  if ne st 2
    ret -1
  end
  sent = 0
  while ult sent n
    left = sub n sent
    if ugt left 1400
      left = 1400
    end
    src = add data sent
    call tls_send_record 23 src left 1
    sent = add sent left
  end
  ret sent
endfn

; read up to mx bytes; waits up to ticks for the first record. Returns the count, 0 on timeout, -1 when closed.
fn tls_recv dst:i64 mx:i64 ticks:i64 -> i64 !hw
  t0 = call tl_now
  loop
    pl = call tg6 4
    po = call tg6 5
    avail = sub pl po
    if ne avail 0
      n = avail
      if ugt n mx
        n = mx
      end
      rp = static TLSRP
      ra = addr rp
      src = add ra po
      call mem_copy dst src n
      po = add po n
      call ts6 5 po
      ret n
    end
    st = call tg6 1
    if ne st 2
      ret -1
    end
    s = call tg6 0
    av = call tl_avail s
    if eq av 0
      call tl_poll
      sst = call tl_state s
      if ne sst 2
        if ne sst 5
          ; the last bytes and the close can come in between the two questions: only when there are still none is it the end
          av = call tl_avail s
          if eq av 0
            ret -1
          end
        end
      end
    end
    if eq av 0
      now = call tl_now
      dt = sub now t0
      if ugt dt ticks
        ret 0
      end
      pause
      cont
    end
    ty = call tls_read_record
    if lt ty 0
      call ts6 1 3
      ret -1
    end
    if eq ty 23
      n = call tg6 10
      call ts6 4 n
      call ts6 5 0
    end
    if eq ty 21
      call ts6 1 3
      ret -1
    end
  end
  ret 0
endfn

fn tls_close !hw
  st = call tg6 1
  s = call tg6 0
  if eq st 2
    xb = static TLSM
    xa = addr xb
    call pt8 xa 0 1
    call pt8 xa 1 0
    call tls_send_record 21 xa 2 1
  end
  call ts6 1 3
  call tl_close s
endfn

; ---- TLS 1.2 (RFC 5246), for a server that has no TLS 1.3 ----
; Only what is still sound in it: a fresh X25519 exchange signed by the certificate's RSA key (RFC 8422), ChaCha20-Poly1305
; (RFC 7905) or AES-128-GCM (RFC 5288), the extended master secret where the server has it (RFC 7627). No RSA key
; exchange, no CBC, no compression, no renegotiation, no resumption.

; out (n bytes) = P_SHA256(secret, the m bytes at seed), m at most 96 (RFC 5246, section 5)
fn tls_prf sec:i64 sn:i64 seed:i64 m:i64 out:i64 n:i64 !hw
  fb = static TLSF
  fa = addr fb
  sd = add fa 32
  tmp = add fa 144
  call mem_copy sd seed m
  call hmac256 sec sn seed m tmp
  call mem_copy fa tmp 32
  tl = add m 32
  done = 0
  while ult done n
    call hmac256 sec sn fa tl tmp
    left = sub n done
    if ugt left 32
      left = 32
    end
    d = add out done
    call mem_copy d tmp left
    done = add done left
    call hmac256 sec sn fa 32 tmp
    call mem_copy fa tmp 32
  end
endfn

; label id and then the an bytes at a and the bn bytes at b, into TLSQ; returns the length
fn tls12_seed id:i64 a:i64 an:i64 b:i64 bn:i64 -> i64 !hw
  qb = static TLSQ
  qa = addr qb
  n = call tls12_label id qa
  d = add qa n
  call mem_copy d a an
  n = add n an
  if ne bn 0
    d = add qa n
    call mem_copy d b bn
    n = add n bn
  end
  ret n
endfn

; what is authenticated beside a record's text: its number, type, version and length (RFC 5246, 6.2.3.3), at x
fn tls12_aad x:i64 seq:i64 ty:i64 n:i64 !hw
  for i 0 8
    sh = sub 7 i
    sh = shl sh 3
    v = shr seq sh
    v = and v 255
    call pt8 x i v
  end
  call pt8 x 8 ty
  call pt16 x 9 0x0303
  call pt16 x 11 n
endfn

; a record of type ty with n bytes in TLSRB, as TLS 1.2 has them. Before the server changes to its keys a record is in
; the clear; after it every record is sealed, with its type outside. Returns as tls_read_record does
fn tls12_read ty:i64 n:i64 -> i64 !hw
  rb = static TLSRB
  ra = addr rb
  rp = static TLSRP
  pa = addr rp
  enc = call tg6 20
  if eq enc 0
    if eq ty 22
      call mem_copy pa ra n
      call ts6 10 n
      ret 22
    end
    if eq ty 20
      ; the change to its keys: only once there are keys, and never in the middle of a handshake message
      kr = call tg6 21
      have = call tg6 8
      if eq kr 0
        call ts6 6 3
        ret -1
      end
      if ne have 0
        call ts6 6 3
        ret -1
      end
      if ne n 1
        call ts6 6 3
        ret -1
      end
      call ts6 20 1
      call ts6 3 0
      ret 20
    end
    if eq ty 21
      call ts6 6 8
      ret 21
    end
    call ts6 6 3
    ret -1
  end
  if ult ty 21
    call ts6 6 3
    ret -1
  end
  if ugt ty 23
    call ts6 6 3
    ret -1
  end
  gcm = call tls_gcm
  ex = 0
  if ne gcm 0
    ex = 8
  end
  low = add ex 16
  if ult n low
    call ts6 6 3
    ret -1
  end
  cn = sub n low
  kb = static TLSK
  ka = addr kb
  sk = add ka 48
  siv = add ka 80
  nb = static TLSN
  na = addr nb
  seq = call tg6 3
  if ne gcm 0
    ; the nonce: four bytes from the key block, then the eight the record begins with
    call mem_copy na siv 4
    n4 = add na 4
    call mem_copy n4 ra 8
  else
    call tls_nonce siv seq na
  end
  xb = static TLSX
  xa = addr xb
  call tls12_aad xa seq ty cn
  db = static TLSD
  da = addr db
  ct = add ra ex
  st64 db 0 sk
  st64 db 1 na
  st64 db 2 xa
  st64 db 3 13
  st64 db 4 ct
  st64 db 5 cn
  st64 db 6 pa
  r = call tls_open_rec da
  if eq r 0
    call ts6 6 3
    ret -1
  end
  seq = add seq 1
  call ts6 3 seq
  call ts6 10 cn
  if eq ty 21
    call ts6 6 8
  end
  ret ty
endfn

; seal n bytes at a as a record of type ty under the client's key and send it
fn tls12_send ty:i64 a:i64 n:i64 !hw
  s = call tg6 0
  to = static TLSTO
  oa = addr to
  kb = static TLSK
  ka = addr kb
  civ = add ka 32
  nb = static TLSN
  na = addr nb
  seq = call tg6 2
  gcm = call tls_gcm
  ex = 0
  xb = static TLSX
  xa = addr xb
  call tls12_aad xa seq ty n
  if ne gcm 0
    ex = 8
    call mem_copy na civ 4
    n4 = add na 4
    call mem_copy n4 xa 8
    o5 = add oa 5
    call mem_copy o5 xa 8
  else
    call tls_nonce civ seq na
  end
  cl = add n ex
  cl = add cl 16
  call pt8 oa 0 ty
  call pt16 oa 1 0x0303
  call pt16 oa 3 cl
  out = add oa 5
  out = add out ex
  db = static TLSD
  da = addr db
  st64 db 0 ka
  st64 db 1 na
  st64 db 2 xa
  st64 db 3 13
  st64 db 4 a
  st64 db 5 n
  st64 db 6 out
  if ne gcm 0
    call gcm_seal da
  else
    call aead_seal da
  end
  seq = add seq 1
  call ts6 2 seq
  t = add cl 5
  call tl_send s oa t
endfn

; the rest of a TLS 1.2 handshake, from after the ServerHello: Certificate, ServerKeyExchange, perhaps a request for a
; certificate of ours (answered with none), ServerHelloDone; then our half of the exchange, the change to the keys and
; Finished both ways. 1 when the session stands
fn tls12_hs -> i64 !hw
  hb = static TLSHS
  ha = addr hb
  sb = static TLSSEC
  sa = addr sb
  rr = static TLSR
  rra = addr rr
  sr = add rra 32
  stage = 0
  creq = 0
  loop
    mt = call tls_hs_next
    if lt mt 0
      call tls_fail 3
      ret 0
    end
    ml = call tls_hs_len
    known = 0
    if eq mt 11
      if ne stage 0
        call tls_fail 3
        ret 0
      end
      if ult ml 6
        call tls_fail 14
        ret 0
      end
      b0 = ld8 hb 4
      b1 = ld8 hb 5
      b2 = ld8 hb 6
      ll3 = shl b0 16
      b1 = shl b1 8
      ll3 = or ll3 b1
      ll3 = or ll3 b2
      t = add ll3 3
      if ne t ml
        call tls_fail 14
        ret 0
      end
      lst = add ha 7
      okc = call x509_chain lst ll3
      if eq okc 0
        call tls_fail 4
        ret 0
      end
      ska = call xg 0 17
      skl = call xg 0 18
      if ugt skl 704
        call tls_fail 4
        ret 0
      end
      kb2 = static TLSPK
      ka2 = addr kb2
      call mem_copy ka2 ska skl
      call ts6 17 skl
      stage = 1
      known = 1
    end
    if eq mt 12
      if ne stage 1
        call tls_fail 3
        ret 0
      end
      if ult ml 41
        call tls_fail 5
        ret 0
      end
      ; a named curve, X25519, a key of 32 bytes; then the scheme and the signature over both randoms and these 36 bytes
      ct = ld8 hb 4
      grp = call pk16 ha 5
      kl = ld8 hb 7
      if ne ct 3
        call tls_fail 2
        ret 0
      end
      if ne grp 0x001d
        call tls_fail 2
        ret 0
      end
      if ne kl 32
        call tls_fail 2
        ret 0
      end
      src = add ha 8
      dst = add sa 224
      call mem_copy dst src 32
      sg = call pk16 ha 40
      sl = call pk16 ha 42
      t = add sl 40
      if ne t ml
        call tls_fail 5
        ret 0
      end
      vb = static TLSV
      va = addr vb
      call mem_copy va rra 64
      v2 = add va 64
      p = add ha 4
      call mem_copy v2 p 36
      sig = add ha 44
      okv = call tls_cv_check sg sig sl va 100
      if eq okv 0
        call tls_fail 5
        ret 0
      end
      stage = 2
      known = 1
    end
    if eq mt 13
      if ne stage 2
        call tls_fail 3
        ret 0
      end
      creq = 1
      known = 1
    end
    if eq mt 14
      if ne stage 2
        call tls_fail 3
        ret 0
      end
      if ne ml 0
        call tls_fail 3
        ret 0
      end
      call tls_hs_pop
      break
    end
    if eq known 0
      call tls_fail 3
      ret 0
    end
    call tls_hs_pop
  end
  have = call tg6 8
  if ne have 0
    call tls_fail 3
    ret 0
  end
  tb = static TLSH
  ta = addr tb
  xb = static TLSTX
  xa = addr xb
  if ne creq 0
    ; asked for a certificate of ours: there is none
    call ts6 11 0
    call tw8 11
    call tw8 0
    call tw16 3
    call tw8 0
    call tw16 0
    call sha_update ta xa 7
    call tls_send_record 22 xa 7 0
  end
  eb = static TLSE
  ea = addr eb
  pub = add ea 32
  call ts6 11 0
  call tw8 16
  call tw8 0
  call tw16 33
  call tw8 32
  call twn pub 32
  call sha_update ta xa 37
  call tls_send_record 22 xa 37 0
  ; the shared secret; a server key that makes it all zero is refused (RFC 8422, 5.11)
  pms = add sa 160
  peer = add sa 224
  call x25519 pms ea peer
  z = 0
  for i 0 32
    c = call pk8 pms i
    z = or z c
  end
  if eq z 0
    call tls_fail 2
    ret 0
  end
  mb = static TLSM
  th = addr mb
  n = 0
  ems = call tg6 22
  if ne ems 0
    call tls_th th
    n = call tls12_seed 1 th 32 0 0
  else
    n = call tls12_seed 2 rra 64 0 0
  end
  qb = static TLSQ
  qa = addr qb
  call tls_prf pms 32 qa n sa 48
  n = call tls12_seed 3 sr 32 rra 32
  kb = add sa 64
  call tls_prf sa 48 qa n kb 88
  kk = static TLSK
  ka = addr kk
  d1 = add ka 48
  d2 = add ka 32
  d3 = add ka 80
  gcm = call tls_gcm
  if ne gcm 0
    s1 = add kb 16
    s2 = add kb 32
    s3 = add kb 36
    call mem_copy ka kb 16
    call mem_copy d1 s1 16
    call mem_copy d2 s2 4
    call mem_copy d3 s3 4
  else
    s1 = add kb 32
    s2 = add kb 64
    s3 = add kb 76
    call mem_copy ka kb 32
    call mem_copy d1 s1 32
    call mem_copy d2 s2 12
    call mem_copy d3 s3 12
  end
  call mem_zero pms 32
  call mem_zero kb 88
  call ts6 21 1
  call ts6 2 0
  call ts6 3 0
  c1 = add th 64
  call pt8 c1 0 1
  call tls_send_record 20 c1 1 0
  call tls_th th
  n = call tls12_seed 4 th 32 0 0
  call ts6 11 0
  call tw8 20
  call tw8 0
  call tw16 12
  vd = add xa 4
  call tls_prf sa 48 qa n vd 12
  call sha_update ta xa 16
  call tls_send_record 22 xa 16 1
  ; the server's change to its keys and its Finished, which must come sealed
  mt = call tls_hs_next
  if ne mt 20
    call tls_fail 6
    ret 0
  end
  enc = call tg6 20
  if eq enc 0
    call tls_fail 6
    ret 0
  end
  ml = call tls_hs_len
  if ne ml 12
    call tls_fail 6
    ret 0
  end
  call tls_th th
  n = call tls12_seed 5 th 32 0 0
  exp = add th 32
  call tls_prf sa 48 qa n exp 12
  got = add ha 4
  same = call mem_eq exp got 12
  if eq same 0
    call tls_fail 6
    ret 0
  end
  call tls_hs_pop
  call ts6 1 2
  ret 1
endfn
