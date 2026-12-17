; W3: Wi-Fi station: IEEE 802.11 management (probe, authenticate, associate), WPA2-Personal (PBKDF2 passphrase hash,
; EAPOL 4-way handshake, AES-CCMP) over a radio driver. The one radio driver here is a VIRTUAL radio, like Linux's
; mac80211_hwsim: 802.11 frames travel inside Ethernet frames of type 0x88b5 on a virtio/e1000/rtl8139 adapter, and a
; simulated access point on the host (tests/wifi_ap.py) speaks the other end. Real Wi-Fi chipsets (Intel, Realtek,
; Atheros, Broadcom: firmware loading, DMA rings, regulatory rules) are NOT implemented; this is the protocol stack
; that such a driver would sit under, tested end to end.
; The station looks like an Ethernet adapter to net.p: nic_send/nic_recv convert to and from 802.11 data frames.
static WLS 256
static WLSSID 64
static WLPASS 80
static WLPMK 64
static WLPTK 64
static WLAN 64
static WLSN 64
static WLTX 2432
static WLBUF 2432
static WLSCAN 512
static WLMS 128
static WLRK 192
static WLDESC 64
static WLTMP 160
static WLUNW 160
; WLS words: 0 state (0 idle, 1 scanning, 2 authenticated, 3 associated, 4 4-way handshake running, 5 connected,
;   6 failed), 1 AP address (6 bytes packed), 2 transmit packet number, 3 last received packet number, 4 sequence
;   counter, 5 ssid length, 6 passphrase length, 7 scan entries, 8 failure code, 9 frames dropped (bad MIC/replay),
;   10 frames decrypted, 11 last EAPOL replay counter, 12 radio mode (1 = virtual radio over an adapter),
;   13 PTK valid, 14 handshake messages seen
; scan entries: 8 of 64 bytes: BSSID 6, SSID length 1, RSN 1, SSID 32
; failure codes: 1 no AP found, 2 authentication, 3 association, 4 handshake timeout, 5 bad MIC, 6 key unwrap
const WL_ETYPE 0x88b5

fn wg i:i64 -> i64
  s = static WLS
  r = ld64 s i
  ret r
endfn

fn ws i:i64 v:i64
  s = static WLS
  st64 s i v
endfn

; little-endian 16 bits at a + off
fn l16 a:i64 off:i64 -> i64 !hw
  lo = call pk8 a off
  o1 = add off 1
  hi = call pk8 a o1
  hi = shl hi 8
  r = or lo hi
  ret r
endfn

fn s16 a:i64 off:i64 v:i64 !hw
  call pt8 a off v
  o1 = add off 1
  h = shr v 8
  call pt8 a o1 h
endfn

fn wifi_state -> i64
  r = call wg 0
  ret r
endfn

fn wifi_fail code:i64
  call ws 8 code
  call ws 0 6
endfn

; ---- carrier frames: Ethernet header + raw 802.11 frame at WLTX ----
fn wltx -> i64 !hw
  b = static WLTX
  a = addr b
  ret a
endfn

; send the 802.11 frame of n bytes already placed at WLTX + 14 to dst (packed address)
fn wl_raw_send dst:i64 n:i64 -> i64 !hw
  t = call wltx
  call mac_put t 0 dst
  sm = call nic_get 2
  call mac_put t 6 sm
  call pt16 t 12 WL_ETYPE
  fl = add n 14
  if ult fl 60
    for i fl 60
      call pt8 t i 0
    end
    fl = 60
  end
  r = call nic_hw_send t fl
  ret r
endfn

; 24-byte header at WLTX + 14: frame control fc, addresses a1 a2 a3 (packed)
fn wl_hdr fc:i64 a1:i64 a3:i64 !hw
  t = call wltx
  h = add t 14
  call s16 h 0 fc
  call s16 h 2 0
  call mac_put h 4 a1
  sm = call nic_get 2
  call mac_put h 10 sm
  call mac_put h 16 a3
  sq = call wg 4
  sq = add sq 1
  call ws 4 sq
  sc = shl sq 4
  call s16 h 22 sc
endfn

fn wl_ssid_ie a:i64 off:i64 -> i64 !hw
  sl = call wg 5
  call pt8 a off 0
  o1 = add off 1
  call pt8 a o1 sl
  o2 = add off 2
  d = add a o2
  sb = static WLSSID
  sa = addr sb
  call mem_copy d sa sl
  r = add o2 sl
  ret r
