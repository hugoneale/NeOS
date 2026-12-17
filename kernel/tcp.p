; N4: TCP (RFC 9293 subset): active and passive open, in-order receive into a 4 KiB ring per socket, stop-and-wait
; send with retransmission, graceful close, RST handling. Four sockets. No out-of-order queue, no congestion
; window, no SACK or timestamps: a segment that is not the next in sequence is answered with a duplicate ACK.
const TS_FREE 0
const TS_SYNSENT 1
const TS_EST 2
const TS_FIN1 3
const TS_FIN2 4
const TS_CLOSEWAIT 5
const TS_LASTACK 6
const TS_TIMEWAIT 7
const TS_LISTEN 8
const TS_SYNRCVD 9
const TS_CLOSED 10
const TCP_RTO 60
static TCPS 1280
static TCPB 16384
static TCPT 6144
; socket words (32 per socket): 0 state, 1 local port, 2 remote ip, 3 remote port, 4 snd_nxt, 5 snd_una, 6 rcv_nxt,
;   7 bytes read from the ring, 8 bytes written to it, 9 tick of last transmission, 10 retries, 11 error (2 = reset),
;   12 unacked data length, 13 peer window, 14 our FIN unacked, 15 time-wait start, 16 SYN unacked

fn tg s:i64 i:i64 -> i64
  t = static TCPS
  k = shl s 5
  k = add k i
  r = ld64 t k
  ret r
endfn

fn ts s:i64 i:i64 v:i64
  t = static TCPS
  k = shl s 5
  k = add k i
  st64 t k v
endfn

; sequence-number comparison: 1 when a is after b (modulo 2^32)
fn seq_gt a:i64 b:i64 -> i64
  d = sub a b
  d = and d 0xffffffff
  r = 0
  if ne d 0
    if ult d 0x80000000
      r = 1
    end
  end
  ret r
endfn

fn tcp_init
  t = static TCPS
  for i 0 160
    st64 t i 0
  end
endfn

fn tcp_window s:i64 -> i64
  w = call tg s 8
  r = call tg s 7
  u = sub w r
  f = sub 4096 u
  ret f
endfn

; send one segment for socket s (header at NTXB + 34). dl bytes of data at address da
fn tcp_seg s:i64 fl:i64 seq:i64 da:i64 dl:i64 -> i64 !hw
  dst = call tg s 2
  ok = call net_route dst
  if eq ok 0
    ret 0
  end
  t = call txa
  u = add t 34
  lp = call tg s 1
  rp = call tg s 3
  call pt16 u 0 lp
  call pt16 u 2 rp
  call pt32 u 4 seq
  ack = call tg s 6
  a2 = and fl 16
  if eq a2 0
    ack = 0
  end
  call pt32 u 8 ack
  hl = 20
  f2 = and fl 2
  if ne f2 0
    hl = 24
  end
  ho = shl hl 2
  call pt8 u 12 ho
  call pt8 u 13 fl
  win = call tcp_window s
  call pt16 u 14 win
  call pt16 u 16 0
  call pt16 u 18 0
  if eq hl 24
    call pt32 u 20 0x020405b4
  end
  d = add u hl
  call mem_copy d da dl
  tl = add hl dl
  my = call net_get 0
  p = 0
  h = shr my 16
  p = add p h
  h = and my 0xffff
  p = add p h
  h = shr dst 16
  p = add p h
  h = and dst 0xffff
  p = add p h
  p = add p 6
  p = add p tl
  p = call csum_add u tl p
  c = call csum_fin p
  call pt16 u 16 c
  r = call ip_output 6 dst tl
  now = call net_now
  call ts s 9 now
  ret r
endfn

fn tcp_alloc -> i64
  r = -1
  for i 0 4
    st = call tg i 0
    if eq st 0
      if lt r 0
        r = i
      end
    end
  end
  if ge r 0
    for k 0 32
      call ts r k 0
    end
    call ts r 13 1024
  end
  ret r
endfn

fn tcp_isn -> i64 !hw
  x = rdtsc
  x = and x 0xffffffff
  ret x
endfn

