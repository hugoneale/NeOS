; N3: DHCP client (RFC 2131) and DNS resolver (RFC 1035, A records over UDP).
static DHB 512
static DHR 640
static DNB 512
static DNR 640
static DNC 512
; DNC: 8 cache entries of 4 words: name hash, ip, expiry tick, spare

; BOOTP/DHCP message in DHB; returns the length. mt = 1 discover, 3 request.
fn dhcp_build mt:i64 xid:i64 reqip:i64 srv:i64 -> i64 !hw
  b = static DHB
  a = addr b
  call mem_zero a 512
  call pt8 a 0 1
  call pt8 a 1 1
  call pt8 a 2 6
  call pt32 a 4 xid
  call pt16 a 10 0x8000
  m = call nic_get 2
  call mac_put a 28 m
  call pt32 a 236 0x63825363
  o = 240
  call pt8 a o 53
  o = add o 1
  call pt8 a o 1
  o = add o 1
  call pt8 a o mt
  o = add o 1
  call pt8 a o 61
  o = add o 1
  call pt8 a o 7
  o = add o 1
  call pt8 a o 1
  o = add o 1
  call mac_put a o m
  o = add o 6
  if eq mt 3
    call pt8 a o 50
    o = add o 1
    call pt8 a o 4
    o = add o 1
    call pt32 a o reqip
    o = add o 4
    call pt8 a o 54
    o = add o 1
    call pt8 a o 4
    o = add o 1
    call pt32 a o srv
    o = add o 4
  end
  call pt8 a o 55
  o = add o 1
  call pt8 a o 4
  o = add o 1
  call pt8 a o 1
  o = add o 1
  call pt8 a o 3
  o = add o 1
  call pt8 a o 6
  o = add o 1
  call pt8 a o 51
  o = add o 1
  call pt8 a o 255
  ret 300
endfn

; parse a reply of n bytes at a for our xid. Returns the message type (2 offer, 5 ack) or 0; NETS words 40-45 get
; 40 yiaddr, 41 mask, 42 router, 43 dns, 44 server id, 45 lease
fn dhcp_parse a:i64 n:i64 xid:i64 -> i64 !hw
  if ult n 241
    ret 0
  end
  op = call pk8 a 0
  if ne op 2
    ret 0
  end
  x = call pk32 a 4
  if ne x xid
    ret 0
  end
  mg = call pk32 a 236
  if ne mg 0x63825363
    ret 0
  end
  y = call pk32 a 16
  call net_set 40 y
  for i 41 46
    call net_set i 0
  end
  mt = 0
  o = 240
  loop
    if uge o n
      break
    end
    c = call pk8 a o
    if eq c 255
      break
    end
    if eq c 0
      o = add o 1
      cont
    end
    o1 = add o 1
    l = call pk8 a o1
    d = add o 2
    if eq c 53
      mt = call pk8 a d
    end
    if eq c 1
      v = call pk32 a d
      call net_set 41 v
    end
    if eq c 3
      v = call pk32 a d
      call net_set 42 v
    end
    if eq c 6
      v = call pk32 a d
      call net_set 43 v
    end
    if eq c 54
      v = call pk32 a d
      call net_set 44 v
    end
    if eq c 51
      v = call pk32 a d
      call net_set 45 v
    end
    o = add d l
  end
  ret mt
endfn

; wait for a DHCP message of type want; returns 1 if seen (and parsed)
fn dhcp_wait sock:i64 xid:i64 want:i64 ticks:i64 -> i64 !hw
  r = static DHR
  ra = addr r
  t0 = call net_now
  loop
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      ret 0
    end
    left = sub ticks dt
    n = call udp_recv sock ra 640 left
    if gt n 0
      mt = call dhcp_parse ra n xid
      if eq mt want
        ret 1
      end
    end
  end
  ret 0
endfn

fn net_cfg ip:i64 mask:i64 gw:i64 dns:i64 lease:i64
  call net_set 0 ip
  call net_set 1 mask
  call net_set 2 gw
  call net_set 3 dns
  call net_set 6 lease
  call net_set 4 2
endfn

; to every router, from 0.0.0.0: an address of its own may still be in use meanwhile
fn dhcp_send ba:i64 n:i64 !hw
  call net_set 34 1
  call udp_send 0xffffffff 68 67 ba n
  call net_set 34 0
endfn

; run DHCP to completion; returns 1 when an address was leased
fn dhcp_run -> i64 !hw
  sock = call udp_open 68
  if lt sock 0
    ret 0
  end
  ; an address of its own (169.254.x.y) stays in use until a router gives a better one: paired devices go on talking
  own = call net_isown
  if eq own 0
    call net_set 0 0
    call net_set 1 0
  end
  tsc = rdtsc
  xid = and tsc 0xffffffff
  b = static DHB
  ba = addr b
  ok = 0
  for try 0 4
    if eq ok 0
      ok2 = call net_prep 0xffffffff
      n = call dhcp_build 1 xid 0 0
      call dhcp_send ba n
      got = call dhcp_wait sock xid 2 150
      if ne got 0
        yi = call net_get 40
        sv = call net_get 44
        n = call dhcp_build 3 xid yi sv
        call dhcp_send ba n
        ack = call dhcp_wait sock xid 5 150
        if ne ack 0
          mk = call net_get 41
          if eq mk 0
            mk = 0xffffff00
          end
          yi = call net_get 40
          gw = call net_get 42
          dn = call net_get 43
          ls = call net_get 45
          sv = call net_get 44
          call net_set 5 sv
          call net_cfg yi mk gw dn ls
          ok = 1
        end
      end
    end
  end
  call udp_close sock
  ret ok
