; What TLS and HTTPS need of the network (see kernel/tlsio.p), in the NeOS image: the stack is a service outside the kernel
; (svc/net.p), asked through kernel/netcli.p. Only the network thread calls these.
fn tl_now -> i64 !hw
  r = call nc_now
  ret r
endfn

fn tl_poll !hw
  call sched_sleep 1
endfn

fn tl_resolve name:i64 n:i64 -> i64 !hw
  r = call nc_resolve name n
  ret r
endfn

fn tl_connect ip:i64 port:i64 -> i64 !hw
  r = call nc_tcp_connect ip port
  ret r
endfn

fn tl_send s:i64 data:i64 ln:i64 -> i64 !hw
  r = call nc_tcp_send s data ln
  ret r
endfn

fn tl_recv s:i64 dst:i64 mx:i64 ticks:i64 -> i64 !hw
  r = call nc_tcp_recv s dst mx ticks
  ret r
endfn

fn tl_avail s:i64 -> i64 !hw
  r = call nc_tcp_avail s
  ret r
endfn

fn tl_state s:i64 -> i64 !hw
  r = call nc_tcp_state s
  ret r
endfn

fn tl_close s:i64 !hw
  call nc_tcp_close s
endfn
