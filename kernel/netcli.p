; The network, as seen from the kernel's side (the desktop's threads still live there): every function asks the network service over
; a link (svc/net.p has the list of requests). The names are those of the stack with nc_ in front, and each returns what the stack
; itself returns when the network is down, so a caller needs no special case for "the service is restarting": it sees a cable pulled.
;
; One request at a time: a second thread waits its turn. nc_epoch goes up each time a new link to the service is made; who keeps
; sockets across calls compares it and knows when they are gone.
const NC_HDR 40
const NC_RHDR 32
const NC_WAIT 2000
static NCS 96
; NCS words: 0 the link's end + 1, 1 epoch, 2 taken, 3 the last call got no answer, 4 and 5 sender of the last datagram
static NCQ 256
static NCA 256
static NCN 16
; what nc_status saw last: status, then the 13 words of svc/net.p
static NCC 136

fn nc_now -> i64
  t = call ticks_now
  ret t
endfn

fn nc_epoch -> i64
  s = static NCS
  r = ld64 s 1
  ret r
endfn

fn nc_take !hw
  s = static NCS
  loop
    f = call irq_save
    l = ld64 s 2
    if eq l 0
      st64 s 2 1
      call irq_restore f
      ret
    end
    call irq_restore f
    call sched_sleep 1
  end
endfn

fn nc_give
  s = static NCS
  st64 s 2 0
endfn

; one request: what, four values, dn bytes already placed after the header of NCQ. The answer is in NCA; returns its first word.
; Word 3 of NCS says whether an answer came at all
fn nc_rpc op:i64 a1:i64 a2:i64 a3:i64 a4:i64 dn:i64 -> i64 !hw
  s = static NCS
  q = static NCQ
  a = static NCA
  st64 s 3 1
  e = ld64 s 0
  if eq e 0
    nm = static NCN
    st64 nm 0 0x74656e2f6e75722f
    e = call kl_link nm 8
    if lt e 0
      ret -1
    end
    e = add e 1
    st64 s 0 e
    ep = ld64 s 1
    ep = add ep 1
    st64 s 1 ep
  end
  e = sub e 1
  st64 q 0 op
  st64 q 1 a1
  st64 q 2 a2
  st64 q 3 a3
  st64 q 4 a4
  n = add NC_HDR dn
  r = call kl_send e q n 100
  if eq r 0
    r = call kl_recv e a 256 NC_WAIT
  end
  if lt r NC_RHDR
    ; gone, or silent for too long: let go of the link. The next call looks for the service again
    call kl_unlink e
    st64 s 0 0
    ret -1
  end
  st64 s 3 0
  r = ld64 a 0
  ret r
endfn

; a call without bytes; `bad` is the answer when the service gave none
fn nc_ask op:i64 a1:i64 a2:i64 bad:i64 -> i64 !hw
  call nc_take
  r = call nc_rpc op a1 a2 0 0 0
  s = static NCS
  x = ld64 s 3
  if ne x 0
    r = bad
  end
  call nc_give
  ret r
endfn

fn nc_get i:i64 -> i64 !hw
  r = call nc_ask 1 i 0 0
  ret r
endfn

; what the network's driver has learned (svc/smartnet.p): what 0 word a of its record, 1 suggest level b for knob a, 2 the level
; of knob a in use, 3 how many levels knob a has, 4 learning on (1) or off (0), 5 forget, 6 take over what the drive had, 7 how
; often the adapter was started again after a level. -100 when the service does not answer
fn nc_smart what:i64 a:i64 b:i64 -> i64 !hw
  call nc_take
  r = call nc_rpc 22 what a b 0 0
  s = static NCS
  x = ld64 s 3
  if ne x 0
    r = -100
  end
  call nc_give
  ret r
endfn

fn nc_nic i:i64 -> i64 !hw
  r = call nc_ask 2 i 0 0
  ret r
endfn

; ask how the network is, and keep the answer for nc_cached. 0 when the service does not answer
fn nc_status -> i64 !hw
  call nc_take
  r = call nc_rpc 3 0 0 0 0 0
  s = static NCS
  x = ld64 s 3
  c = static NCC
  if ne x 0
    r = 0
    for i 0 17
      st64 c i 0
    end
  else
    a = static NCA
    st64 c 0 r
    for i 1 14
      j = add i 3
      v = ld64 a j
      st64 c i v
    end
  end
  call nc_give
  ret r
endfn

; what nc_status saw last, without asking anybody: 0 status, 1 address, 2 mask, 3 gateway, 4 name server, 5 lease state, 6 hardware
; address, 7 frames sent, 8 received, 9 not sent, 10 dropped, 11 bytes sent, 12 bytes received, 13 adapter kind
fn nc_cached i:i64 -> i64
  c = static NCC
  r = ld64 c i
  ret r
endfn

fn nc_tcp_connect ip:i64 port:i64 -> i64 !hw
  r = call nc_ask 4 ip port -1
  ret r
endfn

fn nc_tcp_listen port:i64 -> i64 !hw
  r = call nc_ask 5 port 0 -1
  ret r
endfn

fn nc_tcp_close s:i64 !hw
  r = call nc_ask 6 s 0 0
endfn

fn nc_tcp_state s:i64 -> i64 !hw
  r = call nc_ask 7 s 0 0
  ret r
endfn

fn nc_tcp_avail s:i64 -> i64 !hw
  r = call nc_ask 8 s 0 0
  ret r
endfn

; copy n bytes at address src to the service's parking place; 1 when they are there. The caller holds the turn
fn nc_park src:i64 n:i64 -> i64 !hw
  q = static NCQ
  s = static NCS
  w = phys src n
  off = 0
  while ult off n
    k = sub n off
    if ugt k 216
      k = 216
    end
    for i 0 k
      j = add off i
      c = ld8 w j
      d = add NC_HDR i
      st8 q d c
    end
    r = call nc_rpc 20 off 0 0 0 k
    x = ld64 s 3
    if ne x 0
      ret 0
    end
    if ne r k
      ret 0
    end
    off = add off k
  end
  ret 1
