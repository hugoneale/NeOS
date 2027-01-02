; WS2: block device layer. Up to 7 devices, each a table row; drivers (virtio-blk, AHCI, NVMe) fill rows and
; implement `<drv>_rw row wr lba n` against the shared bounce buffer, which is physically contiguous and below
; 4 GiB so every controller can DMA to it. Callers use blk_read / blk_write with any buffer and sector count.
const BLK_MAX 7
const BLK_W 8
const BLK_BNC_SECT 16
static BLKT 1024
; BLKT word 0: device count. Row d (words 8 + 8*d): 0 kind (1 virtio, 2 ahci, 3 nvme, 4 ide, 5 the drive NeBoot booted from: RAM disk or IDE PIO, see boot/os.p, 6 a drive the disk service holds, see kernel/blkcli.p, 7 a USB drive, see kernel/usbms.p: word 2 is its number there), 1 sectors, 2-4 driver words
static BLKS 64
; BLKS words: 0 bounce buffer (memory from dma_alloc: a driver tells its device dma_pa of it), 1 reads, 2 writes, 3 errors,
; 4 the device a fence stands on + 1 (0: none), 5 and 6 the fence: the first sector that may be written and the one after the last,
; 7 not 0 while the two copies of that device's partition table may be written as well

fn blk_init !hw
  s = static BLKS
  p = ld64 s 0
  if eq p 0
    p = call dma_alloc 8192
    st64 s 0 p
  end
  t = static BLKT
  st64 t 0 0
endfn

; the bounce buffer. A driver that is a service gets no memory before it holds a device (kernel/udev.p), so blk_init may have
; come away empty there: it is asked for again here, where a driver that has its device calls
fn blk_bounce -> i64 !hw
  s = static BLKS
  r = ld64 s 0
  if eq r 0
    r = call dma_alloc 8192
    st64 s 0 r
  end
  ret r
endfn

fn blk_count -> i64
  t = static BLKT
  r = ld64 t 0
  ret r
endfn

fn blk_row d:i64 -> i64
  r = mul d BLK_W
  r = add r 8
  ret r
endfn

; register a device: returns its index or -1
fn blk_add kind:i64 sectors:i64 w2:i64 w3:i64 w4:i64 -> i64 !hw
  t = static BLKT
  n = ld64 t 0
  if uge n BLK_MAX
    ret -1
  end
  r = call blk_row n
  st64 t r kind
  k = add r 1
  st64 t k sectors
  k = add r 2
  st64 t k w2
  k = add r 3
  st64 t k w3
  k = add r 4
  st64 t k w4
  m = add n 1
  st64 t 0 m
  ret n
endfn

fn blk_sectors d:i64 -> i64 !hw
  t = static BLKT
  n = ld64 t 0
  if uge d n
    ret 0
  end
  r = call blk_row d
  r = add r 1
  v = ld64 t r
  ret v
endfn

fn blk_kind d:i64 -> i64 !hw
  t = static BLKT
  n = ld64 t 0
  if uge d n
    ret 0
  end
  r = call blk_row d
  v = ld64 t r
  ret v
endfn

; one chunk of at most BLK_BNC_SECT sectors through the bounce buffer; 0 on success
; dw = device * 2 + (1 if write); off = word offset into b
fn blk_chunk dw:i64 lba:i64 n:i64 off:i64 b:buf -> i64 !hw
  d = shr dw 1
  wr = and dw 1
  s = static BLKS
  bp = ld64 s 0
  bw = phys bp 8192
  nw = shl n 6
  f = call irq_save
  if ne wr 0
    for i 0 nw
      j = add i off
      x = ld64 b j
      st64 bw i x
    end
  end
  row = call blk_row d
  kind = call blk_kind d
  rc = call blk_drv_rw kind row dw lba n
  if eq rc 0
    if eq wr 0
      for i 0 nw
        x = ld64 bw i
        j = add i off
        st64 b j x
      end
    end
  end
  c = 1
  if ne wr 0
    c = 2
  end
  v = ld64 s c
  v = add v 1
  st64 s c v
  if ne rc 0
    e = ld64 s 3
    e = add e 1
    st64 s 3 e
  end
  call irq_restore f
  ret rc
endfn

; read or write n sectors of 512 bytes at lba; b must hold 512*n bytes. 0 on success, nonzero on error
fn blk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  t0 = rdtsc
  r = call blk_rw_do d wr lba n b
  t1 = rdtsc
  t1 = sub t1 t0
  call kv_add PV_BUSY t1
  call kv_add PV_REQ 1
  if eq r 0
    k = add PV_RD wr
    v = shl n 9
    call kv_add k v
  end
  ret r
endfn

fn blk_rw_do d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  sec = call blk_sectors d
  e = add lba n
  if ugt e sec
    ret -2
  end
  if ne wr 0
    ok = call blk_fence_ok d lba e sec
    if eq ok 0
      ret -7
    end
  end
  ; a drive the disk service holds (kernel/blkcli.p): no bounce buffer here, the bytes go between b and the service
  kind = call blk_kind d
  if eq kind 6
    rc = call rblk_rw d wr lba n b
    ret rc
  end
  ; a USB drive has its own frame and waits with interrupts on
  if eq kind 7
    rc = call ublk_rw d wr lba n b
    ret rc
  end
  done = 0
  while ult done n
    c = sub n done
    if ugt c BLK_BNC_SECT
      c = BLK_BNC_SECT
    end
    off = shl done 6
    l = add lba done
    dw = shl d 1
    dw = or dw wr
    rc = call blk_chunk dw l c off b
    if ne rc 0
      ret rc
    end
    done = add done c
  end
  ret 0
endfn

; A fence around the part of drive d that may be written: sectors lo up to hi - 1. Everything else on that drive, sector 0 and the
; partition table included, is refused by blk_rw until the fence is taken down (lo = hi = 0 with d = -1). The installer puts it up
; before it installs beside another system (docs/INSTALL.md): whatever its own code or the volume code then asks for, a sector of
; the other system cannot be written. blk_fence_table opens the two copies of the partition table (sectors 1 to 33 and the last 33)
; for the one step that adds NeOS's lines to it, and closes them again.
fn blk_fence d:i64 lo:i64 hi:i64
  s = static BLKS
  v = add d 1
  st64 s 4 v
  st64 s 5 lo
  st64 s 6 hi
  st64 s 7 0
endfn

fn blk_fence_table on:i64
  s = static BLKS
  st64 s 7 on
endfn

; 1 when sectors lba up to e - 1 of drive d (which has sec sectors) may be written
fn blk_fence_ok d:i64 lba:i64 e:i64 sec:i64 -> i64
  s = static BLKS
  f = ld64 s 4
  v = add d 1
  if ne f v
    ret 1
  end
  lo = ld64 s 5
  hi = ld64 s 6
  if uge lba lo
    if ule e hi
      ret 1
    end
  end
  tb = ld64 s 7
  if eq tb 0
    ret 0
  end
  if uge lba 1
    if ule e 34
      ret 1
    end
  end
  t = sub sec 33
  if uge lba t
    ret 1
  end
  ret 0
endfn

; every drive writes out what it still holds in its own memory, so that a power cut from here on cannot lose or reorder it
fn blk_flush !hw
  f = call irq_save
  call blk_drv_flush
  call irq_restore f
  call rblk_flush
  call ublk_flush
endfn

; look for every disk there is a driver for. Returns the device count.
fn blk_probe -> i64 !hw
  call pci_scan
  call blk_init
  call blk_drv_probe
  n = call blk_count
  ret n
endfn
