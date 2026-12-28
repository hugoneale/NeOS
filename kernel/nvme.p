; WS2: NVMe driver (PCI class 01:08). Polled: one admin queue pair and one I/O queue pair of 16 entries, namespace 1,
; PRP1/PRP2 transfers of up to 8 KiB through the shared bounce buffer, 512-byte logical blocks.
static NVS 128
static NVC 128
; NVS words: 0 arena (from dma_alloc; the controller is told dma_pa of it), 1 mbase base, 2 admin sq tail, 3 admin cq head, 4 admin phase, 5 io tail, 6 io head, 7 io phase,
; 8 doorbell stride in bytes, 9 command id counter
; NVC: the command being built, 16 dwords

fn nvme_ready w:buf want:i64 -> i64 !hw
  for i 0 4000000
    v = ld32 w 7
    v = and v 1
    if eq v want
      ret 0
    end
  end
  ret -1
endfn

; run the command in NVC on queue qid (0 admin, 1 io); returns the completion status field (0 = success), -1 on timeout
fn nvme_exec qid:i64 -> i64 !hw
  s = static NVS
  c = static NVC
  arena = ld64 s 0
  mbase = ld64 s 1
  stride = ld64 s 8
  w = phys mbase 16384
  ; queue memory: admin sq page 0, admin cq page 1, io sq page 2, io cq page 3
  sq = arena
  cq = add arena 4096
  ti = 2
  hi = 3
  ph = 4
  if ne qid 0
    sq = add arena 8192
    cq = add arena 12288
    ti = 5
    hi = 6
    ph = 7
  end
  tail = ld64 s ti
  head = ld64 s hi
  phase = ld64 s ph
  cid = ld64 s 9
  cid = add cid 1
  st64 s 9 cid
  c0 = ld32 c 0
  c0 = and c0 0xffff
  x = shl cid 16
  c0 = or c0 x
  st32 c 0 c0
  sw = phys sq 4096
  o = shl tail 4
  for i 0 16
    v = ld32 c i
    j = add o i
    st32 sw j v
  end
  tail = add tail 1
  if uge tail 16
    tail = 0
  end
  st64 s ti tail
  ; doorbells: SQ y tail at 0x1000 + 2y*stride, CQ y head at 0x1000 + (2y+1)*stride (dword indexes)
  dq = shl qid 1
  db = mul dq stride
  db = add db 0x1000
  db = shr db 2
  st32 w db tail
  cw = phys cq 4096
  r = -1
  t0 = rdtsc
  loop
    e = shl head 2
    e = add e 3
    d3 = ld32 cw e
    p = shr d3 16
    p = and p 1
    if eq p phase
      r = shr d3 17
      r = and r 0x7fff
      head = add head 1
      if uge head 16
        head = 0
        phase = xor phase 1
      end
      st64 s hi head
      st64 s ph phase
      dc = add dq 1
      dc = mul dc stride
      dc = add dc 0x1000
      dc = shr dc 2
      st32 w dc head
      break
    end
    pause
    late = call waited t0 64
    if ne late 0
      break
    end
  end
  ret r
endfn

fn nvme_clear !hw
  c = static NVC
  for i 0 16
    st32 c i 0
  end
endfn

fn nvme_init -> i64 !hw
  s = static NVS
  bdf = call pci_find_cs 0x0108 0
  if lt bdf 0
    ret 0
  end
  call pci_enable bdf
  bar = call pci_bar bdf 0
  st64 s 1 bar
  a = ld64 s 0
  if eq a 0
    a = call dma_alloc 16384
    if eq a 0
      ret 0
    end
    st64 s 0 a
  end
  ap = call dma_pa a
  st64 s 2 0
  st64 s 3 0
  st64 s 5 0
  st64 s 6 0
  z = phys a 16384
  for i 0 2048
    st64 z i 0
  end
  w = phys bar 16384
  cap = ld64 w 0
  ds = shr cap 32
  ds = and ds 15
  stride = shl 4 ds
  st64 s 8 stride
  ; disable, program the admin queues, enable
  cc = ld32 w 5
  nm = xor 1 -1
  cc = and cc nm
  st32 w 5 cc
  r = call nvme_ready w 0
  if ne r 0
    ret 0
  end
  st32 w 9 0x000f000f
  asq = ap
  st32 w 10 asq
  st32 w 11 0
  acq = add ap 4096
  st32 w 12 acq
  st32 w 13 0
  ; IOSQES 6, IOCQES 4, MPS 0, NVM command set, EN
  st32 w 5 0x00460001
  r = call nvme_ready w 1
  if ne r 0
    ret 0
  end
  st64 s 4 1
  st64 s 7 1
  ; create I/O completion queue 1, then submission queue 1
  call nvme_clear
  c = static NVC
  iocq = add ap 12288
  iosq = add ap 8192
  st32 c 0 5
  st32 c 6 iocq
  st32 c 10 0x000f0001
  st32 c 11 1
  r = call nvme_exec 0
  if ne r 0
    ret 0
  end
  call nvme_clear
  st32 c 0 1
  st32 c 6 iosq
  st32 c 10 0x000f0001
  st32 c 11 0x00010001
  r = call nvme_exec 0
  if ne r 0
    ret 0
  end
  ; identify namespace 1 into the bounce buffer
  bp = call blk_bounce
  bpp = call dma_pa bp
  call nvme_clear
  st32 c 0 6
  st32 c 1 1
  st32 c 6 bpp
  st32 c 10 0
  r = call nvme_exec 0
  if ne r 0
    ret 0
  end
  bw = phys bp 4096
  sectors = ld64 bw 0
  fl = ld8 bw 26
  fl = and fl 15
  lf = shl fl 2
  lf = add lf 128
  lf = add lf 2
  lbads = ld8 bw lf
  if ne lbads 9
    ret 0
  end
  d = call blk_add 3 sectors bar 0 0
  if lt d 0
    ret 0
  end
  ret 1
endfn

fn nvme_rw row:i64 wr:i64 lba:i64 n:i64 -> i64 !hw
  c = static NVC
  bp = call blk_bounce
  call nvme_clear
  opc = 2
  if ne wr 0
    opc = 1
  end
  bpp = call dma_pa bp
  st32 c 0 opc
  st32 c 1 1
  st32 c 6 bpp
  nb = shl n 9
  if ugt nb 4096
    p2 = add bpp 4096
    st32 c 8 p2
  end
  st32 c 10 lba
  hi = shr lba 32
  st32 c 11 hi
  nl = sub n 1
  st32 c 12 nl
  r = call nvme_exec 1
  ret r
endfn

; have the drive write what it still holds in its own memory
fn nvme_flush -> i64 !hw
  c = static NVC
  call nvme_clear
  st32 c 1 1
  r = call nvme_exec 1
  ret r
endfn
