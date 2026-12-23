; NeBoot on the kernel core (tools/build-os.sh): the drive NeOS was installed on is found through the kernel's block layer
; (virtio-blk, AHCI, NVMe, IDE) when ATA PIO finds no disk. The disk with the NeOS partition wins (dsk_find in boot/hw.p).
static GDEV 16

fn dsk_blk_ok -> i64 !hw
  n = call blk_probe
  g = static GDEV
  st64 g 0 0
  if eq n 0
    ret 0
  end
  s = static DSK
  st64 s 1 2
  for d 0 n
    st64 g 0 d
    r = call dsk_find
    if ne r 0
      ret 1
    end
  end
  st64 g 0 0
  ret 1
endfn

fn dsk_blk_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  g = static GDEV
  d = ld64 g 0
  r = call blk_rw d wr lba n b
  ret r
endfn

; what was written is on the drive, not in its memory
fn dsk_sync !hw
  call blk_flush
endfn

; before the power goes: files changed in the last moments, then what the drive itself still holds
fn dsk_flush !hw
  call pst_final
  call blk_flush
endfn
