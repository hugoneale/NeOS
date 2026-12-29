; Crypto and TLS boot tests, run with the `tlstest` kernel switch. They print known-answer lines (`KAT name hex`)
; that tests/test_tls.py checks against Python's hashlib/hmac/cryptography, and the TLS session result.
static TT1 512
static TT2 512
static TT3 512

fn print_hex a:i64 n:i64 !hw
  w = phys a n
  for i 0 n
    b = ld8 w i
    call khex b 2
  end
endfn

fn kat_head c1:i64 c2:i64 c3:i64 !hw
  call putc 75
  call putc 65
  call putc 84
  call putc 32
  call putc c1
  call putc c2
  call putc c3
  call putc 32
endfn

fn crypto_tests !hw
  p = 0x74736574736c74
  x = call cmd_has p 7
  if eq x 0
    ret
  end
  a = static TT1
  aa = addr a
  o = static TT2
  oa = addr o
  k = static TT3
  ka = addr k
  ; message "abc" and a 200-byte pattern
  st8 a 0 97
  st8 a 1 98
  st8 a 2 99
  call kat_head 115 50 53
  call hash256 aa 3 oa
  call print_hex oa 32
  call knl
  call kat_head 115 53 49
  call hash512 aa 3 oa
  call print_hex oa 64
  call knl
  for i 0 200
    y = mul i 7
    st8 a i y
  end
  call kat_head 115 50 54
  call hash256 aa 200 oa
  call print_hex oa 32
  call knl
  call kat_head 115 53 50
  call hash512 aa 200 oa
  call print_hex oa 64
  call knl
  ; HMAC key 32 bytes i*3, message the 200 bytes
  for i 0 32
    y = mul i 3
    st8 k i y
  end
  call kat_head 104 109 97
  call hmac256 ka 32 aa 200 oa
  call print_hex oa 32
  call knl
  call crypto_tests2
endfn

static TT4 1024
static TT5 256

fn crypto_tests2 !hw
  a = static TT1
  aa = addr a
  o = static TT2
  oa = addr o
  k = static TT3
  ka = addr k
  ; AEAD: key i+1, nonce 12 bytes i*5, aad 13 bytes, plaintext 100 bytes pattern
  d = static TT5
  da = addr d
  c = static TT4
  ca = addr c
  for i 0 32
    y = add i 1
    st8 k i y
  end
  for i 0 12
    y = mul i 5
    st8 k 32 0
    j = add i 64
    st8 k j y
  end
  for i 0 13
    y = add i 100
    j = add i 128
    st8 k j y
  end
  for i 0 100
    y = mul i 11
    st8 a i y
  end
  nonce = add ka 64
  aad = add ka 128
  st64 d 0 ka
  st64 d 1 nonce
  st64 d 2 aad
  st64 d 3 13
  st64 d 4 aa
  st64 d 5 100
  st64 d 6 ca
  call aead_seal da
  call kat_head 97 101 97
  call print_hex ca 116
  call knl
  ; open it again (must succeed) and with a flipped bit (must fail)
  st64 d 4 ca
  st64 d 6 oa
  r = call aead_open da
  call kat_head 111 112 107
  call khex r 1
  call knl
  b0 = ld8 c 5
  b0 = xor b0 1
  st8 c 5 b0
  r = call aead_open da
  call kat_head 111 112 98
  call khex r 1
  call knl
  ; X25519: secret keys i+1 and i+40, base point 9
  for i 0 32
    y = add i 1
    st8 a i y
    y = add i 40
    j = add i 32
    st8 a j y
    st8 o i 0
  end
  st8 o 0 9
  pub1 = add oa 64
  pub2 = add oa 96
  call x25519 pub1 aa oa
  a2 = add aa 32
  call x25519 pub2 a2 oa
  call kat_head 120 49 112
  call print_hex pub1 32
  call knl
  call kat_head 120 50 112
  call print_hex pub2 32
  call knl
  sh = add oa 128
  call x25519 sh aa pub2
  call ed_tests
  call wifi_crypto_tests
  call tls_net_test
  call pk_feed_test
  call web_test
  call kat_head 120 115 104
  call print_hex sh 32
  call knl
endfn

