; Console and basic printing: PL011 serial (QEMU virt, 0x09000000) and exit through ARM semihosting.
static KTXT 512
static KNUM 32
static EXB 32

fn putc c:i64 !hw
  u = mmio UART
  loop
    fr = ld32 u 6
    f = and fr 32
    if eq f 0
      break
    end
  end
  st32 u 0 c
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

; leave QEMU with an exit status (needs -semihosting-config enable=on,target=native)
fn kexit code:i64 !hw
  cli
  b = static EXB
  st64 b 0 0x20026
  st64 b 1 code
  a = addr b
  r = semihost 0x20 a
  loop
    hlt
  end
endfn

; interrupt state around a critical section on this CPU: f = irq_save, then irq_restore f
; (f is nonzero when IRQs were enabled)
fn irq_save -> i64 !hw
  d = mrs daif
  m = and d 0x80
  f = 1
  if ne m 0
    f = 0
  end
  cli
  ret f
endfn

fn irq_restore f:i64 !hw
  if ne f 0
    sti
  end
endfn

fn cur_el -> i64 !hw
  e = mrs currentel
  e = shr e 2
  ret e
endfn
