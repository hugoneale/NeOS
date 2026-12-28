; shell/disktest.p: the test of the disk service from inside the running system (tests/test_os_disk.py). With `disktest` on the
; kernel's command line, a few seconds after the desktop is up, the shell's thread writes a file of 768 KiB to the drive (the test drive is small) while the
; disk service is ended three times in the middle of a request, reads it back, and says on the serial line what it found. When
; the file is already there (the start after that one) it is only read and compared: what was written with the service dying
; under it has to be what is on the drive.
;   debug console: 'd1' written and read back right, 'd0' not; 'e1' found right after a restart, 'e0' not
const DKT_BLOCKS 192
static DKG 32
static DKB 4096
static DKP 16

fn dkt_say k:i64 !hw
  call atext k
  b = static ATB
  for i 0 200
    c = ld8 b i
    if eq c 0
      break
    end
    call rpt_ser c
  end
endfn

fn dkt_num v:i64 !hw
  d = 1000000000
  on = 0
  while ne d 0
    q = udiv v d
    v = urem v d
    if ne q 0
      on = 1
    end
    if eq d 1
      on = 1
    end
    if ne on 0
      c = add q 48
      call rpt_ser c
    end
    d = udiv d 10
  end
endfn

fn dkt_fill i:i64
  b = static DKB
  x = mul i 0x9e3779b97f4a7c15
  for j 0 512
    v = add x j
    v = xor v 0x5a5a5a5a
    st64 b j v
    x = add x i
  end
endfn

; how many of the file's blocks are what dkt_fill makes
fn dkt_right -> i64 !hw
  p = static DKP
  b = static DKB
  fd = call vfs_open p 13 1
  if lt fd 0
    ret -1
  end
  good = 0
  for i 0 DKT_BLOCKS
    got = call vfs_read fd b 4096
    if ne got 4096
      break
    end
    ok = 1
    x = mul i 0x9e3779b97f4a7c15
    for j 0 512
      v = add x j
      v = xor v 0x5a5a5a5a
      w = ld64 b j
      if ne w v
        ok = 0
      end
      x = add x i
    end
    good = add good ok
  end
  x = call vfs_close fd
  ret good
endfn

fn dkt_tick !hw
  g = static DKG
  done = ld64 g 0
  if ne done 0
    ret
  end
  st = call gget G_STAGE
  if ne st 2
    ret
  end
  p = 0x747365746b736964
  x = call cmd_has p 8
  if eq x 0
    st64 g 0 1
    ret
  end
  now = call ticks_now
  t0 = ld64 g 1
  if eq t0 0
    st64 g 1 now
    ret
  end
  dt = sub now t0
  if ult dt 500
    ret
  end
  st64 g 0 1
  ; "/disktest.bin"
  pa = static DKP
  st64 pa 0 0x7365746b7369642f
  st64 pa 1 0x6e69622e74
  b = static DKB
  have = call vfs_stat pa 13
  if eq have 0
    good = call dkt_right
    call dkt_say AT_DKT_AGAIN
    call dkt_num good
    call rpt_ser 13
    call rpt_ser 10
    outb 0xe9 101
    c = 48
    if eq good DKT_BLOCKS
      c = 49
    end
    outb 0xe9 c
    ret
  end
  ends0 = call rblk_stat 2
  call rblk_arm 3
  fd = call vfs_open pa 13 14
  wrote = 0
  if ge fd 0
    for i 0 DKT_BLOCKS
      call dkt_fill i
      w = call vfs_write fd b 4096
      if ne w 4096
        break
      end
      wrote = add wrote 1
    end
    x = call vfs_close fd
  end
  x = call vfs_sync
  call blk_flush
  call rblk_arm 0
  good = call dkt_right
  ends = call rblk_stat 2
  ends = sub ends ends0
  call dkt_say AT_DKT_WROTE
  call dkt_num wrote
  call dkt_say AT_DKT_READ
  call dkt_num good
  call dkt_say AT_DKT_ENDS
  call dkt_num ends
  call rpt_ser 13
  call rpt_ser 10
  outb 0xe9 100
  c = 48
  if eq good DKT_BLOCKS
    if eq wrote DKT_BLOCKS
      c = 49
    end
  end
  outb 0xe9 c
endfn