; Ed25519: vector layout in EDV: pk 32, sig 64, message at byte 96, message length in word 62
fn ed_tests !hw
  v = static EDV
  va = addr v
  pk = va
  sg = add va 32
  ms = add va 96
  for k 0 2
    call ed_vec k
    n = ld64 v 62
    r = call ed25519_verify sg ms n pk
    call kat_head 101 100 48
    call khex k 1
    call khex r 1
    call knl
    ; flip a message bit: must fail
    b = ld8 v 96
    b = xor b 1
    st8 v 96 b
    r = call ed25519_verify sg ms n pk
    call kat_head 101 100 49
    call khex k 1
    call khex r 1
    call knl
    ; flip a signature bit: must fail
    call ed_vec k
    b = ld8 v 40
    b = xor b 4
    st8 v 40 b
    r = call ed25519_verify sg ms n pk
    call kat_head 101 100 50
    call khex k 1
    call khex r 1
    call knl
  end
endfn

static TLN 64
static TLR 4096
static TLP2 64

; parse 64 hex digits following the 4-byte tag (packed little-endian, e.g. "pin=") on the command line into dst
fn cmd_key tag:i64 dst:i64 -> i64 !hw
  c = static CMD
  m = static MBS
  n = ld64 m 2
  r = 0
  if ult n 68
    ret 0
  end
  lim = sub n 67
  for i 0 lim
    ok = 1
    for k 0 4
      x = ld8 c i
      j = add i k
      x = ld8 c j
      sh = shl k 3
      want = shr tag sh
      want = and want 255
      if ne x want
        ok = 0
      end
    end
    if ne ok 0
      w = phys dst 32
      for k 0 32
        j = shl k 1
        j = add j i
        j = add j 4
        h = ld8 c j
        j1 = add j 1
        l = ld8 c j1
        if ugt h 57
          h = sub h 39
        end
        if ugt l 57
          l = sub l 39
        end
        h = sub h 48
        l = sub l 48
        h = shl h 4
        h = or h l
        st8 w k h
      end
      r = 1
    end
  end
  ret r
endfn

fn tls_net_test !hw
  p = 0x74656e736c74
  x = call cmd_has p 6
  if eq x 0
    ret
  end
  k = call net_init
  ok = call dhcp_run
  gw = call net_get 2
  s = call tcp_connect gw 4433
  call kat_head 116 99 112
  call khex s 2
  call knl
  if lt s 0
    ret
  end
  pb = static TLP2
  pa = addr pb
  hp = call cmd_key 0x3d6e6970 pa
  if ne hp 0
    call tls_set_pin pa
  end
  ca = call cmd_key 0x3d316163 pa
  if ne ca 0
    call x509_add_anchor pa
  end
  ca = call cmd_key 0x3d326163 pa
  if ne ca 0
    call x509_add_spki pa
  end
  nb = static TLN
  na = addr nb
  st64 nb 0 0x736f686c61636f6c
  st8 nb 8 0x74
  r = call tls_connect s na 9
  call kat_head 116 108 115
  call khex r 1
  call knl
  if eq r 0
    f = call tg6 6
    call kat_head 116 102 99
    call khex f 2
    call knl
    ret
  end
  ; GET / HTTP/1.0
  st64 nb 0 0x5448202f20544547
  st64 nb 1 0xa0d302e312f5054
  st64 nb 2 0xa0d
  sent = call tls_send na 18
  rb = static TLR
  ra = addr rb
  total = 0
  first = 0
  for t 0 60
    n = call tls_recv ra 4096 200
    if gt n 0
      if eq first 0
        call kat_head 116 104 100
        call print_hex ra 12
        call knl
        first = 1
      end
      total = add total n
    end
    if lt n 0
      break
    end
    if eq n 0
      if ne first 0
        break
      end
    end
  end
  call kat_head 116 108 110
  call kdec total
  call knl
  call tls_close
endfn

static TW1 256
static TW2 256
static TW3 256
static TW4 512

