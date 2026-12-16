target bare
; ---------------------------------------------------------------- NeBoot hardware layer, all P-Type
; Display: QEMU/Bochs VBE (PCI 1234:1111) linear framebuffer. Keyboard: PS/2 controller polled on ports 0x60/0x64.
; Drive: ATA PIO on the primary bus. Entropy: rdtsc jitter and the CMOS clock. Power: ACPI port 0x604.
const SW 1024
const SH 768
static FB 3145728
static BASE 3145728
mmio LFB 0xfd000000 3145728
const DBG 0xe9
const EXITPORT 0xf4

fn putc c:i64 !hw
  outb DBG c
endfn

fn vbe i:i64 v:i64 !hw
  outw 0x1ce i
  outw 0x1cf v
endfn

; BAR0 of the first PCI display with vendor 0x1234 device 0x1111, or 0
fn findlfb -> i64 !hw
  r = 0
  for dev 0 32
    a = shl dev 11
    a = or a 0x80000000
    outl 0xcf8 a
    id = inl 0xcfc
    if eq id 0x11111234
      a = or a 0x10
      outl 0xcf8 a
      r = inl 0xcfc
      r = and r 0xfffffff0
    end
  end
  ret r
endfn

fn video_init !hw
  call vbe 4 0
  call vbe 1 SW
  call vbe 2 SH
  call vbe 3 32
  call vbe 4 0x41
endfn

fn present fb:buf !hw
  lfb = mmio LFB
  m = mul SW SH
  for i 0 m
    c = ld32 fb i
    st32 lfb i c
  end
endfn

; ---- keyboard: returns 0 for nothing, else a code. 1..126 printable ascii, 8 backspace, 10 enter, 27 esc, 200 up, 201 down, 202 left, 203 right
static KST 64
fn kbd_poll !hw -> i64
  st = inb 0x64
  s1 = and st 1
  if eq s1 0
    ret 0
  end
  sc = inb 0x60
  k = static KST
  if eq sc 0xe0
    st64 k 1 1
    ret 0
  end
  e0 = ld64 k 1
  st64 k 1 0
  if ge sc 0x80
    rel = sub sc 0x80
    if eq rel 0x2a
      st64 k 0 0
    end
    if eq rel 0x36
      st64 k 0 0
    end
    ret 0
  end
  if eq sc 0x2a
    st64 k 0 1
    ret 0
  end
  if eq sc 0x36
    st64 k 0 1
    ret 0
  end
  ; entropy: every key press mixes the cycle counter
  t = rdtsc
  e = ld64 k 2
  e = rotl e 13
  e = xor e t
  e = mul e 0x9e3779b97f4a7c15
  st64 k 2 e
  if ne e0 0
    if eq sc 0x48
      ret 200
    end
    if eq sc 0x50
      ret 201
    end
    if eq sc 0x4b
      ret 202
    end
    if eq sc 0x4d
      ret 203
    end
    ret 0
  end
  if eq sc 0x1c
    ret 10
  end
  if eq sc 0x0e
    ret 8
  end
  if eq sc 0x01
    ret 27
  end
  a = static KMAP
  shf = ld64 k 0
  if ne shf 0
    a = static KMAPS
  end
  c = ld8 a sc
  ret c
endfn

fn entropy_word !hw -> i64
  k = static KST
  e = ld64 k 2
  t = rdtsc
  e = xor e t
  outb 0x70 0
  s = inb 0x71
  s = shl s 40
  e = xor e s
  outb 0x70 2
  s = inb 0x71
  s = shl s 48
  e = xor e s
  ret e
endfn

; ---- ATA PIO (primary bus, master). All return 1 on success.
fn ata_wait !hw -> i64
  for i 0 2000000
    s = inb 0x1f7
    if eq s 0xff
      ret 0
    end
    b = and s 0x80
    if eq b 0
      ret 1
    end
  end
  ret 0
endfn

fn ata_present !hw -> i64
  s = inb 0x1f7
  if eq s 0xff
    ret 0
  end
  outb 0x1f6 0xa0
  r = call ata_wait
  ret r
endfn

fn ata_setup lba:i64 cmd:i64 !hw
  r = shr lba 24
  r = and r 0xf
  r = or r 0xe0
  outb 0x1f6 r
  outb 0x1f2 1
  outb 0x1f3 lba
  r = shr lba 8
  outb 0x1f4 r
  r = shr lba 16
  outb 0x1f5 r
  outb 0x1f7 cmd
endfn

fn ata_drq !hw -> i64
  for i 0 2000000
    s = inb 0x1f7
    d = and s 8
    if ne d 0
      ret 1
    end
    e = and s 1
    if ne e 0
      ret 0
    end
  end
  ret 0
endfn

fn ata_read lba:i64 buf512:buf !hw -> i64
  w = call ata_wait
  if eq w 0
    ret 0
  end
  call ata_setup lba 0x20
  d = call ata_drq
  if eq d 0
    ret 0
  end
  for i 0 256
    x = inw 0x1f0
    st16 buf512 i x
  end
  ret 1
endfn

fn ata_write lba:i64 buf512:buf !hw -> i64
  w = call ata_wait
  if eq w 0
    ret 0
  end
  call ata_setup lba 0x30
  d = call ata_drq
  if eq d 0
    ret 0
  end
  for i 0 256
    x = ld16 buf512 i
    outw 0x1f0 x
  end
  outb 0x1f7 0xe7
  w = call ata_wait
  ret w
endfn

; ---- power
fn poweroff !hw
  outw 0x604 0x2000
  outb EXITPORT 0
  loop
    hlt
  end
endfn

fn reboot !hw
  outb 0x64 0xfe
  loop
    hlt
  end
endfn

; copy a rectangle of FB to the screen
fn present_rect x:i64 y:i64 w:i64 h:i64 !hw
  fb = static FB
  lfb = mmio LFB
  for j 0 h
    yy = add y j
    row = mul yy SW
    row = add row x
    for i 0 w
      k = add row i
      c = ld32 fb k
      st32 lfb k c
    end
  end
endfn