endfn

fn wl_rates_ie a:i64 off:i64 -> i64 !hw
  call pt8 a off 1
  o1 = add off 1
  call pt8 a o1 4
  o2 = add off 2
  call pt8 a o2 0x82
  o3 = add off 3
  call pt8 a o3 0x84
  o4 = add off 4
  call pt8 a o4 0x8b
  o5 = add off 5
  call pt8 a o5 0x96
  r = add off 6
  ret r
endfn

; the RSN element: WPA2, CCMP group and pairwise, PSK. 22 bytes with its header
fn wl_rsn_ie a:i64 off:i64 -> i64 !hw
  w = phys a 1
  p = add a off
  q = phys p 22
  st8 q 0 48
  st8 q 1 20
  st8 q 2 1
  st8 q 3 0
  st8 q 4 0
  st8 q 5 0x0f
  st8 q 6 0xac
  st8 q 7 4
  st8 q 8 1
  st8 q 9 0
  st8 q 10 0
  st8 q 11 0x0f
  st8 q 12 0xac
  st8 q 13 4
  st8 q 14 1
  st8 q 15 0
  st8 q 16 0
  st8 q 17 0x0f
  st8 q 18 0xac
  st8 q 19 2
  st8 q 20 0
  st8 q 21 0
  r = add off 22
  ret r
endfn

fn wl_probe !hw
  t = call wltx
  call wl_hdr 0x0040 0xffffffffffff 0xffffffffffff
  b = add t 38
  c = call wl_ssid_ie b 0
  c = call wl_rates_ie b c
  n = add 24 c
  call wl_raw_send 0xffffffffffff n
endfn

fn wl_auth !hw
  ap = call wg 1
  t = call wltx
  call wl_hdr 0x00b0 ap ap
  b = add t 38
  call s16 b 0 0
  call s16 b 2 1
  call s16 b 4 0
  call wl_raw_send ap 30
endfn

fn wl_assoc !hw
  ap = call wg 1
  t = call wltx
  call wl_hdr 0x0000 ap ap
  b = add t 38
  call s16 b 0 0x0001
  call s16 b 2 10
  c = call wl_ssid_ie b 4
  c = call wl_rates_ie b c
  c = call wl_rsn_ie b c
  n = add 24 c
  call wl_raw_send ap n
endfn

; ---- keys ----
; lexicographic compare of n bytes: 1 when a < b
fn bytes_lt a:i64 b:i64 n:i64 -> i64 !hw
  wa = phys a n
  wb = phys b n
  r = 0
  done = 0
  for i 0 n
    if eq done 0
      x = ld8 wa i
      y = ld8 wb i
      if ult x y
        r = 1
        done = 1
      end
      if ugt x y
        done = 1
      end
    end
  end
  ret r
endfn

; PTK = PRF-384(PMK, "Pairwise key expansion", min(AA,SPA) || max(AA,SPA) || min(ANonce,SNonce) || max(...))
fn wl_ptk !hw
  pb = static WLPMK
  pmk = addr pb
  kb = static WLPTK
  ptk = addr kb
  mb = static WLMS
  ma = addr mb
  ; message = label (22) 0x00 data (76) counter
  w = phys ma 128
  st8 w 0 0x50
  st8 w 1 0x61
  st8 w 2 0x69
  st8 w 3 0x72
  st8 w 4 0x77
  st8 w 5 0x69
  st8 w 6 0x73
  st8 w 7 0x65
  st8 w 8 0x20
  st8 w 9 0x6b
  st8 w 10 0x65
  st8 w 11 0x79
  st8 w 12 0x20
  st8 w 13 0x65
  st8 w 14 0x78
  st8 w 15 0x70
  st8 w 16 0x61
  st8 w 17 0x6e
  st8 w 18 0x73
  st8 w 19 0x69
  st8 w 20 0x6f
  st8 w 21 0x6e
  st8 w 22 0
  ap = call wg 1
  sm = call nic_get 2
  tb = static WLTMP
  ta = addr tb
  a1 = add ta 0
  a2 = add ta 8
  call mac_put a1 0 ap
  call mac_put a2 0 sm
  d = add ma 23
  lt = call bytes_lt a1 a2 6
  if ne lt 0
    call mem_copy d a1 6
    d6 = add d 6
    call mem_copy d6 a2 6
  else
    call mem_copy d a2 6
    d6 = add d 6
    call mem_copy d6 a1 6
  end
  an = static WLAN
  ana = addr an
  sn = static WLSN
  sna = addr sn
  d12 = add d 12
  d44 = add d 44
  lt = call bytes_lt ana sna 32
  if ne lt 0
    call mem_copy d12 ana 32
    call mem_copy d44 sna 32
  else
    call mem_copy d12 sna 32
    call mem_copy d44 ana 32
  end
  for i 0 3
    st8 w 99 i
    t2 = add ta 32
    call hmac1 pmk 32 ma 100 t2
    o = mul i 20
    dd = add ptk o
    n = 20
    if eq i 2
      n = 8
    end
    call mem_copy dd t2 n
  end
  call ws 13 1