fn wifi_crypto_tests !hw
  a = static TW1
  aa = addr a
  o = static TW2
  oa = addr o
  k = static TW3
  ka = addr k
  q = static TW4
  qa = addr q
  ; SHA-1 of 100 bytes, HMAC-SHA1 (key 20 bytes)
  for i 0 100
    y = mul i 3
    st8 a i y
  end
  call sha1 aa 100 oa
  call kat_head 115 49 49
  call print_hex oa 20
  call knl
  for i 0 20
    y = add i 7
    st8 k i y
  end
  call hmac1 ka 20 aa 100 oa
  call kat_head 104 49 49
  call print_hex oa 20
  call knl
  ; PBKDF2: passphrase "password", ssid "IEEE" (4096 iterations, 32 bytes)
  st64 a 0 0x64726f7773736170
  st64 a 1 0x45454549
  pw = aa
  ss = add aa 8
  call pbkdf2 pw 8 ss 4 oa
  call kat_head 112 98 107
  call print_hex oa 32
  call knl
  ; AES-128: key i, block i*3
  for i 0 16
    st8 k i i
    y = mul i 3
    st8 a i y
  end
  call aes_expand qa ka
  call aes_enc qa aa oa
  call kat_head 97 101 115
  call print_hex oa 16
  call knl
  b = add oa 16
  call aes_dec qa oa b
  call kat_head 97 100 99
  call print_hex b 16
  call knl
  ; AES-CCM (M=8): nonce 13 bytes, aad 22 bytes, 45 bytes of data
  for i 0 13
    y = add i 50
    j = add i 32
    st8 k j y
  end
  for i 0 22
    y = add i 9
    st8 a i y
  end
  for i 0 45
    y = mul i 7
    j = add i 64
    st8 a j y
  end
  d = static TW4
  nonce = add ka 32
  ad = aa
  dt = add aa 64
  ob = add oa 32
  mc = add oa 100
  st64 d 33 0
  da = add qa 192
  st64 d 24 qa
  st64 d 25 nonce
  st64 d 26 ad
  st64 d 27 22
  st64 d 28 dt
  st64 d 29 45
  st64 d 30 ob
  st64 d 31 mc
  call ccm_seal da
  call kat_head 99 99 109
  call print_hex ob 45
  call print_hex mc 8
  call knl
  ; open it back
  st64 d 28 ob
  o2 = add oa 120
  st64 d 30 o2
  r = call ccm_open da
  call kat_head 99 99 111
  call khex r 1
  call knl
endfn

; ---- signatures and certificate chains fed from the host (`pkfeed` switch) ----
; The kernel connects to port 4434 of the gateway. The host sends case after case: four words of 32 bits (what, and the
; lengths of three pieces), then the pieces; the kernel answers each with one byte, '1' for accepted and '0' for refused.
;   1 to 10: kernel/pk.p's numbers: pieces are a SubjectPublicKeyInfo, a signature, a message
;   100: a certificate list as TLS sends it, a host name: the whole check a connection makes (x509_chain)
;   101: a certificate list: only the path to something trusted, no host name
;   102: the SHA-256 of a SubjectPublicKeyInfo to trust from now on (32 bytes); 104: a certificate to take as a root;
;   103: forget both kinds
;   110: AES-128-GCM: key (16) and nonce (12), additional data, ciphertext with its tag
;   120: an HTTP answer; after the usual byte come two bytes of length and the text of its page (boot/webtext.p)
;   0: the end
static PKF 131072
static PKFH 32
static PKFO 2048

fn pk_feed_test !hw
  p = 0x646565666b70
  x = call cmd_has p 6
  if eq x 0
    ret
  end
  k = call net_init
  ok = call dhcp_run
  gw = call net_get 2
  s = call tcp_connect gw 4434
  call kat_head 112 107 102
  call khex s 2
  call knl
  if lt s 0
    ret
  end
  call ts6 0 s
  hb = static PKFH
  ha = addr hb
  fb = static PKF
  fa = addr fb
  n = call roots_count
  call kat_head 114 111 111
  call kdec n
  call knl
  cases = 0
  loop
    ok = call tls_read_exact ha 16
    if eq ok 0
      break
    end
    what = ld32 hb 0
    la = ld32 hb 1
    lb = ld32 hb 2
    lc = ld32 hb 3
    if eq what 0
      break
    end
    tot = add la lb
    tot = add tot lc
    if ugt tot 131072
      break
    end
    if ne tot 0
      ok = call tls_read_exact fa tot
      if eq ok 0
        break
      end
    end
    pa = fa
    pb = add fa la
    pc = add pb lb
    r = 0
    if ule what 10
      kind = call pk_set pa la
      if ne kind 0
        r = call pk_verify what pb lb pc lc
      end
    end
    if eq what 100
      call ts6 13 pb
      call ts6 14 lb
      r = call x509_chain pa la
    end
    if eq what 101
      m = call x509_load pa la
      if ne m 0
        now = call rtc_now
        r = call x509_path m now
      end
    end
    if eq what 102
      call x509_add_spki pa
      r = 1
    end
    if eq what 103
      call x509_clear_anchors
      call x509_own_roots
      r = 1
    end
    if eq what 104
      r = call x509_add_root pa la
    end
    if eq what 110
      ; AES-128-GCM: key and nonce, additional data, ciphertext and tag. Opened, then sealed again: both must agree with the host
      if uge lc 16
        if eq la 28
          r = call gcm_feed pa pb lb pc lc
        end
      end
    end
    r = add r 48
    st8 hb 0 r
    sent = call tcp_send s ha 1
    if eq what 120
      ; an HTTP answer: its page's text goes back, two bytes of length first
      ob = static PKFO
      oa = addr ob
      t = slice ob 2 2046
      tl = call wb_page pa la t 1800
      hi = shr tl 8
      st8 ob 0 hi
      st8 ob 1 tl
      tl = add tl 2
      sent = call tcp_send s oa tl
    end
    cases = add cases 1
  end
  call kat_head 112 107 110
  call kdec cases
  call knl
  call tcp_close s
