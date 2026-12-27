; Console and basic printing: COM1 (115200 8N1), the QEMU debug console, and exit through isa-debug-exit.
static KTXT 512
static KNUM 32
; the kernel log ring: every byte written to the console is also kept here, so the Bedrock agents (shell/agentui.p) can read
; what the kernel said (panic bundles included). KLW word 0: bytes ever written
static KLR 8192
static KLW 8
; SERP word 0: 1 when there is a serial port at COM1 (most PCs have none any more)
static SERP 8

fn ser_init !hw
  ; a port that is there keeps what is written to its spare register
  outb 0x3ff 0x5a
  a = inb 0x3ff
  outb 0x3ff 0xa5
  b = inb 0x3ff
  sp = static SERP
  st64 sp 0 0
  if eq a 0x5a
    if eq b 0xa5
      st64 sp 0 1
    end
  end
  outb 0x3f9 0
  outb 0x3fb 0x80
  outb 0x3f8 1
  outb 0x3f9 0
  outb 0x3fb 3
  outb 0x3fa 0xc7
  outb 0x3fc 0x0b
endfn

fn putc c:i64 !hw
  kw = static KLW
  kn = ld64 kw 0
  kr = static KLR
  ki = urem kn 8192
  st8 kr ki c
  kn = add kn 1
  st64 kw 0 kn
  outb DEBUGCON c
  call scl_putc c
  sp = static SERP
  have = ld64 sp 0
  if eq have 0
    ret
  end
  ; a port that never gets ready is given up on, so that printing cannot stop the kernel
  for i 0 200000
    s = inb 0x3fd
    t = and s 0x20
    if ne t 0
      break
    end
  end
  outb COM1 c
endfn

fn kputs b:buf n:i64 !hw
  for i 0 n
    c = ld8 b i
    call putc c
  end
endfn

fn knl !hw
  call putc 10
endfn

; nd hex digits of v, most significant first
fn khex v:i64 nd:i64 !hw
  for i 0 nd
    sh = sub nd i
    sh = sub sh 1
    sh = mul sh 4
    x = shr v sh
    x = and x 15
    c = add x 48
    if uge x 10
      c = add x 87
    end
    call putc c
  end
endfn

; unsigned decimal
fn kdec v:i64 !hw
  b = static KNUM
  n = 0
  x = v
  loop
    q = urem x 10
    x = udiv x 10
    c = add q 48
    st8 b n c
    n = add n 1
    if eq x 0
      break
    end
  end
  loop
    if eq n 0
      break
    end
    n = sub n 1
    c = ld8 b n
    call putc c
  end
endfn

fn kexit code:i64 !hw
  cli
  outb EXITPORT code
  loop
    hlt
  end
endfn


; bytes ever written to the log ring, and byte number i (counted from the start of the log; only the last 8192 are kept)
fn klog_total -> i64
  kw = static KLW
  r = ld64 kw 0
  ret r
endfn

fn klog_byte i:i64 -> i64
  kr = static KLR
  j = urem i 8192
  r = ld8 kr j
  ret r
endfn

; waits on a device are measured in time, never in rounds of a loop: a round takes as long as the compiler and the processor make it.
; 1 when more than g times 2^30 clock ticks have passed since t0 (one is a third of a second at 3 GHz)
fn waited t0:i64 g:i64 -> i64 !hw
  t = rdtsc
  t = sub t t0
  t = shr t 30
  r = 0
  if uge t g
    r = 1
  end
  ret r
endfn
