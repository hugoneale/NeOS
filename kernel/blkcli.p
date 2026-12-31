; The kernel's side of the disk service (svc/disk.p), in the system image in place of kernel/blkdrv.p. virtio-blk, AHCI and NVMe
; controllers are driven by a process outside the kernel; what the block layer (kernel/blk.p) needs from them it asks for here.
; The drivers' sources are in this image too, for one use: blk_emergency, when the kernel has stopped.
; A drive of the service is a row of kind 6 in the block table: word 2 is its number at the service, word 3 what it is there
; (1 virtio, 2 ahci, 3 nvme).
;
; A request is five words: what, the drive, the first sector, how many sectors (at most 16). The answer is one word, 0 when it
; went well. The sectors themselves do not go through messages: the service names the buffer it reads into and writes from when
; it says hello, and the kernel copies between that buffer in the service's memory and the caller's.
;   1 hello   answer: how many drives, the buffer's address, then kind and sectors of each
;   2 read    3 write    4 flush (every drive writes out what it holds in its own memory)
;
; Legacy IDE stays in the kernel: its ports are not the kind a device's base registers describe, so nothing could hand them out.
;
; When the service is gone the caller waits here: the watcher (kernel/svc.p) starts a new one, this side says hello again, checks
; that the drives are the same, and asks again. Reading or writing sectors twice does no harm, so nothing is lost; the caller
; only sees a pause.
const RB_WAIT 3000
const RB_TRIES 40
static RBS 128
; RBS: 0 link end + 1, 1 how often the service was found, 2 lock, 3 the service's number + 1, 4 its buffer, 5 drives it has,
;      6 requests, 7 times a request was asked again, 8 times left to end the service in the middle of a request (the test,
;      shell/disktest.p), 9 requests since that was asked for
static RBQ 64
static RBA 256
static RBN 16

fn rb_take !hw
  s = static RBS
  loop
    f = call irq_save
    l = ld64 s 2
    if eq l 0
      st64 s 2 1
      call irq_restore f
      ret
    end
    call irq_restore f
    call sched_sleep 1
  end
endfn

fn rb_give
  s = static RBS
  st64 s 2 0
endfn

fn rb_drop !hw
  s = static RBS
  e = ld64 s 0
  if ne e 0
    e = sub e 1
    call kl_unlink e
    st64 s 0 0
  end
endfn

; one request and its answer in RBA; the number of bytes that came, negative when the service did not answer
fn rb_ask op:i64 a1:i64 a2:i64 a3:i64 -> i64 !hw
  s = static RBS
  q = static RBQ
  a = static RBA
  e = ld64 s 0
  if eq e 0
    ret -1
  end
  e = sub e 1
  st64 q 0 op
  st64 q 1 a1
  st64 q 2 a2
  st64 q 3 a3
  st64 q 4 0
  r = call kl_send e q 40 100
  left = ld64 s 8
  if ne left 0
    if ne op 1
      c = ld64 s 9
      c = add c 1
      st64 s 9 c
      c = urem c 50
      if eq c 25
        left = sub left 1
        st64 s 8 left
        sv = ld64 s 3
        sv = sub sv 1
        call svc_kill sv 0
      end
    end
  end
  if eq r 0
    r = call kl_recv e a 256 RB_WAIT
  end
  if lt r 8
    call rb_drop
    ret -1
  end
  ret r
endfn

; find the service and learn its drives. first: fill the block table; otherwise the drives must be the ones it had before.
; 0 when it is there
fn rb_hello first:i64 -> i64 !hw
  s = static RBS
  a = static RBA
  call rb_drop
  nm = static RBN
  st64 nm 0 0x7369642f6e75722f
  st8 nm 8 107
  e = call kl_link nm 9
  if lt e 0
    ret -1
  end
  e = add e 1
  st64 s 0 e
  r = call rb_ask 1 0 0 0
  if lt r 16
    ret -1
  end
  n = ld64 a 0
  if ugt n BLK_MAX
    call rb_drop
    ret -1
  end
  bva = ld64 a 1
  st64 s 4 bva
  if ne first 0
    st64 s 5 n
    for i 0 n
      j = shl i 1
      j = add j 2
      k = ld64 a j
      j = add j 1
      sec = ld64 a j
      d = call blk_add 6 sec i k 0
    end
  else
    was = ld64 s 5
    if ne n was
      call rb_drop
      ret -2
    end
    t = static BLKT
    cnt = call blk_count
    for d 0 cnt
      kind = call blk_kind d
      if eq kind 6
        row = call blk_row d
        j = add row 2
        i = ld64 t j
        j = add row 1
        sec = ld64 t j
        j = shl i 1
        j = add j 3
        now = ld64 a j
        if ne now sec
          call rb_drop
          ret -2
        end
      end
    end
  end
  x = ld64 s 1
  x = add x 1
  st64 s 1 x
  ret 0
endfn

; copy n bytes between b (from byte off) and the service's buffer; 0 when done. The link is looked at under the kernel's lock,
; so the service's memory cannot go away in the middle
fn rb_copy out:i64 b:buf off:i64 n:i64 -> i64 !hw
  s = static RBS
  e = ld64 s 0
  if eq e 0
    ret -1
  end
  e = sub e 1
  bva = ld64 s 4
  w = slice b off n
  f = call irq_save
  pid = call kl_peer e
  r = -1
  if gt pid 0
    if ne out 0
      r = call ucopy_out pid bva w n
    else
      r = call ucopy_in pid bva w n
    end
  end
  call irq_restore f
  ret r