endfn

; ---- one page over HTTPS (`web=name` on the command line; `wp=port` for another port than 443, `as=name` to ask the
; server found under web= for another name, `ca2=` as above) ----
static WEBH 256
static WEBA 256
static WEBB 65536

; the text after the 3- or 4-byte tag (packed, n bytes) up to the next space, into dst (at most 250 bytes); its length
fn cmd_str tag:i64 n:i64 dst:buf -> i64
  c = static CMD
  m = static MBS
  ln = ld64 m 2
  r = 0
  if ult ln n
    ret 0
  end
  lim = sub ln n
  for i 0 lim
    ok = 1
    if ne i 0
      b = sub i 1
      x = ld8 c b
      if ne x 32
        ok = 0
      end
    end
    for k 0 n
      j = add i k
      x = ld8 c j
      sh = shl k 3
      want = shr tag sh
      want = and want 255
      if ne x want
        ok = 0
      end
    end
    if ne ok 0
      if eq r 0
        j = add i n
        loop
          if uge j ln
            break
          end
          if uge r 250
            break
          end
          x = ld8 c j
          if ule x 32
            break
          end
          st8 dst r x
          r = add r 1
          j = add j 1
        end
      end
    end
  end
  ret r
endfn

fn web_test !hw
  hb = static WEBH
  ab = static WEBA
  hn = call cmd_str 0x3d626577 4 hb
  if eq hn 0
    ret
  end
  ha = addr hb
  aa = addr ab
  k = call net_init
  ok = call dhcp_run
  port = 443
  pn = call cmd_str 0x3d7077 3 ab
  if ne pn 0
    port = 0
    for i 0 pn
      x = ld8 ab i
      x = sub x 48
      port = mul port 10
      port = add port x
    end
  end
  pb = static TLP2
  pa = addr pb
  ca = call cmd_key 0x3d326163 pa
  if ne ca 0
    call x509_add_spki pa
  end
  bb = static WEBB
  ba = addr bb
  call https_room 65536
  an = call cmd_str 0x3d7361 3 ab
  st = 0
  if ne an 0
    ; the address of one name, the certificate checked for another
    ip = call dns_resolve ha hn
    call kat_head 119 105 112
    call khex ip 8
    call knl
    if ne ip 0
      s = call tcp_connect ip port
      if ge s 0
        r = call tls_connect s aa an
        f = call tg6 6
        call kat_head 119 97 115
        call khex r 1
        call putc 32
        call khex f 2
        call knl
        call tls_close
      end
    end
    ret
  end
  st = call https_get ha hn port 0 0 ba
  call kat_head 119 101 98
  call kdec st
  call putc 32
  far = call https_info 0
  call kdec far
  call putc 32
  f = call https_info 1
  call kdec f
  call putc 32
  got = call https_info 3
  call kdec got
  call knl
  ; the first line of the answer
  if ugt got 0
    call kat_head 119 108 49
    for i 0 got
      if ult i 60
        x = ld8 bb i
        if uge x 32
          call putc x
        end
      end
    end
    call knl
  end
endfn

static GCFD 64
static GCFO 40000

fn gcm_feed kn:i64 aad:i64 an:i64 ct:i64 cl:i64 -> i64 !hw
  d = static GCFD
  ob = static GCFO
  da = addr d
  oa = addr ob
  n = sub cl 16
  if ugt n 16000
    ret 0
  end
  nonce = add kn 16
  st64 d 0 kn
  st64 d 1 nonce
  st64 d 2 aad
  st64 d 3 an
  st64 d 4 ct
  st64 d 5 n
  st64 d 6 oa
  r = call gcm_open da
  if eq r 0
    ret 0
  end
  o2 = add oa 20000
  st64 d 4 oa
  st64 d 6 o2
  call gcm_seal da
  r = call mem_eq o2 ct cl
  ret r
endfn