; active open; returns the socket or -1
fn tcp_connect ip:i64 port:i64 -> i64 !hw
  ok = call net_prep ip
  if eq ok 0
    ret -1
  end
  s = call tcp_alloc
  if lt s 0
    ret -1
  end
  lp = call net_ephemeral
  call ts s 1 lp
  call ts s 2 ip
  call ts s 3 port
  isn = call tcp_isn
  call ts s 4 isn
  call ts s 5 isn
  call ts s 0 TS_SYNSENT
  call ts s 16 1
  call tcp_seg s 2 isn 0 0
  nx = add isn 1
  nx = and nx 0xffffffff
  call ts s 4 nx
  t0 = call net_now
  loop
    call net_poll
    st = call tg s 0
    if eq st TS_EST
      ret s
    end
    if ne st TS_SYNSENT
      break
    end
    now = call net_now
    dt = sub now t0
    if ugt dt 600
      break
    end
    pause
  end
  call ts s 0 0
  ret -1
endfn

; passive open on a port: returns the socket (wait for a client with tcp_accept)
fn tcp_listen port:i64 -> i64
  s = call tcp_alloc
  if lt s 0
    ret -1
  end
  call ts s 1 port
  call ts s 0 TS_LISTEN
  ret s
endfn

; wait up to ticks for a client; returns 1 when the connection is established
fn tcp_accept s:i64 ticks:i64 -> i64 !hw
  t0 = call net_now
  r = 0
  loop
    call net_poll
    st = call tg s 0
    if eq st TS_EST
      r = 1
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

; send len bytes at address data; blocks until everything is acknowledged. Returns bytes sent or -1.
fn tcp_send s:i64 data:i64 ln:i64 -> i64 !hw
  sent = 0
  while ult sent ln
    st = call tg s 0
    if ne st TS_EST
      if ne st TS_CLOSEWAIT
        ret -1
      end
    end
    n = sub ln sent
    if ugt n 1400
      n = 1400
    end
    pw = call tg s 13
    if ult pw n
      if ne pw 0
        n = pw
      end
    end
    tb = static TCPT
    ta = addr tb
    off = mul s 1536
    off = add off ta
    src = add data sent
    call mem_copy off src n
    seq = call tg s 4
    call ts s 12 n
    call ts s 10 0
    call tcp_seg s 24 seq off n
    nx = add seq n
    nx = and nx 0xffffffff
    call ts s 4 nx
    ; wait for the acknowledgement; tcp_timers retransmits
    loop
      call net_poll
      una = call tg s 5
      if eq una nx
        break
      end
      st = call tg s 0
      if ne st TS_EST
        if ne st TS_CLOSEWAIT
          ret -1
        end
      end
      pause
    end
    sent = add sent n
  end
  ret sent
endfn

; bytes ready to read
fn tcp_avail s:i64 -> i64
  w = call tg s 8
  r = call tg s 7
  u = sub w r
  ret u
endfn

; read up to max bytes into dst, waiting up to ticks for the first byte. Returns the count, 0 on timeout, -1 when
; the connection has ended and nothing is left.
fn tcp_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  t0 = call net_now
  loop
    av = call tcp_avail s
    if ne av 0
      break
    end
    st = call tg s 0
    if ne st TS_EST
      if ne st TS_FIN1
        if ne st TS_FIN2
          ret -1
        end
      end
    end
    call net_poll
    now = call net_now
    dt = sub now t0
    if ugt dt ticks
      ret 0
    end
    pause
  end
  av = call tcp_avail s
  n = av
  if ugt n mx
    n = mx
  end
  rd = call tg s 7
  rb = static TCPB
  ra = addr rb
  base = mul s 4096
  base = add base ra
  w = phys base 4096
  d = phys dst n
  for i 0 n
    k = add rd i
    k = and k 4095
    c = ld8 w k
    st8 d i c
  end
  rd = add rd n
  call ts s 7 rd
  if ugt av 2048
    call tcp_seg s 16 0 0 0
  end
  ret n
endfn

; graceful close; returns when the peer has acknowledged our FIN (or after a timeout)
fn tcp_close s:i64 !hw
  st = call tg s 0
  if eq st TS_LISTEN
    call ts s 0 0
    ret
  end
  if eq st TS_CLOSED
    call ts s 0 0
    ret
  end
  if eq st TS_EST
    call tcp_fin s
    call ts s 0 TS_FIN1
  end
  if eq st TS_CLOSEWAIT
    call tcp_fin s
    call ts s 0 TS_LASTACK
  end
  t0 = call net_now
  loop
    call net_poll
    st = call tg s 0
    if eq st 0
      break
    end
    if eq st TS_TIMEWAIT
      break
    end
    if eq st TS_CLOSED
      break
    end
    if eq st TS_FIN2
      break
    end
    now = call net_now
    dt = sub now t0
    if ugt dt 600
      break
    end
    pause
  end
  st = call tg s 0
  if ne st TS_TIMEWAIT
    if ne st TS_FIN2
      call ts s 0 0
    end
  end
