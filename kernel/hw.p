; Console and basic printing: COM1 (115200 8N1), the QEMU debug console, and exit through isa-debug-exit.
static KTXT 512
static KNUM 32

fn ser_init !hw
  outb 0x3f9 0
  outb 0x3fb 0x80
  outb 0x3f8 1
  outb 0x3f9 0
  outb 0x3fb 3
  outb 0x3fa 0xc7
  outb 0x3fc 0x0b
endfn

fn putc c:i64 !hw
  outb DEBUGCON c
  loop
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

; interrupt state around a critical section on this CPU: f = irq_save, then irq_restore f
fn irq_save -> i64 !hw
  f = rflags
  f = and f 0x200
  cli
  ret f
endfn

fn irq_restore f:i64 !hw
  if ne f 0
    sti
  end
endfn