endfn

; ---- data frames ----
; build the LLC/SNAP header and ethertype at body (8 bytes)
fn wl_llc b:i64 off:i64 et:i64 !hw
  p = add b off
  call pt8 p 0 0xaa
  call pt8 p 1 0xaa
  call pt8 p 2 3
  call pt8 p 3 0
  call pt8 p 4 0
  call pt8 p 5 0
  call pt16 p 6 et
endfn

; the CCMP additional authenticated data: masked frame control, the three addresses, masked sequence control
fn wl_aad_build hdr:i64 out:i64 !hw
  fc = call l16 hdr 0
  fc = and fc 0xc7ff
  call s16 out 0 fc
  o2 = add out 2
  h4 = add hdr 4
  call mem_copy o2 h4 18
  sc = call l16 hdr 22
  sc = and sc 15
  o20 = add out 20
  call s16 o20 0 sc
endfn

; CCMP nonce: priority 0, A2 (6 bytes) and the 48-bit packet number big-endian
fn wl_nonce hdr:i64 pn:i64 out:i64 !hw
  call pt8 out 0 0
  h10 = add hdr 10
  o1 = add out 1
  call mem_copy o1 h10 6
  for i 0 6
    sh = sub 5 i
    sh = shl sh 3
    x = shr pn sh
    j = add i 7
    call pt8 out j x
  end
endfn

fn wl_tk_sched !hw
  rb = static WLRK
  ra = addr rb
  kb = static WLPTK
  ka = addr kb
  tk = add ka 32
  call aes_expand ra tk
endfn

; Encrypt and send an Ethernet frame (n bytes at a) as a protected 802.11 data frame to the AP
fn wl_tx_eth a:i64 n:i64 -> i64 !hw
  st = call wg 0
  if ne st 5
    ret 0
  end
  ap = call wg 1
  dm = call mac_get a 0
  t = call wltx
  call wl_hdr 0x4108 ap dm
  h = add t 14
  pn = call wg 2
  pn = add pn 1
  call ws 2 pn
  b = add h 24
  p0 = and pn 255
  call pt8 b 0 p0
  p1 = shr pn 8
  call pt8 b 1 p1
  call pt8 b 2 0
  call pt8 b 3 0x20
  p2 = shr pn 16
  call pt8 b 4 p2
  p3 = shr pn 24
  call pt8 b 5 p3
  p4 = shr pn 32
  call pt8 b 6 p4
  p5 = shr pn 40
  call pt8 b 7 p5
  ; plaintext = LLC/SNAP + payload goes into WLBUF, then is sealed behind the CCMP header
  wb = static WLBUF
  wa = addr wb
  et = call pk16 a 12
  call wl_llc wa 0 et
  pl = sub n 14
  src = add a 14
  d = add wa 8
  call mem_copy d src pl
  dl = add pl 8
  nb = static WLAN
  na = addr nb
  call wl_nonce h pn na
  aadb = static WLMS
  aada = addr aadb
  call wl_aad_build h aada
  ds = static WLDESC
  dsa = addr ds
  rb = static WLRK
  ra = addr rb
  out = add b 8
  mic = add out dl
  st64 ds 0 ra
  st64 ds 1 na
  st64 ds 2 aada
  st64 ds 3 22
  st64 ds 4 wa
  st64 ds 5 dl
  st64 ds 6 out
  st64 ds 7 mic
  call ccm_seal dsa
  tot = add 24 8
  tot = add tot dl
  tot = add tot 8
  r = call wl_raw_send ap tot
  ret r
