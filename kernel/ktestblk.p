; WS2/WS3 boot tests: PCI, block drivers, and later the file system, VFS and persistence.
static BT1 16384
static BT2 16384

; write a pattern across n sectors starting at lba, read it back through a second buffer, compare
fn blk_selftest d:i64 lba:i64 n:i64 seed:i64 -> i64 !hw
  a = static BT1
  b = static BT2
  nw = shl n 6
  for i 0 nw
    x = mul i 2654435761
    x = add x seed
    x = and x 0xffffffff
    st64 a i x
    st64 b i 0
  end
  rc = call blk_rw d 1 lba n a
  if ne rc 0
    ret 0
  end
  rc = call blk_rw d 0 lba n b
  if ne rc 0
    ret 0
  end
  ok = 1
  for i 0 nw
    x = ld64 a i
    y = ld64 b i
    if ne x y
      ok = 0
    end
  end
  ret ok
endfn

fn kblk_tests !hw
  call pci_scan
  call blk_init
  n = call pci_count
  call pr_PCIN
  call kdec n
  call knl
  call t_begin 1
  call pr_T_PCI
  call knl
  r = call vblk_init
  if lt r 0
    na = call ahci_init
    if ne na 0
      r = 0
      call pr_AHCI
      call kdec na
      call knl
    end
  end
  if lt r 0
    nn = call nvme_init
    if ne nn 0
      r = 0
      call pr_NVME
      call knl
    end
  end
  if ge r 0
    cap = call blk_sectors r
    call pr_BLKCAP
    call kdec cap
    call knl
    ok = call blk_selftest r 2048 24 77
    call t_begin ok
    call pr_T_VIO
    call knl
    ok = call blk_selftest r 5 1 99
    call t_begin ok
    call pr_T_BLK1
    call knl
    a = static BT1
    e = call blk_rw r 0 cap 1 a
    ok = 0
    if ne e 0
      ok = 1
    end
    call t_begin ok
    call pr_T_BLKEND
    call knl
  else
    call pr_NODISK
    call knl
  end
endfn