endfn

; ---- DNS ----
; build a query for the dotted name (n bytes at name) in DNB; returns the length
fn dns_build name:i64 n:i64 id:i64 -> i64 !hw
  b = static DNB
  a = addr b
  call mem_zero a 64
  call pt16 a 0 id
  call pt16 a 2 0x0100
  call pt16 a 4 1
  w = phys name n
  o = 12
  start = 12
  o = 13
  cnt = 0
  for i 0 n
    c = ld8 w i
    if eq c 46
      call pt8 a start cnt
      start = o
      o = add o 1
      cnt = 0
    else
      call pt8 a o c
      o = add o 1
      cnt = add cnt 1
    end
  end
  call pt8 a start cnt
  call pt8 a o 0
  o = add o 1
  call pt16 a o 1
  o = add o 2
  call pt16 a o 1
  o = add o 2
  ret o
endfn

; skip a (possibly compressed) name at offset o; returns the offset after it
fn dns_skip a:i64 o:i64 -> i64 !hw
  loop
    c = call pk8 a o
    if eq c 0
      o = add o 1
      break
    end
    t = and c 0xc0
    if ne t 0
      o = add o 2
      break
    end
    o = add o c
    o = add o 1
  end
  ret o
endfn

; the first A record of a reply (n bytes at a) to query id, or 0
fn dns_parse a:i64 n:i64 id:i64 -> i64 !hw
  if ult n 12
    ret 0
  end
  x = call pk16 a 0
  if ne x id
    ret 0
  end
  fl = call pk16 a 2
  rc = and fl 15
  if ne rc 0
    ret 0
  end
  qd = call pk16 a 4
  an = call pk16 a 6
  o = 12
  for i 0 qd
    o = call dns_skip a o
    o = add o 4
  end
  r = 0
  for i 0 an
    if ult o n
      o = call dns_skip a o
      ty = call pk16 a o
      o2 = add o 8
      rl = call pk16 a o2
      o = add o 10
      if eq ty 1
        if eq rl 4
          if eq r 0
            r = call pk32 a o
          end
        end
      end
      o = add o rl
    end
  end
  ret r
endfn

fn name_hash name:i64 n:i64 -> i64 !hw
  w = phys name n
  h = 0xcbf29ce484222325
  for i 0 n
    c = ld8 w i
    h = xor h c
    h = mul h 0x100000001b3
  end
  ret h
endfn

; dotted quad "a.b.c.d" -> address, 0 if the text is not one
fn ip_parse name:i64 n:i64 -> i64 !hw
  w = phys name n
  v = 0
  cur = 0
  dots = 0
  digits = 0
  for i 0 n
    c = ld8 w i
    if eq c 46
      if eq digits 0
        ret 0
      end
      v = shl v 8
      v = or v cur
      cur = 0
      digits = 0
      dots = add dots 1
    else
      if ult c 48
        ret 0
      end
      if ugt c 57
        ret 0
      end
      cur = mul cur 10
      d = sub c 48
      cur = add cur d
      digits = add digits 1
      if ugt cur 255
        ret 0
      end
    end
  end
  if ne dots 3
    ret 0
  end
  if eq digits 0
    ret 0
  end
  v = shl v 8
  v = or v cur
  ret v
endfn

; resolve a host name (dotted quad or DNS A record) through the DHCP-provided server; 0 on failure
fn dns_resolve name:i64 n:i64 -> i64 !hw
  q = call ip_parse name n
  if ne q 0
    ret q
  end
  srv = call net_get 3
  if eq srv 0
    ret 0
  end
  h = call name_hash name n
  now = call net_now
  c = static DNC
  for i 0 8
    k = shl i 2
    e = ld64 c k
    if eq e h
      ex = add k 2
      x = ld64 c ex
      if ugt x now
        ip = add k 1
        r = ld64 c ip
        ret r
      end
    end
  end
  port = call dns_port
  call net_inc 28
  id = call net_get 28
  id = and id 0xffff
  sock = call udp_open 5300
  if lt sock 0
    ret 0
  end
  sp = call net_ephemeral
  call udp_close sock
  sock = call udp_open sp
  b = static DNB
  ba = addr b
  rb = static DNR
  ra = addr rb
  ans = 0
  for try 0 3
    if eq ans 0
      ql = call dns_build name n id
      call udp_send srv sp port ba ql
      m = call udp_recv sock ra 640 200
      if gt m 0
        ans = call dns_parse ra m id
      end
    end
  end
  call udp_close sock
  if ne ans 0
    slot = call net_get 29
    slot = add slot 1
    slot = and slot 7
    call net_set 29 slot
    k = shl slot 2
    st64 c k h
    ip = add k 1
    st64 c ip ans
    ex = add k 2
    ex2 = add now 6000
    st64 c ex ex2
  end
  ret ans
endfn

; the port of the DNS server; 53 unless the kernel was told otherwise (tests point it at a host-side server)
fn dns_port -> i64
  p = call net_get 30
  if eq p 0
    p = 53
  end
  ret p
endfn