endfn

; the rest of what the service parked, bytes from..n, to address dst; 1 when it came. The caller holds the turn
fn nc_unpark dst:i64 from:i64 n:i64 -> i64 !hw
  a = static NCA
  s = static NCS
  w = phys dst n
  off = from
  while ult off n
    k = sub n off
    if ugt k 224
      k = 224
    end
    r = call nc_rpc 21 off k 0 0 0
    x = ld64 s 3
    if ne x 0
      ret 0
    end
    if ne r k
      ret 0
    end
    for i 0 k
      d = add NC_RHDR i
      c = ld8 a d
      j = add off i
      st8 w j c
    end
    off = add off k
  end
  ret 1
endfn

; send ln bytes at address data; returns how many went (ln when all did)
fn nc_tcp_send s:i64 data:i64 ln:i64 -> i64 !hw
  st = static NCS
  q = static NCQ
  done = 0
  call nc_take
  while ult done ln
    k = sub ln done
    if ugt k 1400
      k = 1400
    end
    src = add data done
    r = 0
    if ule k 216
      w = phys src k
      for i 0 k
        c = ld8 w i
        d = add NC_HDR i
        st8 q d c
      end
      r = call nc_rpc 9 s k 0 0 k
    else
      ok = call nc_park src k
      if eq ok 0
        break
      end
      r = call nc_rpc 9 s k 1 0 0
    end
    x = ld64 st 3
    if ne x 0
      break
    end
    if ne r k
      break
    end
    done = add done k
  end
  call nc_give
  ret done
endfn

; one look for what has come: op 10 (TCP) or 14 (UDP). Bytes to address dst; the count, 0 for nothing, negative when it is over
fn nc_recv1 op:i64 s:i64 dst:i64 mx:i64 -> i64 !hw
  st = static NCS
  a = static NCA
  if ugt mx 2048
    mx = 2048
  end
  call nc_take
  r = call nc_rpc op s mx 0 0 0
  x = ld64 st 3
  if ne x 0
    call nc_give
    ret -1
  end
  if gt r 0
    v = ld64 a 1
    st64 st 4 v
    v = ld64 a 2
    st64 st 5 v
    k = r
    if ugt k 224
      k = 224
    end
    w = phys dst r
    for i 0 k
      d = add NC_RHDR i
      c = ld8 a d
      st8 w i c
    end
    if ugt r 224
      ok = call nc_unpark dst 224 r
      if eq ok 0
        r = -1
      end
    end
  end
  call nc_give
  ret r
endfn

; the waiting is done here, a tick at a time: the service never sleeps for one caller
fn nc_recv op:i64 s:i64 dst:i64 mx:i64 ticks:i64 none:i64 -> i64 !hw
  t0 = call ticks_now
  loop
    r = call nc_recv1 op s dst mx
    if ne r none
      ret r
    end
    now = call ticks_now
    dt = sub now t0
    if uge dt ticks
      break
    end
    call sched_sleep 1
  end
  ret none
endfn

fn nc_tcp_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  r = call nc_recv 10 s dst mx ticks 0
  ret r
endfn

fn nc_udp_open port:i64 -> i64 !hw
  r = call nc_ask 11 port 0 -1
  ret r
endfn

fn nc_udp_close s:i64 !hw
  r = call nc_ask 12 s 0 0
endfn

fn nc_udp_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  r = call nc_recv 14 s dst mx ticks -1
  ret r
endfn

; who sent the datagram nc_udp_recv returned last: 0 address, 1 port
fn nc_udp_peer s:i64 which:i64 -> i64
  st = static NCS
  i = add which 4
  r = ld64 st i
  ret r
endfn

fn nc_udp_send dst:i64 sport:i64 dport:i64 data:i64 ln:i64 -> i64 !hw
  st = static NCS
  q = static NCQ
  if ugt ln 1472
    ret 0
  end
  call nc_take
  r = 0
  if ule ln 216
    w = phys data ln
    for i 0 ln
      c = ld8 w i
      d = add NC_HDR i
      st8 q d c
    end
    r = call nc_rpc 13 dst sport dport ln ln
  else
    ok = call nc_park data ln
    if ne ok 0
      x = or ln 0x100000000
      r = call nc_rpc 13 dst sport dport x 0
    end
  end
  x = ld64 st 3
  if ne x 0
    r = 0
  end
  call nc_give
  ret r
endfn

fn nc_ping dst:i64 ticks:i64 -> i64 !hw
  r = call nc_ask 15 dst ticks 0
  ret r
endfn

; the address of the name of n bytes at address name, or 0
fn nc_resolve name:i64 n:i64 -> i64 !hw
  if ugt n 216
    ret 0
  end
  q = static NCQ
  st = static NCS
  call nc_take
  w = phys name n
  for i 0 n
    c = ld8 w i
    d = add NC_HDR i
    st8 q d c
  end
  r = call nc_rpc 16 0 0 0 0 n
  x = ld64 st 3
  if ne x 0
    r = 0
  end
  call nc_give
  ret r
endfn

fn nc_lease -> i64 !hw
  r = call nc_ask 17 0 0 0
  ret r
endfn

; which name server nc_resolve asks, and on which port (0: the usual one)
fn nc_name_server ip:i64 port:i64 !hw
  r = call nc_ask 18 ip port 0
endfn

; the address at the other end of a connection, or 0
fn nc_tcp_peer s:i64 -> i64 !hw
  r = call nc_ask 19 s 0 0
  ret r
endfn