endfn

; ---- EAPOL ----
; send an EAPOL-Key frame (body of el bytes at WLBUF) in an unprotected data frame
fn wl_sdendeapol el:i64 !hw
  ap = call wg 1
  t = call wltx
  call wl_hdr 0x0108 ap ap
  h = add t 14
  b = add h 24
  call wl_llc b 0 0x888e
  wb = static WLBUF
  wa = addr wb
  d = add b 8
  call mem_copy d wa el
  tot = add 24 8
  tot = add tot el
  call wl_raw_send ap tot
endfn

; fill WLBUF with an EAPOL-Key frame: key info, replay counter, nonce at nn (32 bytes), key data kd (kl bytes)
fn wl_eapol_build ki:i64 rc:i64 nn:i64 kd:i64 kl:i64 -> i64 !hw
  wb = static WLBUF
  wa = addr wb
  call mem_zero wa 128
  call pt8 wa 0 2
  call pt8 wa 1 3
  bl = add 95 kl
  call pt16 wa 2 bl
  call pt8 wa 4 2
  call pt16 wa 5 ki
  call pt16 wa 7 16
  call pt32 wa 9 0
  call pt32 wa 13 rc
  d = add wa 17
  call mem_copy d nn 32
  call pt16 wa 97 kl
  dk = add wa 99
  call mem_copy dk kd kl
  n = add 99 kl
  ret n
endfn

; MIC over the EAPOL frame of n bytes at WLBUF with the MIC field zeroed, written into the frame
fn wl_eapol_mic n:i64 !hw
  wb = static WLBUF
  wa = addr wb
  m = add wa 81
  call mem_zero m 16
  kb = static WLPTK
  ka = addr kb
  tb = static WLTMP
  ta = addr tb
  call hmac1 ka 16 wa n ta
  call mem_copy m ta 16
endfn

; process an EAPOL-Key frame of n bytes at e (message 1 or 3 of the 4-way handshake)
fn wl_eapol_in e:i64 n:i64 !hw
  if ult n 99
    ret
  end
  ty = call pk8 e 1
  if ne ty 3
    ret
  end
  ki = call pk16 e 5
  rc = call pk32 e 13
  if eq ki 0x008a
    ; message 1: take the ANonce, make ours, derive the keys, answer with message 2
    an = static WLAN
    ana = addr an
    src = add e 17
    call mem_copy ana src 32
    sn = static WLSN
    sna = addr sn
    call rng_bytes sna 32
    call wl_ptk
    call ws 0 4
    call ws 11 rc
    ; key data of message 2 is our RSN element
    kb2 = static WLTMP
    ka2 = addr kb2
    z = call wl_rsn_ie ka2 0
    ln = call wl_eapol_build 0x010a rc sna ka2 22
    call wl_eapol_mic ln
    call wl_sdendeapol ln
    call ws 14 1
    ret
  end
  if eq ki 0x13ca
    st = call wg 0
    if ne st 4
      ret
    end
    ; message 3: check the ANonce, the MIC and the replay counter, unwrap the key data
    an = static WLAN
    ana = addr an
    src = add e 17
    same = call mem_eq ana src 32
    if eq same 0
      ret
    end
    last = call wg 11
    if ule rc last
      ret
    end
    ; verify the MIC on a copy with the field zeroed
    wb = static WLBUF
    wa = addr wb
    call mem_copy wa e n
    got = static WLTMP
    ga = addr got
    ga = add ga 64
    m = add e 81
    call mem_copy ga m 16
    call wl_eapol_mic n
    mm = add wa 81
    ok = call mem_eq ga mm 16
    if eq ok 0
      call wifi_fail 5
      ret
    end
    kl = call pk16 e 97
    kd = add e 99
    ub = static WLUNW
    ua = addr ub
    kb = static WLPTK
    kk = addr kb
    kek = add kk 16
    if ugt kl 0
      uw = call aes_unwrap kek kd kl ua
      if eq uw 0
        call wifi_fail 6
        ret
      end
    end
    call ws 11 rc
    zb = static WLSN
    za = addr zb
    ; message 4: key info 0x030a (pairwise, MIC, secure), no key data
    call mem_zero za 32
    ln = call wl_eapol_build 0x030a rc za za 0
    call wl_eapol_mic ln
    call wl_sdendeapol ln
    call wl_tk_sched
    call ws 2 0
    call ws 3 0
    call ws 0 5
    call ws 14 2
  end