endfn

fn tcp_fin s:i64 !hw
  seq = call tg s 4
  call tcp_seg s 17 seq 0 0
  nx = add seq 1
  nx = and nx 0xffffffff
  call ts s 4 nx
  call ts s 14 1
  call ts s 10 0
endfn

fn tcp_state s:i64 -> i64
  r = call tg s 0
  ret r
endfn

; find the socket for a segment: exact match first, then a listener on the port; -1 if none
fn tcp_find lp:i64 rip:i64 rp:i64 -> i64
  r = -1
  for i 0 4
    st = call tg i 0
    if ne st 0
      a = call tg i 1
      if eq a lp
        if ne st TS_LISTEN
          b = call tg i 2
          c = call tg i 3
          if eq b rip
            if eq c rp
              r = i
            end
          end
        end
      end
    end
  end
  if lt r 0
    for i 0 4
      st = call tg i 0
      if eq st TS_LISTEN
        a = call tg i 1
        if eq a lp
          r = i
        end
      end
    end
  end
  ret r
endfn

fn tcp_input src:i64 off:i64 ln:i64 !hw
  r = call rxa
  if ult ln 20
    ret
  end
  a = add r off
  my = call net_get 0
  p = 0
  h = shr src 16
  p = add p h
  h = and src 0xffff
  p = add p h
  h = shr my 16
  p = add p h
  h = and my 0xffff
  p = add p h
  p = add p 6
  p = add p ln
  p = call csum_add a ln p
  c = call csum_fin p
  if ne c 0
    call net_inc 14
    ret
  end
  sport = call pk16 a 0
  dport = call pk16 a 2
  seq = call pk32 a 4
  ack = call pk32 a 8
  ho = call pk8 a 12
  ho = shr ho 2
  fl = call pk8 a 13
  win = call pk16 a 14
  if ult ln ho
    ret
  end
  dl = sub ln ho
  da = add a ho
  s = call tcp_find dport src sport
  if lt s 0
    ; no socket: refuse with a reset unless the segment is itself a reset
    rr = and fl 4
    if eq rr 0
      fd = shl dl 8
      fd = or fd fl
      call tcp_refuse src sport dport seq ack fd
    end
    ret
  end
  st = call tg s 0
  rr = and fl 4
  if ne rr 0
    if ne st TS_LISTEN
      call ts s 11 2
      call ts s 0 TS_CLOSED
    end
    ret
  end
  syn = and fl 2
  ackf = and fl 16
  finf = and fl 1
  call ts s 13 win
  if eq st TS_LISTEN
    if ne syn 0
      call ts s 2 src
      call ts s 3 sport
      nx = add seq 1
      nx = and nx 0xffffffff
      call ts s 6 nx
      isn = call tcp_isn
      call ts s 4 isn
      call ts s 5 isn
      call ts s 0 TS_SYNRCVD
      call ts s 16 1
      call tcp_seg s 18 isn 0 0
      nx = add isn 1
      nx = and nx 0xffffffff
      call ts s 4 nx
    end
    ret
  end
  if eq st TS_SYNSENT
    if ne syn 0
      if ne ackf 0
        sn = call tg s 4
        if eq ack sn
          nx = add seq 1
          nx = and nx 0xffffffff
          call ts s 6 nx
          call ts s 5 ack
          call ts s 16 0
          call ts s 0 TS_EST
          call tcp_seg s 16 sn 0 0
        end
      end
    end
    ret
  end
  ; every other state: acknowledgement first
  if ne ackf 0
    sn = call tg s 4
    una = call tg s 5
    g1 = call seq_gt ack una
    g2 = call seq_gt ack sn
    if ne g1 0
      if eq g2 0
        call ts s 5 ack
        call ts s 10 0
        if eq ack sn
          call ts s 12 0
          call ts s 16 0
          fin = call tg s 14
          if ne fin 0
            call ts s 14 0
            if eq st TS_FIN1
              call ts s 0 TS_FIN2
              st = TS_FIN2
            end
            if eq st TS_LASTACK
              call ts s 0 0
              ret
            end
          end
        end
      end
    end
    if eq st TS_SYNRCVD
      call ts s 0 TS_EST
      st = TS_EST
    end
  end
  ; data
  rn = call tg s 6
  if ne dl 0
    if eq seq rn
      av = call tcp_avail s
      room = sub 4096 av
      if ule dl room
        wr = call tg s 8
        rb = static TCPB
        ra = addr rb
        base = mul s 4096
        base = add base ra
        w = phys base 4096
        sw = phys da dl
        for i 0 dl
          k = add wr i
          k = and k 4095
          c = ld8 sw i
          st8 w k c
        end
        wr = add wr dl
        call ts s 8 wr
        rn = add rn dl
        rn = and rn 0xffffffff
        call ts s 6 rn
      end
    end
    sq = call tg s 4
    call tcp_seg s 16 sq 0 0
  end
  if ne finf 0
    fseq = add seq dl
    fseq = and fseq 0xffffffff
    if eq fseq rn
      rn = add rn 1
      rn = and rn 0xffffffff
      call ts s 6 rn
      sq = call tg s 4
      call tcp_seg s 16 sq 0 0
      if eq st TS_EST
        call ts s 0 TS_CLOSEWAIT
      end
      if eq st TS_FIN1
        call ts s 0 TS_TIMEWAIT
        now = call net_now
        call ts s 15 now
      end
      if eq st TS_FIN2
        call ts s 0 TS_TIMEWAIT
        now = call net_now
        call ts s 15 now
      end
    end
  end
