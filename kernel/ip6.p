; N6: IPv6 (RFC 8200) with neighbour discovery and ICMPv6 echo (RFC 4443, 4861): a link-local address from the MAC
; (modified EUI-64), router solicitation and advertisement for a global /64 address, neighbour solicitation and
; advertisement, echo request and reply. No extension headers, no fragmentation, no TCP or UDP over IPv6 yet.
static V6A 128
static V6N 256
; V6A bytes: 0-15 link-local, 16-31 global, 32-47 router, 48 router mac (8), 56 router known, 57 global valid,
;   64 pending echo id (8), 72 echo replies (8), 80 last echo seq (8), 88 prefix length
; V6N: 4 entries of 32 bytes: address 16, mac 8 (at 16), valid 8 (at 24)
static V6T 64

fn v6a_addr -> i64 !hw
  b = static V6A
  a = addr b
  ret a
endfn

fn ip6_init !hw
  a = call v6a_addr
  call mem_zero a 128
  w = phys a 128
  st8 w 0 0xfe
  st8 w 1 0x80
  m0 = call nic_mac_byte 0
  m0 = xor m0 2
  st8 w 8 m0
  m1 = call nic_mac_byte 1
  st8 w 9 m1
  m2 = call nic_mac_byte 2
  st8 w 10 m2
  st8 w 11 0xff
  st8 w 12 0xfe
  m3 = call nic_mac_byte 3
  st8 w 13 m3
  m4 = call nic_mac_byte 4
  st8 w 14 m4
  m5 = call nic_mac_byte 5
  st8 w 15 m5
endfn

; compare the 16 bytes at a and b
fn a6_eq a:i64 b:i64 -> i64 !hw
  wa = phys a 16
  wb = phys b 16
  r = 1
  for i 0 16
    x = ld8 wa i
    y = ld8 wb i
    if ne x y
      r = 0
    end
  end
  ret r
endfn

fn nbr_lookup addr6:i64 -> i64 !hw
  t = static V6N
  ta = addr t
  r = 0
  for i 0 4
    e = shl i 5
    v = add e 24
    ok = ld8 t v
    if ne ok 0
      ea = add ta e
      q = call a6_eq ea addr6
      if ne q 0
        r = call mac_get ea 16
      end
    end
  end
  ret r
endfn

fn nbr_learn addr6:i64 mac:i64 !hw
  t = static V6N
  ta = addr t
  slot = 4
  for i 0 4
    e = shl i 5
    v = add e 24
    ok = ld8 t v
    if ne ok 0
      ea = add ta e
      q = call a6_eq ea addr6
      if ne q 0
        slot = i
      end
    end
  end
  if eq slot 4
    slot = call net_get 31
    nx = add slot 1
    nx = and nx 3
    call net_set 31 nx
  end
  e = shl slot 5
  ea = add ta e
  call mem_copy ea addr6 16
  call mac_put ea 16 mac
  v = add e 24
  st8 t v 1
endfn

; is a an address of ours (link-local or global)?
fn a6_mine a:i64 -> i64 !hw
  v = call v6a_addr
  r = call a6_eq a v
  if ne r 0
    ret 1
  end
  g = add v 16
  gv = call pk8 v 57
  if ne gv 0
    r = call a6_eq a g
  end
  ret r
endfn

; checksum of an ICMPv6 message of n bytes at p, with the pseudo header for src and dst (16 bytes each)
fn icmp6_sum src:i64 dst:i64 p:i64 n:i64 -> i64 !hw
  s = call csum_add src 16 0
  s = call csum_add dst 16 s
  s = add s n
  s = add s 58
  s = call csum_add p n s
  r = call csum_fin s
  ret r
endfn

; send an ICMPv6 message whose body (type/code/checksum/rest, n bytes) is already at NTXB + 54.
; dst is the destination address, dmac the hardware address
fn ip6_output dst:i64 src:i64 dmac:i64 n:i64 -> i64 !hw
  t = call txa
  call mac_put t 0 dmac
  sm = call nic_get 2
  call mac_put t 6 sm
  call pt16 t 12 ETH_IP6
  call pt32 t 14 0x60000000
  call pt16 t 18 n
  call pt8 t 20 58
  call pt8 t 21 255
  s = add t 22
  call mem_copy s src 16
  d = add t 38
  call mem_copy d dst 16
  p = add t 54
  call pt16 p 2 0
  c = call icmp6_sum s d p n
  call pt16 p 2 c
  fl = add n 54
  if ult fl 60
    for i fl 60
      call pt8 t i 0
    end
    fl = 60
  end
  r = call nic_send t fl
  ret r
endfn

; solicited-node multicast hardware address for address a: 33:33:ff + last three bytes
fn mc_mac a:i64 -> i64 !hw
  b13 = call pk8 a 13
  b14 = call pk8 a 14
  b15 = call pk8 a 15
  m = 0x0000ff3333
  m = or m 0
  x = shl b13 24
  y = shl b14 32
  z = shl b15 40
  m = or m x
  m = or m y
  m = or m z
  ret m
endfn

fn v6_solicited dst:i64 !hw
  ; ff02::1:ffXX:XXXX into V6T
  t = static V6T
  ta = addr t
  call mem_zero ta 32
  call pt8 ta 0 0xff
  call pt8 ta 1 2
  call pt8 ta 11 1
  call pt8 ta 12 0xff
  for i 13 16
    b = call pk8 dst i
    call pt8 ta i b
  end
endfn

