; N1: Realtek RTL8139 fast ethernet, I/O-port BAR0, one 8 KiB receive ring (with the wrap area) and four transmit
; slots used round-robin.
static RTLS 128
; RTLS words: 0 io base, 1 read offset in the ring, 2 next tx slot, 3 receive ring, 4 send slots, 5 where the adapter finds the send slots,
;             6 bytes of the ring that were read and the chip has not been told about yet
; The ring and the slots come from dma_alloc; the adapter is told dma_pa of them (see kernel/virtio.p).

fn rtl_init bdf:i64 -> i64 !hw
  s = static RTLS
  io = call pci_bar bdf 0
  if eq io 0
    ret 0
  end
  st64 s 0 io
  p = add io 0x52
  outb p 0
  p = add io 0x37
  outb p 0x10
  t0 = call kst_get 2
  loop
    c = inb p
    c = and c 0x10
    if eq c 0
      break
    end
    now = call kst_get 2
    dt = sub now t0
    if ugt dt 100
      ret 0
    end
    pause
  end
  mac = 0
  for i 0 6
    q = add io i
    b = inb q
    b = and b 255
    sh = shl i 3
    b = shl b sh
    mac = or mac b
  end
  call nic_set 2 mac
  ra = call dma_alloc 12288
  ta = call dma_alloc 8192
  if eq ta 0
    ret 0
  end
  st64 s 3 ra
  st64 s 4 ta
  x = call dma_pa ta
  st64 s 5 x
  call mem_zero ra 12288
  x = call dma_pa ra
  q = add io 0x30
  outl q x
  q = add io 0x3c
  outw q 0
  q = add io 0x44
  rc = 0x8f
  outl q rc
  q = add io 0x37
  outb q 0x0c
  st64 s 1 0
  st64 s 2 0
  st64 s 6 0
  ret 1
endfn

fn rtl_send a:i64 ln:i64 -> i64 !hw
  s = static RTLS
  io = ld64 s 0
  slot = ld64 s 2
  ta = ld64 s 4
  tp = ld64 s 5
  off = mul slot 2048
  dst = add off ta
  call mem_copy dst a ln
  off = add off tp
  sa = shl slot 2
  p = add io 0x20
  p = add p sa
  outl p off
  n = ln
  if ult n 60
    n = 60
  end
  p = add io 0x10
  p = add p sa
  outl p n
  ns = add slot 1
  ns = and ns 3
  st64 s 2 ns
  t0 = call kst_get 2
  ok = 0
  loop
    v = inl p
    t = and v 0x8000
    if ne t 0
      ok = 1
      break
    end
    now = call kst_get 2
    dt = sub now t0
    if ugt dt 100
      break
    end
    pause
  end
  ret ok
endfn

fn rtl_recv -> i64 !hw
  s = static RTLS
  io = ld64 s 0
  ; Empty: the chip's "buffer empty" bit, as long as the chip has been told about every frame that was read. The bit compares
  ; with the place the chip was last told, so while frames are held back (nic_giveback) it is the chip's own write place that
  ; says it: empty is when that is where this driver has read to
  held = ld64 s 6
  e = 0
  if eq held 0
    p = add io 0x37
    c = inb p
    e = and c 1
  else
    p = add io 0x3a
    c = inw p
    c = and c 8191
    rdp = ld64 s 1
    if eq c rdp
      e = 1
    end
  end
  if ne e 0
    o = call nic_owed
    if ne o 0
      rdp = ld64 s 1
      cp = sub rdp 16
      cp = and cp 0xffff
      q = add io 0x38
      outw q cp
      st64 s 6 0
    end
    ret 0
  end
  rdp = ld64 s 1
  ra = ld64 s 3
  w = phys ra 12288
  b0 = ld8 w rdp
  rd1 = add rdp 1
  b1 = ld8 w rd1
  rd2 = add rdp 2
  b2 = ld8 w rd2
  rd3 = add rdp 3
  b3 = ld8 w rd3
  st = shl b1 8
  st = or st b0
  fl = shl b3 8
  fl = or fl b2
  r = 0
  rok = and st 1
  if ne rok 0
    if ugt fl 4
      ln = sub fl 4
      if ule ln 1514
        src = add ra rdp
        src = add src 4
        nbb = static NRXB
        nb = addr nbb
        call mem_copy nb src ln
        r = ln
      end
    end
  end
  nr = add rdp fl
  nr = add nr 4
  nr = add nr 3
  nr = and nr -4
  nr = and nr 8191
  st64 s 1 nr
  ; the chip is told how far its ring was read now or with the next frames (nic_giveback). Its ring is 8 KiB: what is held
  ; back never passes 3 KiB, however many frames that is
  held = ld64 s 6
  held = add held fl
  held = add held 8
  g = call nic_giveback
  if ugt held 3072
    g = 1
    x = call nic_owed
  end
  if ne g 0
    cp = sub nr 16
    cp = and cp 0xffff
    q = add io 0x38
    outw q cp
    held = 0
  end
  st64 s 6 held
  ret r
endfn
