; IDE (ATA PIO) disks on the two legacy channels, as block devices of kind 4. Master and slave of the primary (0x1f0) and
; secondary (0x170) channel are probed with IDENTIFY DEVICE; ATAPI (CD-ROM) and empty slots are skipped. 48-bit LBA is used
; when the drive has it. Row words: 2 I/O base, 3 control base, 4 select (0xa0 master, 0xb0 slave) | lba48 << 8.
static IDEW 512

; status after a ~400 ns delay: four reads of the alternate status register
fn ide_delay ctl:i64 -> i64 !hw
  s = 0
  for i 0 4
    s = inb ctl
  end
  ret s
endfn

; wait for BSY to clear, for g steps of `waited` (kernel/hw.p); returns the status, or -1 on a timeout
fn ide_busy io:i64 g:i64 -> i64 !hw
  p = add io 7
  t0 = rdtsc
  loop
    s = inb p
    b = and s 0x80
    if eq b 0
      ret s
    end
    late = call waited t0 g
    if ne late 0
      break
    end
  end
  ret -1
endfn

; wait for DRQ; 1 when data is ready, 0 on error or timeout
fn ide_drq io:i64 -> i64 !hw
  p = add io 7
  t0 = rdtsc
  loop
    s = inb p
    b = and s 0x80
    if eq b 0
      e = and s 0x21
      if ne e 0
        ret 0
      end
      d = and s 8
      if ne d 0
        ret 1
      end
    end
    late = call waited t0 64
    if ne late 0
      break
    end
  end
  ret 0
endfn

; sectors of the drive at (io, ctl, sel), 0 if there is none; bit 62 of the result is set for LBA48
fn ide_probe io:i64 ctl:i64 sel:i64 -> i64 !hw
  outb ctl 2
  p = add io 6
  outb p sel
  s = call ide_delay ctl
  if eq s 0
    ret 0
  end
  if eq s 0xff
    ret 0
  end
  s = call ide_busy io 8
  if lt s 0
    ret 0
  end
  p = add io 4
  m = inb p
  p = add io 5
  h = inb p
  x = or m h
  if ne x 0
    ret 0
  end
  p = add io 7
  outb p 0xec
  s = call ide_delay ctl
  if eq s 0
    ret 0
  end
  d = call ide_drq io
  if eq d 0
    ret 0
  end
  w = static IDEW
  for i 0 256
    x = inw io
    st16 w i x
  end
  lo = ld16 w 60
  hi = ld16 w 61
  hi = shl hi 16
  n = or hi lo
  f = ld16 w 83
  f = and f 0x400
  if ne f 0
    a = ld16 w 100
    b = ld16 w 101
    c = ld16 w 102
    d4 = ld16 w 103
    b = shl b 16
    c = shl c 32
    d4 = shl d4 48
    n = or a b
    n = or n c
    n = or n d4
    n = or n 0x4000000000000000
  end
  ret n
endfn

fn ide_init -> i64 !hw
  found = 0
  for ch 0 2
    io = 0x1f0
    ctl = 0x3f6
    if eq ch 1
      io = 0x170
      ctl = 0x376
    end
    for dr 0 2
      sel = 0xa0
      if eq dr 1
        sel = 0xb0
      end
      n = call ide_probe io ctl sel
      if ne n 0
        l48 = shr n 62
        l48 = and l48 1
        n = and n 0x3fffffffffffffff
        l48s = shl l48 8
        sl = or sel l48s
        r = call blk_add 4 n io ctl sl
        if ge r 0
          found = add found 1
        end
      end
    end
  end
  ret found
endfn

; one chunk through the bounce buffer: 0 on success
fn ide_rw row:i64 wr:i64 lba:i64 n:i64 -> i64 !hw
  t = static BLKT
  c = add row 2
  io = ld64 t c
  c = add row 3
  ctl = ld64 t c
  c = add row 4
  sl = ld64 t c
  l48 = shr sl 8
  sel = and sl 0xff
  bp = call blk_bounce
  nb = shl n 9
  bw = phys bp nb
  s = call ide_busy io 64
  if lt s 0
    ret -1
  end
  p6 = add io 6
  p2 = add io 2
  p3 = add io 3
  p4 = add io 4
  p5 = add io 5
  p7 = add io 7
  cmd = 0x20
  if ne l48 0
    cmd = 0x24
  end
  if ne wr 0
    cmd = 0x30
    if ne l48 0
      cmd = 0x34
    end
  end
  if ne l48 0
    outb p6 sel
    outb p2 0
    x = shr lba 24
    outb p3 x
    x = shr lba 32
    outb p4 x
    x = shr lba 40
    outb p5 x
    outb p2 n
    outb p3 lba
    x = shr lba 8
    outb p4 x
    x = shr lba 16
    outb p5 x
    x = and sel 0x10
    x = or x 0x40
    outb p6 x
  else
    x = shr lba 24
    x = and x 15
    y = and sel 0x10
    x = or x y
    x = or x 0xe0
    outb p6 x
    outb p2 n
    outb p3 lba
    x = shr lba 8
    outb p4 x
    x = shr lba 16
    outb p5 x
  end
  outb p7 cmd
  call ide_delay ctl
  for k 0 n
    d = call ide_drq io
    if eq d 0
      ret -2
    end
    base = shl k 8
    if eq wr 0
      for i 0 256
        x = inw io
        j = add base i
        st16 bw j x
      end
    else
      for i 0 256
        j = add base i
        x = ld16 bw j
        outw io x
      end
    end
  end
  if ne wr 0
    w = static IDED
    st64 w 0 1
    s = call ide_busy io 64
    if lt s 0
      ret -3
    end
  end
  s = inb p7
  e = and s 0x21
  if ne e 0
    ret -4
  end
  ret 0
endfn

; every IDE drive writes out what it still holds in its own memory (FLUSH CACHE), when something was written since the last time
static IDED 8
fn ide_flush !hw
  w = static IDED
  m = ld64 w 0
  if eq m 0
    ret
  end
  st64 w 0 0
  t = static BLKT
  n = call blk_count
  for d 0 n
    kind = call blk_kind d
    if eq kind 4
      row = call blk_row d
      c = add row 2
      io = ld64 t c
      c = add row 3
      ctl = ld64 t c
      c = add row 4
      sl = ld64 t c
      cmd = 0xe7
      l48 = shr sl 8
      if ne l48 0
        cmd = 0xea
      end
      s = call ide_busy io 64
      if ge s 0
        p = add io 6
        outb p sl
        s = call ide_delay ctl
        p = add io 7
        outb p cmd
        s = call ide_delay ctl
        s = call ide_busy io 64
      end
    end
  end
endfn