; neighbour solicitation for target (16 bytes); returns after sending
fn ns_send target:i64 src:i64 !hw
  call v6_solicited target
  t = static V6T
  ta = addr t
  tx = call txa
  p = add tx 54
  call pt8 p 0 135
  call pt8 p 1 0
  call pt32 p 4 0
  q = add p 8
  call mem_copy q target 16
  call pt8 p 24 1
  call pt8 p 25 1
  sm = call nic_get 2
  call mac_put p 26 sm
  mm = call mc_mac target
  call ip6_output ta src mm 32
endfn

; router solicitation to ff02::2
fn rs_send !hw
  t = static V6T
  ta = addr t
  call mem_zero ta 32
  call pt8 ta 0 0xff
  call pt8 ta 1 2
  call pt8 ta 15 2
  tx = call txa
  p = add tx 54
  call pt8 p 0 133
  call pt8 p 1 0
  call pt32 p 4 0
  call pt8 p 8 1
  call pt8 p 9 1
  sm = call nic_get 2
  call mac_put p 10 sm
  v = call v6a_addr
  call ip6_output ta v 0x020000003333 16
endfn

fn na_send dst:i64 dmac:i64 target:i64 flags:i64 !hw
  tx = call txa
  p = add tx 54
  call pt8 p 0 136
  call pt8 p 1 0
  call pt32 p 4 0
  call pt8 p 4 flags
  q = add p 8
  call mem_copy q target 16
  call pt8 p 24 2
  call pt8 p 25 1
  sm = call nic_get 2
  call mac_put p 26 sm
  call ip6_output dst target dmac 32
endfn

fn ip6_input n:i64 !hw
  r = call rxa
  if ult n 62
    ret
  end
  call net_inc 27
  nh = call pk8 r 20
  if ne nh 58
    ret
  end
  pl = call pk16 r 18
  src = add r 22
  dst = add r 38
  p = add r 54
  if ugt pl 1460
    ret
  end
  avail = sub n 54
  if ugt pl avail
    ret
  end
  c = call icmp6_sum src dst p pl
  if ne c 0
    call net_inc 14
    ret
  end
  ty = call pk8 p 0
  smac = call mac_get r 6
  v = call v6a_addr
  if eq ty 135
    tg = add p 8
    mine = call a6_mine tg
    if ne mine 0
      call nbr_learn src smac
      call na_send src smac tg 0x60
    end
  end
  if eq ty 136
    tg = add p 8
    call nbr_learn tg smac
  end
  if eq ty 134
    ; router advertisement: remember the router, build a global address from the first /64 prefix option
    call nbr_learn src smac
    ra = add v 32
    call mem_copy ra src 16
    wv = phys v 128
    st8 wv 56 1
    o = 16
    loop
      if uge o pl
        break
      end
      ot = call pk8 p o
      o1 = add o 1
      ol = call pk8 p o1
      if eq ol 0
        break
      end
      if eq ot 3
        pf = add o 16
        pxl = add o 2
        plen = call pk8 p pxl
        if eq plen 64
          ga = add v 16
          pa = add p pf
          call mem_copy ga pa 8
          ia = add v 8
          ga2 = add ga 8
          call mem_copy ga2 ia 8
          st8 wv 57 1
        end
      end
      ol8 = shl ol 3
      o = add o ol8
    end
  end
  if eq ty 128
    mine = call a6_mine dst
    if ne mine 0
      ; reply: same body, type 129, from dst to src
      tx = call txa
      tp = add tx 54
      call mem_copy tp p pl
      call pt8 tp 0 129
      call ip6_output src dst smac pl
      call net_inc 24
    end
  end
  if eq ty 129
    id = call pk16 p 4
    want = call pk8 v 64
    wi = call pk16 v 64
    if eq id wi
      call net_inc 32
    end
  end
endfn

; ask for a router and wait for its advertisement; returns 1 when a global address was configured
fn ip6_autoconf ticks:i64 -> i64 !hw
  call ip6_init
  v = call v6a_addr
  t0 = call net_now
  last = 0
  loop
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      break
    end
    if uge now last
      call rs_send
      last = add now 100
    end
    call net_poll
    g = call pk8 v 57
    if ne g 0
      ret 1
    end
    pause
  end
  ret 0
endfn

; ping an IPv6 address (16 bytes at dst); the next hop is the router unless dst is the router itself
fn ip6_ping dst:i64 ticks:i64 -> i64 !hw
  v = call v6a_addr
  m = call nbr_lookup dst
  src = v
  g = call pk8 v 57
  if ne g 0
    src = add v 16
  end
  t0 = call net_now
  if eq m 0
    last = 0
    loop
      now = call net_now
      dt = sub now t0
      if ugt dt ticks
        ret 0
      end
      if uge now last
        call ns_send dst v
        last = add now 100
      end
      call net_poll
      m = call nbr_lookup dst
      if ne m 0
        break
      end
      pause
    end
  end
  c0 = call net_get 32
  seq = call net_get 33
  seq = add seq 1
  call net_set 33 seq
  tx = call txa
  p = add tx 54
  call pt8 p 0 128
  call pt8 p 1 0
  call pt16 p 4 0x4e36
  call pt16 p 6 seq
  for i 8 40
    call pt8 p i i
  end
  call pt16 v 64 0x4e36
  call ip6_output dst src m 40
  loop
    call net_poll
    c1 = call net_get 32
    if ne c1 c0
      ret 1
    end
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      ret 0
    end
    pause
  end
  ret 0
endfn