endfn

; ---- receive ----
fn wl_scan_add bssid:i64 body:i64 bl:i64 !hw
  sc = static WLSCAN
  sa = addr sc
  n = call wg 7
  ; update an existing entry for this BSSID
  idx = n
  for i 0 n
    o = shl i 6
    e = add sa o
    m = call mac_get e 0
    if eq m bssid
      idx = i
    end
  end
  if eq idx n
    if uge n 8
      ret
    end
    n2 = add n 1
    call ws 7 n2
  end
  o = shl idx 6
  e = add sa o
  call mac_put e 0 bssid
  call pt8 e 6 0
  call pt8 e 7 0
  ; information elements follow the 12 fixed bytes of a beacon or probe response
  p = 12
  while ult p bl
    id = call pk8 body p
    p1 = add p 1
    ln = call pk8 body p1
    d = add p 2
    dend = add d ln
    if ugt dend bl
      break
    end
    if eq id 0
      if ule ln 32
        call pt8 e 6 ln
        dd = add e 8
        src = add body d
        call mem_copy dd src ln
      end
    end
    if eq id 48
      call pt8 e 7 1
    end
    p = dend
  end
endfn

; Handle one carrier frame in NRXB (n bytes). Returns the length of an Ethernet frame left in NRXB, else 0.
fn wl_rx n:i64 -> i64 !hw
  r = call rxa
  et = call pk16 r 12
  if ne et WL_ETYPE
    ret 0
  end
  if ult n 38
    ret 0
  end
  f = add r 14
  fln = sub n 14
  fc = call l16 f 0
  ty = shr fc 2
  ty = and ty 3
  stype = shr fc 4
  stype = and stype 15
  a1 = call mac_get f 4
  a2 = call mac_get f 10
  a3 = call mac_get f 16
  me = call nic_get 2
  if eq ty 0
    body = add f 24
    bl = sub fln 24
    if eq stype 5
      call wl_scan_add a3 body bl
    end
    if eq stype 8
      call wl_scan_add a3 body bl
    end
    st = call wg 0
    if eq stype 11
      if eq a1 me
        if ult bl 6
          ret 0
        end
        sq = call l16 body 2
        status = call l16 body 4
        if eq st 1
          if eq sq 2
            if eq status 0
              call ws 0 2
            else
              call wifi_fail 2
            end
          end
        end
      end
    end
    if eq stype 1
      if eq a1 me
        if ult bl 6
          ret 0
        end
        status = call l16 body 2
        if eq st 2
          if eq status 0
            call ws 0 3
          else
            call wifi_fail 3
          end
        end
      end
    end
    ret 0
  end
  if ne ty 2
    ret 0
  end
  ; data frame from the AP to us (From DS)
  if ne a1 me
    ret 0
  end
  prot = and fc 0x4000
  body = add f 24
  bl = sub fln 24
  wb = static WLBUF
  wa = addr wb
  if eq prot 0
    ; only EAPOL is accepted unprotected
    if ult bl 10
      ret 0
    end
    e2 = call pk16 body 6
    if eq e2 0x888e
      ee = add body 8
      el = sub bl 8
      call wl_eapol_in ee el
    end
    ret 0
  end
  st = call wg 0
  if ne st 5
    ret 0
  end
  if ult bl 24
    ret 0
  end
  ; CCMP header: PN0 PN1 reserved (ExtIV) PN2 PN3 PN4 PN5
  p0 = call pk8 body 0
  p1 = call pk8 body 1
  p2 = call pk8 body 4
  p3 = call pk8 body 5
  p4 = call pk8 body 6
  p5 = call pk8 body 7
  pn = shl p5 40
  x = shl p4 32
  pn = or pn x
  x = shl p3 24
  pn = or pn x
  x = shl p2 16
  pn = or pn x
  x = shl p1 8
  pn = or pn x
  pn = or pn p0
  last = call wg 3
  if ule pn last
    c = call wg 9
    c = add c 1
    call ws 9 c
    ret 0
  end
  dl = sub bl 16
  nb = static WLAN
  na = addr nb
  call wl_nonce f pn na
  aadb = static WLMS
  aada = addr aadb
  call wl_aad_build f aada
  ds = static WLDESC
  dsa = addr ds
  rb = static WLRK
  ra = addr rb
  ct = add body 8
  mic = add ct dl
  st64 ds 0 ra
  st64 ds 1 na
  st64 ds 2 aada
  st64 ds 3 22
  st64 ds 4 ct
  st64 ds 5 dl
  tb = static WLTX
  ta = addr tb
  st64 ds 6 ta
  st64 ds 7 mic
  ok = call ccm_open dsa
  if eq ok 0
    c = call wg 9
    c = add c 1
    call ws 9 c
    ret 0
  end
  call ws 3 pn
  c = call wg 10
  c = add c 1
  call ws 10 c
  if ult dl 8
    ret 0
  end
  ; plaintext (LLC/SNAP + payload) is at WLTX; rebuild an Ethernet frame in NRXB
  pl = sub dl 8
  etype = call pk16 ta 6
  call mac_put r 0 a1
  call mac_put r 6 a3
  call pt16 r 12 etype
  d = add r 14
  s2 = add ta 8
  call mem_copy d s2 pl
  tot = add pl 14
  ret tot
