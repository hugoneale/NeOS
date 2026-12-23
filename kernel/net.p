; N2: Ethernet, ARP, IPv4, ICMP echo and the UDP layer. The stack is single-threaded and poll-driven: one thread
; calls net_poll (directly or from a blocking wait) and owns NTXB. A sender calls net_prep first, because resolving
; a hardware address polls the network, then builds the frame in NTXB and sends it without polling in between.
; Addresses are plain 64-bit integers; every memory access goes through a bounds-checked `phys` window.
static NETS 512
static ARPT 512
static NARPB 128
; NETS words: 0 ip, 1 netmask, 2 gateway, 3 dns server, 4 state (0 down, 1 link, 2 configured), 5 dhcp server,
;   6 lease seconds, 7 ip id, 8 next ephemeral port, 9 echo replies seen, 10 arp next slot, 11 last echo seq,
;   12 last echo rtt (ticks), 13 frames in, 14 bad checksums, 15 dhcp xid, 20 next-hop mac (cached by net_prep),
;   21 next-hop ok, 22 ping reply wanted id, 23 arp requests answered, 24 icmp echo requests answered,
;   25 udp datagrams dropped (no socket), 26 tcp segments in, 27 ipv6 packets in, 34 a DHCP message is being sent
const ETH_IP 0x0800
const ETH_ARP 0x0806
const ETH_IP6 0x86dd

fn net_get i:i64 -> i64
  n = static NETS
  r = ld64 n i
  ret r
endfn

fn net_set i:i64 v:i64
  n = static NETS
  st64 n i v
endfn

fn net_inc i:i64
  n = static NETS
  v = ld64 n i
  v = add v 1
  st64 n i v
endfn

fn rxa -> i64 !hw
  b = static NRXB
  a = addr b
  ret a
endfn

fn txa -> i64 !hw
  b = static NTXB
  a = addr b
  ret a
endfn

; big-endian access to memory at physical address a
fn pk8 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 1
  v = ld8 w 0
  ret v
endfn

fn pk16 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 2
  h = ld8 w 0
  l = ld8 w 1
  h = shl h 8
  v = or h l
  ret v
endfn

fn pk32 a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 4
  v = 0
  for i 0 4
    c = ld8 w i
    v = shl v 8
    v = or v c
  end
  ret v
endfn

fn pt8 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 1
  st8 w 0 v
endfn

fn pt16 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 2
  h = shr v 8
  st8 w 0 h
  st8 w 1 v
endfn

fn pt32 a:i64 off:i64 v:i64 !hw
  p = add a off
  w = phys p 4
  for i 0 4
    s = sub 3 i
    s = shl s 3
    c = shr v s
    st8 w i c
  end
endfn

; the 16-bit one's-complement sum of n bytes at a, added to init (not folded or inverted)
fn csum_add a:i64 n:i64 init:i64 -> i64 !hw
  s = init
  if eq n 0
    ret s
  end
  w = phys a n
  i = 0
  lim = and n -2
  while ult i lim
    h = ld8 w i
    j = add i 1
    l = ld8 w j
    h = shl h 8
    h = or h l
    s = add s h
    i = add i 2
  end
  t = and n 1
  if ne t 0
    h = ld8 w lim
    h = shl h 8
    s = add s h
  end
  ret s
endfn

fn csum_fin s:i64 -> i64
  r = s
  while ugt r 0xffff
    h = shr r 16
    l = and r 0xffff
    r = add h l
  end
  r = xor r 0xffff
  r = and r 0xffff
  ret r
endfn

; write the 6-byte packed mac m at a+off
fn mac_put a:i64 off:i64 m:i64 !hw
  p = add a off
  w = phys p 6
  for i 0 6
    s = shl i 3
    c = shr m s
    st8 w i c
  end
endfn

fn mac_get a:i64 off:i64 -> i64 !hw
  p = add a off
  w = phys p 6
  m = 0
  for i 0 6
    c = ld8 w i
    s = shl i 3
    c = shl c s
    m = or m c
  end
  ret m
endfn

; ---- ARP cache: 8 entries of 4 words (ip, mac, valid, spare) ----
fn arp_lookup ip:i64 -> i64
  t = static ARPT
  r = 0
  for i 0 8
    k = shl i 2
    v = add k 2
    ok = ld64 t v
    if ne ok 0
      e = ld64 t k
      if eq e ip
        m = add k 1
        r = ld64 t m
      end
    end
  end
  ret r
endfn

fn arp_learn ip:i64 mac:i64
  t = static ARPT
  slot = 8
  for i 0 8
    k = shl i 2
    v = add k 2
    ok = ld64 t v
    if ne ok 0
      e = ld64 t k
      if eq e ip
        slot = i
      end
    end
  end
  if eq slot 8
    slot = call net_get 10
    nx = add slot 1
    nx = and nx 7
    call net_set 10 nx
  end
  k = shl slot 2
  st64 t k ip
  m = add k 1
  st64 t m mac
  v = add k 2
  st64 t v 1
