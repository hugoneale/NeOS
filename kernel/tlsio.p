; What TLS and HTTPS need of the network, by one set of names. Here: the stack in the same image (kernel/tcp.p), as the
; stand-alone kernel and its tests build it. The NeOS image has boot/tlsio.p in its place, which asks the network service.
fn tl_now -> i64 !hw
  r = call net_now
  ret r
endfn

fn tl_poll !hw
  x = call net_poll
endfn

fn tl_resolve name:i64 n:i64 -> i64 !hw
  r = call dns_resolve name n
  ret r
endfn

fn tl_connect ip:i64 port:i64 -> i64 !hw
  r = call tcp_connect ip port
  ret r
endfn

fn tl_send s:i64 data:i64 ln:i64 -> i64 !hw
  r = call tcp_send s data ln
  ret r
endfn

fn tl_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  r = call tcp_recv s dst mx ticks
  ret r
endfn

fn tl_avail s:i64 -> i64 !hw
  r = call tcp_avail s
  ret r
endfn

fn tl_state s:i64 -> i64 !hw
  r = call tcp_state s
  ret r
endfn

fn tl_close s:i64 !hw
  call tcp_close s
endfn
