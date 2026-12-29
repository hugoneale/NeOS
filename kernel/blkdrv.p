; The drivers behind the block layer (kernel/blk.p), where they run in the same program as it: the kernel of the tests, the
; installer, and the disk service (svc/disk.p). The system image has kernel/blkcli.p in this file's place: there virtio-blk, AHCI
; and NVMe are driven by the disk service, and the kernel asks it.

; one chunk through the bounce buffer; dw = device * 2 + (1 if write)
fn blk_drv_rw kind:i64 row:i64 dw:i64 lba:i64 n:i64 -> i64 !hw
  wr = and dw 1
  rc = -1
  if eq kind 1
    rc = call vblk_rw row wr lba n
  end
  if eq kind 2
    rc = call ahci_rw row wr lba n
  end
  if eq kind 3
    rc = call nvme_rw row wr lba n
  end
  if eq kind 4
    rc = call ide_rw row wr lba n
  end
  if eq kind 5
    rc = call bdrv_rw wr lba n
  end
  ret rc
endfn

; virtio drives do not hold anything back unless asked to, and the IDE driver does this after every write
fn blk_drv_flush !hw
  n = call blk_count
  for d 0 n
    row = call blk_row d
    kind = call blk_kind d
    if eq kind 2
      r = call ahci_cmd row 0 0 0 0xea
    end
    if eq kind 3
      r = call nvme_flush
    end
  end
endfn

fn blk_drv_probe !hw
  r = call vblk_init
  r = call ahci_init
  r = call nvme_init
  r = call ide_init
  call ublk_probe
endfn

; no drive is anybody else's here
fn rblk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64
  ret -1
endfn

fn rblk_flush
endfn
