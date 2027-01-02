; svc/net.p: the network service. The adapter's driver and the whole stack (kernel/nic.p to kernel/netinit.p, the same sources the
; kernel's own tests build) run here, in a process of their own that owns the adapter and nothing else. Whoever wants the network
; links to /run/net and asks. When this process dies the kernel starts it again (kernel/svc.p): connections that were open are
; lost, as when a cable is pulled, and nothing else stops.
;
; A request is five words (what, and four values) and then bytes; the answer is four words (the result and three values) and then
; bytes. A message holds 256 bytes, so more than that goes through a parking place of 2048 bytes, one for each link: 20 puts bytes
; there, 21 takes them out, and send and receive say whether they used it.
;
;   1 get(i)                      a word of the stack's state: 0 address, 1 mask, 2 gateway, 3 name server, 4 lease state
;   2 nic(i)                      a word of the adapter's: 0 kind, 2 hardware address, 3 frames sent, 4 received
;   3 status()                    0 no adapter, 1 no address, 2 address, 3 the gateway answers; then 13 words (see nt_status)
;   4 tcp_connect(ip, port)       5 tcp_listen(port)       6 tcp_close(s)       7 tcp_state(s)       8 tcp_avail(s)
;   9 tcp_send(s, n, parked)      bytes follow, or lie in the parking place
;  10 tcp_recv(s, max)            what is there now, never waits; the first 224 bytes follow, all of it is in the parking place
;  11 udp_open(port)             12 udp_close(s)
;  13 udp_send(dst, sport, dport, n | parked << 32)
;  14 udp_recv(s, max)            as 10; the values are the sender's address and port
;  15 ping(dst, ticks)           16 resolve(name)          17 lease()   ask for an address again
;  18 name_server(ip, port)     19 tcp_peer(s)   the address at the other end
;  20 put(offset) + bytes        21 take(offset, n)
;  22 smart(what, a, b)          what the driver has learned (svc/smartnet.p): 0 word a of its record, 1 suggest level b for
;                                knob a, 2 the level of knob a in use, 3 how many levels knob a has
const NT_HDR 40
const NT_RHDR 32
const NT_PARK 2048
static NTQ 256
static NTA 256
static NTP 8192
static NTS 32

fn nt_park l:i64 -> i64 !hw
  b = static NTP
  a = addr b
  o = shl l 11
  a = add a o
  ret a
endfn

; no lease: an address of its own on this cable (RFC 3927, 169.254.x.y from the hardware address), so that two devices with nothing
; but a cable between them can talk. It asks whether somebody has it first. The status stays "without an address": this is no internet.
fn nt_ownaddr !hw
  m = call nic_get 2
  for t 0 8
    h = mul m 0x9e3779b1
    h = add h t
    h = mul h 0x9e3779b1
    ; the top bits: the lower ones do not depend on the end of the hardware address, the part that differs between two cards alike
    h = shr h 48
    a = and h 0xff
    b = shr h 8
    b = and b 0xff
    b = urem b 254
    b = add b 1
    ip = shl b 8
    ip = or ip a
    ip = or ip 0xa9fe0000
    call net_set 0 0
    call net_set 1 0xffff0000
    call net_set 2 0
    call arp_send 1 0 ip
    x = 0
    t0 = call net_now
    loop
      n = call net_poll
      x = call arp_lookup ip
      now = call net_now
      dt = sub now t0
      if ne x 0
        break
      end
      if ugt dt 50
        break
      end
      call svc_sleep 2
    end
    if eq x 0
      call net_set 0 ip
      break
    end
  end
endfn

; the 13 words after the status: address, mask, gateway, name server, lease state, hardware address, frames sent, received, not
; sent, dropped, bytes sent, bytes received, adapter kind
fn nt_status a:buf -> i64 !hw
  for i 0 5
    v = call net_get i
    j = add i 4
    st64 a j v
  end
  v = call nic_get 2
  st64 a 9 v
  for i 0 4
    k = add i 3
    v = call nic_get k
    j = add i 10
    st64 a j v
  end
  nb = static NBYT
  v = ld64 nb 0
  st64 a 14 v
  v = ld64 nb 1
  st64 a 15 v
  v = call nic_get 0
  st64 a 16 v
  r = call net_status
  ret r
endfn

