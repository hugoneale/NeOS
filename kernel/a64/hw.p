; Console, the debug channel and the ways out, on AArch64.
;  - the kernel's log goes to the PL011 serial port and, like every byte the x86 kernel writes to port 0xe9, to the debug channel
;  - the debug channel is ARM semihosting (SYS_WRITEC), which QEMU writes to a file for the tests. A machine without it answers the
;    first try with an unknown instruction; exc.p then switches the channel off for good
;  - x86 port I/O in shared code arrives here as port_in and port_out (the compiler turns `inb` and `outb` into these calls):
;    0xe9 is the debug channel, 0xf4 the exit port, 0x3f8 the serial line, 0x1000 to 0xffff the board's window of PCI ports, and every other port is
;    one with no chip behind it: it reads all ones and a write is lost
static SHB 64
; SHB words: 0 the character on its way out, 1 and 2 the exit block, 3 set when semihosting is not there, 4 the same for PSCI
static CLK 32
; CLK words: 0 the counter's ticks a second, 1 nanoseconds a tick when that is a whole number

fn ser_init !hw
  c = static CLK
  f = mrs cntfrq_el0
  if eq f 0
    f = 62500000
  end
  st64 c 0 f
  q = udiv 1000000000 f
  m = mul q f
  if ne m 1000000000
    q = 0
  end
  st64 c 1 q
  ; programs may read the counter and its rate: their clock is the same one (svc/a64/rt.p)
  msr cntkctl_el1 2
  ; this is processor 0 (smp.p cpu_id)
  msr tpidr_el1 0
endfn

; nanoseconds since the counter started. Shared code reads `rdtsc` as a clock of about a GHz (waits, animation, entropy): the
; compiler sends every `rdtsc` here, so all of it keeps its meaning whatever this board's counter runs at
fn tsc_now -> i64 !hw
  c = static CLK
  t = mrs cntvct_el0
  q = ld64 c 1
  if ne q 0
    t = mul t q
    ret t
  end
  f = ld64 c 0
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

fn semi op:i64 a:i64 -> i64 !hw
  s = static SHB
  off = ld64 s 3
  if ne off 0
    ret -1
  end
  r = semihost op a
  ret r
endfn

fn dbg_putc c:i64 !hw
  s = static SHB
  st64 s 0 c
  a = addr s
  r = call semi 3 a
endfn

fn putc c:i64 !hw
  kw = static KLW
  kn = ld64 kw 0
  kr = static KLR
  ki = urem kn 8192
  st8 kr ki c
  kn = add kn 1
  st64 kw 0 kn
  call dbg_putc c
  call scl_putc c
  u = mmio UART
  ; a port that never gets ready is given up on, so that printing cannot stop the kernel
  for i 0 200000
    fr = ld32 u 6
    f = and fr 32
    if eq f 0
      break
    end
  end
  st32 u 0 c
endfn

; power off through the firmware (PSCI); comes back only where there is none
fn psci fnid:i64 -> i64 !hw
  s = static SHB
  off = ld64 s 4
  if ne off 0
    ret -1
  end
  r = hvc fnid 0 0 0
  ret r
endfn

; ask the firmware to start processor id at entry, with ctx in its first register
fn psci_on id:i64 entry:i64 ctx:i64 -> i64 !hw
  s = static SHB
  off = ld64 s 4
  if ne off 0
    ret -1
  end
  r = hvc 0xc4000003 id entry ctx
  ret r
endfn

fn kexit code:i64 !hw
  cli
  s = static SHB
  st64 s 1 0x20026
  st64 s 2 code
  a = addr s
  a = add a 8
  r = call semi 0x20 a
  r = call psci 0x84000008
  loop
    hlt
  end
endfn

fn port_in port:i64 size:i64 -> i64 !hw
  r = 0xff
  if eq size 2
    r = 0xffff
  end
  if eq size 4
    r = 0xffffffff
  end
  if eq port 0x3fd
    ret 0x20
  end
  if uge port 0x1000
    if ult port 0x10000
      a = add port PIO_BASE
      w = phys a 4
      if eq size 1
        r = ld8 w 0
      end
      if eq size 2
        r = ld16 w 0
      end
      if eq size 4
        r = ld32 w 0
      end
    end
  end
  ret r
endfn

fn port_out port:i64 v:i64 size:i64 !hw
  if eq port 0xe9
    call dbg_putc v
    ret
  end
  if eq port 0xf4
    call kexit v
  end
  if eq port 0x3f8
    u = mmio UART
    st32 u 0 v
    ret
  end
  if uge port 0x1000
    if ult port 0x10000
      a = add port PIO_BASE
      w = phys a 4
      if eq size 1
        st8 w 0 v
      end
      if eq size 2
        st16 w 0 v
      end
      if eq size 4
        st32 w 0 v
      end
    end
  end
endfn

; The processor's own random number source. The processors this kernel runs on so far (Cortex-A72, A76) have none: the
; instruction for it (RNDR) came with ARMv8.5. The kernel's generator is then seeded from the clock and the timing of
; interrupts alone, as on an x86 processor without RDRAND.
fn hw_rng_has -> i64 !hw
  ret 0
endfn

fn hwr_init !hw
endfn

fn hw_random -> i64 !hw
  ret 0
endfn