endfn

; one chunk of at most 16 sectors with the service as it is now (iw: its drive * 2 + 1 for a write); 0 when done, -1 when the service has to be found again,
; any other value is the drive's own refusal
fn rb_once iw:i64 lba:i64 n:i64 b:buf off:i64 -> i64 !hw
  a = static RBA
  i = shr iw 1
  wr = and iw 1
  nb = shl n 9
  if ne wr 0
    r = call rb_copy 1 b off nb
    if ne r 0
      ret -1
    end
    r = call rb_ask 3 i lba n
    if lt r 0
      ret -1
    end
    r = ld64 a 0
    if eq r -1
      r = -5
    end
    ret r
  end
  r = call rb_ask 2 i lba n
  if lt r 0
    ret -1
  end
  r = ld64 a 0
  if ne r 0
    if eq r -1
      r = -5
    end
    ret r
  end
  r = call rb_copy 0 b off nb
  if ne r 0
    ret -1
  end
  ret 0
endfn

; wait for the service to be there again; 0 when it is
fn rb_again !hw -> i64
  s = static RBS
  x = ld64 s 7
  x = add x 1
  st64 s 7 x
  for k 0 RB_TRIES
    r = call rb_hello 0
    if eq r 0
      ret 0
    end
    if eq r -2
      ret -2
    end
    call sched_sleep 25
  end
  ret -1
endfn

fn rblk_rw d:i64 wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  t = static BLKT
  s = static RBS
  row = call blk_row d
  j = add row 2
  i = ld64 t j
  call rb_take
  x = ld64 s 6
  x = add x 1
  st64 s 6 x
  done = 0
  rc = 0
  while ult done n
    c = sub n done
    if ugt c BLK_BNC_SECT
      c = BLK_BNC_SECT
    end
    off = shl done 9
    l = add lba done
    iw = shl i 1
    iw = or iw wr
    rc = call rb_once iw l c b off
    if eq rc -1
      rc = call rb_again
      if ne rc 0
        rc = -7
        break
      end
    else
      if ne rc 0
        break
      end
      done = add done c
    end
  end
  call rb_give
  ret rc
endfn

fn rblk_flush !hw
  s = static RBS
  n = ld64 s 5
  if eq n 0
    ret
  end
  call rb_take
  for k 0 3
    r = call rb_ask 4 0 0 0
    if ge r 0
      break
    end
    r = call rb_again
    if ne r 0
      break
    end
  end
  call rb_give
endfn

; the test: end the service in the middle of the next n requests that are 50 apart (0: stop that)
fn rblk_arm n:i64
  s = static RBS
  st64 s 8 n
  st64 s 9 0
endfn

; what the Terminal and the tests can ask: 0 drives at the service, 1 requests, 2 asked again, 3 times the service was found
fn rblk_stat i:i64 -> i64
  s = static RBS
  k = 5
  if eq i 1
    k = 6
  end
  if eq i 2
    k = 7
  end
  if eq i 3
    k = 1
  end
  r = ld64 s k
  ret r
endfn

; A kernel that has stopped cannot ask a process for anything: nothing is scheduled any more. For the one sector it wants to
; leave behind (kernel/trace.p) it has the three drivers a second time, and they run only here: the controllers are found and
; reset as at a first start, whatever the service was doing with them, and the sector is written by the kernel itself.
; d is the drive's row in the block table as it was. 0 when the sector is on the drive
fn blk_emergency d:i64 lba:i64 b:buf -> i64 !hw
  t = static BLKT
  kind = call blk_kind d
  if ne kind 6
    ret -1
  end
  row = call blk_row d
  j = add row 2
  i = ld64 t j
  ; the service's table had its drives in the order these three find them
  st64 t 0 0
  r = call vblk_init
  r = call ahci_init
  r = call nvme_init
  n = call blk_count
  if uge i n
    ret -1
  end
  bp = call blk_bounce
  bw = phys bp 512
  for k 0 64
    x = ld64 b k
    st64 bw k x
  end
  row = call blk_row i
  kind = call blk_kind i
  dw = shl i 1
  dw = or dw 1
  rc = call blk_drv_rw kind row dw lba 1
  if eq kind 2
    r = call ahci_cmd row 0 0 0 0xea
  end
  if eq kind 3
    r = call nvme_flush
  end
  ret rc
endfn

; the drivers that are still in the kernel; 1 to 3 only ever run from blk_emergency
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

; the disk service's drives are asked through rblk_flush
fn blk_drv_flush !hw
  call ide_flush
  call bdrv_flush
endfn

; start the disk service and take its drives into the block table, then the IDE drives. Called once, when NeBoot looks for the
; drive NeOS is on; the watcher's thread is running by then
fn blk_drv_probe !hw
  s = static RBS
  sv = ld64 s 3
  if eq sv 0
    sv = call svc_add SVI_DISK SVC_DISK_CLASS 0x6b736964
    if ge sv 0
      x = add sv 1
      st64 s 3 x
      pid = call svc_start sv
      ; it looks at every controller before it answers: a slow drive takes its time
      call rb_take
      for k 0 400
        r = call rb_hello 1
        if eq r 0
          break
        end
        call sched_sleep 5
      end
      call rb_give
    end
  end
  r = call ide_init
  call ublk_probe
endfn
