; WS2: virtio-blk over PCI, legacy (transitional) register interface through I/O port BAR0, split virtqueue, polled.
; One request is three chained descriptors: header, data (the shared bounce buffer), status byte.
static VBLS 64
; VBLS words: 0 queue, 1 request page (both from dma_alloc; the device is told dma_pa of them), 2 queue size, 3 io base, 4 used index seen,
; 5 avail index, 6 device found

fn vblk_init -> i64 !hw
  s = static VBLS
  id = 0x10011af4
  bdf = call pci_find_id id 0
  if lt bdf 0
    ret -1
  end
  call pci_enable bdf
  io = call pci_bar bdf 0
  st64 s 3 io
  q = ld64 s 0
  if eq q 0
    q = call dma_alloc 16384
    if eq q 0
      ret -6
    end
    st64 s 0 q
  end
  rq = add q 12288
  st64 s 1 rq
  p = add io 18
  outb p 0
  outb p 1
  outb p 3
  ; negotiate no optional features
  p = add io 4
  outl p 0
  p = add io 14
  outw p 0
  p = add io 12
  qs = inw p
  if eq qs 0
    ret -2
  end
  if ugt qs 256
    ret -3
  end
  st64 s 2 qs
  w = phys q 16384
  nw = shr 16384 3
  for i 0 nw
    st64 w i 0
  end
  qp = call dma_pa q
  qp = shr qp 12
  p = add io 8
  outl p qp
  p = add io 18
  outb p 7
  ; capacity in sectors, two 32-bit halves at device config offset 20
  p = add io 20
  lo = inl p
  p = add io 24
  hi = inl p
  hi = shl hi 32
  lo = and lo 0xffffffff
  cap = or lo hi
  r = call blk_add 1 cap io qs 0
  ret r
endfn

fn vblk_rw row:i64 wr:i64 lba:i64 n:i64 -> i64 !hw
  s = static VBLS
  t = static BLKT
  q = ld64 s 0
  rq = ld64 s 1
  qs = ld64 s 2
  io = ld64 s 3
  bp = call blk_bounce
  qw = phys q 16384
  rw = phys rq 64
  ; header: type (0 in, 1 out), reserved, sector
  ty = 0
  if ne wr 0
    ty = 1
  end
  st32 rw 0 ty
  st32 rw 1 0
  st64 rw 1 lba
  st8 rw 24 255
  ; descriptor 0: header, 1: data, 2: status (each 16 bytes: addr 8, len 4, flags 2, next 2)
  rqp = call dma_pa rq
  st64 qw 0 rqp
  st32 qw 2 16
  st16 qw 6 1
  st16 qw 7 1
  nb = shl n 9
  bpp = call dma_pa bp
  st64 qw 2 bpp
  st32 qw 6 nb
  fl = 1
  if eq wr 0
    fl = 3
  end
  st16 qw 14 fl
  st16 qw 15 2
  sa = add rqp 24
  st64 qw 4 sa
  st32 qw 10 1
  st16 qw 22 2
  st16 qw 23 0
  ; avail ring at 16 * qs: flags, idx, ring[]
  av = mul qs 16
  ai = ld64 s 5
  slot = urem ai qs
  ri = add slot 2
  ao = shr av 1
  ri = add ri ao
  st16 qw ri 0
  ai = add ai 1
  st64 s 5 ai
  ix = add ao 1
  st16 qw ix ai
  p = add io 16
  outw p 0
  ; used ring at align(av + 6 + 2*qs, 4096): flags, idx
  uo = mul qs 2
  uo = add uo av
  uo = add uo 6
  uo = add uo 4095
  uo = and uo -4096
  ui = shr uo 1
  ui = add ui 1
  want = and ai 0xffff
  t0 = rdtsc
  loop
    got = ld16 qw ui
    if eq got want
      break
    end
    pause
    late = call waited t0 64
    if ne late 0
      ret -4
    end
  end
  st = ld8 rw 24
  if ne st 0
    ret -5
  end
  ret 0
endfn
