; K3 support: a kernel GDT with a 64-bit TSS so double faults (for example a stack that ran into its guard
; page) are taken on their own stack (IST1) and still produce a panic bundle.
static GDT 64
static TSS 128
static DFSTK 16384

fn gdt_init !hw
  g = static GDT
  st64 g 0 0
  st64 g 1 0x00af9a000000ffff
  st64 g 2 0x00cf92000000ffff
  t = static TSS
  tb = addr t
  for i 0 16
    st64 t i 0
  end
  d = static DFSTK
  db = addr d
  top = add db 16384
  top = and top -16
  lo = and top 0xffffffff
  hi = shr top 32
  st32 t 9 lo
  st32 t 10 hi
  st16 t 51 104
  ; 64-bit available TSS descriptor at selector 0x18
  w = 103
  b0 = and tb 0xffffff
  b0 = shl b0 16
  w = or w b0
  ty = shl 0x89 40
  w = or w ty
  b3 = shr tb 24
  b3 = and b3 0xff
  b3 = shl b3 56
  w = or w b3
  st64 g 3 w
  b4 = shr tb 32
  st64 g 4 b4
  s = slice g 0 40
  lgdt s
  ltr 0x18
endfn