; answer the request of n bytes in NTQ that came over link l; returns the length of the answer in NTA
fn nt_serve l:i64 n:i64 -> i64 !hw
  q = static NTQ
  a = static NTA
  qa = addr q
  aa = addr a
  op = ld64 q 0
  a1 = ld64 q 1
  a2 = ld64 q 2
  a3 = ld64 q 3
  a4 = ld64 q 4
  park = call nt_park l
  r = -38
  len = NT_RHDR
  extra = sub n NT_HDR
  din = add qa NT_HDR
  dout = add aa NT_RHDR
  st64 a 1 0
  st64 a 2 0
  st64 a 3 0
  ; a number that is no socket is answered, not followed into the tables
  if uge op 6
    if ule op 10
      if uge a1 5
        op = 0
        r = -9
      end
    end
  end
  if eq op 12
    if uge a1 4
      op = 0
      r = -9
    end
  end
  if eq op 14
    if uge a1 4
      op = 0
      r = -9
    end
  end
  if eq op 1
    r = 0
    if ult a1 16
      r = call net_get a1
    end
  end
  if eq op 2
    r = 0
    if ult a1 16
      r = call nic_get a1
    end
  end
  if eq op 3
    r = call nt_status a
    len = 136
  end
  if eq op 4
    r = call tcp_connect a1 a2
  end
  if eq op 5
    r = call tcp_listen a1
  end
  if eq op 6
    call tcp_close a1
    r = 0
  end
  if eq op 7
    r = call tcp_state a1
  end
  if eq op 8
    r = call tcp_avail a1
  end
  if eq op 9
    src = din
    if ne a3 0
      src = park
      extra = NT_PARK
    end
    r = -22
    if ule a2 extra
      r = call tcp_send a1 src a2
    end
  end
  if eq op 10
    if ugt a2 NT_PARK
      a2 = NT_PARK
    end
    ; never waits: the stack's own call would spin until the next tick
    r = call tcp_avail a1
    if ne r 0
      r = call tcp_recv a1 park a2 0
    else
      ts = call tcp_state a1
      r = -1
      if eq ts TS_EST
        r = 0
      end
      if eq ts TS_FIN1
        r = 0
      end
      if eq ts TS_FIN2
        r = 0
      end
    end
    if gt r 0
      k = r
      if ugt k 224
        k = 224
      end
      call mem_copy dout park k
      len = add len k
    end
  end
  if eq op 11
    r = call udp_open a1
  end
  if eq op 12
    call udp_close a1
    r = 0
  end
  if eq op 13
    cnt = and a4 0xffffffff
    pk = shr a4 32
    src = din
    if ne pk 0
      src = park
      extra = NT_PARK
    end
    r = -22
    if ule cnt extra
      r = call udp_send a1 a2 a3 src cnt
    end
  end
  if eq op 14
    if ugt a2 NT_PARK
      a2 = NT_PARK
    end
    r = -1
    ut = static UDPS
    ui = shl a1 3
    ui = add ui 5
    got = ld64 ut ui
    if ne got 0
      r = call udp_recv a1 park a2 0
    end
    if gt r 0
      k = r
      if ugt k 224
        k = 224
      end
      call mem_copy dout park k
      len = add len k
      v = call udp_peer a1 0
      st64 a 1 v
      v = call udp_peer a1 1
      st64 a 2 v
    end
  end
  if eq op 15
    if ugt a2 300
      a2 = 300
    end
    r = call net_ping a1 a2
  end
  if eq op 16
    r = 0
    if ule extra 216
      r = call dns_resolve din extra
    end
  end
  if eq op 17
    r = call dhcp_run
    if eq r 0
      call nt_ownaddr
    end
  end
  if eq op 18
    ; which name server to ask, and on which port (0: the usual one)
    call net_set 3 a1
    call net_set 30 a2
    r = 0
  end
  if eq op 19
    r = 0
    if ult a1 5
      r = call tg a1 2
    end
  end
  if eq op 20
    r = -22
    e = add a1 extra
    if ule e NT_PARK
      if ule a1 NT_PARK
        dst = add park a1
        call mem_copy dst din extra
        r = extra
      end
    end
  end
  if eq op 21
    r = -22
    if ugt a2 224
      a2 = 224
    end
    e = add a1 a2
    if ule e NT_PARK
      if ule a1 NT_PARK
        src = add park a1
        call mem_copy dout src a2
        len = add len a2
        r = a2
      end
    end
  end
  if eq op 22
    r = call sn_ask a1 a2 a3
  end
  st64 a 0 r
  ret len
endfn

fn main -> i64 !hw
  k = call net_init
  if ne k 0
    ok = call dhcp_run
    if eq ok 0
      call nt_ownaddr
    end
    call sn_start k
  end
  q = static NTQ
  a = static NTA
  t0 = call net_now
  loop
    busy = 0
    if ne k 0
      c0 = call nic_get 11
      busy = call net_poll
      call sn_meter busy c0
      call sn_tick
    end
    for l 0 4
      rq = slice q 0 256
      n = syscall 19 l rq 0
      if eq n -32
        x = syscall 20 l
      end
      if ge n NT_HDR
        ln = call nt_serve l n
        ans = slice a 0 ln
        x = syscall 18 l ans 0
        busy = 1
      end
    end
    if eq busy 0
      call svc_nap 1
    end
    ; no lease: a router may have come up since
    if ne k 0
      now = call net_now
      dt = sub now t0
      if ugt dt 6000
        t0 = now
        st = call net_get 4
        if lt st 2
          ok = call dhcp_run
          my = call net_get 0
          if eq my 0
            call nt_ownaddr
          end
        end
      end
    end
  end
  ret 0
endfn
