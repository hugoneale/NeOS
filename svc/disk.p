; svc/disk.p: the disk service. The drivers for virtio-blk, AHCI and NVMe controllers (kernel/vblk.p, kernel/ahci.p,
; kernel/nvme.p, the same sources the kernel's own tests run) and the block table (kernel/blk.p) as a process outside the
; kernel. It holds every storage controller the machine has (PCI class 1) and nothing else: no file, no key, no other device.
; What is on the drive is sealed before it gets here (kernel/vol.p), so this process only ever sees sectors it cannot read.
;
; It answers on /run/disk, to whoever was allowed to link to that name: the kernel (kernel/blkcli.p, where the requests are
; written down), and nobody else unless the shell says so. Sectors do not travel in messages. They are read into and written
; from one buffer of 8 KiB here, whose address the hello tells; the kernel copies between it and the caller.
static DKQ 256
static DKA 256

fn dk_serve n:i64 -> i64 !hw
  q = static DKQ
  a = static DKA
  t = static BLKT
  op = ld64 q 0
  d = ld64 q 1
  lba = ld64 q 2
  cnt = ld64 q 3
  st64 a 0 -38
  if eq op 1
    c = call blk_count
    bp = call blk_bounce
    st64 a 0 c
    st64 a 1 bp
    for i 0 c
      j = shl i 1
      j = add j 2
      k = call blk_kind i
      st64 a j k
      j = add j 1
      sec = call blk_sectors i
      st64 a j sec
    end
    ln = shl c 4
    ln = add ln 16
    ret ln
  end
  if eq op 4
    call blk_drv_flush
    st64 a 0 0
    ret 8
  end
  wr = -1
  if eq op 2
    wr = 0
  end
  if eq op 3
    wr = 1
  end
  if lt wr 0
    ret 8
  end
  ; nothing outside the drive, nothing longer than the buffer
  st64 a 0 -22
  c = call blk_count
  if uge d c
    ret 8
  end
  x = sub cnt 1
  if uge x BLK_BNC_SECT
    ret 8
  end
  sec = call blk_sectors d
  if uge lba sec
    ret 8
  end
  e = add lba cnt
  if ugt e sec
    ret 8
  end
  row = call blk_row d
  kind = call blk_kind d
  dw = shl d 1
  dw = or dw wr
  rc = call blk_drv_rw kind row dw lba cnt
  if ne rc 0
    ; the drive refused or did not answer in time
    rc = -5
  end
  st64 a 0 rc
  ret 8
endfn

fn main -> i64 !hw
  n = call blk_probe
  q = static DKQ
  a = static DKA
  loop
    busy = 0
    for l 0 4
      rq = slice q 0 256
      n = syscall 19 l rq 0
      if eq n -32
        x = syscall 20 l
      end
      if ge n 40
        ln = call dk_serve n
        ans = slice a 0 ln
        x = syscall 18 l ans 0
        busy = 1
      end
    end
    if eq busy 0
      call svc_nap 100
    end
  end
  ret 0
endfn
