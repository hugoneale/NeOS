; N1: virtio-net, legacy (transitional) PCI interface: I/O-port BAR0, split virtqueues. Queue 0 receives, queue 1
; sends. Receive buffers are 2048 bytes behind a 10-byte virtio-net header; sends are synchronous.
; QEMU: -device virtio-net-pci,disable-modern=on   (the modern-only interface is the next step)
const VIO_RXN 32
static VIOS 128
; VIOS words: 0 iobase, 1 qsize rx, 2 qsize tx, 3 rx queue base, 4 tx queue base, 5 rx avail idx, 6 rx used seen,
;             7 tx avail idx, 8 tx used seen, 9 rx used offset, 10 tx used offset,
;             11 receive buffers, 12 where the device finds them, 13 send buffer, 14 where the device finds it
; The queues and buffers are memory the device reads and writes by itself: they come from dma_alloc, and the device is told
; dma_pa of them. Inside the kernel the two are the same number; in the network service they are not (kernel/udev.p).

; set up one queue; returns its (page aligned) base address, 0 on failure
fn vio_queue q:i64 mem:i64 -> i64 !hw
  io = static VIOS
  base = ld64 io 0
  p = add base 14
  outw p q
  p = add base 12
  n = inw p
  n = and n 0xffff
  if eq n 0
    ret 0
  end
  if ugt n 1024
    ret 0
  end
  qb = mem
  ; used ring offset = align(16 n + 6 + 2 n, 4096)
  uo = mul n 18
  uo = add uo 6
  uo = add uo 4095
  uo = and uo -4096
  if eq q 0
    st64 io 1 n
    st64 io 9 uo
  else
    st64 io 2 n
    st64 io 10 uo
  end
  pfn = call dma_pa qb
  pfn = shr pfn 12
  p = add base 8
  outl p pfn
  ret qb
endfn

fn vio_init bdf:i64 -> i64 !hw
  io = static VIOS
  base = call pci_bar bdf 0
  st64 io 0 base
  p = add base 18
  outb p 0
  outb p 1
  outb p 3
  hf = inl base
  gf = and hf 0x20
  p = add base 4
  outl p gf
  ma = call dma_alloc 40960
  mb = call dma_alloc 40960
  rx = call dma_alloc 65536
  txa = call dma_alloc 4096
  if eq txa 0
    ret 0
  end
  q0 = call vio_queue 0 ma
  q1 = call vio_queue 1 mb
  if eq q0 0
    ret 0
  end
  if eq q1 0
    ret 0
  end
  rxp = call dma_pa rx
  txp = call dma_pa txa
  st64 io 11 rx
  st64 io 12 rxp
  st64 io 13 txa
  st64 io 14 txp
  st64 io 3 q0
  st64 io 4 q1
  ; a device that is started again begins its rings again
  st64 io 6 0
  st64 io 7 0
  st64 io 8 0
  ; MAC from the device configuration space
  mac = 0
  for i 0 6
    p = add base 20
    p = add p i
    b = inb p
    b = and b 255
    s = mul i 8
    b = shl b s
    mac = or mac b
  end
  call nic_set 2 mac
  ; post the receive buffers
  n0 = ld64 io 1
  qa = phys q0 32768
  uo = ld64 io 9
  ao = mul n0 16
  for i 0 VIO_RXN
    d = mul i 2
    a = mul i 2048
    a = add a rxp
    st64 qa d a
    d1 = mul i 4
    d1 = add d1 2
    st32 qa d1 2048
    d2 = mul i 8
    d2 = add d2 6
    st16 qa d2 2
    r = shr ao 1
    r = add r 2
    r = add r i
    st16 qa r i
  end
  r = shr ao 1
  r = add r 1
  st16 qa r VIO_RXN
  st64 io 5 VIO_RXN
  p = add base 18
  outb p 7
  p = add base 16
  outw p 0
  ret 1
endfn

fn vio_send a:i64 ln:i64 -> i64 !hw
  io = static VIOS
  base = ld64 io 0
  q1 = ld64 io 4
  n1 = ld64 io 2
  uo = ld64 io 10
  qa = phys q1 32768
  txa = ld64 io 13
  txp = ld64 io 14
  d = phys txa 2048
  for i 0 10
    st8 d i 0
  end
  s = phys a ln
  for i 0 ln
    c = ld8 s i
    k = add i 10
    st8 d k c
  end
  ; descriptor 0 -> VTX
  st64 qa 0 txp
  tl = add ln 10
  st32 qa 2 tl
  st16 qa 6 0
  ao = mul n1 16
  ai = ld64 io 7
  m = sub n1 1
  e = and ai m
  r = shr ao 1
  r = add r 2
  r = add r e
  st16 qa r 0
  ai = add ai 1
  st64 io 7 ai
  fence
  r = shr ao 1
  r = add r 1
  st16 qa r ai
  fence
  p = add base 16
  outw p 1
  ; wait for the device to use it
  seen = ld64 io 8
  uidx = shr uo 1
  uidx = add uidx 1
  t0 = call kst_get 2
  ok = 0
  loop
    u = ld16 qa uidx
    if ne u seen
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
  if ne ok 0
    u = ld16 qa uidx
    st64 io 8 u
  end
  ret ok
endfn

fn vio_recv -> i64 !hw
  io = static VIOS
  base = ld64 io 0
  q0 = ld64 io 3
  n0 = ld64 io 1
  uo = ld64 io 9
  qa = phys q0 32768
  uidx = shr uo 1
  uidx = add uidx 1
  u = ld16 qa uidx
  seen = ld64 io 6
  sn = and seen 0xffff
  if eq u sn
    o = call nic_owed
    if ne o 0
      p = add base 16
      outw p 0
    end
    ret 0
  end
  m = sub n0 1
  e = and seen m
  eo = mul e 8
  eo = add eo uo
  eo = add eo 4
  eo = shr eo 2
  id = ld32 qa eo
  eo = add eo 1
  ln = ld32 qa eo
  rx = ld64 io 11
  r = 0
  if ugt ln 10
    ln = sub ln 10
    if ule ln 1514
      id = and id 31
      b = mul id 2048
      b = add b rx
      b = add b 10
      nbb = static NRXB
      nb = addr nbb
      call mem_copy nb b ln
      r = ln
    end
  end
  ; give the buffer back
  ao = mul n0 16
  ai = ld64 io 5
  e = and ai m
  q = shr ao 1
  q = add q 2
  q = add q e
  st16 qa q id
  ai = add ai 1
  st64 io 5 ai
  fence
  q = shr ao 1
  q = add q 1
  st16 qa q ai
  seen = add seen 1
  st64 io 6 seen
  fence
  ; the buffer is back in the ring; the adapter is told now or with the next ones (nic_giveback), at most 8 of its 32 later
  g = call nic_giveback
  if ne g 0
    p = add base 16
    outw p 0
  end
  ret r
endfn