endfn

fn mac_bcast -> i64
  ret 0xffffffffffff
endfn

; an ARP frame (request when op = 1, reply when op = 2) from our address to (tmac, tip)
fn arp_send op:i64 tmac:i64 tip:i64 !hw
  b = static NARPB
  a = addr b
  dm = tmac
  if eq op 1
    dm = 0xffffffffffff
  end
  call mac_put a 0 dm
  sm = call nic_get 2
  call mac_put a 6 sm
  call pt16 a 12 ETH_ARP
  call pt16 a 14 1
  call pt16 a 16 ETH_IP
  call pt8 a 18 6
  call pt8 a 19 4
  call pt16 a 20 op
  call mac_put a 22 sm
  my = call net_get 0
  call pt32 a 28 my
  tm = tmac
  if eq op 1
    tm = 0
  end
  call mac_put a 32 tm
  call pt32 a 38 tip
  for i 42 60
    call pt8 a i 0
  end
  call nic_send a 60
endfn

fn arp_input n:i64 !hw
  r = call rxa
  if ult n 42
    ret
  end
  op = call pk16 r 20
  smac = call mac_get r 22
  sip = call pk32 r 28
  tip = call pk32 r 38
  my = call net_get 0
  call arp_learn sip smac
  if eq op 1
    if eq tip my
      if ne my 0
        call arp_send 2 smac sip
        call net_inc 23
      end
    end
  end
endfn

; ---- timing ----
fn net_now -> i64 !hw
  t = call kst_get 2
  ret t
endfn

; ---- receive path ----
fn net_poll -> i64 !hw
  cnt = 0
  for i 0 32
    n = call nic_recv
    if eq n 0
      break
    end
    cnt = add cnt 1
    call net_rx n
  end
  call tcp_timers
  ret cnt
endfn

fn net_rx n:i64 !hw
  r = call rxa
  call net_inc 13
  if ult n 14
    ret
  end
  et = call pk16 r 12
  if eq et ETH_ARP
    call arp_input n
  end
  if eq et ETH_IP
    call ip_input n
  end
  if eq et ETH_IP6
    call ip6_input n
  end
endfn

fn ip_input n:i64 !hw
  r = call rxa
  if ult n 34
    ret
  end
  vi = call pk8 r 14
  v = shr vi 4
  if ne v 4
    ret
  end
  ihl = and vi 15
  if ult ihl 5
    ret
  end
  ihl = and vi 15
  ihl = shl ihl 2
  ip0 = add r 14
  s = call csum_add ip0 ihl 0
  c = call csum_fin s
  if ne c 0
    call net_inc 14
    ret
  end
  tot = call pk16 r 16
  fr = call pk16 r 20
  fr = and fr 0x3fff
  if ne fr 0
    ret
  end
  dst = call pk32 r 30
  my = call net_get 0
  ok = 0
  if eq dst my
    ok = 1
  end
  if eq dst 0xffffffff
    ok = 1
  end
  if eq my 0
    ok = 1
  end
  mk = call net_get 1
  bc = xor mk 0xffffffff
  bc = or my bc
  if eq dst bc
    ok = 1
  end
  if eq ok 0
    ret
  end
  proto = call pk8 r 23
  src = call pk32 r 26
  l4 = add 14 ihl
  l4len = sub tot ihl
  maxl = sub n l4
  if ugt l4len maxl
    l4len = maxl
  end
  ; learn the sender's hardware address when it is on our subnet
  sm = call mac_get r 6
  loc = and src mk
  mine = and my mk
  if eq loc mine
    if ne my 0
      call arp_learn src sm
    end
  end
  if eq proto 1
    call icmp_input src l4 l4len
  end
  if eq proto 17
    call udp_input src l4 l4len
  end
  if eq proto 6
    call net_inc 26
    call tcp_input src l4 l4len
  end
endfn

; ---- transmit path ----
; 1 when the address is one NeOS chose itself (169.254.x.y, boot/link.p), not one from a router
fn net_isown -> i64
  my = call net_get 0
  h = shr my 16
  r = 0
  if eq h 0xa9fe
    r = 1
  end
  ret r
endfn

; the sender's address: nothing while asking a router for one (word 34, kernel/dhcp.p)
fn net_src -> i64
  my = call net_get 0
  ask = call net_get 34
  if ne ask 0
    my = 0
  end
  ret my
endfn

; the next hop for dst, or 0 when dst is a broadcast (sent to the broadcast hardware address)
fn net_hop dst:i64 -> i64
  my = call net_get 0
  mk = call net_get 1
  hop = dst
  a = and dst mk
  b = and my mk
  if ne a b
    hop = call net_get 2
  end
  ret hop