endfn

; answer a segment with no socket by sending a reset (RFC 9293, 3.10.7.1)
fn tcp_refuse src:i64 sport:i64 dport:i64 seq:i64 ack:i64 fd:i64 !hw
  fl = and fd 255
  dl = shr fd 8
  ok = call net_route src
  if eq ok 0
    ret
  end
  t = call txa
  u = add t 34
  call pt16 u 0 dport
  call pt16 u 2 sport
  ackf = and fl 16
  rseq = 0
  rack = 0
  rf = 4
  if ne ackf 0
    rseq = ack
  else
    rf = 20
    syn = and fl 2
    x = add seq dl
    x = add x syn
    rack = and x 0xffffffff
  end
  call pt32 u 4 rseq
  call pt32 u 8 rack
  call pt8 u 12 0x50
  call pt8 u 13 rf
  call pt16 u 14 0
  call pt16 u 16 0
  call pt16 u 18 0
  my = call net_get 0
  p = 0
  h = shr my 16
  p = add p h
  h = and my 0xffff
  p = add p h
  h = shr src 16
  p = add p h
  h = and src 0xffff
  p = add p h
  p = add p 26
  p = call csum_add u 20 p
  c = call csum_fin p
  call pt16 u 16 c
  call ip_output 6 src 20
endfn

; retransmission and time-wait; called from net_poll
fn tcp_timers !hw
  now = call net_now
  for s 0 4
    st = call tg s 0
    if ne st 0
      last = call tg s 9
      dt = sub now last
      if ugt dt TCP_RTO
        un = call tg s 12
        sy = call tg s 16
        fi = call tg s 14
        need = 0
        if ne un 0
          need = 1
        end
        if ne sy 0
          need = 1
        end
        if ne fi 0
          need = 1
        end
        if ne need 0
          rt = call tg s 10
          rt = add rt 1
          call ts s 10 rt
          if ugt rt 8
            call ts s 11 2
            call ts s 0 TS_CLOSED
          else
            sa = call tg s 5
            if ne un 0
              tb = static TCPT
              ta = addr tb
              off = mul s 1536
              off = add off ta
              call tcp_seg s 24 sa off un
            else
              if ne sy 0
                f = 2
                if eq st TS_SYNRCVD
                  f = 18
                end
                call tcp_seg s f sa 0 0
              else
                sq = call tg s 4
                sq = sub sq 1
                sq = and sq 0xffffffff
                call tcp_seg s 17 sq 0 0
              end
            end
          end
        end
      end
      if eq st TS_TIMEWAIT
        t0 = call tg s 15
        d2 = sub now t0
        if ugt d2 200
          call ts s 0 0
        end
      end
    end
  end
endfn
