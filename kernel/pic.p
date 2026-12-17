; 8259 PIC (remapped to vectors 0x20-0x2f) and the 8254 PIT. The PIC carries the ISA lines: PIT, keyboard, mouse.
static IRQC 128

fn pic_init !hw
  outb 0x20 0x11
  outb 0xa0 0x11
  outb 0x21 0x20
  outb 0xa1 0x28
  outb 0x21 4
  outb 0xa1 2
  outb 0x21 1
  outb 0xa1 1
  outb 0x21 0xfb
  outb 0xa1 0xff
endfn

; unmask or mask one line (0-15)
fn pic_mask irq:i64 on:i64 !hw
  port = 0x21
  line = irq
  if uge irq 8
    port = 0xa1
    line = sub irq 8
  end
  m = inb port
  bit = shl 1 line
  if ne on 0
    bit = xor bit 0xff
    m = and m bit
  else
    m = or m bit
  end
  outb port m
endfn

fn pic_eoi irq:i64 !hw
  if uge irq 8
    outb 0xa0 0x20
  end
  outb 0x20 0x20
endfn

fn pit_init hz:i64 !hw
  d = udiv 1193182 hz
  outb 0x43 0x34
  lo = and d 0xff
  outb 0x40 lo
  hi = shr d 8
  outb 0x40 hi
endfn

fn irq_handle vec:i64 fa:i64 !hw
  irq = sub vec 32
  c = static IRQC
  n = ld64 c irq
  n = add n 1
  st64 c irq n
  if eq irq 0
    call kst_inc 0
  end
  if eq irq 1
    call kbd_irq
  end
  if eq irq 12
    call mouse_irq
  end
  call pic_eoi irq
endfn

fn irq_count irq:i64 -> i64
  c = static IRQC
  r = ld64 c irq
  ret r
endfn