endfn

; make the hardware address for dst available from what is already known, without touching the network.
; Returns 1 when ip_output may be used.
fn net_route dst:i64 -> i64
  call net_set 21 0
  my = call net_get 0
  mk = call net_get 1
  b = and my mk
  bc = xor mk 0xffffffff
  bc = or b bc
  if eq dst 0xffffffff
    call net_set 20 0xffffffffffff
    call net_set 21 1
    ret 1
  end
  if eq my 0
    call net_set 20 0xffffffffffff
    call net_set 21 1
    ret 1
  end
  if eq dst bc
    call net_set 20 0xffffffffffff
    call net_set 21 1
    ret 1
  end
  hop = call net_hop dst
  if eq hop 0
    ret 0
  end
  m = call arp_lookup hop
  if eq m 0
    ret 0
  end
  call net_set 20 m
  call net_set 21 1
  ret 1
endfn

; like net_route but asks the network (ARP) when the hardware address is not known; polls while it waits
fn net_prep dst:i64 -> i64 !hw
  r = call net_route dst
  if ne r 0
    ret 1
  end
  hop = call net_hop dst
  if eq hop 0
    ret 0
  end
  t0 = call net_now
  last = 0
  m = 0
  loop
    now = call net_now
    dt = sub now t0
    if ugt dt 300
      break
    end
    if uge now last
      call arp_send 1 0 hop
      last = add now 100
    end
    call net_poll
    m = call arp_lookup hop
    if ne m 0
      break
    end
    pause
  end
  if eq m 0
    ret 0
  end
  r = call net_route dst
  ret r
endfn

; the payload (plen bytes) is already at NTXB + 34; add the IP and Ethernet headers and send
fn ip_output proto:i64 dst:i64 plen:i64 -> i64 !hw
  ok = call net_get 21
  if eq ok 0
    ret 0
  end
  t = call txa
  m = call net_get 20
  call mac_put t 0 m
  sm = call nic_get 2
  call mac_put t 6 sm
  call pt16 t 12 ETH_IP
  call pt8 t 14 0x45
  call pt8 t 15 0
  tot = add plen 20
  call pt16 t 16 tot
  id = call net_get 7
  id = add id 1
  call net_set 7 id
  call pt16 t 18 id
  call pt16 t 20 0x4000
  call pt8 t 22 64
  call pt8 t 23 proto
  call pt16 t 24 0
  my = call net_src
  call pt32 t 26 my
  call pt32 t 30 dst
  h = add t 14
  s = call csum_add h 20 0
  c = call csum_fin s
  call pt16 t 24 c
  fl = add tot 14
  if ult fl 60
    for i fl 60
      call pt8 t i 0
    end
    fl = 60
  end
  r = call nic_send t fl
  ret r
endfn

; ---- ICMP echo ----
fn icmp_input src:i64 off:i64 ln:i64 !hw
  r = call rxa
  if ult ln 8
    ret
  end
  a = add r off
  s = call csum_add a ln 0
  c = call csum_fin s
  if ne c 0
    call net_inc 14
    ret
  end
  ty = call pk8 a 0
  if eq ty 8
    ok = call net_route src
    if ne ok 0
      t = call txa
      pl = add t 34
      call mem_copy pl a ln
      call pt8 pl 0 0
      call pt16 pl 2 0
      s = call csum_add pl ln 0
      c = call csum_fin s
      call pt16 pl 2 c
      call ip_output 1 src ln
      call net_inc 24
    end
  end
  if eq ty 0
    id = call pk16 a 4
    sq = call pk16 a 6
    want = call net_get 22
    if eq id want
      call net_set 11 sq
      now = call net_now
      st = call pk32 a 8
      rtt = sub now st
      call net_set 12 rtt
      call net_inc 9
    end
  end
endfn

; send one echo request; returns the sequence number used
fn icmp_ping dst:i64 id:i64 seq:i64 -> i64 !hw
  ok = call net_prep dst
  if eq ok 0
    ret 0
  end
  t = call txa
  pl = add t 34
  call pt8 pl 0 8
  call pt8 pl 1 0
  call pt16 pl 2 0
  call pt16 pl 4 id
  call pt16 pl 6 seq
  now = call net_now
  call pt32 pl 8 now
  for i 12 40
    x = add i 0x30
    call pt8 pl i x
  end
  s = call csum_add pl 40 0
  c = call csum_fin s
  call pt16 pl 2 c
  call net_set 22 id
  call ip_output 1 dst 40
  ret seq
endfn

