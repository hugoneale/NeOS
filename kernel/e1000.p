; N1: Intel 8254x ("e1000") and 82574 ("e1000e") gigabit adapters, memory-mapped BAR0, legacy descriptors, polled.
; 32 receive descriptors with 2048-byte buffers, 8 transmit descriptors.
static E1KS 128
; E1KS words: 0 mmio base, 1 rx ring address, 2 tx ring address, 3 next rx index, 4 tx tail,
;             5 receive buffers, 6 where the adapter finds them, 7 send buffers, 8 where the adapter finds them
; Rings and buffers come from dma_alloc; the adapter is told dma_pa of them (see kernel/virtio.p).
const E1K_RXN 32
const E1K_TXN 8

fn e1k_rd off:i64 -> i64 !hw
  s = static E1KS
  b = ld64 s 0
  w = phys b 131072
  i = shr off 2
  v = ld32 w i
  ret v
endfn

fn e1k_wr off:i64 v:i64 !hw
  s = static E1KS
  b = ld64 s 0
  w = phys b 131072
  i = shr off 2
  st32 w i v
endfn

fn e1k_init bdf:i64 -> i64 !hw
  s = static E1KS
  bar = call pci_bar bdf 0
  if eq bar 0
    ret 0
  end
  st64 s 0 bar
  call e1k_wr 0xd8 0xffffffff
  call e1k_wr 0x100 0
  call e1k_wr 0x400 0
  c = call e1k_rd 0
  c = or c 0x04000000
  call e1k_wr 0 c
  call nic_delay 2
  call e1k_wr 0xd8 0xffffffff
  c = call e1k_rd 0
  c = or c 0x60
  call e1k_wr 0 c
  ; MAC from receive address 0
  lo = call e1k_rd 0x5400
  hi = call e1k_rd 0x5404
  hi = and hi 0xffff
  hs = shl hi 32
  mac = or lo hs
  call nic_set 2 mac
  hi2 = call e1k_rd 0x5404
  hi2 = or hi2 0x80000000
  call e1k_wr 0x5404 hi2
  for i 0 128
    o = shl i 2
    o = add o 0x5200
    call e1k_wr o 0xffffffff
  end
  ; receive ring
  ra = call dma_alloc 4096
  ta = call dma_alloc 4096
  bufv = call dma_alloc 65536
  tbv = call dma_alloc 16384
  if eq tbv 0
    ret 0
  end
  st64 s 1 ra
  st64 s 2 ta
  st64 s 5 bufv
  bufa = call dma_pa bufv
  st64 s 6 bufa
  st64 s 7 tbv
  x = call dma_pa tbv
  st64 s 8 x
  rw = phys ra 512
  for i 0 E1K_RXN
    d = mul i 2
    a = mul i 2048
    a = add a bufa
    st64 rw d a
    d1 = mul i 2
    d1 = add d1 1
    st64 rw d1 0
  end
  x = call dma_pa ra
  call e1k_wr 0x2800 x
  call e1k_wr 0x2804 0
  call e1k_wr 0x2808 512
  call e1k_wr 0x2810 0
  t = sub E1K_RXN 1
  call e1k_wr 0x2818 t
  st64 s 3 0
  ; transmit ring
  x = call dma_pa ta
  call e1k_wr 0x3800 x
  call e1k_wr 0x3804 0
  tl = mul E1K_TXN 16
  call e1k_wr 0x3808 tl
  call e1k_wr 0x3810 0
  call e1k_wr 0x3818 0
  st64 s 4 0
  call e1k_wr 0x410 0x0060200a
  tc = 0x0004010a
  call e1k_wr 0x400 tc
  ; enable receive: EN, BAM, 2048-byte buffers, strip CRC
  rc = 0x04008102
  call e1k_wr 0x100 rc
  ret 1
endfn

fn e1k_send a:i64 ln:i64 -> i64 !hw
  s = static E1KS
  ta = ld64 s 2
  tail = ld64 s 4
  tw = phys ta 128
  tba = ld64 s 7
  tbp = ld64 s 8
  off = mul tail 2048
  dst = add off tba
  call mem_copy dst a ln
  off = add off tbp
  d = mul tail 2
  st64 tw d off
  d2 = mul tail 8
  d2 = add d2 4
  st16 tw d2 ln
  d3 = mul tail 16
  d3 = add d3 11
  st8 tw d3 0x0b
  d4 = mul tail 16
  d4 = add d4 12
  st8 tw d4 0
  nt = add tail 1
  nt = and nt 7
  st64 s 4 nt
  fence
  call e1k_wr 0x3818 nt
  t0 = call kst_get 2
  ok = 0
  loop
    st = ld8 tw d4
    t = and st 1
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

fn e1k_recv -> i64 !hw
  s = static E1KS
  ra = ld64 s 1
  idx = ld64 s 3
  rw = phys ra 512
  so = mul idx 16
  so = add so 12
  st = ld8 rw so
  t = and st 1
  if eq t 0
    o = call nic_owed
    if ne o 0
      li = sub idx 1
      li = and li 31
      call e1k_wr 0x2818 li
    end
    ret 0
  end
  lo = mul idx 8
  lo = add lo 4
  ln = ld16 rw lo
  r = 0
  eo = mul idx 16
  eo = add eo 13
  er = ld8 rw eo
  if eq er 0
    if ule ln 1514
      ba = ld64 s 5
      src = mul idx 2048
      src = add src ba
      nbb = static NRXB
      nb = addr nbb
      call mem_copy nb src ln
      r = ln
    end
  end
  st8 rw so 0
  ; the tail moves now or with the next frames (nic_giveback): at most 8 of the 32 descriptors are held back
  g = call nic_giveback
  if ne g 0
    call e1k_wr 0x2818 idx
  end
  ni = add idx 1
  ni = and ni 31
  st64 s 3 ni
  ret r
endfn
