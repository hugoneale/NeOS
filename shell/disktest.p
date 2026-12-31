; shell/disktest.p: the test of the disk service from inside the running system (tests/test_os_disk.py). With `disktest` on the
; kernel's command line, a few seconds after the desktop is up, the shell's thread writes a file of 768 KiB to the drive (the test drive is small) while the
; disk service is ended three times in the middle of a request, reads it back, and says on the serial line what it found. When
; the file is already there (the start after that one) it is only read and compared: what was written with the service dying
; under it has to be what is on the drive.
; Then the same with a second file of 440 KiB and the files service (svc/files.p) ended three times, and last the first file
; once more with nothing ended, for the time it takes.
;   debug console: 'd1' written and read back right with the disk service ending, 'd0' not; 'f1' / 'f0' the same for the files
;   service; after a restart 'e1' / 'e0' for the first file and 'h1' / 'h0' for the second
const DKT_BLOCKS 192
const DKT_FBLOCKS 110
static DKBAR 32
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

; how many of the first n blocks of the file (its path of pn bytes is in DKP) are what dkt_fill makes
fn dkt_right pn:i64 n:i64 -> i64 !hw
  p = static DKP
  b = static DKB
  fd = call vfs_open p pn 1
  if lt fd 0
    ret -1
  end
  good = 0
  for i 0 n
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

; write n blocks to the file; how many went
fn dkt_write pn:i64 n:i64 -> i64 !hw
  p = static DKP
  b = static DKB
  fd = call vfs_open p pn 14
  wrote = 0
  if ge fd 0
    for i 0 n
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
  ret wrote
endfn

; "/disktest.bin" (13 bytes) or "/filetest.bin"
fn dkt_path which:i64
  pa = static DKP
  st64 pa 0 0x7365746b7369642f
  if ne which 0
    st64 pa 0 0x736574656c69662f
  end
  st64 pa 1 0x6e69622e74
endfn

fn dkt_mark c:i64 ok:i64 !hw
  outb 0xe9 c
  d = add ok 48
  outb 0xe9 d
endfn

fn dkt_tick !hw
  g = static DKBAR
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
  pa = static DKP
  call dkt_path 0
  have = call vfs_stat pa 13
  if eq have 0
    ; the start after the one that wrote them: both files have to be on the drive as written
    good = call dkt_right 13 DKT_BLOCKS
    call dkt_say AT_DKT_AGAIN
    call dkt_num good
    call rpt_ser 13
    call rpt_ser 10
    ok = 0
    if eq good DKT_BLOCKS
      ok = 1
    end
    call dkt_mark 101 ok
    call dkt_path 1
    good = call dkt_right 13 DKT_FBLOCKS
    call dkt_say AT_DKT_FAGAIN
    call dkt_num good
    call rpt_ser 13
    call rpt_ser 10
    ok = 0
    if eq good DKT_FBLOCKS
      ok = 1
    end
    call dkt_mark 104 ok
    ret
  end
  ; the disk service ended in the middle of requests
  ; (or the USB service, when the drive NeOS runs from is a USB drive: tests/test_os_usb.py)
  ends0 = call rblk_stat 2
  x = call uc_stat 2
  ends0 = add ends0 x
  call rblk_arm 3
  call uc_arm 3
  t1 = call ticks_now
  wrote = call dkt_write 13 DKT_BLOCKS
  call blk_flush
  call rblk_arm 0
  call uc_arm 0
  good = call dkt_right 13 DKT_BLOCKS
  ends = call rblk_stat 2
  x = call uc_stat 2
  ends = add ends x
  ends = sub ends ends0
  call dkt_say AT_DKT_WROTE
  call dkt_num wrote
  call dkt_say AT_DKT_READ
  call dkt_num good
  call dkt_say AT_DKT_ENDS
  call dkt_num ends
  call rpt_ser 13
  call rpt_ser 10
  ok = 0
  if eq good DKT_BLOCKS
    if eq wrote DKT_BLOCKS
      ok = 1
    end
  end
  call dkt_mark 100 ok
  ; the files service ended in the middle of requests
  call dkt_path 1
  ends0 = call fc_stat 1
  call fc_arm 3
  wrote = call dkt_write 13 DKT_FBLOCKS
  call fc_arm 0
  good = call dkt_right 13 DKT_FBLOCKS
  ends = call fc_stat 1
  ends = sub ends ends0
  call dkt_say AT_DKT_FWROTE
  call dkt_num wrote
  call dkt_say AT_DKT_READ
  call dkt_num good
  call dkt_say AT_DKT_ENDS
  call dkt_num ends
  call rpt_ser 13
  call rpt_ser 10
  ok = 0
  if eq good DKT_FBLOCKS
    if eq wrote DKT_FBLOCKS
      ok = 1
    end
  end
  call dkt_mark 102 ok
  ; how long it takes with nobody ending anything: the same file once more, written, then read
  call dkt_path 0
  t1 = call ticks_now
  wrote = call dkt_write 13 DKT_BLOCKS
  call blk_flush
  t2 = call ticks_now
  good = call dkt_right 13 DKT_BLOCKS
  t3 = call ticks_now
  call dkt_say AT_DKT_SPEED
  t2 = sub t2 t1
  call dkt_num t2
  call dkt_say AT_DKT_SPEED2
  t3 = sub t3 t1
  t3 = sub t3 t2
  call dkt_num t3
  call rpt_ser 13
  call rpt_ser 10
endfn
