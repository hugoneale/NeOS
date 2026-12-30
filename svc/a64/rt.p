; What a service needs of the machine on AArch64, added to svc/rt.p by tools/build_svcs.sh.
; The driver code shared with the x86 build reads `rdtsc` as a clock of about a GHz: here it is the processor's counter in
; nanoseconds, as in the kernel (kernel/a64/hw.p). The kernel lets programs read the counter and its rate.
fn tsc_now -> i64 !hw
  t = mrs cntvct_el0
  f = mrs cntfrq_el0
  if eq f 0
    ret t
  end
  s = udiv t f
  r = urem t f
  s = mul s 1000000000
  r = mul r 1000000000
  r = udiv r f
  s = add s r
  ret s
endfn

; The PC's ports. No device a service drives on this board has any (a PCI card's port range is not handed to programs
; here), so a port reads as one with nothing behind it and a write is lost: a driver that needs ports finds no device.
fn port_in port:i64 size:i64 -> i64 !hw
  r = 0xff
  if eq size 2
    r = 0xffff
  end
  if eq size 4
    r = 0xffffffff
  end
  ret r
endfn

fn port_out port:i64 v:i64 size:i64 !hw
endfn
