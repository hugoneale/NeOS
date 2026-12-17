; NeBoot on the kernel core (tools/build-os.sh): the drive NeOS was installed on is found through the kernel's block layer
; (virtio-blk, AHCI, NVMe, IDE) when ATA PIO finds no disk. The disk with the NeOS partition (MBR type 0xda) wins.
static GDEV 16
static GSEC 512

fn dsk_blk_ok -> i64 !hw
  n = call blk_probe
  g = static GDEV
  st64 g 0 0
  if eq n 0
    ret 0
  end
  t = static GSEC
  for d 0 n
    rc = call blk_rw d 0 0 1 t
    if eq rc 0
      sg = ld16 t 255
      if eq sg 0xaa55
        for e 0 4
          o = mul e 16
          o = add o 450
          ty = ld8 t o
          if eq ty 0xda
            st64 g 0 d
            ret 1
          end
        end
      end
    end
  end
  ret 1
endfn

fn dsk_blk_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  g = static GDEV
  d = ld64 g 0
  r = call blk_rw d wr lba n b
  ret r
endfn