endfn

; ---- station control ----
fn wl_pump !hw
  loop
    n = call nic_hw_recv
    if eq n 0
      break
    end
    r = call wl_rx n
  end
endfn

; the BSSID of a scanned network called ssid (sn bytes at address sp), or 0
fn wl_find sp:i64 sn:i64 -> i64 !hw
  sc = static WLSCAN
  sa = addr sc
  cnt = call wg 7
  for i 0 cnt
    o = shl i 6
    e = add sa o
    l = call pk8 e 6
    if eq l sn
      e8 = add e 8
      same = call mem_eq e8 sp sn
      if ne same 0
        m = call mac_get e 0
        ret m
      end
    end
  end
  ret 0
endfn

; wait up to t ticks (100 per second) for the state to reach at least want (or fail); returns the state
fn wl_wait want:i64 t:i64 -> i64 !hw
  t0 = call kst_get 2
  lim = add t0 t
  loop
    call wl_pump
    st = call wg 0
    if uge st want
      ret st
    end
    now = call kst_get 2
    if uge now lim
      ret st
    end
    pause
  end
  ret 0
endfn

; scan: broadcast a probe request and collect responses for t ticks; returns the number of networks seen
fn wifi_scan t:i64 -> i64 !hw
  call ws 12 1
  call ws 7 0
  call ws 0 1
  call wl_probe
  t0 = call kst_get 2
  lim = add t0 t
  nx = add t0 15
  loop
    call wl_pump
    now = call kst_get 2
    if uge now lim
      break
    end
    if uge now nx
      call wl_probe
      nx = add now 15
    end
    pause
  end
  r = call wg 7
  ret r
endfn

; connect to the network ssid (sn bytes at address sp) with passphrase pp (pn bytes at address pa).
; Returns 1 when the 4-way handshake is done, else 0 (wifi_get 8 says why).
fn wifi_connect sp:i64 sn:i64 pa:i64 pn:i64 t:i64 -> i64 !hw
  call ws 12 1
  call ws 7 0
  call ws 8 0
  call ws 13 0
  call ws 0 1
  sb = static WLSSID
  sa = addr sb
  call mem_zero sa 64
  call mem_copy sa sp sn
  call ws 5 sn
  pb = static WLPMK
  pk = addr pb
  call pbkdf2 pa pn sp sn pk
  ; find the network
  bs = 0
  for k 0 5
    call wl_probe
    call wl_wait 9 20
    bs = call wl_find sp sn
    if ne bs 0
      break
    end
  end
  if eq bs 0
    call wifi_fail 1
    ret 0
  end
  call ws 1 bs
  call ws 0 1
  call wl_auth
  st = call wl_wait 2 t
  if ne st 2
    if ne st 6
      call wifi_fail 2
    end
    ret 0
  end
  call wl_assoc
  st = call wl_wait 3 t
  if lt st 3
    call wifi_fail 3
    ret 0
  end
  if eq st 6
    ret 0
  end
  st = call wl_wait 5 t
  if ne st 5
    if ne st 6
      call wifi_fail 4
    end
    ret 0
  end
  ret 1
endfn

fn wifi_get i:i64 -> i64
  r = call wg i
  ret r
endfn