; ping and wait up to `ticks`; returns the round trip in ticks plus one, 0 on timeout
fn net_ping dst:i64 ticks:i64 -> i64 !hw
  c0 = call net_get 9
  seq = call net_get 11
  seq = add seq 1
  seq = and seq 0xffff
  call net_set 11 seq
  sent = call icmp_ping dst 0x4e45 seq
  if eq sent 0
    ret 0
  end
  t0 = call net_now
  r = 0
  loop
    call net_poll
    c1 = call net_get 9
    if ne c1 c0
      r = call net_get 12
      r = add r 1
      break
    end
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    pause
  end
  ret r
endfn

; ---- UDP sockets: 4 slots of 8 words (port, in use, length, src ip, src port, spare...) and 4 x 1536 bytes ----
static UDPS 512
static UDPB 6144

fn udp_open port:i64 -> i64
  t = static UDPS
  r = -1
  for i 0 4
    k = shl i 3
    u = add k 1
    inuse = ld64 t u
    if eq inuse 0
      if lt r 0
        r = i
        st64 t k port
        st64 t u 1
        l = add k 2
        st64 t l 0
      end
    end
  end
  ret r
endfn

fn udp_close s:i64
  t = static UDPS
  k = shl s 3
  u = add k 1
  st64 t u 0
endfn

fn udp_input src:i64 off:i64 ln:i64 !hw
  r = call rxa
  if ult ln 8
    ret
  end
  a = add r off
  dport = call pk16 a 2
  sport = call pk16 a 0
  ul = call pk16 a 4
  if ugt ul ln
    ul = ln
  end
  if ult ul 8
    ret
  end
  cs = call pk16 a 6
  if ne cs 0
    ; pseudo header: src, dst, 0, 17, udp length
    ps = call pk32 r 26
    pd = call pk32 r 30
    s = 0
    h = shr ps 16
    s = add s h
    h = and ps 0xffff
    s = add s h
    h = shr pd 16
    s = add s h
    h = and pd 0xffff
    s = add s h
    s = add s 17
    s = add s ul
    s = call csum_add a ul s
    c = call csum_fin s
    if ne c 0
      call net_inc 14
      ret
    end
  end
  t = static UDPS
  hit = 0
  for i 0 4
    k = shl i 3
    u = add k 1
    inuse = ld64 t u
    if ne inuse 0
      p = ld64 t k
      if eq p dport
        l = add k 2
        have = ld64 t l
        if eq have 0
          pl = sub ul 8
          if ugt pl 1536
            pl = 1536
          end
          b = static UDPB
          ba = addr b
          dst = mul i 1536
          dst = add dst ba
          src8 = add a 8
          call mem_copy dst src8 pl
          st64 t l pl
          l = add k 3
          st64 t l src
          l = add k 4
          st64 t l sport
          l = add k 5
          st64 t l 1
          hit = 1
        end
      end
    end
  end
  if eq hit 0
    call net_inc 25
  end
endfn

; wait up to `ticks` for a datagram on socket s; copies up to max bytes to dst and returns the length (-1 on
; timeout). The sender's address and port stay readable with udp_peer.
fn udp_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  t = static UDPS
  k = shl s 3
  t0 = call net_now
  r = -1
  loop
    l = add k 5
    got = ld64 t l
    if ne got 0
      l = add k 2
      n = ld64 t l
      if ugt n mx
        n = mx
      end
      b = static UDPB
      ba = addr b
      sa = mul s 1536
      sa = add sa ba
      call mem_copy dst sa n
      st64 t l 0
      l = add k 5
      st64 t l 0
      r = n
      break
    end
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    call net_poll
    pause
  end
  ret r
endfn

fn udp_peer s:i64 which:i64 -> i64
  t = static UDPS
  k = shl s 3
  k = add k 3
  k = add k which
  r = ld64 t k
  ret r
endfn

; send len bytes at address data from local port sport to dst:dport
fn udp_send dst:i64 sport:i64 dport:i64 data:i64 ln:i64 -> i64 !hw
  ok = call net_prep dst
  if eq ok 0
    ret 0
  end
  t = call txa
  u = add t 34
  call pt16 u 0 sport
  call pt16 u 2 dport
  ul = add ln 8
  call pt16 u 4 ul
  call pt16 u 6 0
  d = add u 8
  call mem_copy d data ln
  my = call net_src
  s = 0
  h = shr my 16
  s = add s h
  h = and my 0xffff
  s = add s h
  h = shr dst 16
  s = add s h
  h = and dst 0xffff
  s = add s h
  s = add s 17
  s = add s ul
  s = call csum_add u ul s
  c = call csum_fin s
  if eq c 0
    c = 0xffff
  end
  call pt16 u 6 c
  r = call ip_output 17 dst ul
  ret r
endfn

fn net_ephemeral -> i64
  p = call net_get 8
  if eq p 0
    p = 49152
  end
  p = add p 1
  if ugt p 65000
    p = 49152
  end
  call net_set 8 p
  ret p
endfn
